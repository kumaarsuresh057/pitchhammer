import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/bid_slab.dart';
import '../models/player_role.dart';
import '../models/role_limit.dart';
import '../models/team.dart';
import '../state/auction_controller.dart';
import '../theme/app_theme.dart';
import 'room/room_shell_screen.dart';

const _uuid = Uuid();

class CreateRoomScreen extends StatefulWidget {
  const CreateRoomScreen({super.key});

  @override
  State<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _TeamDraft {
  final TextEditingController nameCtrl;
  final TextEditingController shortCtrl;
  int colorValue;

  _TeamDraft({required String name, required String shortName, required this.colorValue})
      : nameCtrl = TextEditingController(text: name),
        shortCtrl = TextEditingController(text: shortName);

  void dispose() {
    nameCtrl.dispose();
    shortCtrl.dispose();
  }
}

const List<List<String>> _defaultTeamPresets = [
  ['Royal Strikers', 'RST'],
  ['Super Kings', 'SPK'],
  ['Metro Challengers', 'MCH'],
  ['Knight Riders', 'KNR'],
  ['Deccan Eagles', 'DEC'],
  ['Coastal Titans', 'CTN'],
  ['Northern Capitals', 'NCP'],
  ['Desert Royals', 'DRY'],
  ['Eastern Giants', 'EGT'],
  ['Western Warriors', 'WWR'],
  ['Highland Hawks', 'HLH'],
  ['Bay Buccaneers', 'BBC'],
  ['Valley Panthers', 'VPN'],
  ['Crown Monarchs', 'CMN'],
  ['Storm Blazers', 'SBL'],
  ['Delta Sharks', 'DSK'],
];

class _CreateRoomScreenState extends State<CreateRoomScreen> {
  final _nameCtrl = TextEditingController(text: 'Premier Cricket Auction');
  final _creditsCtrl = TextEditingController(text: '1000');
  final _basePriceCtrl = TextEditingController(text: '20');
  final _squadSizeCtrl = TextEditingController(text: '15');

