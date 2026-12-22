import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/auction_room.dart';
import '../models/bid_slab.dart';
import '../models/player.dart';
import '../models/player_role.dart';
import '../models/role_limit.dart';
import '../models/team.dart';
import '../data/sample_players.dart';
import '../services/auction_backend.dart';
import '../services/firebase_bootstrap.dart';
import '../services/firestore_auction_backend.dart';
import '../services/local_auction_backend.dart';

const _uuid = Uuid();

enum RoomViewMode {
  auctioneer('Auctioneer'),
  owner('Team Owner');

  final String label;
  const RoomViewMode(this.label);
}

class AuctionController extends ChangeNotifier {
  final LocalAuctionBackend _localBackend = LocalAuctionBackend();
  FirestoreAuctionBackend? _firestoreBackend;

  AuctionBackend get activeBackend {
    if (FirebaseBootstrap.isAvailable) {
      _firestoreBackend ??= FirestoreAuctionBackend();
      return _firestoreBackend!;
    }
    return _localBackend;
  }

  bool get isOnlineBackendAvailable => FirebaseBootstrap.isAvailable;

  List<AuctionRoom> _rooms = [];
  List<AuctionRoom> get rooms => _rooms;

  AuctionRoom? _activeRoom;
  AuctionRoom? get activeRoom => _activeRoom;

  StreamSubscription<AuctionRoom?>? _roomSub;

  RoomViewMode _viewMode = RoomViewMode.auctioneer;
  RoomViewMode get viewMode => _viewMode;

  String? _activeTeamId;
  String? get activeTeamId => _activeTeamId;

  bool _busy = false;
  bool get busy => _busy;

  String? _lastError;
  String? get lastError => _lastError;

  Future<void> initialize() async {
    await refreshRooms();
  }

  Future<void> refreshRooms() async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      _rooms = await activeBackend.listRooms();
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<AuctionRoom> createRoom({
    required String name,
    required int squadSize,
    required int startingCredits,
    required int defaultBasePrice,
    required Map<PlayerRole, RoleLimit> roleLimits,
    required List<BidSlab> bidSlabs,
    required List<Team> teams,
    required bool includeSamplePlayers,
    int? sampleCount,
  }) async {
    final validationError = RoleLimit.validateLimits(roleLimits, squadSize);
    if (validationError != null) {
      throw AuctionException(validationError);
    }
    if (teams.length < 2) {
      throw const AuctionException('Add at least 2 teams to start an auction.');
    }

    final now = DateTime.now();
    final players = includeSamplePlayers
        ? generateSamplePlayers(
            teamCount: teams.length,
            squadSize: squadSize,
            defaultBasePrice: defaultBasePrice,
            targetCount: sampleCount,
          )
        : <Player>[];

    final room = AuctionRoom(
      id: _uuid.v4(),
      code: generateRoomCode(),
      name: name.trim().isEmpty ? 'PitchHammer League' : name.trim(),
      squadSize: squadSize,
      defaultStartingCredits: startingCredits,
      defaultBasePrice: defaultBasePrice,
      roleLimits: roleLimits,
      bidSlabs: bidSlabs.isEmpty ? BidSlab.defaultSlabs() : bidSlabs,
      teams: teams,
      players: players,
      hostUid: activeBackend.currentUserId,
      isOnline: activeBackend.isOnline,
      createdAt: now,
      updatedAt: now,
    );

    final created = await activeBackend.createRoom(room);
    await refreshRooms();
    await openRoom(created, mode: RoomViewMode.auctioneer);
    return created;
  }

  Future<AuctionRoom?> findRoomByCode(String code) async {
    return activeBackend.findRoomByCode(code);
  }

