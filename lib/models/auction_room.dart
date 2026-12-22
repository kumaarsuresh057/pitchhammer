import 'dart:math' as math;

import 'bid_event.dart';
import 'bid_slab.dart';
import 'player.dart';
import 'player_role.dart';
import 'role_limit.dart';
import 'team.dart';

class TeamSnapshot {
  final Team team;
  final List<Player> squad;
  final int spent;
  final int remainingCredits;
  final Map<PlayerRole, int> roleCounts;
  final int squadSize;

  const TeamSnapshot({
    required this.team,
    required this.squad,
    required this.spent,
    required this.remainingCredits,
    required this.roleCounts,
    required this.squadSize,
  });

  int get count => squad.length;
  int get remainingSlots => math.max(0, squadSize - count);
  bool get isFull => count >= squadSize;
  double get purseFraction =>
      team.startingCredits <= 0 ? 0 : (remainingCredits / team.startingCredits).clamp(0.0, 1.0);
}

class BidEligibility {
  final bool canBid;
  final int maxBid;
  final int reserveCost;
  final int nextBidAmount;
  final bool isHighestBidder;
  final String? blockReason;

  const BidEligibility({
    required this.canBid,
    required this.maxBid,
    required this.reserveCost,
    required this.nextBidAmount,
    required this.isHighestBidder,
    this.blockReason,
  });
}

class AuctionRoom {
  final String id;
  final String code;
  final String name;
  final int squadSize;
  final int defaultStartingCredits;
  final int defaultBasePrice;
  final Map<PlayerRole, RoleLimit> roleLimits;
  final List<BidSlab> bidSlabs;
  final List<Team> teams;
  final List<Player> players;
  final String? currentPlayerId;
  final List<CurrentBid> currentBidStack;
  final List<HistoryEvent> history;
  final String hostUid;
  final bool isOnline;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int unsoldRound;

  const AuctionRoom({
    required this.id,
    required this.code,
    required this.name,
    this.squadSize = 15,
    required this.defaultStartingCredits,
    required this.defaultBasePrice,
    required this.roleLimits,
    required this.bidSlabs,
    required this.teams,
    required this.players,
    this.currentPlayerId,
    this.currentBidStack = const [],
    this.history = const [],
    required this.hostUid,
    this.isOnline = false,
    required this.createdAt,
    required this.updatedAt,
    this.unsoldRound = 1,
  });

  Player? get currentPlayer {
    if (currentPlayerId == null) return null;
    for (final p in players) {
      if (p.id == currentPlayerId) return p;
    }
    return null;
  }

  CurrentBid? get highestBid => currentBidStack.isEmpty ? null : currentBidStack.last;

  int get currentBidAmount => highestBid?.amount ?? 0;

  int incrementFor(int amount) {
    final sorted = [...bidSlabs]..sort((a, b) => a.minBid.compareTo(b.minBid));
    for (final slab in sorted) {
      if (slab.matches(amount)) return math.max(1, slab.increment);
    }
    if (sorted.isNotEmpty) return math.max(1, sorted.last.increment);
    return 10;
  }

  BidSlab? activeSlabFor(int amount) {
    final sorted = [...bidSlabs]..sort((a, b) => a.minBid.compareTo(b.minBid));
    for (final slab in sorted) {
      if (slab.matches(amount)) return slab;
    }
    return sorted.isEmpty ? null : sorted.last;
  }

  int nextBidForCurrentPlayer() {
    final player = currentPlayer;
    if (player == null) return 0;
    if (highestBid == null) return player.basePrice;
    return highestBid!.amount + incrementFor(highestBid!.amount);
  }

  List<Player> get pendingPlayers =>
      players.where((p) => p.status == PlayerStatus.pending).toList()
        ..sort((a, b) => a.auctionOrder.compareTo(b.auctionOrder));

  List<Player> get soldPlayers => players.where((p) => p.status == PlayerStatus.sold).toList();

  List<Player> get unsoldPlayers => players.where((p) => p.status == PlayerStatus.unsold).toList();

  bool get isComplete =>
      currentPlayer == null &&
      pendingPlayers.isEmpty &&
      (unsoldPlayers.isEmpty || teams.every((t) => snapshotForTeam(t.id).isFull));

  Team? teamById(String? id) {
    if (id == null) return null;
    for (final t in teams) {
      if (t.id == id) return t;
    }
    return null;
  }

  TeamSnapshot snapshotForTeam(String teamId) {
    final team = teamById(teamId) ?? teams.first;
    final squad = players
        .where((p) => p.status == PlayerStatus.sold && p.soldToTeamId == team.id)
        .toList();
    final spent = squad.fold<int>(0, (sum, p) => sum + (p.soldPrice ?? 0));
    final roleCounts = {
      for (final r in PlayerRole.values) r: squad.where((p) => p.role == r).length,
    };
    return TeamSnapshot(
      team: team,
      squad: squad,
      spent: spent,
      remainingCredits: team.startingCredits - spent,
      roleCounts: roleCounts,
      squadSize: squadSize,
    );
  }

