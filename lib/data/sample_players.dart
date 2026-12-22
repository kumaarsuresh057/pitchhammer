import 'dart:math' as math;

import 'package:uuid/uuid.dart';

import '../models/player.dart';
import '../models/player_role.dart';

const _uuid = Uuid();

class _SeedPlayer {
  final String name;
  final PlayerRole role;
  final double priceMultiplier;
  final String tag;

  const _SeedPlayer(this.name, this.role, this.priceMultiplier, this.tag);
}

const List<_SeedPlayer> _marqueeSeeds = [
  // Batsmen
  _SeedPlayer('Aarav Sharma', PlayerRole.batsman, 4.0, 'RHB • Opener'),
  _SeedPlayer('Vihaan Nair', PlayerRole.batsman, 3.5, 'LHB • Top Order'),
  _SeedPlayer('Kabir Verma', PlayerRole.batsman, 3.0, 'RHB • Finisher'),
  _SeedPlayer('Rohan Kulkarni', PlayerRole.batsman, 2.5, 'RHB • Anchor'),
  _SeedPlayer('Devansh Patel', PlayerRole.batsman, 2.0, 'LHB • Middle Order'),
  _SeedPlayer('Ishaan Deshmukh', PlayerRole.batsman, 2.0, 'RHB • Opener'),
  _SeedPlayer('Siddharth Iyer', PlayerRole.batsman, 1.5, 'RHB • Power Hitter'),
  _SeedPlayer('Pranav Joshi', PlayerRole.batsman, 1.5, 'LHB • Anchor'),
  _SeedPlayer('Yash Thakur', PlayerRole.batsman, 1.0, 'RHB • Top Order'),
  _SeedPlayer('Arjun Reddy', PlayerRole.batsman, 1.0, 'LHB • Finisher'),
  // Wicket-Keepers
  _SeedPlayer('Kunal Rathore', PlayerRole.wicketKeeper, 3.5, 'WK • RHB Finisher'),
  _SeedPlayer('Nikhil Menon', PlayerRole.wicketKeeper, 2.5, 'WK • LHB Opener'),
  _SeedPlayer('Tanmay Tiwari', PlayerRole.wicketKeeper, 2.0, 'WK • Middle Order'),
  _SeedPlayer('Harshvardhan Rao', PlayerRole.wicketKeeper, 1.5, 'WK • RHB'),
  _SeedPlayer('Aniket Bansal', PlayerRole.wicketKeeper, 1.0, 'WK • LHB'),
  // All-Rounders
  _SeedPlayer('Vikramaditya Singh', PlayerRole.allRounder, 4.5, 'Fast • RHB'),
  _SeedPlayer('Shreyas Malhotra', PlayerRole.allRounder, 3.5, 'Off-Spin • LHB'),
  _SeedPlayer('Adwait Gokhale', PlayerRole.allRounder, 3.0, 'Med-Fast • RHB'),
  _SeedPlayer('Dhruv Saxena', PlayerRole.allRounder, 2.5, 'Leg-Spin • RHB'),
  _SeedPlayer('Ritesh Chaudhary', PlayerRole.allRounder, 2.0, 'LA-Spin • LHB'),
  _SeedPlayer('Manav Kapoor', PlayerRole.allRounder, 1.5, 'Med-Fast • LHB'),
  _SeedPlayer('Omkar Sawant', PlayerRole.allRounder, 1.0, 'Off-Spin • RHB'),
  // Bowlers
  _SeedPlayer('Zaid Qureshi', PlayerRole.bowler, 4.0, 'Express Pace • RAF'),
  _SeedPlayer('Tejaswin Bhat', PlayerRole.bowler, 3.5, 'Death Specialist • RAF'),
  _SeedPlayer('Karthikeya Pillai', PlayerRole.bowler, 3.0, 'Wrist Spin • LS'),
  _SeedPlayer('Samarth Chawla', PlayerRole.bowler, 2.5, 'Swing • LAF'),
  _SeedPlayer('Gaurav Rawat', PlayerRole.bowler, 2.0, 'Mystery Spin • OS'),
  _SeedPlayer('Varun Sengupta', PlayerRole.bowler, 2.0, 'Seam • RAFM'),
  _SeedPlayer('Abhinav Mishra', PlayerRole.bowler, 1.5, 'LA Orthodox'),
  _SeedPlayer('Chirag Solanki', PlayerRole.bowler, 1.5, 'Bouncer • RAF'),
  _SeedPlayer('Mayank Tripathi', PlayerRole.bowler, 1.0, 'Swing • RAFM'),
  _SeedPlayer('Neeraj Yadav', PlayerRole.bowler, 1.0, 'Leg-Spin'),
];

