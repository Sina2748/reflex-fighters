import 'dart:math';
import 'dart:ui';

import 'arenas.dart';

// --- The Desk's world (the first arena, see arenas.dart; the screen shows part of it, see follow_camera.dart) ---
const double worldWidth = 2400;
const double worldHeight = 1350; // 2400 x 1350 is the screen's shape (16:9), so zoomed right out it fits exactly
const double worldFloorY = worldHeight - Arena.floorFromBottom; // the floor line, near the bottom (y grows downwards)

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

/// Which way a fan blows.
enum FanDirection { left, right, up, down }

/// A desk fan (see hazards.dart for when it blows and how hard). Sideways
/// fans stand on the floor or a ledge and blow along it ([reach] x
/// [zoneHeight]). An up fan (an updraft) stands on the floor or a ledge and
/// blows straight up, lifting fighters like a lift made of wind; a down fan
/// hangs from a ledge's underside (or a cord from the ceiling) and pushes
/// fighters in the air down. Up and down zones are [verticalWidth] wide and
/// [length] long.
class Fan {
  const Fan({
    required this.x,
    this.blowsRight = true,
    this.direction,
    this.height = 0,
    this.alwaysOn = false,
    this.length = verticalLength,
  });

  // --- Tuning numbers ---
  static const double reach = 700; // a sideways wind zone: this long from the fan...
  static const double zoneHeight = 260; // ...and this tall from what it stands on
  static const double verticalWidth = 200; // an up or down zone is this wide...
  static const double verticalLength = 700; // ...and at most this long
  static const double upSpeed = 900; // an updraft lifts fighters at this speed (pixels per second)...
  static const double downSpeed = 600; // ...and a down fan pushes fighters in the air down at least this fast
  // How big the fan itself is drawn (only a drawing: nothing bumps into it, but nothing should cut through it either).
  static const double headY = 130; // a sideways desk fan: the middle of its round guard, this high above what it stands on...
  static const double headRadius = 105; // ...this big...
  static const double headInset = 75; // ...this far in from the fan's spot (towards where it blows)...
  static const double baseWidth = 50; // ...on a flat base this wide
  static const double verticalRadius = 55; // an up or down fan: its guard (seen side on, a flat disc) is this wide each side...
  static const double verticalStem = 45; // ...this far from where it stands or hangs...
  static const double verticalBaseWidth = 60; // ...on a base (or bracket) this wide

  final double x;

  /// A sideways fan: blowing right (true) or left. (Ignored when [direction] is up or down.)
  final bool blowsRight;

  /// Which way it blows (null: sideways, as [blowsRight] says).
  final FanDirection? direction;

  /// Standing (sideways, up): how high what it stands on is (0 on the floor,
  /// a ledge's height on a ledge). Hanging (down): how high it hangs.
  final double height;

  /// Blows all the time (updrafts, so players can rely on them), instead of
  /// taking turns with the other fans.
  final bool alwaysOn;

  /// How far an up or down fan's wind reaches.
  final double length;

  FanDirection get blows => direction ?? (blowsRight ? FanDirection.right : FanDirection.left);
  bool get isUp => blows == FanDirection.up;
  bool get isDown => blows == FanDirection.down;
  bool get isVertical => isUp || isDown;

  /// A sideways fan blowing right (false for one blowing left, up or down).
  bool get pushesRight => blows == FanDirection.right;

  /// The wind zone, for a floor at [floorY].
  Rect zone(double floorY) {
    switch (blows) {
      case FanDirection.left:
      case FanDirection.right:
        return Rect.fromLTWH(pushesRight ? x : x - reach, floorY - height - zoneHeight, reach, zoneHeight);
      case FanDirection.up:
        return Rect.fromLTWH(x - verticalWidth / 2, floorY - height - length, verticalWidth, length);
      case FanDirection.down:
        return Rect.fromLTWH(x - verticalWidth / 2, floorY - height, verticalWidth, length < height ? length : height);
    }
  }

  /// Does the fan's drawing overlap [r] (more than just touching)? Tighter than
  /// [body]: a sideways fan's guard is round, so a spring by its corner is fine.
  bool drawnOver(Rect r, double floorY) {
    final inner = r.deflate(1);
    if (isVertical) return body(floorY).overlaps(inner);
    final mountY = floorY - height;
    final c = Offset(x + (pushesRight ? 1 : -1) * headInset, mountY - headY);
    bool circle(Offset centre, double radius) {
      final nx = centre.dx.clamp(inner.left, inner.right), ny = centre.dy.clamp(inner.top, inner.bottom);
      return (centre.dx - nx) * (centre.dx - nx) + (centre.dy - ny) * (centre.dy - ny) < radius * radius;
    }
    return circle(c, headRadius) ||
        circle(c - const Offset(0, headRadius + 7), 7) ||
        Rect.fromCenter(center: Offset(x, mountY - 5), width: baseWidth, height: 10).overlaps(inner) ||
        _neckCrosses(Offset(x, mountY - 8), c, inner);
  }

  /// The slanted neck from the base up to the guard (a thick line).
  static bool _neckCrosses(Offset a, Offset b, Rect r) {
    for (var t = 0.0; t <= 1; t += 0.1) {
      if (r.inflate(6).contains(Offset.lerp(a, b, t)!)) return true;
    }
    return false;
  }

