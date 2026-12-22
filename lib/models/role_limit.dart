import 'player_role.dart';

class RoleLimit {
  final int min;
  final int max;

  const RoleLimit({required this.min, required this.max});

  RoleLimit copyWith({int? min, int? max}) => RoleLimit(
        min: min ?? this.min,
        max: max ?? this.max,
      );

  Map<String, dynamic> toJson() => {'min': min, 'max': max};

  factory RoleLimit.fromJson(Map<String, dynamic> json) => RoleLimit(
        min: (json['min'] as num?)?.toInt() ?? 0,
        max: (json['max'] as num?)?.toInt() ?? 15,
      );

  static Map<PlayerRole, RoleLimit> defaultFor15() => const {
        PlayerRole.batsman: RoleLimit(min: 4, max: 6),
        PlayerRole.wicketKeeper: RoleLimit(min: 1, max: 3),
        PlayerRole.allRounder: RoleLimit(min: 2, max: 4),
        PlayerRole.bowler: RoleLimit(min: 4, max: 6),
      };

  static String? validateLimits(Map<PlayerRole, RoleLimit> limits, int squadSize) {
    int sumMin = 0;
    int sumMax = 0;
    for (final role in PlayerRole.values) {
      final l = limits[role] ?? const RoleLimit(min: 0, max: 15);
      if (l.min < 0 || l.max < 0) {
        return '${role.label} limits cannot be negative.';
      }
      if (l.min > l.max) {
        return '${role.label} min (${l.min}) cannot exceed max (${l.max}).';
      }
      sumMin += l.min;
      sumMax += l.max;
    }
    if (sumMin > squadSize) {
      return 'Minimum role counts sum to $sumMin, which exceeds squad size ($squadSize).';
    }
    if (sumMax < squadSize) {
      return 'Maximum role counts sum to $sumMax, which cannot fill squad size ($squadSize).';
    }
    return null;
  }
}
