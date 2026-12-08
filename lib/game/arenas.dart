import 'dart:ui';

import 'arena.dart';
import 'pickup.dart';

/// Everything about one arena, as data: its name, how big the world is,
/// where everything stands (its [layout]), where the fighters start, how
/// often each item drops there and its colours. A new arena is just a new
/// recipe in [Arenas.all]; the game, the CPU and the tests work from these.
class Arena {
  const Arena({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.layout,
    required this.p1StartX,
    required this.p2StartX,
    this.itemWeights = const {},
    required this.backgroundColour,
    required this.floorColour,
    this.seed,
  });

  // --- The same for every arena ---
  static const double floorFromBottom = 120; // the floor line is this far above the bottom of the world

  /// A short name for code and saved settings, e.g. 'desk'.
  final String id;

  /// The name players see, e.g. 'The Desk'.
  final String name;

  /// The world's size (its layout's width and ceiling match).
  final double width;
  final double height;

  /// The barriers, ledges, paper walls, springs, desk fans and spike pits.
  final ArenaLayout layout;

  /// Where player 1 and player 2 start each round (on the floor).
  final double p1StartX;
  final double p2StartX;

  /// How often each kind of item drops here: 1.0 normal (the default for a
  /// kind not listed), 2.0 twice as often, 0 never.
  final Map<ItemKind, double> itemWeights;

  /// Placeholder colours until the arena has its own art.
  final Color backgroundColour;
  final Color floorColour;

  /// The generator seed it was made from (see arena_gen.dart); null for a hand-made arena.
  final int? seed;

  /// The floor line, near the bottom of the world (y grows downwards).
  double get floorY => height - floorFromBottom;

  /// How often [kind] drops here (see [itemWeights]).
  double itemWeight(ItemKind kind) => itemWeights[kind] ?? 1;

  /// The first arena: a big desk with a folded paper screen in the middle,
  /// card ledges in four rows, paper walls, springs, desk fans and thumbtacks.
  static const desk = Arena(
    id: 'desk',
    name: 'The Desk',
    width: worldWidth,
    height: worldHeight,
    layout: deskLayout,
    p1StartX: 850, // 700 apart, either side of the middle, so a round doesn't start with a long walk
    p2StartX: 1550,
    backgroundColour: Color(0xFF0E1A2B),
    floorColour: Color(0xFF1F3A5F),
  );

  /// Paper Dungeon (generated, seed 5): tight, low and close up: many short ledges, a stone-block
  /// wall and spike traps on each side. Darts and mines drop more.
  /// Kept from the arena generator (arena_gen.dart); fixed here so it never changes between builds.
  static const dungeon = Arena(
    id: 'dungeon',
    name: 'Paper Dungeon',
    width: 2000,
    height: 1350,
    seed: 5,
    p1StartX: 700,
    p2StartX: 1300,
    itemWeights: {ItemKind.darts: 2, ItemKind.mine: 2},
    backgroundColour: Color(0xFF211B2D),
    floorColour: Color(0xFF4A405C),
    layout: ArenaLayout(
      width: 2000,
      edgeMargin: 30,
      ceiling: 1230,
      windScale: 1,
      barriers: [Barrier(centreX: 1000, width: 24, height: 80)],
      walls: [Barrier(centreX: 249, width: 30, height: 220), Barrier(centreX: 1751, width: 30, height: 220)],
      springs: [],
      fans: [],
      pits: [Pit(centreX: 398, width: 150), Pit(centreX: 1602, width: 150)],
      ledges: [
        Ledge(centreX: 1000, width: 120, height: 120),
        Ledge(centreX: 598, width: 128, height: 126),
        Ledge(centreX: 826, width: 168, height: 126),
        Ledge(centreX: 1174, width: 168, height: 126),
        Ledge(centreX: 1402, width: 128, height: 126),
        Ledge(centreX: 689, width: 124, height: 269),
        Ledge(centreX: 929, width: 123, height: 269),
        Ledge(centreX: 1071, width: 123, height: 269),
        Ledge(centreX: 1311, width: 124, height: 269),
        Ledge(centreX: 790, width: 120, height: 390),
        Ledge(centreX: 1210, width: 120, height: 390),
      ],
    ),
  );