  /// Everything the fan's drawing covers, for a floor at [floorY]: a sideways
  /// fan from its base to the knob on top of its guard; an up or down fan
  /// from its base (or bracket) to the far side of its guard.
  Rect body(double floorY) {
    final mountY = floorY - height;
    if (!isVertical) {
      final c = Offset(x + (pushesRight ? 1 : -1) * headInset, mountY - headY);
      return Rect.fromCircle(center: c, radius: headRadius)
          .expandToInclude(Rect.fromCircle(center: c - const Offset(0, headRadius + 7), radius: 7)) // the knob on top
          .expandToInclude(Rect.fromCenter(center: Offset(x, mountY - 5), width: baseWidth, height: 10));
    }
    final dir = isUp ? -1.0 : 1.0;
    final far = mountY + dir * (verticalStem + verticalRadius * 0.35); // the guard's far side
    return Rect.fromLTRB(x - verticalRadius, mountY < far ? mountY - 8 : far, x + verticalRadius, mountY < far ? far : mountY + 8)
        .expandToInclude(Rect.fromCenter(center: Offset(x, mountY - dir * 4), width: verticalBaseWidth, height: 8));
  }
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

/// A stretch of the floor that is water (or lava, see [ArenaLayout.lava])
/// instead of solid ground, from [fromX] to [toX]. Feet reaching its surface
/// is a KO, like a pit; a fight over it happens on ledges and islands (the
/// solid stretches left between, see [ArenaLayout.solidFloor]).
class Sea {
  const Sea({required this.fromX, required this.toX});

  // --- Tuning numbers ---
  static const double surfaceDrop = 30; // the water is drawn this far below the floor line
  static const double minIsland = 300; // every solid stretch of floor in a sea arena is at least this wide
  static const double startClearance = 200; // the starts are at least this far from the water's edge

  final double fromX;
  final double toX;

  double get left => fromX;
  double get right => toX;
  double get width => toX - fromX;

  /// Is [x] (the middle of a body or an item) over the water?
  bool isOver(double x) => x > fromX && x < toX;
}

/// Where the barriers and ledges are, and how wide the world is (solid
/// walls at x 0 and [width]). Each arena's recipe in arenas.dart has one;
/// add a new kind of thing as another list here.
class ArenaLayout {
  const ArenaLayout({
    this.barriers = const [],
    this.ledges = const [],
    this.walls = const [],
    this.springs = const [],
    this.fans = const [],
    this.pits = const [],
    this.sea = const [],
    this.lava = false,
    this.width = 1280,
    this.edgeMargin = 60,
    this.ceiling = double.infinity,
    this.windScale = 1,
  });

  final List<Barrier> barriers;
  final List<Ledge> ledges;

  /// Tall paper walls that break after a few hits (they come back each round; see hazards.dart).
  final List<Barrier> walls;
  final List<Spring> springs;
  final List<Fan> fans;
  final List<Pit> pits;

  /// Stretches of the floor that are water: falling in is a KO.
  final List<Sea> sea;

  /// The sea is lava instead (the same rules, only drawn red-orange and bubbling).
  final bool lava;

  /// The world's width: walls at x 0 and here.
  final double width;

  /// The middle of a body can come this close to a wall.
  final double edgeMargin;

  /// How far above the floor the world goes (the top of a body stops there; only a jetpack gets that high).
  final double ceiling;

  /// How hard the desk fans blow here: 1 normal, more for a windier arena (the Ship's sea wind).
  final double windScale;

  /// The stretch of sea under [x], or null (solid floor there).
  Sea? seaUnder(double x) {
    for (final s in sea) {
      if (s.isOver(x)) return s;
    }
    return null;
  }

  /// The solid stretches of floor (left, right), left to right: the whole
  /// width with no sea, otherwise the islands and the shores by the walls.
  List<(double, double)> get solidFloor {
    final out = <(double, double)>[];
    var from = 0.0;
    for (final s in [...sea]..sort((a, b) => a.fromX.compareTo(b.fromX))) {
      if (s.fromX > from) out.add((from, s.fromX));
      from = max(from, s.toX);
    }
    if (from < width) out.add((from, width));
    return out;
  }

  /// The furthest left and right the middle of a fighter can go.
  double get minX => edgeMargin;
  double get maxX => width - edgeMargin;

  /// Nothing but the floor, 1280 wide, a fighter's middle kept 60 from each
  /// edge (most tests use this, so only the arena tests deal with the layout).
  static const empty = ArenaLayout();

  // --- The Desk's ledges: four rows, each one jump (under ~170 px) above the last ---
  static const double lowRow = 150;
  static const double midRow = 300;
  static const double highRow = 450;
  static const double topRow = 600;
  static const double ledgeWidth = 240; // wide enough that a jump doesn't fly past one
  static const double wallWidth = 30; // a breakable paper wall...
  static const double wallHeight = 220; // ...too tall to jump over (a jump climbs ~170)

  /// The Desk's layout (the first arena; its recipe is [Arena.desk] in arenas.dart).
  static const standard = deskLayout;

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
