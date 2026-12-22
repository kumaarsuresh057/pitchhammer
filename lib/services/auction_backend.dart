import 'dart:math' as math;

import '../models/auction_room.dart';
import '../models/player.dart';

class AuctionException implements Exception {
  final String message;
  const AuctionException(this.message);

  @override
  String toString() => message;
}

abstract class AuctionBackend {
  bool get isOnline;
  String get currentUserId;

  Future<List<AuctionRoom>> listRooms();
  Future<AuctionRoom?> findRoomByCode(String code);
  Stream<AuctionRoom?> watchRoom(String roomId);

  Future<AuctionRoom> createRoom(AuctionRoom room);
  Future<void> deleteRoom(String roomId);

  Future<AuctionRoom> claimTeam({
    required String roomId,
    required String teamId,
    required String ownerName,
  });

  Future<AuctionRoom> bringPlayerToBlock({
    required String roomId,
    required String playerId,
  });

  Future<AuctionRoom> bringNextPendingPlayer(String roomId);

  Future<AuctionRoom> placeBid({
    required String roomId,
    required String teamId,
    int? customAmount,
  });

  Future<AuctionRoom> undoLastBid(String roomId);

  Future<AuctionRoom> markSold(String roomId);

  Future<AuctionRoom> markUnsold(String roomId);

  Future<AuctionRoom> undoLastSale(String roomId);

  Future<AuctionRoom> reauctionUnsold(String roomId);

  Future<AuctionRoom> addPlayers({
    required String roomId,
    required List<Player> players,
  });

  Future<AuctionRoom> updatePlayer({
    required String roomId,
    required Player player,
  });

  Future<AuctionRoom> removePlayer({
    required String roomId,
    required String playerId,
  });

  Future<AuctionRoom> resetAuction(String roomId);
}

String generateRoomCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rng = math.Random.secure();
  return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
}
