import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../services/spreadsheet_service.dart';
import '../../state/auction_controller.dart';
import '../../theme/app_theme.dart';
import 'auction_stage_tab.dart';
import 'history_tab.dart';
import 'players_tab.dart';
import 'teams_tab.dart';

class RoomShellScreen extends StatefulWidget {
  const RoomShellScreen({super.key});

  @override
  State<RoomShellScreen> createState() => _RoomShellScreenState();
}

class _RoomShellScreenState extends State<RoomShellScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AuctionController>();
    final room = controller.activeRoom;

    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('PitchHammer')),
        body: const Center(child: Text('Room not loaded.')),
      );
    }

    final tabs = [
      const AuctionStageTab(),
      const TeamsTab(),
      const PlayersTab(),
      const HistoryTab(),
    ];

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) controller.closeRoom();
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                room.name,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
              Row(
                children: [
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: room.code));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Room code ${room.code} copied!')),
                      );
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'CODE: ${room.code}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            color: AppColors.gold,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.copy_rounded, size: 12, color: AppColors.gold),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: (room.isOnline ? AppColors.primary : AppColors.textMuted)
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      room.isOnline ? 'LIVE' : 'LOCAL',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: room.isOnline ? AppColors.primary : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            // Switch Auctioneer / Team Owner view smoothly (hidden for non-hosts online)
            if (controller.isCurrentUserHost)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ActionChip(
                  avatar: Icon(
                    controller.viewMode == RoomViewMode.auctioneer
                        ? Icons.gavel_rounded
                        : Icons.pan_tool_alt_rounded,
                    size: 15,
                    color: controller.viewMode == RoomViewMode.auctioneer
                        ? AppColors.gold
                        : AppColors.primary,
                  ),
                  label: Text(
                    controller.viewMode == RoomViewMode.auctioneer ? 'Host' : 'Owner',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  backgroundColor: AppColors.surfaceElevated,
                  side: const BorderSide(color: AppColors.border),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    final next = controller.viewMode == RoomViewMode.auctioneer
                        ? RoomViewMode.owner
                        : RoomViewMode.auctioneer;
                    controller.setViewMode(next);
                  },
                ),
              ),
            PopupMenuButton<String>(
              color: AppColors.surface,
              onSelected: (value) async {
                try {
                  switch (value) {
                    case 'excel':
                      await SpreadsheetService.exportSquadsToExcel(room);
                      break;
                    case 'csv':
                      await SpreadsheetService.exportSquadsToCsv(room);
                      break;
                    case 'reauction':
                      await controller.reauctionUnsold();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Unsold players moved back to queue.')),
                        );
                      }
                      break;
                    case 'reset':
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: AppColors.surface,
                          title: const Text('Reset Auction?'),
                          content: const Text(
                            'All sold/unsold players return to Pending and every team gets full starting credits back.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.danger,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Reset'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) await controller.resetAuction();
                      break;
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
                    );
                  }
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'excel',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.table_view_rounded, color: AppColors.primary),
                    title: Text('Export Excel (.xlsx)'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'csv',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.description_outlined, color: AppColors.info),
                    title: Text('Export CSV'),
                  ),
                ),
                if (controller.isCurrentUserHost) ...const [
                  PopupMenuItem(
                    value: 'reauction',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.replay_rounded, color: AppColors.gold),
                      title: Text('Re-auction Unsold'),
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'reset',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.restart_alt_rounded, color: AppColors.danger),
                      title: Text('Reset Auction'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        body: IndexedStack(index: _tabIndex, children: tabs),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.gavel_outlined),
              selectedIcon: Icon(Icons.gavel_rounded),
              label: 'Stage',
            ),
            NavigationDestination(
              icon: const Icon(Icons.shield_outlined),
              selectedIcon: const Icon(Icons.shield_rounded),
              label: 'Teams (${room.teams.length})',
            ),
            NavigationDestination(
              icon: const Icon(Icons.people_outline_rounded),
              selectedIcon: const Icon(Icons.people_rounded),
              label: 'Players (${room.pendingPlayers.length})',
            ),
            const NavigationDestination(
              icon: Icon(Icons.history_rounded),
              selectedIcon: Icon(Icons.history_toggle_off_rounded),
              label: 'Export',
            ),
          ],
        ),
      ),
    );
  }
}
