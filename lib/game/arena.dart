import 'dart:ui';

// --- The world the game is played in (the screen shows part of it, see follow_camera.dart) ---
const double worldWidth = 2400;
const double worldHeight = 1350; // 2400 x 1350 is the screen's shape (16:9), so zoomed right out it fits exactly
const double worldFloorY = worldHeight - 120; // the floor line, near the bottom (y grows downwards)

/// A short folded-paper screen standing on the floor. Fighters can't walk or
/// dash through it (they jump over it), darts stop at it and bombs bounce
/// off it. Punches and the bomb's blast ignore it. Only rules here; the game draws it.
class Barrier {
  const Barrier({required this.centreX, required this.width, required this.height});

  final double centreX;
  final double width;

  /// How tall it stands above the floor.
  final double height;

  double get left => centreX - width / 2;
  double get right => centreX + width / 2;

  /// Its rectangle, standing on the floor at [floorY].
  Rect rect(double floorY) => Rect.fromLTWH(left, floorY - height, width, height);
}

/// A strip of folded card to stand on. One-way: you jump up through it
/// from below and land on it only while falling; walk off either end and you
/// drop to the floor. Fighters on the floor walk under it freely.
class Ledge {
  const Ledge({required this.centreX, required this.width, required this.height});

  final double centreX;
  final double width;

  /// How far its top is above the floor.
  final double height;

  double get left => centreX - width / 2;
  double get right => centreX + width / 2;

  /// The y of its top, for a floor at [floorY].
  double top(double floorY) => floorY - height;

  /// Is [x] (the middle of a body or an item) over the ledge?
  bool isOver(double x) => x >= left && x <= right;
}

/// A folded paper spring lying on the floor: a fighter who walks or lands on
/// it is thrown straight up (see hazards.dart for the cooldown).
class Spring {
  const Spring({required this.centreX, this.width = 60});

  /// Launch speed upwards (pixels per second): with a jump's gravity it
  /// rises about 720 px, so it reaches the high row (450) with time to steer.
  static const double launchSpeed = 2140;
  static const double height = 18; // how tall it stands (drawing, and the squash)

  final double centreX;
  final double width;

  double get left => centreX - width / 2;
  double get right => centreX + width / 2;

  /// Is [x] (the middle of a body) on it?
  bool isOver(double x) => x >= left && x <= right;
}

/// A desk fan standing on the floor, blowing along the floor (see
/// hazards.dart for when it blows and how hard).
class Fan {
  const Fan({required this.x, required this.blowsRight});

  static const double reach = 700; // the wind zone: this long from the fan...
  static const double zoneHeight = 260; // ...and this tall from the floor

  final double x;
  final bool blowsRight;

  /// The wind zone, for a floor at [floorY].
  Rect zone(double floorY) =>
      Rect.fromLTWH(blowsRight ? x : x - reach, floorY - zoneHeight, reach, zoneHeight);
}

/// A tray of cartoon paper thumbtacks set into the floor: feet touching
/// them (the middle of the body over the tray) means a KO.
class Pit {
  const Pit({required this.centreX, this.width = 150});

  static const double tackHeight = 14; // the tacks stick up this much (drawing)

  final double centreX;
  final double width;

  double get left => centreX - width / 2;
  double get right => centreX + width / 2;

  /// Is [x] (the middle of a body) over the tacks?
  bool isOver(double x) => x >= left && x <= right;
}

/// Where the barriers and ledges are, and how wide the world is (solid
/// walls at x 0 and [width]). Move things around by editing the numbers in
/// [standard]; add a new kind of thing as another list here.
class ArenaLayout {
  const ArenaLayout({
    this.barriers = const [],
    this.ledges = const [],
    this.walls = const [],
    this.springs = const [],
    this.fans = const [],
    this.pits = const [],
    this.width = 1280,
    this.edgeMargin = 60,
    this.ceiling = double.infinity,
  });