  int _teamCount = 4;
  late List<_TeamDraft> _teamDrafts;
  late Map<PlayerRole, RoleLimit> _roleLimits;
  late List<BidSlab> _slabs;
  bool _includeSamplePlayers = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _roleLimits = Map<PlayerRole, RoleLimit>.from(RoleLimit.defaultFor15());
    _slabs = [...BidSlab.defaultSlabs()];
    _teamDrafts = List.generate(16, (i) {
      final preset = _defaultTeamPresets[i];
      return _TeamDraft(
        name: preset[0],
        shortName: preset[1],
        colorValue: AppColors.teamPalette[i % AppColors.teamPalette.length].toARGB32(),
      );
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _creditsCtrl.dispose();
    _basePriceCtrl.dispose();
    _squadSizeCtrl.dispose();
    for (final d in _teamDrafts) {
      d.dispose();
    }
    super.dispose();
  }

  int get _squadSize => (int.tryParse(_squadSizeCtrl.text.trim()) ?? 15).clamp(5, 30);
  int get _credits => (int.tryParse(_creditsCtrl.text.trim()) ?? 1000).clamp(50, 10000000);
  int get _basePrice => (int.tryParse(_basePriceCtrl.text.trim()) ?? 20).clamp(1, _credits);

  Future<void> _submit() async {
    final roleErr = RoleLimit.validateLimits(_roleLimits, _squadSize);
    if (roleErr != null) {
      _showError(roleErr);
      return;
    }

    if (_basePrice * _squadSize > _credits) {
      _showError(
        'Starting credits ($_credits) are too low for $_squadSize players at base price $_basePrice (need at least ${_basePrice * _squadSize}).',
      );
      return;
    }

    final teams = <Team>[];
    for (int i = 0; i < _teamCount; i++) {
      final d = _teamDrafts[i];
      final tName = d.nameCtrl.text.trim().isEmpty ? 'Team ${i + 1}' : d.nameCtrl.text.trim();
      final tShort = d.shortCtrl.text.trim().isEmpty
          ? tName.substring(0, tName.length >= 3 ? 3 : tName.length).toUpperCase()
          : d.shortCtrl.text.trim().toUpperCase();
      teams.add(Team(
        id: _uuid.v4(),
        name: tName,
        shortName: tShort,
        colorValue: d.colorValue,
        startingCredits: _credits,
      ));
    }

    final sortedSlabs = [..._slabs]..sort((a, b) => a.minBid.compareTo(b.minBid));

    setState(() => _creating = true);
    try {
      final controller = context.read<AuctionController>();
      await controller.createRoom(
        name: _nameCtrl.text.trim(),
        squadSize: _squadSize,
        startingCredits: _credits,
        defaultBasePrice: _basePrice,
        roleLimits: _roleLimits,
        bidSlabs: sortedSlabs,
        teams: teams,
        includeSamplePlayers: _includeSamplePlayers,
      );
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const RoomShellScreen()),
        );
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roleErr = RoleLimit.validateLimits(_roleLimits, _squadSize);
    final sumMin = PlayerRole.values.fold<int>(0, (s, r) => s + (_roleLimits[r]?.min ?? 0));
    final sumMax = PlayerRole.values.fold<int>(0, (s, r) => s + (_roleLimits[r]?.max ?? 0));

    return Scaffold(
      appBar: AppBar(title: const Text('Create Auction Room')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          _sectionTitle('Basic Settings'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Auction / Tournament Name',
                      prefixIcon: Icon(Icons.emoji_events_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _creditsCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Credits / Team',
                            prefixIcon: Icon(Icons.toll_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _squadSizeCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Squad Size',
                            prefixIcon: Icon(Icons.groups_rounded),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _basePriceCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Default / Min Player Base Price (credits)',
                      helperText: 'Each player can have their own custom base price later.',
                      prefixIcon: Icon(Icons.sell_outlined),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          _sectionTitle('Teams ($_teamCount)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('Team Count', style: TextStyle(fontWeight: FontWeight.w600)),
                      const Spacer(),
                      IconButton.outlined(
                        onPressed: _teamCount > 2 ? () => setState(() => _teamCount--) : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          '$_teamCount',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton.outlined(
                        onPressed: _teamCount < 16 ? () => setState(() => _teamCount++) : null,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  ...List.generate(_teamCount, (i) {
                    final d = _teamDrafts[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              final nextColorIdx =
                                  (AppColors.teamPalette.indexWhere((c) => c.toARGB32() == d.colorValue) + 1) %
                                      AppColors.teamPalette.length;
                              setState(() => d.colorValue = AppColors.teamPalette[nextColorIdx].toARGB32());
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Color(d.colorValue),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(Icons.palette_outlined, size: 16, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: d.nameCtrl,
                              decoration: InputDecoration(
                                labelText: 'Team ${i + 1}',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 1,
                            child: TextField(
                              controller: d.shortCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'Code',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          _sectionTitle('Squad Role Limits (Min / Max)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...PlayerRole.values.map((role) {
                    final limit = _roleLimits[role] ?? const RoleLimit(min: 0, max: 15);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: role.color, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${role.label} (${role.code})',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          ),
                          _stepperChip(
                            label: 'Min',
                            value: limit.min,
                            onChanged: (v) {
                              setState(() {
                                final clamped = v.clamp(0, _squadSize);
                                _roleLimits[role] = limit.copyWith(
                                  min: clamped,
                                  max: limit.max < clamped ? clamped : limit.max,
                                );
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          _stepperChip(
                            label: 'Max',
                            value: limit.max,
                            onChanged: (v) {
                              setState(() {
                                final clamped = v.clamp(0, _squadSize);
                                _roleLimits[role] = limit.copyWith(
                                  max: clamped,
                                  min: limit.min > clamped ? clamped : limit.min,
                                );
                              });
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(height: 18),
                  Row(
                    children: [
                      Icon(
                        roleErr == null ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                        size: 16,
                        color: roleErr == null ? AppColors.primary : AppColors.danger,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          roleErr ?? 'Valid! Min sum: $sumMin ≤ $_squadSize ≤ Max sum: $sumMax',
                          style: TextStyle(
                            fontSize: 12,
                            color: roleErr == null ? AppColors.primary : AppColors.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionTitle('Tiered Bid Increment Slabs'),
              TextButton.icon(
                onPressed: _addOrEditSlab,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Slab'),
              ),
            ],
          ),
          Card(
            child: Column(
              children: [
                ..._slabs.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final slab = entry.value;
                  return ListTile(
                    dense: true,
                    title: Text(
                      '${formatCredits(slab.minBid)}${slab.maxBid == null ? '+' : ' – ${formatCredits(slab.maxBid!)}'} credits',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '+${slab.increment}',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _addOrEditSlab(editIndex: idx),
                        ),
                        if (_slabs.length > 1)
                          IconButton(
                            icon: const Icon(Icons.close, size: 18, color: AppColors.textMuted),
                            onPressed: () => setState(() => _slabs.removeAt(idx)),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

          const SizedBox(height: 20),
          Card(
            child: SwitchListTile(
              value: _includeSamplePlayers,
              onChanged: (v) => setState(() => _includeSamplePlayers = v),
              activeThumbColor: AppColors.primary,
              title: const Text(
                'Load sample cricket players',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Pre-fills ${_teamCount * _squadSize < 32 ? 32 : _teamCount * _squadSize} balanced players across BAT / WK / AR / BOWL with tiered base prices. You can edit or import CSV/Excel anytime.',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: ElevatedButton.icon(
            onPressed: _creating ? null : _submit,
            icon: _creating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : const Icon(Icons.gavel_rounded),
            label: Text(_creating ? 'Creating Room...' : 'Create Auction Room'),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _stepperChip({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => onChanged(value - 1),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Icon(Icons.remove, size: 14),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: const TextStyle(fontSize: 9, color: AppColors.textMuted)),
              Text('$value', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            ],
          ),
          InkWell(
            onTap: () => onChanged(value + 1),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Icon(Icons.add, size: 14),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addOrEditSlab({int? editIndex}) async {
    final existing = editIndex != null ? _slabs[editIndex] : null;
    final minCtrl = TextEditingController(text: existing?.minBid.toString() ?? '0');
    final maxCtrl = TextEditingController(text: existing?.maxBid?.toString() ?? '');
    final incCtrl = TextEditingController(text: existing?.increment.toString() ?? '25');

    final saved = await showDialog<BidSlab>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(existing == null ? 'Add Bid Slab' : 'Edit Bid Slab'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: minCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'From Bid (credits)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: maxCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'To Bid (leave blank for ∞)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: incCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Increment (+credits)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final minV = int.tryParse(minCtrl.text.trim()) ?? 0;
              final maxText = maxCtrl.text.trim();
              final maxV = maxText.isEmpty ? null : int.tryParse(maxText);
              final incV = int.tryParse(incCtrl.text.trim()) ?? 10;
              if (incV <= 0) return;
              Navigator.pop(ctx, BidSlab(minBid: minV, maxBid: maxV, increment: incV));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved != null) {
      setState(() {
        if (editIndex != null) {
          _slabs[editIndex] = saved;
        } else {
          _slabs.add(saved);
        }
        _slabs.sort((a, b) => a.minBid.compareTo(b.minBid));
      });
    }
  }
}
