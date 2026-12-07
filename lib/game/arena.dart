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

/// Where the barriers and ledges are, and how wide the world is (solid
/// walls at x 0 and [width]). Move things around by editing the numbers in
/// [standard]; add a new kind of thing as another list here.
class ArenaLayout {
  const ArenaLayout({this.barriers = const [], this.ledges = const [], this.width = 1280, this.edgeMargin = 60});

  final List<Barrier> barriers;
  final List<Ledge> ledges;

  /// The world's width: walls at x 0 and here.
  final double width;

  /// The middle of a body can come this close to a wall.
  final double edgeMargin;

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

  /// The world the game is played in: [worldWidth] wide, mirrored left to
  /// right around the paper screen in the middle, so neither side has an
  /// advantage. Every ledge can be reached from the floor with normal jumps
  /// and left by walking off an end (see ledge_graph.dart and its test).
  static const standard = ArenaLayout(
    width: worldWidth,
    edgeMargin: 30, // half a body: the body touches the wall
    barriers: [
      // In the middle. 80 tall, not 60: a dart flies level at about 75 px (a
      // fighter's chest), so a 60 px screen would let close-range darts over it.
      Barrier(centreX: 1200, width: 24, height: 80),
    ],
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
