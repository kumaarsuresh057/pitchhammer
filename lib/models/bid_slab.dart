class BidSlab {
  final int minBid;
  final int? maxBid; // null means no upper cap (infinity)
  final int increment;

  const BidSlab({
    required this.minBid,
    this.maxBid,
    required this.increment,
  });

  bool matches(int amount) {
    if (amount < minBid) return false;
    if (maxBid != null && amount > maxBid!) return false;
    return true;
  }

  String get rangeLabel => maxBid == null ? '$minBid+' : '$minBid – $maxBid';

  BidSlab copyWith({int? minBid, int? maxBid, bool clearMax = false, int? increment}) {
    return BidSlab(
      minBid: minBid ?? this.minBid,
      maxBid: clearMax ? null : (maxBid ?? this.maxBid),
      increment: increment ?? this.increment,
    );
  }

  Map<String, dynamic> toJson() => {
        'minBid': minBid,
        'maxBid': maxBid,
        'increment': increment,
      };

  factory BidSlab.fromJson(Map<String, dynamic> json) => BidSlab(
        minBid: (json['minBid'] as num?)?.toInt() ?? 0,
        maxBid: (json['maxBid'] as num?)?.toInt(),
        increment: (json['increment'] as num?)?.toInt() ?? 10,
      );

  static List<BidSlab> defaultSlabs() => const [
        BidSlab(minBid: 0, maxBid: 199, increment: 10),
        BidSlab(minBid: 200, maxBid: 499, increment: 25),
        BidSlab(minBid: 500, maxBid: 999, increment: 50),
        BidSlab(minBid: 1000, maxBid: null, increment: 100),
      ];
}