  List<TeamSnapshot> get teamSnapshots => teams.map((t) => snapshotForTeam(t.id)).toList();

  /// Minimum cost required to fill [slotsToReserve] future slots after the current lot,
  /// using the cheapest remaining base prices in the pool (padded with [defaultBasePrice]).
  int minReserveCostAfterLot(int slotsToReserve, {String? excludePlayerId}) {
    if (slotsToReserve <= 0) return 0;
    final poolPrices = players
        .where((p) =>
            p.id != excludePlayerId &&
            (p.status == PlayerStatus.pending || p.status == PlayerStatus.unsold))
        .map((p) => p.basePrice)
        .toList()
      ..sort();

    int total = 0;
    final fallbackFloor = poolPrices.isNotEmpty
        ? math.min(poolPrices.first, defaultBasePrice)
        : defaultBasePrice;

    for (int i = 0; i < slotsToReserve; i++) {
      total += i < poolPrices.length ? poolPrices[i] : fallbackFloor;
    }
    return total;
  }

  /// Smart Max-Bid for a team on a specific player (or generally if [player] is null).
  int generalMaxBidForTeam(String teamId) {
    final snap = snapshotForTeam(teamId);
    if (snap.isFull) return 0;
    final reserve = minReserveCostAfterLot(math.max(0, snap.remainingSlots - 1));
    return math.max(0, snap.remainingCredits - reserve);
  }

  /// Complete fairness + role-balance eligibility check enforced for every bid.
  BidEligibility evaluateBidEligibility(String teamId, {Player? forPlayer}) {
    final player = forPlayer ?? currentPlayer;
    if (player == null) {
      return const BidEligibility(
        canBid: false,
        maxBid: 0,
        reserveCost: 0,
        nextBidAmount: 0,
        isHighestBidder: false,
        blockReason: 'No active player',
      );
    }

    final snap = snapshotForTeam(teamId);
    final nextBid = forPlayer == null
        ? nextBidForCurrentPlayer()
        : (highestBid == null ? player.basePrice : highestBid!.amount + incrementFor(highestBid!.amount));
    final isTop = highestBid?.teamId == teamId;
    final slotsAfter = math.max(0, snap.remainingSlots - 1);
    final reserve = minReserveCostAfterLot(slotsAfter, excludePlayerId: player.id);
    final maxBid = math.max(0, snap.remainingCredits - reserve);

    if (snap.isFull) {
      return BidEligibility(
        canBid: false,
        maxBid: 0,
        reserveCost: 0,
        nextBidAmount: nextBid,
        isHighestBidder: false,
        blockReason: 'Squad full ($squadSize/$squadSize)',
      );
    }

    final limit = roleLimits[player.role] ?? RoleLimit(min: 0, max: squadSize);
    final currentRoleCount = snap.roleCounts[player.role] ?? 0;
    if (currentRoleCount >= limit.max) {
      return BidEligibility(
        canBid: false,
        maxBid: maxBid,
        reserveCost: reserve,
        nextBidAmount: nextBid,
        isHighestBidder: isTop,
        blockReason: 'Max ${player.role.code} (${limit.max}) reached',
      );
    }

    // Ensure buying this role still leaves enough slots to satisfy all role minimums.
    int remainingMinNeeded = 0;
    final missingLabels = <String>[];
    for (final role in PlayerRole.values) {
      final rl = roleLimits[role] ?? const RoleLimit(min: 0, max: 15);
      final afterCount = (snap.roleCounts[role] ?? 0) + (role == player.role ? 1 : 0);
      final need = math.max(0, rl.min - afterCount);
      remainingMinNeeded += need;
      if (need > 0) missingLabels.add('$need ${role.code}');
    }

    if (remainingMinNeeded > slotsAfter) {
      return BidEligibility(
        canBid: false,
        maxBid: maxBid,
        reserveCost: reserve,
        nextBidAmount: nextBid,
        isHighestBidder: isTop,
        blockReason: 'Need slot for ${missingLabels.join(', ')}',
      );
    }

    if (isTop) {
      return BidEligibility(
        canBid: false,
        maxBid: maxBid,
        reserveCost: reserve,
        nextBidAmount: nextBid,
        isHighestBidder: true,
        blockReason: 'Currently highest bidder',
      );
    }

    if (maxBid < player.basePrice) {
      return BidEligibility(
        canBid: false,
        maxBid: maxBid,
        reserveCost: reserve,
        nextBidAmount: nextBid,
        isHighestBidder: false,
        blockReason: 'Reserve $reserve cr for $slotsAfter left',
      );
    }

    if (nextBid > maxBid) {
      return BidEligibility(
        canBid: false,
        maxBid: maxBid,
        reserveCost: reserve,
        nextBidAmount: nextBid,
        isHighestBidder: false,
        blockReason: 'Over max bid ($maxBid cr)',
      );
    }

    return BidEligibility(
      canBid: true,
      maxBid: maxBid,
      reserveCost: reserve,
      nextBidAmount: nextBid,
      isHighestBidder: false,
    );
  }

