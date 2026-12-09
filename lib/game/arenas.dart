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

  /// Paper Dungeon (generated, seed 44): tight, low and close up, a stone-block wall outside each start,
  /// and a lift by the left wall up to the high ledges. Darts and mines drop more.
  /// Kept from the arena generator (arena_gen.dart); fixed here so it never changes between builds.
  static const dungeon = Arena(
    id: 'dungeon',
    name: 'Paper Dungeon',
    width: 2000,
    height: 1350,
    seed: 44,
    p1StartX: 622,
    p2StartX: 1339,
    itemWeights: {ItemKind.darts: 2, ItemKind.mine: 2},
    backgroundColour: Color(0xFF211B2D),
    floorColour: Color(0xFF4A405C),
    layout: ArenaLayout(
      width: 2000,
      edgeMargin: 30,
      ceiling: 1230,
      windScale: 1,
      barriers: [Barrier(centreX: 981, width: 24, height: 80)],
      walls: [Barrier(centreX: 321, width: 30, height: 220), Barrier(centreX: 1752, width: 30, height: 220)],
      springs: [],
      fans: [],
      pits: [],
      sea: [],
      lava: false,
      platforms: [MovingPlatform(fromX: 130, fromHeight: 108, toX: 130, toHeight: 389, width: 192, speed: 179)],
      ledges: [
        Ledge(centreX: 981, width: 180, height: 120),
        Ledge(centreX: 592, width: 198, height: 133),
        Ledge(centreX: 1402, width: 182, height: 133),
        Ledge(centreX: 497, width: 242, height: 262),
        Ledge(centreX: 1515, width: 259, height: 262),
        Ledge(centreX: 359, width: 196, height: 389),
        Ledge(centreX: 739, width: 253, height: 389),
      ],
    ),
  );

  /// Paper Temple (generated, seed 35): a climbing tower with an updraft and a lift beside it, a spike
  /// trap, and the sea along one side. The jetpack drops more.
  /// Kept from the arena generator (arena_gen.dart); fixed here so it never changes between builds.
  static const temple = Arena(
    id: 'temple',
    name: 'Paper Temple',
    width: 2200,
    height: 1800,
    seed: 35,
    p1StartX: 909,
    p2StartX: 1509,
    itemWeights: {ItemKind.jetpack: 2.5, ItemKind.stick: 1.3, ItemKind.bomb: 1.3, ItemKind.darts: 1.3},
    backgroundColour: Color(0xFF0E2C28),
    floorColour: Color(0xFF2F6B5D),
    layout: ArenaLayout(
      width: 2200,
      edgeMargin: 30,
      ceiling: 1680,
      windScale: 1,
      barriers: [Barrier(centreX: 1209, width: 24, height: 80)],
      walls: [],
      springs: [],
      fans: [Fan(x: 705, direction: FanDirection.up, alwaysOn: true, length: 210)],
      pits: [Pit(centreX: 2060, width: 150)],
      sea: [Sea(fromX: 0, toX: 432)],
      lava: false,
      platforms: [MovingPlatform(fromX: 377, fromHeight: 103, toX: 377, toHeight: 270, width: 231, speed: 140)],
      ledges: [
        Ledge(centreX: 1209, width: 180, height: 120),
        Ledge(centreX: 1687, width: 489, height: 127),
        Ledge(centreX: 705, width: 360, height: 270),
        Ledge(centreX: 1386, width: 406, height: 270),
        Ledge(centreX: 1082, width: 423, height: 418),
        Ledge(centreX: 1640.5, width: 393, height: 418),
        Ledge(centreX: 1386, width: 195, height: 572),
        Ledge(centreX: 1831, width: 208, height: 572),
      ],
    ),
  );

  /// Paper Ship (generated, seed 6): a deck at sea with a crate island at each wall, a ferry across the
  /// water to each, and a strong sea wind from the fans. Bombs drop more; the chainsaw half as often
  /// (on the narrow deck with sea all round there is nowhere to run from it: it ended 43% of rounds).
  /// Kept from the arena generator (arena_gen.dart); fixed here so it never changes between builds.
  static const ship = Arena(
    id: 'ship',
    name: 'Paper Ship',
    width: 2800,
    height: 1100,
    seed: 6,
    p1StartX: 995,
    p2StartX: 1713,
    itemWeights: {ItemKind.bomb: 2, ItemKind.saw: 0.5},
    backgroundColour: Color(0xFF0A2540),
    floorColour: Color(0xFF2B5B79),
    layout: ArenaLayout(
      width: 2800,
      edgeMargin: 30,
      ceiling: 980,
      windScale: 1.4,
      barriers: [Barrier(centreX: 1354, width: 24, height: 80)],
      walls: [],
      springs: [],
      fans: [Fan(x: 40, blowsRight: true), Fan(x: 2760, blowsRight: false)],
      pits: [],
      sea: [Sea(fromX: 318, toX: 702), Sea(fromX: 1998, toX: 2417)],
      lava: false,
      platforms: [MovingPlatform(fromX: 592, fromHeight: 69, toX: 428, toHeight: 69, width: 220, speed: 122), MovingPlatform(fromX: 2112, fromHeight: 65, toX: 2304, toHeight: 65, width: 227, speed: 168)],
      ledges: [
        Ledge(centreX: 1354, width: 180, height: 120),
        Ledge(centreX: 966, width: 183, height: 135),
        Ledge(centreX: 1756, width: 193, height: 135),
        Ledge(centreX: 1164, width: 237, height: 281),
        Ledge(centreX: 1629, width: 186, height: 281),
        Ledge(centreX: 880, width: 236, height: 431),
        Ledge(centreX: 1831.3, width: 243.5, height: 431),
      ],
    ),
  );

  /// Paper Volcano (generated, seed 14): a lava lake by each wall, a slow ferry over one to a rock
  /// island, and a lift by the other. The gas can drops more.
  /// Kept from the arena generator (arena_gen.dart); fixed here so it never changes between builds.
  static const volcano = Arena(
    id: 'volcano',
    name: 'Paper Volcano',
    width: 2800,
    height: 1350,
    seed: 14,
    p1StartX: 843,
    p2StartX: 1593,
    itemWeights: {ItemKind.gasCan: 2},
    backgroundColour: Color(0xFF2A0E0E),
    floorColour: Color(0xFF6B2415),
    layout: ArenaLayout(
      width: 2800,
      edgeMargin: 30,
      ceiling: 1230,
      windScale: 1,
      barriers: [Barrier(centreX: 1218, width: 24, height: 80)],
      walls: [],
      springs: [],
      fans: [],
      pits: [],
      sea: [Sea(fromX: 0, toX: 461), Sea(fromX: 1985, toX: 2477)],
      lava: true,
      platforms: [MovingPlatform(fromX: 2097, fromHeight: 61, toX: 2365, toHeight: 61, width: 224, speed: 120), MovingPlatform(fromX: 367, fromHeight: 100, toX: 367, toHeight: 293, width: 186, speed: 165)],
      ledges: [
        Ledge(centreX: 1218, width: 180, height: 120),
        Ledge(centreX: 731, width: 256, height: 136),
        Ledge(centreX: 1700, width: 248, height: 136),
        Ledge(centreX: 778.3, width: 552.5, height: 293),
        Ledge(centreX: 1187, width: 181, height: 436),
        Ledge(centreX: 1365, width: 244, height: 584),
      ],
    ),
  );
  /// Paper Volcano II (generated, seed 1): a lava lake by each wall, a slow ferry over the left
  /// one, a lift by the right one, and an updraft over a pit to the high ledge on the right.
  /// The gas can drops more. Kept from the arena generator (arena_gen.dart); fixed here so it
  /// never changes between builds. (Its generator id was 'volcano', like the first Volcano; it
  /// is 'volcano2' here so each arena's id is its own.)
  static const volcano2 = Arena(
    id: 'volcano2',
    name: 'Paper Volcano II',
    width: 2800,
    height: 1350,
    seed: 1,
    p1StartX: 1300,
    p2StartX: 1905,
    itemWeights: {ItemKind.gasCan: 2},
    backgroundColour: Color(0xFF2A0E0E),
    floorColour: Color(0xFF6B2415),
    layout: ArenaLayout(
      width: 2800,
      edgeMargin: 30,
      ceiling: 1230,
      windScale: 1,
      barriers: [Barrier(centreX: 1603, width: 24, height: 80)],
      walls: [],
      springs: [],
      fans: [Fan(x: 2149, direction: FanDirection.up, alwaysOn: true, length: 547)],
      pits: [Pit(centreX: 1068, width: 130), Pit(centreX: 2149, width: 130)],
      sea: [Sea(fromX: 337, toX: 783), Sea(fromX: 2405, toX: 2800)],
      lava: true,
      platforms: [MovingPlatform(fromX: 674, fromHeight: 48, toX: 446, toHeight: 48, width: 218, speed: 120), MovingPlatform(fromX: 2475, fromHeight: 90, toX: 2475, toHeight: 607, width: 208, speed: 130)],
      ledges: [
        Ledge(centreX: 1603, width: 180, height: 120),
        Ledge(centreX: 128, width: 256, height: 147),
        Ledge(centreX: 1099.3, width: 530.5, height: 147),
        Ledge(centreX: 123.5, width: 247, height: 307),
        Ledge(centreX: 1350, width: 229, height: 307),
        Ledge(centreX: 128.5, width: 257, height: 450),
        Ledge(centreX: 1514.5, width: 385, height: 450),
        Ledge(centreX: 1295, width: 205, height: 607),
        Ledge(centreX: 2149, width: 360, height: 607),
      ],
    ),
  );
}

/// Every arena the game has (the Test Lab can pick any of them; the tests check all of them).
class Arenas {
  static const all = [Arena.desk, Arena.dungeon, Arena.temple, Arena.ship, Arena.volcano, Arena.volcano2];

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
