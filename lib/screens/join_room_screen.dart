import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/auction_room.dart';
import '../state/auction_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/team_avatar.dart';
import 'room/room_shell_screen.dart';

class JoinRoomScreen extends StatefulWidget {
  const JoinRoomScreen({super.key});

  @override
  State<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends State<JoinRoomScreen> {
  final _codeCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  AuctionRoom? _foundRoom;
  String? _selectedTeamId;
  bool _searching = false;
  bool _joining = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _ownerNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() {
      _searching = true;
      _error = null;
      _foundRoom = null;
    });
    try {
      final room = await context.read<AuctionController>().findRoomByCode(code);
      if (room == null) {
        setState(() => _error = 'No room found with code "$code".');
      } else {
        setState(() {
          _foundRoom = room;
          _selectedTeamId = room.teams.isNotEmpty ? room.teams.first.id : null;
        });
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _joinAsOwner() async {
    final room = _foundRoom;
    final teamId = _selectedTeamId;
    if (room == null || teamId == null) return;
    setState(() => _joining = true);
    try {
      final controller = context.read<AuctionController>();
      await controller.openRoom(room, mode: RoomViewMode.owner, teamId: teamId);
      await controller.claimTeam(
        teamId: teamId,
        ownerName: _ownerNameCtrl.text.trim().isEmpty ? 'Owner' : _ownerNameCtrl.text.trim(),
      );
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const RoomShellScreen()),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _joinAsAuctioneer() async {
    final room = _foundRoom;
    if (room == null) return;
    final controller = context.read<AuctionController>();
    await controller.openRoom(room, mode: RoomViewMode.auctioneer);
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const RoomShellScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = _foundRoom;
    return Scaffold(
      appBar: AppBar(title: const Text('Join Auction Room')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Enter 6-character room code',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          textCapitalization: TextCapitalization.characters,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 18,
                            letterSpacing: 3,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(hintText: 'AB12CD'),
                          onSubmitted: (_) => _lookup(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _searching ? null : _lookup,
                        child: _searching
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Find'),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
          if (room != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(room.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      '${room.teams.length} teams • ${formatCredits(room.defaultStartingCredits)} cr • Squad ${room.squadSize}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _ownerNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Your Name (Team Owner)',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Select Your Team', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    ...room.teams.map((t) {
                      final selected = _selectedTeamId == t.id;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? t.color.withValues(alpha: 0.16)
                              : AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? t.color : AppColors.border,
                            width: selected ? 1.6 : 1,
                          ),
                        ),
                        child: ListTile(
                          leading: TeamAvatar(team: t, size: 38, highlighted: selected),
                          title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            t.ownerName == null
                                ? 'Available to claim'
                                : 'Owner: ${t.ownerName}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          trailing: selected
                              ? Icon(Icons.check_circle_rounded, color: t.color)
                              : null,
                          onTap: () => setState(() => _selectedTeamId = t.id),
                        ),
                      );
                    }),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _joining ? null : _joinAsOwner,
                        icon: const Icon(Icons.pan_tool_alt_rounded),
                        label: Text(_joining ? 'Joining...' : 'Join as Team Owner'),
                      ),
                    ),
                    if (!room.isOnline ||
                        room.hostUid == context.read<AuctionController>().activeBackend.currentUserId) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _joinAsAuctioneer,
                          icon: const Icon(Icons.gavel_rounded),
                          label: const Text('Open as Auctioneer'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