  /// Paper Temple (generated, seed 21): a tall climbing tower with springs in the corners. The jetpack drops more.
  /// Kept from the arena generator (arena_gen.dart); fixed here so it never changes between builds.
  static const temple = Arena(
    id: 'temple',
    name: 'Paper Temple',
    width: 1800,
    height: 1800,
    seed: 21,
    p1StartX: 600,
    p2StartX: 1200,
    itemWeights: {ItemKind.jetpack: 2.5},
    backgroundColour: Color(0xFF0E2C28),
    floorColour: Color(0xFF2F6B5D),
    layout: ArenaLayout(
      width: 1800,
      edgeMargin: 30,
      ceiling: 1680,
      windScale: 1,
      barriers: [Barrier(centreX: 900, width: 24, height: 80)],
      walls: [],
      springs: [Spring(centreX: 120), Spring(centreX: 1680)],
      fans: [],
      pits: [Pit(centreX: 368, width: 150), Pit(centreX: 1432, width: 150)],
      ledges: [
        Ledge(centreX: 900, width: 120, height: 120),
        Ledge(centreX: 744, width: 191, height: 142),
        Ledge(centreX: 1056, width: 191, height: 142),
        Ledge(centreX: 577, width: 184, height: 281),
        Ledge(centreX: 1223, width: 184, height: 281),
        Ledge(centreX: 760, width: 235, height: 428),
        Ledge(centreX: 1040, width: 235, height: 428),
        Ledge(centreX: 797, width: 187, height: 582),
        Ledge(centreX: 1003, width: 187, height: 582),
        Ledge(centreX: 796, width: 189, height: 735),
        Ledge(centreX: 1004, width: 189, height: 735),
        Ledge(centreX: 779, width: 222, height: 895),
        Ledge(centreX: 1021, width: 222, height: 895),
        Ledge(centreX: 785, width: 211, height: 1051),
        Ledge(centreX: 1015, width: 211, height: 1051),
      ],
    ),
  );

  /// Paper Ship (generated, seed 0): a wide, windy deck with masts and crates, holes in the deck and a
  /// strong sea wind from the fans. Bombs drop more.
  /// Kept from the arena generator (arena_gen.dart); fixed here so it never changes between builds.
  static const ship = Arena(
    id: 'ship',
    name: 'Paper Ship',
    width: 2800,
    height: 1100,
    seed: 0,
    p1StartX: 1000,
    p2StartX: 1800,
    itemWeights: {ItemKind.bomb: 2},
    backgroundColour: Color(0xFF0A2540),
    floorColour: Color(0xFF2B5B79),
    layout: ArenaLayout(
      width: 2800,
      edgeMargin: 30,
      ceiling: 980,
      windScale: 1.4,
      barriers: [Barrier(centreX: 1400, width: 24, height: 80)],
      walls: [],
      springs: [],
      fans: [Fan(x: 40, blowsRight: true), Fan(x: 2760, blowsRight: false)],
      pits: [
        Pit(centreX: 232, width: 150),
        Pit(centreX: 558, width: 150),
        Pit(centreX: 2242, width: 150),
        Pit(centreX: 2568, width: 150),
      ],
      ledges: [
        Ledge(centreX: 1400, width: 120, height: 120),
        Ledge(centreX: 1027, width: 208, height: 141),
        Ledge(centreX: 1773, width: 208, height: 141),
        Ledge(centreX: 787, width: 216, height: 298),
        Ledge(centreX: 1292, width: 193, height: 298),
        Ledge(centreX: 1508, width: 193, height: 298),
        Ledge(centreX: 2013, width: 216, height: 298),
        Ledge(centreX: 979, width: 171, height: 440),
        Ledge(centreX: 1821, width: 171, height: 440),
      ],
    ),
  );

