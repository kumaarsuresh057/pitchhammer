import 'package:flutter_test/flutter_test.dart';
import 'package:pitchhammer/models/auction_room.dart';
import 'package:pitchhammer/models/bid_slab.dart';
import 'package:pitchhammer/models/player.dart';
import 'package:pitchhammer/models/player_role.dart';
import 'package:pitchhammer/models/role_limit.dart';
import 'package:pitchhammer/models/team.dart';
import 'package:pitchhammer/services/auction_backend.dart';
import 'package:pitchhammer/services/auction_engine.dart';

AuctionRoom _buildTestRoom({
  int squadSize = 4,
  int startingCredits = 300,
  int defaultBasePrice = 20,
  Map<PlayerRole, RoleLimit>? roleLimits,
  List<Player>? players,
}) {
  final now = DateTime(2026, 12, 22);
  return AuctionRoom(
    id: 'room-1',
    code: 'TST123',
    name: 'Test Cup',
    squadSize: squadSize,
    defaultStartingCredits: startingCredits,
    defaultBasePrice: defaultBasePrice,
    roleLimits: roleLimits ??
        const {
          PlayerRole.batsman: RoleLimit(min: 1, max: 2),
          PlayerRole.wicketKeeper: RoleLimit(min: 1, max: 1),
          PlayerRole.allRounder: RoleLimit(min: 0, max: 2),
          PlayerRole.bowler: RoleLimit(min: 1, max: 2),
        },
    bidSlabs: BidSlab.defaultSlabs(),
    teams: const [
      Team(id: 't1', name: 'Royal Strikers', shortName: 'RST', colorValue: 0xFF3B82F6, startingCredits: 300),
      Team(id: 't2', name: 'Super Kings', shortName: 'SPK', colorValue: 0xFFF59E0B, startingCredits: 300),
    ],
    players: players ??
        const [
          Player(id: 'p1', name: 'Bat A', role: PlayerRole.batsman, basePrice: 50, auctionOrder: 0),
          Player(id: 'p2', name: 'Bat B', role: PlayerRole.batsman, basePrice: 20, auctionOrder: 1),
          Player(id: 'p3', name: 'WK A', role: PlayerRole.wicketKeeper, basePrice: 20, auctionOrder: 2),
          Player(id: 'p4', name: 'Bowl A', role: PlayerRole.bowler, basePrice: 20, auctionOrder: 3),
          Player(id: 'p5', name: 'AR A', role: PlayerRole.allRounder, basePrice: 20, auctionOrder: 4),
          Player(id: 'p6', name: 'Bat C', role: PlayerRole.batsman, basePrice: 20, auctionOrder: 5),
        ],
    hostUid: 'host',
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  test('RoleLimit validates sums against squad size 15', () {
    expect(RoleLimit.validateLimits(RoleLimit.defaultFor15(), 15), isNull);

    final invalidMin = {
      PlayerRole.batsman: const RoleLimit(min: 6, max: 8),
      PlayerRole.wicketKeeper: const RoleLimit(min: 2, max: 4),
      PlayerRole.allRounder: const RoleLimit(min: 4, max: 6),
      PlayerRole.bowler: const RoleLimit(min: 5, max: 7),
    };
    expect(RoleLimit.validateLimits(invalidMin, 15), isNotNull);
  });

  test('Tiered bid slabs apply correct increments across boundaries', () {
    final room = _buildTestRoom();
    expect(room.incrementFor(50), 10);
    expect(room.incrementFor(199), 10);
    expect(room.incrementFor(200), 25);
    expect(room.incrementFor(499), 25);
    expect(room.incrementFor(500), 50);
    expect(room.incrementFor(999), 50);
    expect(room.incrementFor(1000), 100);
    expect(room.incrementFor(2500), 100);
  });

  test('Smart Max-Bid reserves funds for remaining empty slots', () {
    var room = _buildTestRoom(squadSize: 4, startingCredits: 300);
    room = AuctionEngine.bringPlayerToBlock(room, 'p1');
    // 3 slots left after p1; cheapest 3 remaining base prices = 20 + 20 + 20 = 60
    final elig = room.evaluateBidEligibility('t1');
    expect(elig.canBid, isTrue);
    expect(elig.reserveCost, 60);
    expect(elig.maxBid, 240);
    expect(elig.nextBidAmount, 50);

    // Attempting to bid above maxBid (240) must be blocked.
    expect(
      () => AuctionEngine.placeBid(room, teamId: 't1', placedByUid: 'u1', customAmount: 250),
      throwsA(isA<AuctionException>()),
    );

    // Bidding exactly at maxBid succeeds.
    room = AuctionEngine.placeBid(room, teamId: 't1', placedByUid: 'u1', customAmount: 240);
    expect(room.highestBid?.amount, 240);
    expect(room.highestBid?.teamId, 't1');

    // Next bid uses slab 200-499 (+25) -> 265, which exceeds t2's maxBid (240).
    final t2Elig = room.evaluateBidEligibility('t2');
    expect(t2Elig.nextBidAmount, 265);
    expect(t2Elig.canBid, isFalse);
  });

  test('Role min/max fairness lock prevents impossible 15-style squads', () {
    // Squad size 4: min BAT=1, WK=1, BOWL=1, AR=0; max WK=1.
    var room = _buildTestRoom(squadSize: 4, startingCredits: 300);
    // Sell p1 (BAT) and p2 (BAT) to t1 -> t1 now has 2 BAT, 2 slots left, needs WK=1 & BOWL=1.
    room = AuctionEngine.bringPlayerToBlock(room, 'p1');
    room = AuctionEngine.placeBid(room, teamId: 't1', placedByUid: 'u1');
    room = AuctionEngine.markSold(room);

    room = AuctionEngine.bringPlayerToBlock(room, 'p2');
    room = AuctionEngine.placeBid(room, teamId: 't1', placedByUid: 'u1');
    room = AuctionEngine.markSold(room);

    // Bringing AR (p5) on block: t1 has 2 slots left and still needs 1 WK + 1 BOWL -> MUST be locked!
    room = AuctionEngine.bringPlayerToBlock(room, 'p5');
    final arElig = room.evaluateBidEligibility('t1');
    expect(arElig.canBid, isFalse);
    expect(arElig.blockReason, contains('WK'));

    // Bringing WK (p3) works for t1!
    room = AuctionEngine.bringPlayerToBlock(room, 'p3');
    expect(room.evaluateBidEligibility('t1').canBid, isTrue);
  });

  test('Undo bid, unsold re-auction, undo sale, and JSON round-trip work', () {
    var room = _buildTestRoom();
    room = AuctionEngine.bringPlayerToBlock(room, 'p1');
    room = AuctionEngine.placeBid(room, teamId: 't1', placedByUid: 'u1');
    room = AuctionEngine.placeBid(room, teamId: 't2', placedByUid: 'u2');
    expect(room.highestBid?.amount, 60);

    room = AuctionEngine.undoLastBid(room);
    expect(room.highestBid?.teamId, 't1');
    expect(room.highestBid?.amount, 50);

    room = AuctionEngine.markSold(room);
    expect(room.soldPlayers.length, 1);
    expect(room.snapshotForTeam('t1').remainingCredits, 250);

    room = AuctionEngine.undoLastSale(room);
    expect(room.soldPlayers.length, 0);
    expect(room.snapshotForTeam('t1').remainingCredits, 300);

    room = AuctionEngine.bringPlayerToBlock(room, 'p1');
    room = AuctionEngine.markUnsold(room);
    expect(room.unsoldPlayers.length, 1);

    room = AuctionEngine.reauctionUnsold(room);
    expect(room.unsoldPlayers.length, 0);
    expect(room.unsoldRound, 2);

    // JSON round-trip
    final restored = AuctionRoom.fromJson(room.toJson());
    expect(restored.code, room.code);
    expect(restored.players.length, room.players.length);
    expect(restored.teams.length, room.teams.length);
    expect(restored.unsoldRound, 2);
  });

  test('Online mode locks bidding to claimed team owner or host', () {
    var room = _buildTestRoom().copyWith(isOnline: true, hostUid: 'host-uid');
    room = AuctionEngine.claimTeam(room, teamId: 't1', ownerUid: 'owner-1', ownerName: 'Amit');
    room = AuctionEngine.bringPlayerToBlock(room, 'p1');

    // Another owner cannot bid for t1
    expect(
      () => AuctionEngine.placeBid(room, teamId: 't1', placedByUid: 'owner-2'),
      throwsA(isA<AuctionException>()),
    );

    // Another owner cannot steal t1
    expect(
      () => AuctionEngine.claimTeam(room, teamId: 't1', ownerUid: 'owner-2', ownerName: 'Fake'),
      throwsA(isA<AuctionException>()),
    );

    // Claimed owner can bid for t1
    room = AuctionEngine.placeBid(room, teamId: 't1', placedByUid: 'owner-1');
    expect(room.highestBid?.teamId, 't1');

    // Host can bid on behalf of t2 (manual override)
    room = AuctionEngine.placeBid(room, teamId: 't2', placedByUid: 'host-uid');
    expect(room.highestBid?.teamId, 't2');
  });
}
