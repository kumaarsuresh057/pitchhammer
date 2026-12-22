import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/auction_room.dart';
import '../../models/player.dart';
import '../../models/player_role.dart';
import '../../models/role_limit.dart';
import '../../state/auction_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/credit_text.dart';
import '../../widgets/role_badge.dart';
import '../../widgets/team_avatar.dart';

class AuctionStageTab extends StatelessWidget {
  const AuctionStageTab({super.key});

  Future<void> _exec(BuildContext context, Future<void> Function() action, {String? successMsg, bool heavyHaptic = false}) async {
    try {
      await action();
      if (heavyHaptic) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.mediumImpact();
      }
      if (successMsg != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMsg), duration: const Duration(seconds: 2)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AuctionController>();
    final room = controller.activeRoom;
    if (room == null) return const SizedBox.shrink();

    final player = room.currentPlayer;
    final isHost = controller.viewMode == RoomViewMode.auctioneer;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // Compact progress strip
        _progressBanner(room),
        const SizedBox(height: 12),

        // Current Player Hero Block
        if (player == null)
          _idleStageCard(context, controller, room, isHost)
        else
          _livePlayerHero(context, room, player),

        const SizedBox(height: 14),

        if (isHost)
          _auctioneerControls(context, controller, room, player)
        else
          _ownerControls(context, controller, room, player),

        // Recent lot bids
        if (player != null && room.currentBidStack.isNotEmpty) ...[
          const SizedBox(height: 16),
          _currentLotBidLog(room),
        ],
      ],
    );
  }

  Widget _progressBanner(AuctionRoom room) {
    final sold = room.soldPlayers.length;
    final pending = room.pendingPlayers.length;
    final unsold = room.unsoldPlayers.length;

    return Row(
      children: [
        _statPill('SOLD', '$sold', AppColors.primary),
        const SizedBox(width: 8),
        _statPill('PENDING', '$pending', AppColors.info),
        const SizedBox(width: 8),
        _statPill('UNSOLD', '$unsold', AppColors.danger),
        const SizedBox(width: 8),
        _statPill('ROUND', '${room.unsoldRound}', AppColors.gold),
      ],
    );
  }

  Widget _statPill(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _idleStageCard(
    BuildContext context,
    AuctionController controller,
    AuctionRoom room,
    bool isHost,
  ) {
    final hasPending = room.pendingPlayers.isNotEmpty;
    final hasUnsold = room.unsoldPlayers.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF15253E), Color(0xFF0E1729)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
            ),
            child: Icon(
              hasPending ? Icons.sports_cricket_rounded : Icons.emoji_events_rounded,
              color: AppColors.gold,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            hasPending
                ? 'Ready for Next Player'
                : hasUnsold
                    ? 'Pending Pool Empty'
                    : 'Auction Complete!',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            hasPending
                ? '${room.pendingPlayers.length} player(s) waiting in the queue.'
                : hasUnsold
                    ? '${room.unsoldPlayers.length} unsold player(s) can be re-auctioned in Round ${room.unsoldRound + 1}.'
                    : 'All players processed! Open the Export tab to share Excel / CSV squads.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          if (isHost) ...[
            const SizedBox(height: 18),
            if (hasPending)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _exec(context, controller.bringNextPendingPlayer),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Bring Next Player on Block'),
                ),
              )
            else if (hasUnsold)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: const Color(0xFF281800),
                  ),
                  onPressed: () => _exec(
                    context,
                    controller.reauctionUnsold,
                    successMsg: 'Unsold players moved to queue!',
                  ),
                  icon: const Icon(Icons.replay_rounded),
                  label: Text('Re-auction ${room.unsoldPlayers.length} Unsold Players'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _livePlayerHero(BuildContext context, AuctionRoom room, Player player) {
    final top = room.highestBid;
    final topTeam = top != null ? room.teamById(top.teamId) : null;
    final currentAmount = top?.amount ?? 0;
    final nextBid = room.nextBidForCurrentPlayer();
    final activeInc = top == null ? null : room.incrementFor(currentAmount);
    final slab = top == null ? null : room.activeSlabFor(currentAmount);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            (topTeam?.color ?? player.role.color).withValues(alpha: 0.22),
            AppColors.surface,
            AppColors.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: (topTeam?.color ?? AppColors.border).withValues(alpha: topTeam != null ? 0.8 : 1.0),
          width: topTeam != null ? 1.6 : 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: AppColors.danger),
                    SizedBox(width: 5),
                    Text(
                      'ON THE BLOCK',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.danger,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              RoleBadge(role: player.role, showFullLabel: true),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            player.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          if (player.tag.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              player.tag,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
          const SizedBox(height: 16),

          // Price Display Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.bg.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BASE PRICE',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      CreditText(
                        player.basePrice,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 38, color: AppColors.border),
                const SizedBox(width: 14),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        top == null ? 'OPENING BID' : 'CURRENT HIGHEST BID',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.gold,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      CreditText(
                        top == null ? player.basePrice : currentAmount,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: AppColors.gold,
                          height: 1.05,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Highest bidder / Slab pill
          Row(
            children: [
              if (topTeam != null) ...[
                TeamAvatar(team: topTeam, size: 32, highlighted: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'HIGHEST BIDDER',
                        style: TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        topTeam.name,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ] else
                const Expanded(
                  child: Text(
                    'No bids yet — waiting for opening bid',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Next: $nextBid cr',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primary),
                    ),
                    Text(
                      slab == null ? 'Base opening' : 'Slab ${slab.rangeLabel} (+$activeInc)',
                      style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _auctioneerControls(
    BuildContext context,
    AuctionController controller,
    AuctionRoom room,
    Player? player,
  ) {
    if (player == null) {
      return const SizedBox.shrink();
    }

    final hasBid = room.highestBid != null;
    final nextBid = room.nextBidForCurrentPlayer();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Manual Hammer Action Bar (No anti-sniping timer)
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => _exec(
                  context,
                  controller.markUnsold,
                  successMsg: '${player.name} marked UNSOLD.',
                  heavyHaptic: true,
                ),
                icon: const Icon(Icons.block_rounded, size: 18),
                label: const Text('UNSOLD'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
              ),
              onPressed: room.currentBidStack.isEmpty
                  ? null
                  : () => _exec(context, controller.undoLastBid, successMsg: 'Last bid undone.'),
              child: const Icon(Icons.undo_rounded, size: 20),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: const Color(0xFF042218),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: !hasBid
                    ? null
                    : () => _exec(
                          context,
                          controller.markSold,
                          successMsg: 'SOLD to ${room.highestBid!.teamName} for ${room.highestBid!.amount} cr!',
                          heavyHaptic: true,
                        ),
                icon: const Icon(Icons.gavel_rounded, size: 20),
                label: Text(hasBid ? 'SOLD (${room.highestBid!.amount} cr)' : 'SOLD'),
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),
        Row(
          children: [
            const Icon(Icons.shield_outlined, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(
              'Tap a team to bid $nextBid cr (Fairness Locked)',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: room.teams.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.55,
          ),
          itemBuilder: (ctx, i) {
            final team = room.teams[i];
            final snap = room.snapshotForTeam(team.id);
            final elig = room.evaluateBidEligibility(team.id);
            final isTop = elig.isHighestBidder;

            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: elig.canBid
                    ? () => _exec(context, () => controller.placeBid(teamId: team.id))
                    : null,
                child: Ink(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isTop
                        ? team.color.withValues(alpha: 0.22)
                        : elig.canBid
                            ? AppColors.surfaceElevated
                            : AppColors.surface.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isTop
                          ? team.color
                          : elig.canBid
                              ? AppColors.border
                              : AppColors.border.withValues(alpha: 0.45),
                      width: isTop ? 1.8 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          TeamAvatar(team: team, size: 28, highlighted: isTop),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              team.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: elig.canBid || isTop ? AppColors.textPrimary : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          CreditText(
                            snap.remainingCredits,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: elig.canBid || isTop ? AppColors.gold : AppColors.textMuted,
                            ),
                          ),
                          Text(
                            '${snap.count}/${room.squadSize}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      Text(
                        isTop
                            ? '✓ Highest bidder'
                            : elig.canBid
                                ? 'Max bid: ${formatCredits(elig.maxBid)} cr'
                                : (elig.blockReason ?? 'Locked'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: isTop
                              ? AppColors.primary
                              : elig.canBid
                                  ? AppColors.textSecondary
                                  : AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _ownerControls(
    BuildContext context,
    AuctionController controller,
    AuctionRoom room,
    Player? player,
  ) {
    final activeTeam = room.teamById(controller.activeTeamId) ?? room.teams.first;
    final snap = room.snapshotForTeam(activeTeam.id);
    final elig = room.evaluateBidEligibility(activeTeam.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Team switcher strip (useful in Local Test Mode & viewing another team)
        if (!room.isOnline) ...[
          const Text(
            'Active Team (Demo Switcher)',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: room.teams.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final t = room.teams[i];
                final sel = t.id == activeTeam.id;
                return ChoiceChip(
                  selected: sel,
                  label: Text(t.shortName),
                  selectedColor: t.color.withValues(alpha: 0.3),
                  onSelected: (_) => controller.selectActiveTeam(t.id),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],

        // My Team Wallet Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    TeamAvatar(team: activeTeam, size: 42, highlighted: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(activeTeam.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          Text(
                            'Squad ${snap.count}/${room.squadSize} • ${snap.remainingSlots} slot(s) left',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('PURSE LEFT', style: TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                        CreditText(
                          snap.remainingCredits,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.gold),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: PlayerRole.values.map((role) {
                    final cnt = snap.roleCounts[role] ?? 0;
                    final lim = room.roleLimits[role] ?? const RoleLimit(min: 0, max: 15);
                    final metMin = cnt >= lim.min;
                    return Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: metMin ? AppColors.primary.withValues(alpha: 0.4) : AppColors.border,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              role.code,
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: role.color),
                            ),
                            Text(
                              '$cnt / ${lim.min}-${lim.max}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Big Owner Bid Button
        SizedBox(
          width: double.infinity,
          height: 62,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: elig.isHighestBidder
                  ? AppColors.surfaceElevated
                  : elig.canBid
                      ? AppColors.primary
                      : AppColors.surfaceElevated,
              foregroundColor: elig.canBid ? const Color(0xFF042218) : AppColors.textSecondary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: player != null && elig.canBid
                ? () => _exec(context, () => controller.placeBid(teamId: activeTeam.id))
                : null,
            icon: Icon(
              elig.isHighestBidder
                  ? Icons.check_circle_rounded
                  : elig.canBid
                      ? Icons.pan_tool_alt_rounded
                      : Icons.lock_outline_rounded,
              size: 24,
            ),
            label: Text(
              player == null
                  ? 'Waiting for next player...'
                  : elig.isHighestBidder
                      ? 'YOU HOLD HIGHEST BID'
                      : elig.canBid
                          ? 'BID ${formatCredits(elig.nextBidAmount)} CREDITS'
                          : (elig.blockReason ?? 'BID LOCKED'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.4),
            ),
          ),
        ),
        if (player != null) ...[
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Smart Max Bid: ${formatCredits(elig.maxBid)} cr (reserves ${formatCredits(elig.reserveCost)} cr for remaining slots)',
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }

  Widget _currentLotBidLog(AuctionRoom room) {
    final reversed = room.currentBidStack.reversed.toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Current Lot Bid Ladder',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            ...reversed.take(8).toList().asMap().entries.map((entry) {
              final i = entry.key;
              final b = entry.value;
              final team = room.teamById(b.teamId);
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    if (team != null) TeamAvatar(team: team, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        b.teamName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w500,
                        ),
                      ),
                    ),
                    CreditText(
                      b.amount,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: i == 0 ? AppColors.gold : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