  /// Paper Volcano (generated, seed 6): lava pits (two on each side) and walls. The gas can drops more.
  /// Kept from the arena generator (arena_gen.dart); fixed here so it never changes between builds.
  static const volcano = Arena(
    id: 'volcano',
    name: 'Paper Volcano',
    width: 2400,
    height: 1350,
    seed: 6,
    p1StartX: 900,
    p2StartX: 1500,
    itemWeights: {ItemKind.gasCan: 2},
    backgroundColour: Color(0xFF2A0E0E),
    floorColour: Color(0xFF6B2415),
    layout: ArenaLayout(
      width: 2400,
      edgeMargin: 30,
      ceiling: 1230,
      windScale: 1,
      barriers: [Barrier(centreX: 1200, width: 24, height: 80)],
      walls: [Barrier(centreX: 233, width: 30, height: 220), Barrier(centreX: 2167, width: 30, height: 220)],
      springs: [],
      fans: [],
      pits: [
        Pit(centreX: 367, width: 130),
        Pit(centreX: 679, width: 130),
        Pit(centreX: 1721, width: 130),
        Pit(centreX: 2033, width: 130),
      ],
      ledges: [
        Ledge(centreX: 1200, width: 120, height: 120),
        Ledge(centreX: 1040, width: 220, height: 133),
        Ledge(centreX: 1360, width: 220, height: 133),
        Ledge(centreX: 1085, width: 211, height: 274),
        Ledge(centreX: 1315, width: 211, height: 274),
        Ledge(centreX: 935, width: 197, height: 427),
        Ledge(centreX: 1465, width: 197, height: 427),
        Ledge(centreX: 1074, width: 232, height: 573),
        Ledge(centreX: 1326, width: 232, height: 573),
      ],
    ),
  );
}

/// Every arena the game has (the Test Lab can pick any of them; the tests check all of them).
class Arenas {
  static const all = [Arena.desk, Arena.dungeon, Arena.temple, Arena.ship, Arena.volcano];

  /// The arena called [id] (The Desk if there is none).
  static Arena byId(String id) => all.firstWhere((a) => a.id == id, orElse: () => Arena.desk);
}

/// The Desk's layout: [worldWidth] wide, mirrored left to right around the
/// paper screen in the middle, so neither side has an advantage. Every ledge
/// can be reached from the floor with normal jumps and left by walking off
/// an end (see ledge_graph.dart and the arena tests).
const deskLayout = ArenaLayout(
  width: worldWidth,
  edgeMargin: 30, // half a body: the body touches the wall
  ceiling: worldFloorY, // the top of the world
  barriers: [
    // In the middle. 80 tall, not 60: a dart flies level at about 75 px (a
    // fighter's chest), so a 60 px screen would let close-range darts over it.
    Barrier(centreX: 1200, width: 24, height: 80),
  ],
  // Between each start and its outer wall, closing off a corner with a spring
  // in it, far enough out that the fan can blow you into the pit in front of it.
  walls: [
    Barrier(centreX: 250, width: ArenaLayout.wallWidth, height: ArenaLayout.wallHeight),
    Barrier(centreX: 2150, width: ArenaLayout.wallWidth, height: ArenaLayout.wallHeight),
  ],
  // In the corners behind the walls: up to the high ledges over the low ones.
  springs: [Spring(centreX: 120), Spring(centreX: 2280)],
  // At the outer walls, blowing towards the middle (they take turns).
  fans: [Fan(x: 40, blowsRight: true), Fan(x: 2360, blowsRight: false)],
  // Under the low ledges, between each wall and start: nothing walks off a
  // ledge end onto them, and a fan can blow you in.
  pits: [Pit(centreX: 550), Pit(centreX: 1850)],
  ledges: [
    // The step over the paper screen.
    Ledge(centreX: 1200, width: 120, height: 120),
    // Low: one on each side, straight up from the floor.
    Ledge(centreX: 560, width: ArenaLayout.ledgeWidth, height: ArenaLayout.lowRow),
    Ledge(centreX: 1840, width: ArenaLayout.ledgeWidth, height: ArenaLayout.lowRow),
    // Middle: two on each side, either side of each low one.
    Ledge(centreX: 300, width: ArenaLayout.ledgeWidth, height: ArenaLayout.midRow),
    Ledge(centreX: 900, width: ArenaLayout.ledgeWidth, height: ArenaLayout.midRow),
    Ledge(centreX: 1500, width: ArenaLayout.ledgeWidth, height: ArenaLayout.midRow),
    Ledge(centreX: 2100, width: ArenaLayout.ledgeWidth, height: ArenaLayout.midRow),
    // High: over each low one, and one over the middle.
    Ledge(centreX: 600, width: ArenaLayout.ledgeWidth, height: ArenaLayout.highRow),
    Ledge(centreX: 1200, width: ArenaLayout.ledgeWidth, height: ArenaLayout.highRow),
    Ledge(centreX: 1800, width: ArenaLayout.ledgeWidth, height: ArenaLayout.highRow),
    // Top: one on each side of the middle.
    Ledge(centreX: 900, width: ArenaLayout.ledgeWidth, height: ArenaLayout.topRow),
    Ledge(centreX: 1500, width: ArenaLayout.ledgeWidth, height: ArenaLayout.topRow),
  ],
);
