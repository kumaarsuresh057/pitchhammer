import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/auction_room.dart';
import '../models/player.dart';
import 'auction_backend.dart';
import 'auction_engine.dart';
import 'firebase_bootstrap.dart';

/// Real-time online multi-phone auction backend powered by Cloud Firestore.
/// Uses transactions for every bid and hammer action so concurrent bids from
/// multiple team owners never overwrite each other or violate credit caps.
class FirestoreAuctionBackend implements AuctionBackend {
  static const String _collection = 'auction_rooms';

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _rooms => _db.collection(_collection);

  @override
  bool get isOnline => true;

  @override
  String get currentUserId => FirebaseBootstrap.currentUid;

  Future<AuctionRoom> _transact(String roomId, AuctionRoom Function(AuctionRoom room) fn) {
    final docRef = _rooms.doc(roomId);
    return _db.runTransaction<AuctionRoom>((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists || snap.data() == null) {
        throw const AuctionException('Auction room not found online.');
      }
      final current = AuctionRoom.fromJson(snap.data()!);
      final updated = fn(current);
      tx.set(docRef, updated.toJson());
      return updated;
    });
  }

  @override
  Future<List<AuctionRoom>> listRooms() async {
    final query = await _rooms.orderBy('updatedAt', descending: true).limit(30).get();
    return query.docs.map((d) => AuctionRoom.fromJson(d.data())).toList();
  }

  @override
  Future<AuctionRoom?> findRoomByCode(String code) async {
    final normalized = code.trim().toUpperCase();
    final query = await _rooms.where('code', isEqualTo: normalized).limit(1).get();
    if (query.docs.isEmpty) return null;
    return AuctionRoom.fromJson(query.docs.first.data());
  }

  @override
  Stream<AuctionRoom?> watchRoom(String roomId) {
    return _rooms.doc(roomId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return AuctionRoom.fromJson(snap.data()!);
    });
  }

  @override
  Future<AuctionRoom> createRoom(AuctionRoom room) async {
    final onlineRoom = room.copyWith(isOnline: true, hostUid: currentUserId);
    await _rooms.doc(onlineRoom.id).set(onlineRoom.toJson());
    return onlineRoom;
  }

  @override
  Future<void> deleteRoom(String roomId) async {
    await _rooms.doc(roomId).delete();
  }

  @override
  Future<AuctionRoom> claimTeam({
    required String roomId,
    required String teamId,
    required String ownerName,
  }) =>
      _transact(
        roomId,
        (r) => AuctionEngine.claimTeam(r, teamId: teamId, ownerUid: currentUserId, ownerName: ownerName),
      );

  @override
  Future<AuctionRoom> bringPlayerToBlock({required String roomId, required String playerId}) =>
      _transact(roomId, (r) => AuctionEngine.bringPlayerToBlock(r, playerId));

  @override
  Future<AuctionRoom> bringNextPendingPlayer(String roomId) =>
      _transact(roomId, AuctionEngine.bringNextPendingPlayer);

  @override
  Future<AuctionRoom> placeBid({required String roomId, required String teamId, int? customAmount}) =>
      _transact(
        roomId,
        (r) => AuctionEngine.placeBid(
          r,
          teamId: teamId,
          placedByUid: currentUserId,
          customAmount: customAmount,
        ),
      );

  @override
  Future<AuctionRoom> undoLastBid(String roomId) => _transact(roomId, AuctionEngine.undoLastBid);

  @override
  Future<AuctionRoom> markSold(String roomId) => _transact(roomId, AuctionEngine.markSold);

  @override
  Future<AuctionRoom> markUnsold(String roomId) => _transact(roomId, AuctionEngine.markUnsold);

  @override
  Future<AuctionRoom> undoLastSale(String roomId) => _transact(roomId, AuctionEngine.undoLastSale);

  @override
  Future<AuctionRoom> reauctionUnsold(String roomId) =>
      _transact(roomId, AuctionEngine.reauctionUnsold);

  @override
  Future<AuctionRoom> addPlayers({required String roomId, required List<Player> players}) =>
      _transact(roomId, (r) => AuctionEngine.addPlayers(r, players));

  @override
  Future<AuctionRoom> updatePlayer({required String roomId, required Player player}) =>
      _transact(roomId, (r) => AuctionEngine.updatePlayer(r, player));

  @override
  Future<AuctionRoom> removePlayer({required String roomId, required String playerId}) =>
      _transact(roomId, (r) => AuctionEngine.removePlayer(r, playerId));

  @override
  Future<AuctionRoom> resetAuction(String roomId) => _transact(roomId, AuctionEngine.resetAuction);
}
