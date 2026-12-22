import 'package:material_ui/material_ui.dart';

import '../models/player_role.dart';

class RoleBadge extends StatelessWidget {
  final PlayerRole role;
  final bool showFullLabel;
  final bool compact;

  const RoleBadge({
    super.key,
    required this.role,
    this.showFullLabel = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 9,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: role.color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: role.color.withValues(alpha: 0.5), width: 1),
      ),
      child: Text(
        showFullLabel ? role.label : role.code,
        style: TextStyle(
          color: role.color,
          fontSize: compact ? 10 : 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