  final List<Barrier> barriers;
  final List<Ledge> ledges;

  /// Tall paper walls that break after a few hits (they come back each round; see hazards.dart).
  final List<Barrier> walls;
  final List<Spring> springs;
  final List<Fan> fans;
  final List<Pit> pits;

  /// The world's width: walls at x 0 and here.
  final double width;

  /// The middle of a body can come this close to a wall.
  final double edgeMargin;

  /// How far above the floor the world goes (the top of a body stops there; only a jetpack gets that high).
  final double ceiling;

  /// The furthest left and right the middle of a fighter can go.
  double get minX => edgeMargin;
  double get maxX => width - edgeMargin;

  /// Nothing but the floor, 1280 wide, a fighter's middle kept 60 from each
  /// edge (most tests use this, so only the arena tests deal with the layout).
  static const empty = ArenaLayout();

  // --- The standard world's ledges: four rows, each one jump (under ~170 px) above the last ---
  static const double lowRow = 150;
  static const double midRow = 300;
  static const double highRow = 450;
  static const double topRow = 600;
  static const double ledgeWidth = 240; // wide enough that a jump doesn't fly past one
  static const double wallWidth = 30; // a breakable paper wall...
  static const double wallHeight = 220; // ...too tall to jump over (a jump climbs ~170)

  /// The world the game is played in: [worldWidth] wide, mirrored left to
  /// right around the paper screen in the middle, so neither side has an
  /// advantage. Every ledge can be reached from the floor with normal jumps
  /// and left by walking off an end (see ledge_graph.dart and its test).
  static const standard = ArenaLayout(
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
      Barrier(centreX: 250, width: wallWidth, height: wallHeight),
      Barrier(centreX: 2150, width: wallWidth, height: wallHeight),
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
      Ledge(centreX: 560, width: ledgeWidth, height: lowRow),
      Ledge(centreX: 1840, width: ledgeWidth, height: lowRow),
      // Middle: two on each side, either side of each low one.
      Ledge(centreX: 300, width: ledgeWidth, height: midRow),
      Ledge(centreX: 900, width: ledgeWidth, height: midRow),
      Ledge(centreX: 1500, width: ledgeWidth, height: midRow),
      Ledge(centreX: 2100, width: ledgeWidth, height: midRow),
      // High: over each low one, and one over the middle.
      Ledge(centreX: 600, width: ledgeWidth, height: highRow),
      Ledge(centreX: 1200, width: ledgeWidth, height: highRow),
      Ledge(centreX: 1800, width: ledgeWidth, height: highRow),
      // Top: one on each side of the middle.
      Ledge(centreX: 900, width: ledgeWidth, height: topRow),
      Ledge(centreX: 1500, width: ledgeWidth, height: topRow),
    ],
  );

  /// The ledge that something at [x] lands on when it falls from [fromY] to
  /// [toY] this frame (its bottom edge), or null. One-way: only something
  /// that was above the top the frame before lands on it.
  Ledge? landingLedge(double x, double fromY, double toY, double floorY) {
    Ledge? best;
    for (final l in ledges) {
      final top = l.top(floorY);
      if (l.isOver(x) && fromY <= top && toY >= top && (best == null || top < best.top(floorY))) best = l;
    }
    return best;
  }

  /// The ledge whose top something at [x] is resting on, with its bottom at [y] (null on the floor).
  Ledge? ledgeUnder(double x, double y, double floorY) {
    for (final l in ledges) {
      if (l.isOver(x) && (y - l.top(floorY)).abs() < 0.001) return l;
    }
    return null;
  }

  /// The y of the surface below [x] at or under height [y]: a ledge top or the floor.
  double groundBelow(double x, double y, double floorY) {
    var ground = floorY;
    for (final l in ledges) {
      final top = l.top(floorY);
      if (l.isOver(x) && top >= y - 0.001 && top < ground) ground = top;
    }
    return ground;
  }
}
