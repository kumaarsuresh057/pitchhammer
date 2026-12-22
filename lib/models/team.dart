import 'package:material_ui/material_ui.dart';

class Team {
  final String id;
  final String name;
  final String shortName;
  final int colorValue;
  final int startingCredits;
  final String? ownerUid;
  final String? ownerName;

  const Team({
    required this.id,
    required this.name,
    required this.shortName,
    required this.colorValue,
    required this.startingCredits,
    this.ownerUid,
    this.ownerName,
  });

  Color get color => Color(colorValue);

  Team copyWith({
    String? id,
    String? name,
    String? shortName,
    int? colorValue,
    int? startingCredits,
    String? ownerUid,
    bool clearOwner = false,
    String? ownerName,
  }) {
    return Team(
      id: id ?? this.id,
      name: name ?? this.name,
      shortName: shortName ?? this.shortName,
      colorValue: colorValue ?? this.colorValue,
      startingCredits: startingCredits ?? this.startingCredits,
      ownerUid: clearOwner ? null : (ownerUid ?? this.ownerUid),
      ownerName: clearOwner ? null : (ownerName ?? this.ownerName),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'shortName': shortName,
        'colorValue': colorValue,
        'startingCredits': startingCredits,
        'ownerUid': ownerUid,
        'ownerName': ownerName,
      };

  factory Team.fromJson(Map<String, dynamic> json) => Team(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Team',
        shortName: (json['shortName'] as String?) ?? 'TM',
        colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF3B82F6,
        startingCredits: (json['startingCredits'] as num?)?.toInt() ?? 1000,
        ownerUid: json['ownerUid'] as String?,
        ownerName: json['ownerName'] as String?,
      );
}
