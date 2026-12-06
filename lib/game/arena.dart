import 'dart:ui';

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

/// Where the barriers and ledges are. Move them around by editing the numbers in [standard].
class ArenaLayout {
  const ArenaLayout({this.barriers = const [], this.ledges = const []});

  final List<Barrier> barriers;
  final List<Ledge> ledges;

  /// Nothing but the floor (most tests use this, so only the arena tests deal with the layout).
  static const empty = ArenaLayout();

  /// The arena the game is played in.
  static const standard = ArenaLayout(
    barriers: [
      // In the middle. 80 tall, not 60: a dart flies level at about 75 px (a
      // fighter's chest), so a 60 px screen would let close-range darts over it.
      Barrier(centreX: 640, width: 24, height: 80),
    ],
    ledges: [
      // Two high ledges at mid-screen height (y 360), wide enough that a jump
      // from the step (~280 px across) doesn't fly past them. A jump (~195 px
      // high) can't reach them from the floor...
      Ledge(centreX: 430, width: 240, height: 240),
      Ledge(centreX: 850, width: 240, height: 240),
      // ...so a small one in the lower third (y 480), over the paper screen,
      // is the step up: floor -> here -> either high ledge.
      Ledge(centreX: 640, width: 120, height: 120),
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