const List<String> _firstNames = [
  'Aryan', 'Raghav', 'Soham', 'Keshav', 'Lakshay', 'Mihir', 'Naman', 'Parth',
  'Rishi', 'Sahil', 'Tushar', 'Uday', 'Vivaan', 'Zoya', 'Akash', 'Bhavesh',
  'Chetan', 'Darshan', 'Eshan', 'Farhan', 'Gopal', 'Hitesh', 'Indrajeet', 'Jayant',
  'Kartik', 'Lalit', 'Mohit', 'Nitin', 'Ojas', 'Piyush', 'Rajeev', 'Sandeep',
  'Tarun', 'Utkarsh', 'Vishal', 'Yuvraj', 'Sameer', 'Deepak', 'Ashwin', 'Kiran',
];

const List<String> _lastNames = [
  'Jain', 'Gupta', 'Mehta', 'Pandey', 'Bhatt', 'Saini', 'Dubey', 'Chauhan',
  'Rana', 'Shetty', 'Hegde', 'Kamat', 'Bose', 'Das', 'Ghosh', 'Roy',
  'Chakraborty', 'Tiwari', 'Kaur', 'Gill', 'Brar', 'Sandhu', 'Patil', 'More',
  'Gaikwad', 'Shinde', 'Kale', 'Naik', 'Kamath', 'Menon', 'Pillai', 'Verma',
];

const Map<PlayerRole, List<String>> _roleTags = {
  PlayerRole.batsman: ['RHB • Opener', 'LHB • Top Order', 'RHB • Finisher', 'LHB • Middle'],
  PlayerRole.wicketKeeper: ['WK • RHB', 'WK • LHB Opener', 'WK • Finisher'],
  PlayerRole.allRounder: ['Med-Fast • RHB', 'Off-Spin • LHB', 'LA-Spin • RHB', 'Fast • LHB'],
  PlayerRole.bowler: ['Pace • RAF', 'Swing • LAF', 'Leg-Spin', 'Off-Spin', 'Death • RAFM'],
};

/// Generates a balanced sample roster sized at least for [teamCount] * [squadSize]
/// (or a smaller starter set if requested) with tiered per-player base prices.
List<Player> generateSamplePlayers({
  required int teamCount,
  required int squadSize,
  required int defaultBasePrice,
  int? targetCount,
}) {
  final minNeeded = math.max(32, targetCount ?? (teamCount * squadSize));
  final unit = math.max(5, defaultBasePrice);
  final players = <Player>[];
  final usedNames = <String>{};

  for (final seed in _marqueeSeeds) {
    final price = _roundToCleanCredit((unit * seed.priceMultiplier).round(), unit);
    players.add(Player(
      id: _uuid.v4(),
      name: seed.name,
      role: seed.role,
      basePrice: math.max(unit, price),
      tag: seed.tag,
      auctionOrder: players.length,
    ));
    usedNames.add(seed.name);
  }

  // Proportionally fill remaining slots: ~34% BAT, ~13% WK, ~20% AR, ~33% BOWL
  final roleCycle = [
    PlayerRole.batsman,
    PlayerRole.bowler,
    PlayerRole.allRounder,
    PlayerRole.batsman,
    PlayerRole.bowler,
    PlayerRole.wicketKeeper,
    PlayerRole.batsman,
    PlayerRole.bowler,
    PlayerRole.allRounder,
    PlayerRole.bowler,
    PlayerRole.batsman,
    PlayerRole.allRounder,
    PlayerRole.bowler,
    PlayerRole.wicketKeeper,
    PlayerRole.batsman,
  ];

  final multipliers = [1.0, 1.0, 1.5, 1.0, 2.0, 1.0, 1.5, 2.5, 1.0];
  int idx = 0;
  while (players.length < minNeeded) {
    final role = roleCycle[idx % roleCycle.length];
    final f = _firstNames[(idx * 7 + 3) % _firstNames.length];
    final l = _lastNames[(idx * 11 + 5) % _lastNames.length];
    var candidate = '$f $l';
    int suffix = 2;
    while (usedNames.contains(candidate)) {
      candidate = '$f $l $suffix';
      suffix++;
    }
    usedNames.add(candidate);

    final tags = _roleTags[role]!;
    final mult = multipliers[idx % multipliers.length];
    final price = math.max(unit, _roundToCleanCredit((unit * mult).round(), unit));

    players.add(Player(
      id: _uuid.v4(),
      name: candidate,
      role: role,
      basePrice: price,
      tag: tags[idx % tags.length],
      auctionOrder: players.length,
    ));
    idx++;
  }

  return players;
}

int _roundToCleanCredit(int value, int unit) {
  final step = unit >= 50 ? 10 : 5;
  return ((value + step - 1) ~/ step) * step;
}
