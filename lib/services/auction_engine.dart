import 'package:uuid/uuid.dart';

import '../models/auction_room.dart';
import '../models/bid_event.dart';
import '../models/player.dart';
import 'auction_backend.dart';

const _uuid = Uuid();

/// Pure domain state transitions shared by Local and Firestore backends
/// so fairness and validation rules are guaranteed identical in both modes.
class AuctionEngine {
  static AuctionRoom claimTeam(
    AuctionRoom room, {
    required String teamId,
    required String ownerUid,
    required String ownerName,
  }) {
    final target = room.teamById(teamId);
    if (target == null) throw const AuctionException('Team not found.');
    if (target.ownerUid != null && target.ownerUid != ownerUid && room.isOnline) {
      throw AuctionException('${target.name} is already claimed by ${target.ownerName ?? 'another owner'}.');
    }
    final now = DateTime.now();
    final teams = room.teams.map((t) {
      if (t.id == teamId) {
        return t.copyWith(ownerUid: ownerUid, ownerName: ownerName.trim().isEmpty ? 'Owner' : ownerName.trim());
      }
      // Release any previously claimed team by this same uid in online mode.
      if (room.isOnline && t.ownerUid == ownerUid) {
        return t.copyWith(clearOwner: true);
      }
      return t;
    }).toList();

    return room.copyWith(
      teams: teams,
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.system,
          message: '${ownerName.trim().isEmpty ? 'Owner' : ownerName.trim()} joined as ${target.name}.',
          teamId: target.id,
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom bringPlayerToBlock(AuctionRoom room, String playerId) {
    final idx = room.players.indexWhere((p) => p.id == playerId);
    if (idx < 0) throw const AuctionException('Player not found.');
    final target = room.players[idx];
    if (target.status == PlayerStatus.sold) {
      throw AuctionException('${target.name} is already sold.');
    }
    final now = DateTime.now();
    final updatedPlayers = room.players.map((p) {
      if (p.id == playerId) return p.copyWith(status: PlayerStatus.live);
      if (p.status == PlayerStatus.live && p.id != playerId) {
        return p.copyWith(status: PlayerStatus.pending);
      }
      return p;
    }).toList();

    return room.copyWith(
      players: updatedPlayers,
      currentPlayerId: playerId,
      currentBidStack: const [],
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.broughtToBlock,
          message: '${target.name} (${target.role.code}) on the block • Base ${target.basePrice} cr.',
          playerId: target.id,
          amount: target.basePrice,
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom bringNextPendingPlayer(AuctionRoom room) {
    final pending = room.pendingPlayers;
    if (pending.isEmpty) {
      throw const AuctionException('No pending players left. Re-auction unsold players or add more.');
    }
    return bringPlayerToBlock(room, pending.first.id);
  }

  static AuctionRoom placeBid(
    AuctionRoom room, {
    required String teamId,
    required String placedByUid,
    int? customAmount,
  }) {
    final player = room.currentPlayer;
    if (player == null) throw const AuctionException('No player is currently on the block.');
    final team = room.teamById(teamId);
    if (team == null) throw const AuctionException('Team not found.');

    if (room.isOnline && placedByUid != room.hostUid && team.ownerUid != placedByUid) {
      throw AuctionException('Only the claimed owner of ${team.name} (or the Host) can place bids for it.');
    }

    final eligibility = room.evaluateBidEligibility(teamId);
    if (!eligibility.canBid) {
      throw AuctionException(eligibility.blockReason ?? 'This team cannot bid right now.');
    }

    final bidAmount = customAmount ?? eligibility.nextBidAmount;
    if (bidAmount < eligibility.nextBidAmount) {
      throw AuctionException('Bid must be at least ${eligibility.nextBidAmount} cr.');
    }
    if (bidAmount > eligibility.maxBid) {
      throw AuctionException(
        'Max allowed bid for ${team.shortName} is ${eligibility.maxBid} cr (reserving ${eligibility.reserveCost} cr for remaining slots).',
      );
    }

    final now = DateTime.now();
    final bid = CurrentBid(
      teamId: team.id,
      teamName: team.name,
      amount: bidAmount,
      timestamp: now,
      placedByUid: placedByUid,
    );

    return room.copyWith(
      currentBidStack: [...room.currentBidStack, bid],
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.bid,
          message: '${team.shortName} bid $bidAmount cr for ${player.name}',
          playerId: player.id,
          teamId: team.id,
          amount: bidAmount,
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom undoLastBid(AuctionRoom room) {
    final player = room.currentPlayer;
    if (player == null || room.currentBidStack.isEmpty) {
      throw const AuctionException('No bid to undo for the current player.');
    }
    final removed = room.currentBidStack.last;
    final nextStack = room.currentBidStack.sublist(0, room.currentBidStack.length - 1);
    final now = DateTime.now();
    return room.copyWith(
      currentBidStack: nextStack,
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.undo,
          message: 'Undid ${removed.teamName} bid (${removed.amount} cr) on ${player.name}',
          playerId: player.id,
          teamId: removed.teamId,
          amount: removed.amount,
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom markSold(AuctionRoom room) {
    final player = room.currentPlayer;
    if (player == null) throw const AuctionException('No player is currently on the block.');
    final top = room.highestBid;
    if (top == null) {
      throw const AuctionException('No bids yet — place a bid or mark the player Unsold.');
    }
    final winner = room.teamById(top.teamId);
    if (winner == null) throw const AuctionException('Winning team not found.');

    final now = DateTime.now();
    final updatedPlayers = room.players.map((p) {
      if (p.id == player.id) {
        return p.copyWith(
          status: PlayerStatus.sold,
          soldToTeamId: winner.id,
          soldPrice: top.amount,
        );
      }
      return p;
    }).toList();

    return room.copyWith(
      players: updatedPlayers,
      clearCurrentPlayer: true,
      currentBidStack: const [],
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.sold,
          message: 'SOLD! ${player.name} (${player.role.code}) → ${winner.name} for ${top.amount} cr',
          playerId: player.id,
          teamId: winner.id,
          amount: top.amount,
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom markUnsold(AuctionRoom room) {
    final player = room.currentPlayer;
    if (player == null) throw const AuctionException('No player is currently on the block.');
    final now = DateTime.now();
    final updatedPlayers = room.players.map((p) {
      if (p.id == player.id) {
        return p.copyWith(
          status: PlayerStatus.unsold,
          clearSoldTo: true,
          clearSoldPrice: true,
        );
      }
      return p;
    }).toList();

    return room.copyWith(
      players: updatedPlayers,
      clearCurrentPlayer: true,
      currentBidStack: const [],
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.unsold,
          message: 'UNSOLD: ${player.name} (${player.role.code}) passed at base ${player.basePrice} cr',
          playerId: player.id,
          amount: player.basePrice,
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom undoLastSale(AuctionRoom room) {
    final lastSaleIdx = room.history.lastIndexWhere((e) => e.type == HistoryEventType.sold);
    if (lastSaleIdx < 0) throw const AuctionException('No completed sale to undo.');
    final event = room.history[lastSaleIdx];
    final playerId = event.playerId;
    if (playerId == null) throw const AuctionException('Cannot undo sale: missing player.');

    final now = DateTime.now();
    final updatedPlayers = room.players.map((p) {
      if (p.id == playerId) {
        return p.copyWith(
          status: PlayerStatus.pending,
          clearSoldTo: true,
          clearSoldPrice: true,
        );
      }
      return p;
    }).toList();

    final playerName = room.players.firstWhere((p) => p.id == playerId).name;
    return room.copyWith(
      players: updatedPlayers,
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.undo,
          message: 'Reversed sale of $playerName back to Pending pool.',
          playerId: playerId,
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom reauctionUnsold(AuctionRoom room) {
    final unsoldCount = room.unsoldPlayers.length;
    if (unsoldCount == 0) {
      throw const AuctionException('There are no unsold players to re-auction.');
    }
    final nextOrderStart = room.players.fold<int>(0, (m, p) => p.auctionOrder > m ? p.auctionOrder : m) + 1;
    int offset = 0;
    final updatedPlayers = room.players.map((p) {
      if (p.status == PlayerStatus.unsold) {
        final copy = p.copyWith(
          status: PlayerStatus.pending,
          clearSoldTo: true,
          clearSoldPrice: true,
          auctionOrder: nextOrderStart + offset,
        );
        offset++;
        return copy;
      }
      return p;
    }).toList();

    final now = DateTime.now();
    final nextRound = room.unsoldRound + 1;
    return room.copyWith(
      players: updatedPlayers,
      unsoldRound: nextRound,
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.reauction,
          message: 'Moved $unsoldCount unsold player(s) back to queue (Round $nextRound).',
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom addPlayers(AuctionRoom room, List<Player> incoming) {
    if (incoming.isEmpty) return room;
    final maxOrder = room.players.fold<int>(-1, (m, p) => p.auctionOrder > m ? p.auctionOrder : m);
    final normalized = <Player>[];
    for (int i = 0; i < incoming.length; i++) {
      final p = incoming[i];
      normalized.add(p.copyWith(
        id: p.id.isEmpty ? _uuid.v4() : p.id,
        status: PlayerStatus.pending,
        clearSoldTo: true,
        clearSoldPrice: true,
        auctionOrder: maxOrder + 1 + i,
      ));
    }
    final now = DateTime.now();
    return room.copyWith(
      players: [...room.players, ...normalized],
      updatedAt: now,
      history: _appendHistory(
        room.history,
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.system,
          message: 'Added ${normalized.length} player(s) to the auction pool.',
          timestamp: now,
        ),
      ),
    );
  }

  static AuctionRoom updatePlayer(AuctionRoom room, Player updated) {
    final idx = room.players.indexWhere((p) => p.id == updated.id);
    if (idx < 0) throw const AuctionException('Player not found.');
    final updatedPlayers = [...room.players];
    updatedPlayers[idx] = updated;
    return room.copyWith(players: updatedPlayers, updatedAt: DateTime.now());
  }

  static AuctionRoom removePlayer(AuctionRoom room, String playerId) {
    final target = room.players.where((p) => p.id == playerId).firstOrNull;
    if (target == null) return room;
    if (target.id == room.currentPlayerId) {
      throw const AuctionException('Cannot delete the player currently on the block.');
    }
    return room.copyWith(
      players: room.players.where((p) => p.id != playerId).toList(),
      updatedAt: DateTime.now(),
    );
  }

  static AuctionRoom resetAuction(AuctionRoom room) {
    final now = DateTime.now();
    final updatedPlayers = room.players
        .map((p) => p.copyWith(
              status: PlayerStatus.pending,
              clearSoldTo: true,
              clearSoldPrice: true,
            ))
        .toList();
    return room.copyWith(
      players: updatedPlayers,
      clearCurrentPlayer: true,
      currentBidStack: const [],
      unsoldRound: 1,
      updatedAt: now,
      history: [
        HistoryEvent(
          id: _uuid.v4(),
          type: HistoryEventType.system,
          message: 'Auction reset — all players returned to Pending pool and credits restored.',
          timestamp: now,
        ),
      ],
    );
  }

  static List<HistoryEvent> _appendHistory(List<HistoryEvent> existing, HistoryEvent next) {
    final list = [...existing, next];
    // Keep document size healthy for Firestore (1 MB limit) while retaining recent audit logs.
    if (list.length > 500) {
      return list.sublist(list.length - 500);
    }
    return list;
  }
}
