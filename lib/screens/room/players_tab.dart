import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/auction_room.dart';
import '../../models/player.dart';
import '../../models/player_role.dart';
import '../../services/spreadsheet_service.dart';
import '../../state/auction_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/credit_text.dart';
import '../../widgets/role_badge.dart';

const _uuid = Uuid();

class PlayersTab extends StatefulWidget {
  const PlayersTab({super.key});

  @override
  State<PlayersTab> createState() => _PlayersTabState();
}

class _PlayersTabState extends State<PlayersTab> {
  PlayerStatus? _statusFilter;
  PlayerRole? _roleFilter;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AuctionController>();
    final room = controller.activeRoom;
    if (room == null) return const SizedBox.shrink();

    final isHost = controller.viewMode == RoomViewMode.auctioneer;
    final filtered = room.players.where((p) {
      if (_statusFilter != null && p.status != _statusFilter) return false;
      if (_roleFilter != null && p.role != _roleFilter) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        if (!p.name.toLowerCase().contains(q) && !p.tag.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList()
      ..sort((a, b) => a.auctionOrder.compareTo(b.auctionOrder));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _search = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Search players...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                ),
              ),
              if (isHost) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Import CSV / Excel',
                  onPressed: () => _importPlayers(context, controller, room),
                  icon: const Icon(Icons.upload_file_rounded),
                ),
                const SizedBox(width: 4),
                IconButton.filled(
                  tooltip: 'Add Player',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: const Color(0xFF042218),
                  ),
                  onPressed: () => _showPlayerEditor(context, controller, room),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                ),
              ],
            ],
          ),
        ),
        // Filter chips
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _filterChip('All (${room.players.length})', _statusFilter == null && _roleFilter == null, () {
                setState(() {
                  _statusFilter = null;
                  _roleFilter = null;
                });
              }),
              _filterChip('Pending (${room.pendingPlayers.length})', _statusFilter == PlayerStatus.pending, () {
                setState(() => _statusFilter =
                    _statusFilter == PlayerStatus.pending ? null : PlayerStatus.pending);
              }),
              _filterChip('Sold (${room.soldPlayers.length})', _statusFilter == PlayerStatus.sold, () {
                setState(() => _statusFilter =
                    _statusFilter == PlayerStatus.sold ? null : PlayerStatus.sold);
              }),
              _filterChip('Unsold (${room.unsoldPlayers.length})', _statusFilter == PlayerStatus.unsold, () {
                setState(() => _statusFilter =
                    _statusFilter == PlayerStatus.unsold ? null : PlayerStatus.unsold);
              }),
              const SizedBox(width: 6),
              ...PlayerRole.values.map((role) => _filterChip(
                    role.code,
                    _roleFilter == role,
                    () => setState(() => _roleFilter = _roleFilter == role ? null : role),
                  )),
            ],
          ),
        ),
        if (isHost && room.unsoldPlayers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.replay_rounded, color: AppColors.gold, size: 18),
                label: Text('Re-auction ${room.unsoldPlayers.length} Unsold Player(s)'),
                onPressed: () async {
                  await controller.reauctionUnsold();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Unsold players returned to Pending queue.')),
                    );
                  }
                },
              ),
            ),
          ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text('No matching players.', style: TextStyle(color: AppColors.textMuted)),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final p = filtered[i];
                    final soldTeam = room.teamById(p.soldToTeamId);
                    final isLive = p.id == room.currentPlayerId;

                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        leading: RoleBadge(role: p.role, compact: true),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.name,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isLive)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.danger.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'LIVE',
                                  style: TextStyle(
                                    color: AppColors.danger,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [
                                'Base: ${formatCredits(p.basePrice)} cr',
                                if (p.tag.isNotEmpty) p.tag,
                              ].join(' • '),
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                            if (p.status == PlayerStatus.sold && soldTeam != null)
                              Text(
                                'Sold to ${soldTeam.shortName} for ${formatCredits(p.soldPrice ?? 0)} cr',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              )
                            else if (p.status == PlayerStatus.unsold)
                              const Text(
                                'Unsold',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.danger,
                                ),
                              ),
                          ],
                        ),
                        trailing: isHost && p.status != PlayerStatus.sold && !isLive
                            ? PopupMenuButton<String>(
                                color: AppColors.surface,
                                onSelected: (val) async {
                                  try {
                                    if (val == 'block') {
                                      await controller.bringPlayerToBlock(p.id);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('${p.name} moved to Auction Stage!')),
                                        );
                                      }
                                    } else if (val == 'edit') {
                                      await _showPlayerEditor(context, controller, room, existing: p);
                                    } else if (val == 'delete') {
                                      await controller.removePlayer(p.id);
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
                                      );
                                    }
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'block',
                                    child: Text('Put on Auction Block'),
                                  ),
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit / Base Price'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete', style: TextStyle(color: AppColors.danger)),
                                  ),
                                ],
                              )
                            : p.status == PlayerStatus.sold
                                ? CreditText(
                                    p.soldPrice ?? 0,
                                    style: const TextStyle(
                                      color: AppColors.gold,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  )
                                : null,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        selected: selected,
        visualDensity: VisualDensity.compact,
        selectedColor: AppColors.primary.withValues(alpha: 0.25),
        onSelected: (_) => onTap(),
      ),
    );
  }

  Future<void> _importPlayers(
    BuildContext context,
    AuctionController controller,
    AuctionRoom room,
  ) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Import Player Pool',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Columns supported: Name, Role (BAT/WK/AR/BOWL), BasePrice, Tag, Notes',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.upload_file_rounded, color: AppColors.primary),
                title: const Text('Pick CSV or Excel (.xlsx) file'),
                onTap: () => Navigator.pop(ctx, 'pick'),
              ),
              ListTile(
                leading: const Icon(Icons.download_rounded, color: AppColors.info),
                title: const Text('Share sample CSV template'),
                onTap: () => Navigator.pop(ctx, 'template'),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == 'template') {
      await SpreadsheetService.shareImportTemplate(defaultBasePrice: room.defaultBasePrice);
      return;
    }
    if (choice != 'pick') return;

    try {
      final result = await SpreadsheetService.pickAndParsePlayers(
        defaultBasePrice: room.defaultBasePrice,
      );
      if (result == null) return;
      if (result.players.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No valid player rows found in that file.'),
              backgroundColor: AppColors.danger,
            ),
          );
        }
        return;
      }
      await controller.addPlayers(result.players);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported ${result.players.length} players from ${result.fileName}'
              '${result.skippedRows > 0 ? ' (${result.skippedRows} empty skipped)' : ''}.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  Future<void> _showPlayerEditor(
    BuildContext context,
    AuctionController controller,
    AuctionRoom room, {
    Player? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: (existing?.basePrice ?? room.defaultBasePrice).toString(),
    );
    final tagCtrl = TextEditingController(text: existing?.tag ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    PlayerRole role = existing?.role ?? PlayerRole.batsman;

    final saved = await showDialog<Player>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(existing == null ? 'Add Player' : 'Edit Player'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Player Name'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<PlayerRole>(
                  initialValue: role,
                  dropdownColor: AppColors.surfaceElevated,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: PlayerRole.values
                      .map((r) => DropdownMenuItem(value: r, child: Text('${r.label} (${r.code})')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => role = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Base Price (credits)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tagCtrl,
                  decoration: const InputDecoration(labelText: 'Style / Tag (optional)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes (optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final price = int.tryParse(priceCtrl.text.trim()) ?? room.defaultBasePrice;
                Navigator.pop(
                  ctx,
                  (existing ??
                          Player(
                            id: _uuid.v4(),
                            name: name,
                            role: role,
                            basePrice: price > 0 ? price : room.defaultBasePrice,
                          ))
                      .copyWith(
                    name: name,
                    role: role,
                    basePrice: price > 0 ? price : room.defaultBasePrice,
                    tag: tagCtrl.text.trim(),
                    notes: notesCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved != null) {
      if (existing == null) {
        await controller.addPlayers([saved]);
      } else {
        await controller.updatePlayer(saved);
      }
    }
  }
}
