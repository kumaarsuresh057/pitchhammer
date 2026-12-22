class CurrentBid {
  final String teamId;
  final String teamName;
  final int amount;
  final DateTime timestamp;
  final String? placedByUid;

  const CurrentBid({
    required this.teamId,
    required this.teamName,
    required this.amount,
    required this.timestamp,
    this.placedByUid,
  });

  Map<String, dynamic> toJson() => {
        'teamId': teamId,
        'teamName': teamName,
        'amount': amount,
        'timestamp': timestamp.toIso8601String(),
        'placedByUid': placedByUid,
      };

  factory CurrentBid.fromJson(Map<String, dynamic> json) => CurrentBid(
        teamId: (json['teamId'] as String?) ?? '',
        teamName: (json['teamName'] as String?) ?? 'Team',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        timestamp: DateTime.tryParse((json['timestamp'] as String?) ?? '') ?? DateTime.now(),
        placedByUid: json['placedByUid'] as String?,
      );
}

enum HistoryEventType {
  bid,
  sold,
  unsold,
  broughtToBlock,
  undo,
  reauction,
  system,
}

class HistoryEvent {
  final String id;
  final HistoryEventType type;
  final String message;
  final String? playerId;
  final String? teamId;
  final int? amount;
  final DateTime timestamp;

  const HistoryEvent({
    required this.id,
    required this.type,
    required this.message,
    this.playerId,
    this.teamId,
    this.amount,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'message': message,
        'playerId': playerId,
        'teamId': teamId,
        'amount': amount,
        'timestamp': timestamp.toIso8601String(),
      };

  factory HistoryEvent.fromJson(Map<String, dynamic> json) {
    final typeName = (json['type'] as String?) ?? 'system';
    final matched = HistoryEventType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => HistoryEventType.system,
    );
    return HistoryEvent(
      id: (json['id'] as String?) ?? '',
      type: matched,
      message: (json['message'] as String?) ?? '',
      playerId: json['playerId'] as String?,
      teamId: json['teamId'] as String?,
      amount: (json['amount'] as num?)?.toInt(),
      timestamp: DateTime.tryParse((json['timestamp'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}
