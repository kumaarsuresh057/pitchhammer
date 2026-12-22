import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/auction_room.dart';
import '../state/auction_controller.dart';
import '../theme/app_theme.dart';
import 'create_room_screen.dart';
import 'firebase_setup_screen.dart';
import 'join_room_screen.dart';
import 'room/room_shell_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AuctionController>();
    final isOnline = controller.isOnlineBackendAvailable;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.refreshRooms,
          color: AppColors.primary,
          backgroundColor: AppColors.surface,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            children: [
              // Brand Hero
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF162844), Color(0xFF0E1B30)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.primary, Color(0xFF047857)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.gavel_rounded, color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PitchHammer',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                ),
                              ),
                              Text(
                                'Fair Cricket Credit Auction',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const FirebaseSetupScreen()),
                      ),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: (isOnline ? AppColors.primary : AppColors.gold).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: (isOnline ? AppColors.primary : AppColors.gold).withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isOnline ? Icons.wifi_tethering_rounded : Icons.smartphone_rounded,
                              size: 16,
                              color: isOnline ? AppColors.primary : AppColors.gold,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                isOnline
                                    ? 'Online Real-Time Sync Ready'
                                    : 'Local Test Mode • Tap for Online Setup',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isOnline ? AppColors.primary : AppColors.gold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: isOnline ? AppColors.primary : AppColors.gold,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const CreateRoomScreen()),
                            ),
                            icon: const Icon(Icons.add_circle_outline_rounded),
                            label: const Text('Create Room'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const JoinRoomScreen()),
                            ),
                            icon: const Icon(Icons.login_rounded),
                            label: const Text('Join Code'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Feature Highlights Strip
              Row(
                children: [
                  _featureChip(Icons.groups_rounded, '15-Player\nSquads', AppColors.info),
                  const SizedBox(width: 8),
                  _featureChip(Icons.shield_outlined, 'Smart\nMax-Bid', AppColors.primary),
                  const SizedBox(width: 8),
                  _featureChip(Icons.trending_up_rounded, 'Tiered\nBid Slabs', AppColors.gold),
                  const SizedBox(width: 8),
                  _featureChip(Icons.table_view_rounded, 'Excel\nExport', AppColors.violet),
                ],
              ),
              const SizedBox(height: 24),

              // Rooms Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isOnline ? 'Live & Recent Rooms' : 'Your Auction Rooms',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${controller.rooms.length} room${controller.rooms.length == 1 ? '' : 's'}',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (controller.busy && controller.rooms.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (controller.rooms.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
                    child: Column(
                      children: [
                        Icon(
                          Icons.sports_cricket_rounded,
                          size: 48,
                          color: AppColors.textMuted.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No auction rooms yet',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Create a room with custom teams, credits, 15-player role limits, and tiered bid slabs.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...controller.rooms.map((room) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _roomCard(context, controller, room),
                    )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _featureChip(IconData icon, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roomCard(BuildContext context, AuctionController controller, AuctionRoom room) {
    final sold = room.soldPlayers.length;
    final total = room.players.length;
    final progress = total == 0 ? 0.0 : sold / total;
    final uid = controller.activeBackend.currentUserId;
    final isHost = !room.isOnline || room.hostUid == uid;
    final claimedTeam = room.teams.where((t) => t.ownerUid == uid).firstOrNull;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          if (isHost) {
            await controller.openRoom(room, mode: RoomViewMode.auctioneer);
            if (context.mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RoomShellScreen()),
              );
            }
          } else if (claimedTeam != null) {
            await controller.openRoom(room, mode: RoomViewMode.owner, teamId: claimedTeam.id);
            if (context.mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RoomShellScreen()),
              );
            }
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const JoinRoomScreen()),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      room.name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      room.code,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.gold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  if (isHost)
                    IconButton(
                      tooltip: 'Delete room',
                      icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.textMuted),
                      onPressed: () => _confirmDelete(context, controller, room),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _metaPill('${room.teams.length} teams'),
                  _metaPill('${formatCredits(room.defaultStartingCredits)} cr/team'),
                  _metaPill('Squad ${room.squadSize}'),
                  _metaPill('$sold/$total sold'),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: AppColors.surfaceElevated,
                  valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AuctionController controller,
    AuctionRoom room,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete room?'),
        content: Text('Remove "${room.name}" (${room.code}) permanently?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.deleteRoom(room.id);
    }
  }
}
