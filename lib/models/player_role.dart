import 'package:material_ui/material_ui.dart';

enum PlayerRole {
  batsman('BAT', 'Batsman', Color(0xFF38BDF8)),
  wicketKeeper('WK', 'Wicket-Keeper', Color(0xFFF59E0B)),
  allRounder('AR', 'All-Rounder', Color(0xFF10B981)),
  bowler('BOWL', 'Bowler', Color(0xFFA78BFA));

  final String code;
  final String label;
  final Color color;

  const PlayerRole(this.code, this.label, this.color);

  static PlayerRole fromString(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase().replaceAll('-', '').replaceAll(' ', '');
    switch (normalized) {
      case 'BAT':
      case 'BATSMAN':
      case 'BATTER':
      case 'BATTERS':
        return PlayerRole.batsman;
      case 'WK':
      case 'WICKETKEEPER':
      case 'KEEPER':
      case 'WKBAT':
        return PlayerRole.wicketKeeper;
      case 'AR':
      case 'ALLROUNDER':
      case 'ALLROUND':
        return PlayerRole.allRounder;
      case 'BOWL':
      case 'BOWLER':
      case 'BOWLERS':
        return PlayerRole.bowler;
      default:
        return PlayerRole.batsman;
    }
  }

  String toJson() => code;
}