  AuctionRoom copyWith({
    String? id,
    String? code,
    String? name,
    int? squadSize,
    int? defaultStartingCredits,
    int? defaultBasePrice,
    Map<PlayerRole, RoleLimit>? roleLimits,
    List<BidSlab>? bidSlabs,
    List<Team>? teams,
    List<Player>? players,
    String? currentPlayerId,
    bool clearCurrentPlayer = false,
    List<CurrentBid>? currentBidStack,
    List<HistoryEvent>? history,
    String? hostUid,
    bool? isOnline,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? unsoldRound,
  }) {
    return AuctionRoom(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      squadSize: squadSize ?? this.squadSize,
      defaultStartingCredits: defaultStartingCredits ?? this.defaultStartingCredits,
      defaultBasePrice: defaultBasePrice ?? this.defaultBasePrice,
      roleLimits: roleLimits ?? this.roleLimits,
      bidSlabs: bidSlabs ?? this.bidSlabs,
      teams: teams ?? this.teams,
      players: players ?? this.players,
      currentPlayerId: clearCurrentPlayer ? null : (currentPlayerId ?? this.currentPlayerId),
      currentBidStack: currentBidStack ?? this.currentBidStack,
      history: history ?? this.history,
      hostUid: hostUid ?? this.hostUid,
      isOnline: isOnline ?? this.isOnline,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      unsoldRound: unsoldRound ?? this.unsoldRound,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'squadSize': squadSize,
        'defaultStartingCredits': defaultStartingCredits,
        'defaultBasePrice': defaultBasePrice,
        'roleLimits': {
          for (final entry in roleLimits.entries) entry.key.toJson(): entry.value.toJson(),
        },
        'bidSlabs': bidSlabs.map((s) => s.toJson()).toList(),
        'teams': teams.map((t) => t.toJson()).toList(),
        'players': players.map((p) => p.toJson()).toList(),
        'currentPlayerId': currentPlayerId,
        'currentBidStack': currentBidStack.map((b) => b.toJson()).toList(),
        'history': history.map((h) => h.toJson()).toList(),
        'hostUid': hostUid,
        'isOnline': isOnline,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'unsoldRound': unsoldRound,
      };

  factory AuctionRoom.fromJson(Map<String, dynamic> json) {
    final rawLimits = (json['roleLimits'] as Map<String, dynamic>?) ?? {};
    final parsedLimits = <PlayerRole, RoleLimit>{};
    for (final role in PlayerRole.values) {
      final entry = rawLimits[role.toJson()] as Map<String, dynamic>?;
      parsedLimits[role] = entry != null
          ? RoleLimit.fromJson(entry)
          : (RoleLimit.defaultFor15()[role] ?? const RoleLimit(min: 0, max: 15));
    }

    final rawSlabs = (json['bidSlabs'] as List<dynamic>?) ?? [];
    final slabs = rawSlabs.isNotEmpty
        ? rawSlabs.map((e) => BidSlab.fromJson(Map<String, dynamic>.from(e as Map))).toList()
        : BidSlab.defaultSlabs();

    final rawTeams = (json['teams'] as List<dynamic>?) ?? [];
    final rawPlayers = (json['players'] as List<dynamic>?) ?? [];
    final rawBidStack = (json['currentBidStack'] as List<dynamic>?) ?? [];
    final rawHistory = (json['history'] as List<dynamic>?) ?? [];

    return AuctionRoom(
      id: (json['id'] as String?) ?? '',
      code: (json['code'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Cricket Auction',
      squadSize: (json['squadSize'] as num?)?.toInt() ?? 15,
      defaultStartingCredits: (json['defaultStartingCredits'] as num?)?.toInt() ?? 1000,
      defaultBasePrice: (json['defaultBasePrice'] as num?)?.toInt() ?? 20,
      roleLimits: parsedLimits,
      bidSlabs: slabs,
      teams: rawTeams.map((e) => Team.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      players: rawPlayers.map((e) => Player.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      currentPlayerId: json['currentPlayerId'] as String?,
      currentBidStack: rawBidStack
          .map((e) => CurrentBid.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      history: rawHistory
          .map((e) => HistoryEvent.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      hostUid: (json['hostUid'] as String?) ?? '',
      isOnline: (json['isOnline'] as bool?) ?? false,
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? '') ?? DateTime.now(),
      unsoldRound: (json['unsoldRound'] as num?)?.toInt() ?? 1,
    );
  }
}
