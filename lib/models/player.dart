import 'player_role.dart';

enum PlayerStatus {
  pending('Pending'),
  live('Live'),
  sold('Sold'),
  unsold('Unsold');

  final String label;
  const PlayerStatus(this.label);

  static PlayerStatus fromString(String? raw) {
    switch ((raw ?? '').toLowerCase()) {
      case 'live':
        return PlayerStatus.live;
      case 'sold':
        return PlayerStatus.sold;
      case 'unsold':
        return PlayerStatus.unsold;
      default:
        return PlayerStatus.pending;
    }
  }
}

class Player {
  final String id;
  final String name;
  final PlayerRole role;
  final int basePrice;
  final String tag; // e.g., country, city, or style like "Pace • RHB"
  final String notes;
  final PlayerStatus status;
  final String? soldToTeamId;
  final int? soldPrice;
  final int auctionOrder;

  const Player({
    required this.id,
    required this.name,
    required this.role,
    required this.basePrice,
    this.tag = '',
    this.notes = '',
    this.status = PlayerStatus.pending,
    this.soldToTeamId,
    this.soldPrice,
    this.auctionOrder = 0,
  });

  Player copyWith({
    String? id,
    String? name,
    PlayerRole? role,
    int? basePrice,
    String? tag,
    String? notes,
    PlayerStatus? status,
    String? soldToTeamId,
    bool clearSoldTo = false,
    int? soldPrice,
    bool clearSoldPrice = false,
    int? auctionOrder,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      basePrice: basePrice ?? this.basePrice,
      tag: tag ?? this.tag,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      soldToTeamId: clearSoldTo ? null : (soldToTeamId ?? this.soldToTeamId),
      soldPrice: clearSoldPrice ? null : (soldPrice ?? this.soldPrice),
      auctionOrder: auctionOrder ?? this.auctionOrder,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role.toJson(),
        'basePrice': basePrice,
        'tag': tag,
        'notes': notes,
        'status': status.name,
        'soldToTeamId': soldToTeamId,
        'soldPrice': soldPrice,
        'auctionOrder': auctionOrder,
      };

  factory Player.fromJson(Map<String, dynamic> json) => Player(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Unnamed Player',
        role: PlayerRole.fromString(json['role'] as String?),
        basePrice: (json['basePrice'] as num?)?.toInt() ?? 50,
        tag: (json['tag'] as String?) ?? '',
        notes: (json['notes'] as String?) ?? '',
        status: PlayerStatus.fromString(json['status'] as String?),
        soldToTeamId: json['soldToTeamId'] as String?,
        soldPrice: (json['soldPrice'] as num?)?.toInt(),
        auctionOrder: (json['auctionOrder'] as num?)?.toInt() ?? 0,
      );
}
