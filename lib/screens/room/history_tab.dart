import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/bid_event.dart';
import '../../services/spreadsheet_service.dart';
import '../../state/auction_controller.dart';
import '../../theme/app_theme.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  bool _exporting = false;

  Future<void> _export(Future<String> Function() action, String label) async {
    setState(() => _exporting = true);
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label ready to share/save!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AuctionController>();
    final room = controller.activeRoom;
    if (room == null) return const SizedBox.shrink();

    final isHost = controller.viewMode == RoomViewMode.auctioneer;
    final reversed = room.history.reversed.toList();
    final totalSpent = room.soldPlayers.fold<int>(0, (s, p) => s + (p.soldPrice ?? 0));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // Export Squads Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withValues(alpha: 0.16),
                AppColors.surface,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.table_view_rounded, color: AppColors.primary),
                  SizedBox(width: 8),
                  Text(
                    'Export Final Squads',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${room.soldPlayers.length} player(s) sold • Total spent: ${formatCredits(totalSpent)} cr\n'
                'Excel workbook includes Summary, All Squads, individual team sheets, and Unsold list.',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _exporting
                          ? null
                          : () => _export(
                                () => SpreadsheetService.exportSquadsToExcel(room),
                                'Excel (.xlsx)',
                              ),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Excel (.xlsx)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _exporting
                          ? null
                          : () => _export(
                                () => SpreadsheetService.exportSquadsToCsv(room),
                                'CSV',
                              ),
                      icon: const Icon(Icons.description_outlined, size: 18),
                      label: const Text('CSV Sheet'),
                    ),
                  ),
                ],
              ),
              if (isHost && room.soldPlayers.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () async {
                      try {
                        await controller.undoLastSale();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Last sale reversed back to Pending pool.')),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.undo_rounded, size: 16, color: AppColors.gold),
                    label: const Text(
                      'Undo Last Completed Sale',
                      style: TextStyle(color: AppColors.gold),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Auction Activity Log',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Text(
              '${reversed.length} events',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (reversed.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No auction events recorded yet.', style: TextStyle(color: AppColors.textMuted)),
              ),
            ),
          )
        else
          ...reversed.map((event) => _eventTile(event)),
      ],
    );
  }

  Widget _eventTile(HistoryEvent event) {
    final IconData icon;
    final Color color;
    switch (event.type) {
      case HistoryEventType.sold:
        icon = Icons.gavel_rounded;
        color = AppColors.primary;
        break;
      case HistoryEventType.unsold:
        icon = Icons.block_rounded;
        color = AppColors.danger;
        break;
      case HistoryEventType.bid:
        icon = Icons.arrow_upward_rounded;
        color = AppColors.gold;
        break;
      case HistoryEventType.undo:
        icon = Icons.undo_rounded;
        color = AppColors.info;
        break;
      case HistoryEventType.reauction:
        icon = Icons.replay_rounded;
        color = AppColors.violet;
        break;
      case HistoryEventType.broughtToBlock:
        icon = Icons.play_arrow_rounded;
        color = AppColors.info;
        break;
      case HistoryEventType.system:
        icon = Icons.info_outline_rounded;
        color = AppColors.textMuted;
        break;
    }

    final hh = event.timestamp.hour.toString().padLeft(2, '0');
    final mm = event.timestamp.minute.toString().padLeft(2, '0');
    final ss = event.timestamp.second.toString().padLeft(2, '0');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: event.type == HistoryEventType.sold
              ? AppColors.primary.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              event.message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: event.type == HistoryEventType.sold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$hh:$mm:$ss',
            style: const TextStyle(
              fontSize: 10,
              fontFamily: 'monospace',
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