  Future<void> openRoom(
    AuctionRoom room, {
    RoomViewMode mode = RoomViewMode.auctioneer,
    String? teamId,
  }) async {
    await _roomSub?.cancel();
    _activeRoom = room;
    _viewMode = mode;
    _activeTeamId = teamId ?? (room.teams.isNotEmpty ? room.teams.first.id : null);
    _lastError = null;
    notifyListeners();

    _roomSub = activeBackend.watchRoom(room.id).listen(
      (updated) {
        if (updated != null) {
          _activeRoom = updated;
          if (_activeTeamId == null && updated.teams.isNotEmpty) {
            _activeTeamId = updated.teams.first.id;
          }
          notifyListeners();
        }
      },
      onError: (Object err) {
        _lastError = err.toString();
        notifyListeners();
      },
    );
  }

  Future<void> closeRoom() async {
    await _roomSub?.cancel();
    _roomSub = null;
    _activeRoom = null;
    notifyListeners();
    await refreshRooms();
  }

  Future<void> deleteRoom(String roomId) async {
    await activeBackend.deleteRoom(roomId);
    if (_activeRoom?.id == roomId) {
      await closeRoom();
    } else {
      await refreshRooms();
    }
  }

  bool get isCurrentUserHost {
    final room = _activeRoom;
    if (room == null) return false;
    return !room.isOnline || room.hostUid == activeBackend.currentUserId;
  }

  void setViewMode(RoomViewMode mode) {
    if (mode == RoomViewMode.auctioneer && !isCurrentUserHost) return;
    _viewMode = mode;
    notifyListeners();
  }

  void selectActiveTeam(String teamId) {
    _activeTeamId = teamId;
    notifyListeners();
  }

  Future<void> claimTeam({required String teamId, required String ownerName}) async {
    final room = _activeRoom;
    if (room == null) return;
    final updated = await activeBackend.claimTeam(
      roomId: room.id,
      teamId: teamId,
      ownerName: ownerName,
    );
    _activeRoom = updated;
    _activeTeamId = teamId;
    _viewMode = RoomViewMode.owner;
    notifyListeners();
  }

  Future<void> bringPlayerToBlock(String playerId) => _run(
        () => activeBackend.bringPlayerToBlock(roomId: _requireRoomId(), playerId: playerId),
      );

  Future<void> bringNextPendingPlayer() => _run(
        () => activeBackend.bringNextPendingPlayer(_requireRoomId()),
      );

  Future<void> placeBid({required String teamId, int? customAmount}) => _run(
        () => activeBackend.placeBid(
          roomId: _requireRoomId(),
          teamId: teamId,
          customAmount: customAmount,
        ),
      );

  Future<void> undoLastBid() => _run(
        () => activeBackend.undoLastBid(_requireRoomId()),
      );

  Future<void> markSold() => _run(
        () => activeBackend.markSold(_requireRoomId()),
      );

  Future<void> markUnsold() => _run(
        () => activeBackend.markUnsold(_requireRoomId()),
      );

  Future<void> undoLastSale() => _run(
        () => activeBackend.undoLastSale(_requireRoomId()),
      );

  Future<void> reauctionUnsold() => _run(
        () => activeBackend.reauctionUnsold(_requireRoomId()),
      );

  Future<void> addPlayers(List<Player> players) => _run(
        () => activeBackend.addPlayers(roomId: _requireRoomId(), players: players),
      );

  Future<void> updatePlayer(Player player) => _run(
        () => activeBackend.updatePlayer(roomId: _requireRoomId(), player: player),
      );

  Future<void> removePlayer(String playerId) => _run(
        () => activeBackend.removePlayer(roomId: _requireRoomId(), playerId: playerId),
      );

  Future<void> resetAuction() => _run(
        () => activeBackend.resetAuction(_requireRoomId()),
      );

  String _requireRoomId() {
    final room = _activeRoom;
    if (room == null) throw const AuctionException('No active room selected.');
    return room.id;
  }

  Future<void> _run(Future<AuctionRoom> Function() action) async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      final updated = await action();
      _activeRoom = updated;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _roomSub?.cancel();
    super.dispose();
  }
}
