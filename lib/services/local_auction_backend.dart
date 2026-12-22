import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/auction_room.dart';
import '../models/player.dart';
import 'auction_backend.dart';
import 'auction_engine.dart';

class LocalAuctionBackend implements AuctionBackend {
  static const _storageKey = 'pitchhammer_local_rooms_v1';

  final Map<String, AuctionRoom> _rooms = {};
  final Map<String, StreamController<AuctionRoom?>> _controllers = {};
  bool _loaded = false;

  @override
  bool get isOnline => false;

  @override
  String get currentUserId => 'local-host';

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      for (final item in list) {
        final room = AuctionRoom.fromJson(Map<String, dynamic>.from(item as Map));
        _rooms[room.id] = room;
      }
    } catch (_) {
      // Ignore corrupt cache and start fresh.
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_rooms.values.map((r) => r.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  void _emit(String roomId) {
    final ctrl = _controllers[roomId];
    if (ctrl != null && !ctrl.isClosed) {
      ctrl.add(_rooms[roomId]);
    }
  }

  Future<AuctionRoom> _mutate(String roomId, AuctionRoom Function(AuctionRoom room) fn) async {
    await _ensureLoaded();
    final existing = _rooms[roomId];
    if (existing == null) throw const AuctionException('Auction room not found.');
    final updated = fn(existing);
    _rooms[roomId] = updated;
    await _persist();
    _emit(roomId);
    return updated;
  }

  @override
  Future<List<AuctionRoom>> listRooms() async {
    await _ensureLoaded();
    final list = _rooms.values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  Future<AuctionRoom?> findRoomByCode(String code) async {
    await _ensureLoaded();
    final normalized = code.trim().toUpperCase();
    for (final room in _rooms.values) {
      if (room.code.toUpperCase() == normalized) return room;
    }
    return null;
  }

  @override
  Stream<AuctionRoom?> watchRoom(String roomId) {
    final ctrl = _controllers.putIfAbsent(
      roomId,
      () => StreamController<AuctionRoom?>.broadcast(),
    );
    () async {
      await _ensureLoaded();
      if (!ctrl.isClosed) ctrl.add(_rooms[roomId]);
    }();
    return ctrl.stream;
  }

  @override
  Future<AuctionRoom> createRoom(AuctionRoom room) async {
    await _ensureLoaded();
    final localRoom = room.copyWith(isOnline: false);
    _rooms[localRoom.id] = localRoom;
    await _persist();
    _emit(localRoom.id);
    return localRoom;
  }

  @override
  Future<void> deleteRoom(String roomId) async {
    await _ensureLoaded();
    _rooms.remove(roomId);
    await _persist();
    _emit(roomId);
  }

  @override
  Future<AuctionRoom> claimTeam({
    required String roomId,
    required String teamId,
    required String ownerName,
  }) =>
      _mutate(
        roomId,
        (r) => AuctionEngine.claimTeam(r, teamId: teamId, ownerUid: currentUserId, ownerName: ownerName),
      );

  @override
  Future<AuctionRoom> bringPlayerToBlock({required String roomId, required String playerId}) =>
      _mutate(roomId, (r) => AuctionEngine.bringPlayerToBlock(r, playerId));

  @override
  Future<AuctionRoom> bringNextPendingPlayer(String roomId) =>
      _mutate(roomId, AuctionEngine.bringNextPendingPlayer);

  @override
  Future<AuctionRoom> placeBid({required String roomId, required String teamId, int? customAmount}) =>
      _mutate(
        roomId,
        (r) => AuctionEngine.placeBid(
          r,
          teamId: teamId,
          placedByUid: currentUserId,
          customAmount: customAmount,
        ),
      );

  @override
  Future<AuctionRoom> undoLastBid(String roomId) => _mutate(roomId, AuctionEngine.undoLastBid);

  @override
  Future<AuctionRoom> markSold(String roomId) => _mutate(roomId, AuctionEngine.markSold);

  @override
  Future<AuctionRoom> markUnsold(String roomId) => _mutate(roomId, AuctionEngine.markUnsold);

  @override
  Future<AuctionRoom> undoLastSale(String roomId) => _mutate(roomId, AuctionEngine.undoLastSale);

  @override
  Future<AuctionRoom> reauctionUnsold(String roomId) =>
      _mutate(roomId, AuctionEngine.reauctionUnsold);

  @override
  Future<AuctionRoom> addPlayers({required String roomId, required List<Player> players}) =>
      _mutate(roomId, (r) => AuctionEngine.addPlayers(r, players));

  @override
  Future<AuctionRoom> updatePlayer({required String roomId, required Player player}) =>
      _mutate(roomId, (r) => AuctionEngine.updatePlayer(r, player));

  @override
  Future<AuctionRoom> removePlayer({required String roomId, required String playerId}) =>
      _mutate(roomId, (r) => AuctionEngine.removePlayer(r, playerId));

  @override
  Future<AuctionRoom> resetAuction(String roomId) => _mutate(roomId, AuctionEngine.resetAuction);
}
