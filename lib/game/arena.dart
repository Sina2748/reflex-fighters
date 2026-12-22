import 'dart:math';
import 'dart:ui';

import 'arenas.dart';
import 'scale.dart';

// --- The Desk's world (the first arena, see arenas.dart; the screen shows part of it, see follow_camera.dart) ---
const double worldWidth = 2400;
const double worldHeight = 1350; // 2400 x 1350 is the screen's shape (16:9), so zoomed right out it fits exactly
const double worldFloorY = worldHeight - Arena.floorFromBottom; // the floor line, near the bottom (y grows downwards)

/// What a breakable wall or floor block is made of: how many hits break it
/// (see [hitsToBreak]) and how it is drawn.
enum WallMaterial {
  /// Folded paper: one hit breaks it.
  paper,

  /// Paper printed with bricks: three hits (a grenade blast breaks it at once).
  brick,

  /// Grey card as hard as cement: it never breaks.
  cement;

  /// Hits that break it (each punch, stick hit, dart, or every 0.25 s of a
  /// running chainsaw is one; a grenade blast breaks it at once), or null: never.
  int? get hitsToBreak => switch (this) {
        WallMaterial.paper => 1,
        WallMaterial.brick => 3,
        WallMaterial.cement => null,
      };
}

/// Something solid fighters can't walk through and darts and grenades
/// don't fly through: a barrier, a wall, a spike wall, a tree trunk, a floor block.
abstract interface class Solid {
  double get centreX;
  double get left;
  double get right;

  /// Its rectangle, for a floor at [floorY].
  Rect rect(double floorY);
}

/// A short folded-paper screen standing on the floor. Fighters can't walk or
/// dash through it (they jump over it), darts stop at it and bombs bounce
/// off it. Punches and the bomb's blast ignore it. Only rules here; the game draws it.
/// (The same class is used for the walls, see [ArenaLayout.walls], with their [material].)
class Barrier implements Solid {
  const Barrier({required this.centreX, required this.width, required this.height, this.material = WallMaterial.brick, this.baseHeight = 0});

  /// What a wall is made of (only walls break; for a barrier it means nothing).
  final WallMaterial material;

  @override
  final double centreX;
  final double width;

  /// How tall it is.
  final double height;

  /// How far above the floor its bottom is: 0 on the floor, otherwise the
  /// top of the ledge, floor block or branch it stands on (only walls and spike walls).
  final double baseHeight;

  /// How far above the floor its top is.
  double get topHeight => baseHeight + height;

  /// Raised (standing on something, not the floor)?
  bool get raised => baseHeight > 0;

  /// Does it reach down into the space of a body whose feet are [feetHeight]
  /// above the floor? (A wall on the floor always does; a fighter can walk under a raised one if there's room.)
  bool reachesDownTo(double feetHeight) => baseHeight < feetHeight + fighterHeight;

  /// A fighter's height (Fighter.bodyHeight; here so the arena needn't know about fighters).
  static const double fighterHeight = 160 * fighterScale;

  @override
  double get left => centreX - width / 2;
  @override
  double get right => centreX + width / 2;

  /// Its rectangle, its bottom [baseHeight] above the floor at [floorY].
  @override
  Rect rect(double floorY) => Rect.fromLTWH(left, floorY - baseHeight - height, width, height);
}

/// The top of a wall (paper, brick or cement; on the floor or raised, see
/// [Barrier.baseHeight]): something to stand on, like a ledge, a bit wider
/// than the wall so you needn't land exactly on it. It goes when the wall
/// breaks (see Hazards.goneLedges). Spike walls have none (their tacks are a KO).
/// Not in [ArenaLayout.ledges] (the CPU's route map and the arena checks
/// leave them out); landing and standing see them (see [ArenaLayout.wallTops]).
/// Two for the same wall are equal.
class WallTop extends Ledge {
  WallTop(this.wall) : super(centreX: wall.centreX, width: wall.width + 2 * overhang, height: wall.topHeight);

  static const double overhang = 15;

  final Barrier wall;

  @override
  bool operator ==(Object other) => other is WallTop && identical(other.wall, wall);

  @override
  int get hashCode => identityHashCode(wall);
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

  /// Is [x] (the middle of a body or an item) over the ledge? [grip]: also up to this far past either end
  /// (a fighter's feet hold on a little past the edge, see Fighter.edgeGrip).
  bool isOver(double x, {double grip = 0}) => x >= left - grip && x <= right + grip;
}

/// A floor block: a solid slab you stand on like a ledge, but you can't jump
/// up through it from below (your head bumps it) or walk through its sides.
/// It breaks like a wall of its [material] (and comes back next round, once
/// nobody is in its space); the match keeps track (see Hazards).
class SolidLedge extends Ledge implements Solid {
  const SolidLedge({required super.centreX, required super.height, this.material = WallMaterial.brick, super.width = blockWidth});

  static const double blockWidth = 240;
  static const double thickness = 30;

  final WallMaterial material;

  /// The slab, from its top down [thickness].
  @override
  Rect rect(double floorY) => Rect.fromLTWH(left, floorY - height, width, thickness);
}

/// A folded-paper tree: a trunk with three branches to stand on (like
/// ledges, at [branchHeights], alternating sides, starting on the left or,
/// [flipped], the right) and its top to stand on too. The bottom of the trunk
/// (up to the lowest branch) is solid for fighters; darts and grenades stop
/// at the whole trunk. It never breaks. Its branches and top are also in the
/// layout's ledges (the tree piece puts them there, see arena_pieces.dart).
class Tree {
  const Tree({required this.x, this.flipped = false});

  static const double trunkWidth = 40;
  static const double trunkHeight = 400;
  static const double branchWidth = 180;
  static const List<double> branchHeights = [130, 260, 390];

  final double x;
  final bool flipped;

  /// The branches, lowest first (a branch's inner end touches the trunk).
  List<Ledge> get branches => [
        for (var i = 0; i < branchHeights.length; i++)
          Ledge(
              centreX: x + ((i.isEven != flipped) ? -1 : 1) * (trunkWidth / 2 + branchWidth / 2),
              width: branchWidth,
              height: branchHeights[i]),
      ];

  /// The top of the trunk, to stand on.
  Ledge get top => Ledge(centreX: x, width: trunkWidth, height: trunkHeight);

  /// The part of the trunk fighters bump into: from the floor to the lowest branch.
  Barrier get base => Barrier(centreX: x, width: trunkWidth, height: branchHeights.first, material: WallMaterial.cement);

  /// The whole trunk (what stops darts and grenades).
  Barrier get trunk => Barrier(centreX: x, width: trunkWidth, height: trunkHeight, material: WallMaterial.cement);
}

/// What a station sends out (see stations.dart).
enum StationKind {
  /// A guided paper missile, pointed with the direction keys.
  missile,

  /// A small paper quadcopter, flown anywhere; it shoots darts (Task 8.6: it replaced the robot).
  quadcopter,

  /// An air strike (Task 10.4: it replaced the grenade launcher): aim a bullseye anywhere, call it, and 3 s later
  /// dumb missiles fall on it from the sky.
  airStrike,
}

/// A station: a small folded-paper booth standing on the floor, a ledge, a
/// floor block or a branch ([height] above the floor). A fighter standing in
/// front of it holds S / Down to get in and uses it for a few seconds (the
/// rules are in stations.dart). It isn't solid: fighters walk past it.
class Station {
  const Station({required this.kind, required this.x, this.height = 0});

  static const double width = 80;
  static const double boothHeight = 100;

  final StationKind kind;

  /// Its middle.
  final double x;

  /// How high what it stands on is (0: the floor).
  final double height;

  double get left => x - width / 2;
  double get right => x + width / 2;

  /// The y of what it stands on, for a floor at [floorY].
  double surfaceY(double floorY) => floorY - height;

  /// The booth, for a floor at [floorY].
  Rect rect(double floorY) => Rect.fromLTWH(left, floorY - height - boothHeight, width, boothHeight);
}

/// A folded paper spring lying on the floor: a fighter who walks or lands on
/// it is thrown straight up (see hazards.dart for the cooldown).
class Spring {
  const Spring({required this.centreX, this.width = 60, this.baseHeight = 0});

  /// Launch speed upwards (pixels per second): with a jump's gravity it
  /// rises about 720 px, so it reaches the high row (450) with time to steer.
  static const double launchSpeed = 2140;
  static const double height = 18; // how tall it stands (drawing, and the squash)

  final double centreX;
  final double width;

  /// How high what it stands on is: 0 on the floor, otherwise the top of the
  /// floor block, ledge, branch or wall it sits on. It throws you as high above that as a floor spring does.
  final double baseHeight;

  bool get raised => baseHeight > 0;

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

  /// Is [x] (the middle of a body) over the tacks? [grip]: only more than this far in from either edge
  /// (a fighter's feet still hold on the floor just past the edge, see Fighter.edgeGrip).
  bool isOver(double x, {double grip = 0}) => x >= left + grip && x <= right - grip;
}

/// A card ledge that moves along a straight line between two points and
/// back, pausing [pauseTime] at each end: a lift (up and down) or a ferry
/// (left and right). Where it is depends only on the round clock (see
/// [at]), so every round goes the same way; each round starts with it at its
/// start point. One-way like any ledge; what stands on it is carried (see
/// [PlatformLedge] and hazards.dart). It passes through walls and other
/// ledges and never squashes anyone. Only rules here; the game draws it.
class MovingPlatform {
  const MovingPlatform({
    required this.fromX,
    required this.fromHeight,
    required this.toX,
    required this.toHeight,
    this.width = 200,
    this.speed = 160,
  });

  // --- Tuning numbers ---
  static const double pauseTime = 1; // it waits this long at each end
  static const double minSpeed = 120; // pixels per second, set per platform between these
  static const double maxSpeed = 200;
  static const double minWidth = 180; // how wide, set per platform between these
  static const double maxWidth = 240;

  /// Its middle and height at the start point (where each round begins) and at the other end.
  final double fromX, fromHeight, toX, toHeight;
  final double width;

  /// How fast it moves between the ends (pixels per second).
  final double speed;

  /// Up and down (a lift), or left and right (a ferry).
  bool get isLift => fromX == toX;
  bool get isFerry => !isLift;

  /// How long one way takes, and a whole trip there and back with both pauses.
  double get travelTime => sqrt((toX - fromX) * (toX - fromX) + (toHeight - fromHeight) * (toHeight - fromHeight)) / speed;
  double get cycleTime => 2 * (travelTime + pauseTime);

  /// How far along its path it is at round time [t]: 0 at the start, 1 at the
  /// other end. It waits at the start for [pauseTime], moves at a steady
  /// speed, waits at the end, and comes back.
  double progress(double t) {
    final c = t % cycleTime, go = travelTime;
    if (c < pauseTime) return 0;
    if (c < pauseTime + go) return (c - pauseTime) / go;
    if (c < 2 * pauseTime + go) return 1;
    return 1 - (c - 2 * pauseTime - go) / go;
  }

  /// Its middle x and height at round time [t].
  (double, double) at(double t) {
    final k = progress(t);
    return (fromX + (toX - fromX) * k, fromHeight + (toHeight - fromHeight) * k);
  }

  /// Is it waiting at its start ([atEnd] false) or its other end at time [t], with at least [left] seconds of the wait to go?
  bool waitingAt(bool atEnd, double t, {double left = 0}) {
    final c = t % cycleTime, go = travelTime;
    final (start, stop) = atEnd ? (pauseTime + go, 2 * pauseTime + go) : (0.0, pauseTime);
    if (!atEnd && c >= cycleTime - 1e-9) return false;
    return c >= start && c <= stop - left;
  }

  /// The ledge it makes when it is at its start ([atEnd] false) or its other end.
  Ledge ledgeAt(bool atEnd) => Ledge(centreX: atEnd ? toX : fromX, width: width, height: atEnd ? toHeight : fromHeight);

  /// The lowest and highest it goes, and the furthest left and right it reaches.
  double get lowest => min(fromHeight, toHeight);
  double get highest => max(fromHeight, toHeight);
  double get leftmost => min(fromX, toX) - width / 2;
  double get rightmost => max(fromX, toX) + width / 2;
}

/// A moving platform as a ledge, right now: the match keeps one for each
/// platform (see Hazards.platformLedges) and moves it every frame, so
/// fighters, items, mines and gasoline can stand on it like any ledge. [dx]
/// and [dy] are how far it moved this frame (what it carries moves the same).
class PlatformLedge extends Ledge {
  PlatformLedge(this.platform)
      : _x = platform.fromX,
        _h = platform.fromHeight,
        _lastH = platform.fromHeight,
        super(centreX: platform.fromX, width: platform.width, height: platform.fromHeight);

  final MovingPlatform platform;
  double _x, _h, _lastH;

  /// How far it moved this frame (x, and up in height).
  double dx = 0, dy = 0;

  @override
  double get centreX => _x;
  @override
  double get height => _h;

  /// Its top a frame ago (something falling onto it lands if it was above this).
  double lastTop(double floorY) => floorY - _lastH;

  /// Put it where it is at round time [t] (noting how far it moved).
  void moveTo(double t) {
    final (x, h) = platform.at(t);
    dx = x - _x;
    dy = h - _h;
    _lastH = _h;
    _x = x;
    _h = h;
  }

  /// Back to its start point (a new round): nothing moved.
  void reset() {
    _x = platform.fromX;
    _h = _lastH = platform.fromHeight;
    dx = dy = 0;
  }
}

/// A stretch of the floor that is water (or, with [lava], lava) instead of
/// solid ground, from [fromX] to [toX]. Feet reaching its surface is a KO,
/// like a pit; a fight over it happens on ledges and islands (the solid
/// stretches left between, see [ArenaLayout.solidFloor]). Sea and lava have
/// the same rules; lava is only drawn red-orange and bubbling (and says
/// "SIZZLE!"). One arena can have both.
class Sea {
  const Sea({required this.fromX, required this.toX, this.lava = false});

  // --- Tuning numbers ---
  static const double surfaceDrop = 30; // the water is drawn this far below the floor line
  static const double minIsland = 300; // every solid stretch of floor in a sea arena is at least this wide
  static const double startClearance = 200; // the starts are at least this far from the water's edge

  final double fromX;
  final double toX;

  /// Lava instead of water.
  final bool lava;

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
    this.platforms = const [],
    this.trees = const [],
    this.spikeWalls = const [],
    this.stations = const [],
    this.width = 1280,
    this.edgeMargin = 60,
    this.ceiling = double.infinity,
    this.windScale = 1,
  });

  final List<Barrier> barriers;
  final List<Ledge> ledges;

  /// The same layout without the ledges in [gone] (broken floor blocks), the rest the very same objects.
  ArenaLayout withoutLedges(Set<Ledge> gone) => withLedges([for (final l in ledges) if (!gone.contains(l)) l]);

  /// The same layout with [ledges] instead of its own, the rest the very same objects.
  ArenaLayout withLedges(List<Ledge> ledges) => ArenaLayout(
        barriers: barriers,
        ledges: ledges,
        walls: walls,
        springs: springs,
        fans: fans,
        pits: pits,
        sea: sea,
        platforms: platforms,
        trees: trees,
        spikeWalls: spikeWalls,
        stations: stations,
        width: width,
        edgeMargin: edgeMargin,
        ceiling: ceiling,
        windScale: windScale,
      );

  /// The walls nothing gets past along the floor: cement walls and spike walls
  /// (too tall to jump, and they never break) low enough that nobody walks under them. They split the floor into stretches.
  List<Barrier> get floorDividers => [
        for (final w in [for (final w in walls) if (w.material.hitsToBreak == null) w, ...spikeWalls])
          if (w.reachesDownTo(0)) w,
      ];

  /// The walls' tops, to stand on (spike walls have none).
  List<WallTop> get wallTops => [for (final w in walls) WallTop(w)];

  /// The ledges plus the walls' tops: everything landing and standing look at.
  List<Ledge> get surfaces => walls.isEmpty ? ledges : [...ledges, ...wallTops];

  /// The walls and spike walls standing on something (not the floor).
  List<Barrier> get raisedWalls => [for (final w in [...walls, ...spikeWalls]) if (w.raised) w];

  /// The floor block the spring [s] sits on, or null.
  SolidLedge? blockUnderSpring(Spring s) {
    if (!s.raised) return null;
    for (final b in blocks) {
      if ((b.height - s.baseHeight).abs() < 0.5 && b.isOver(s.centreX)) return b;
    }
    return null;
  }

  /// The floor block [w] stands on (with its bottom on the block's top), or null.
  SolidLedge? blockUnder(Barrier w) {
    if (!w.raised) return null;
    for (final b in blocks) {
      if ((b.height - w.baseHeight).abs() < 0.5 && b.isOver(w.centreX)) return b;
    }
    return null;
  }

  /// Tall paper walls that break after a few hits (they come back each round; see hazards.dart).
  final List<Barrier> walls;
  final List<Spring> springs;
  final List<Fan> fans;
  final List<Pit> pits;

  /// Stretches of the floor that are water or lava: falling in is a KO.
  final List<Sea> sea;

  /// Lifts and ferries (where they are right now: Hazards.platformLedges).
  final List<MovingPlatform> platforms;

  /// Trees (their branches and tops are in [ledges] too: the tree piece puts them there, see arena_pieces.dart).
  final List<Tree> trees;

  /// Walls covered in paper thumbtacks: solid, never break, and touching one is a KO.
  final List<Barrier> spikeWalls;

  /// Booths to get into (see stations.dart).
  final List<Station> stations;

  /// The trees' branches and tops, for telling them apart from the other ledges (drawing).
  Set<Ledge> get treeLedges => {
    for (final l in ledges)
      if (trees.any((t) => [...t.branches, t.top].any((b) => b.centreX == l.centreX && b.height == l.height && b.width == l.width))) l,
  };

  /// The floor blocks (the solid ledges).
  List<SolidLedge> get blocks => [for (final l in ledges) if (l is SolidLedge) l];

  /// What fighters can't walk through, besides the walls (which can break): the barriers, the trees' bases and the spike walls.
  List<Solid> get fixedSolids => [...barriers, for (final t in trees) t.base, ...spikeWalls];

  /// What stops darts and grenades, besides the walls and blocks: the barriers, the whole trunks and the spike walls.
  List<Solid> get fixedProjectileSolids => [...barriers, for (final t in trees) t.trunk, ...spikeWalls];

  /// The world's width: walls at x 0 and here.
  final double width;

  /// The middle of a body can come this close to a wall.
  final double edgeMargin;

  /// How far above the floor the world goes (the top of a body stops there; only a jetpack gets that high).
  final double ceiling;

  /// How hard the desk fans blow here: 1 normal, more for a windier arena (the Ship's sea wind).
  final double windScale;

  /// The stretch of sea under [x], or null (solid floor there). [grip]: only more than this far past the
  /// edge of dry ground (a fighter's feet still hold just past it, see Fighter.edgeGrip).
  Sea? seaUnder(double x, {double grip = 0}) {
    for (final s in sea) {
      if (!s.isOver(x)) continue;
      if (grip > 0 && solidFloor.any((f) => x >= f.$1 - grip && x <= f.$2 + grip)) return null;
      return s;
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

  /// The Desk's layout (the first arena, see arena_data.dart).
  static ArenaLayout get standard => Arena.desk.layout;

  /// The ledge that something at [x] lands on when it falls from [fromY] to
  /// [toY] this frame (its bottom edge), or null. One-way: only something
  /// that was above the top the frame before lands on it. [moving]: the
  /// moving platforms where they are now (above their top a frame ago counts).
  Ledge? landingLedge(double x, double fromY, double toY, double floorY,
      {List<PlatformLedge> moving = const [], Set<Ledge> gone = const {}, double grip = 0}) {
    Ledge? best;
    for (final l in surfaces) {
      if (gone.contains(l)) continue; // (a broken floor block, a fallen wall's top)
      final top = l.top(floorY);
      if (l.isOver(x, grip: grip) && fromY <= top && toY >= top && (best == null || top < best.top(floorY))) best = l;
    }
    for (final l in moving) {
      final top = l.top(floorY);
      if (l.isOver(x, grip: grip) && fromY <= max(top, l.lastTop(floorY)) + 0.001 && toY >= top && (best == null || top < best.top(floorY))) best = l;
    }
    return best;
  }

  /// The ledge whose top something at [x] is resting on, with its bottom at [y] (null on the floor).
  /// [wallTops]: the walls' tops count too (not for the CPU's route map, which has none).
  /// [grip]: a surface also counts up to this far past its ends (where a fighter's feet still hold, see Fighter.edgeGrip);
  /// one the middle is really over comes first.
  Ledge? ledgeUnder(double x, double y, double floorY,
      {List<PlatformLedge> moving = const [], Set<Ledge> gone = const {}, bool wallTops = true, double grip = 0}) {
    Ledge? near;
    for (final l in [...(wallTops ? surfaces : ledges), ...moving]) {
      if ((y - l.top(floorY)).abs() >= 0.001 || (l is! PlatformLedge && gone.contains(l))) continue;
      if (l.isOver(x)) return l;
      if (grip > 0 && near == null && l.isOver(x, grip: grip)) near = l;
    }
    return near;
  }

  /// The y of the surface below [x] at or under height [y]: a ledge top or the floor.
  double groundBelow(double x, double y, double floorY,
      {List<PlatformLedge> moving = const [], Set<Ledge> gone = const {}, bool wallTops = true, double grip = 0}) {
    var ground = floorY;
    for (final l in [...(wallTops ? surfaces : ledges), ...moving]) {
      if (gone.contains(l)) continue;
      final top = l.top(floorY);
      if (l.isOver(x, grip: grip) && top >= y - 0.001 && top < ground) ground = top;
    }
    return ground;
  }
}

/// Where a fighter starts a round: [x] (the body's middle) and how high up ([height] above the floor: 0 on the floor,
/// a ledge's height on a ledge). Task 10.0.
class StartSpot {
  const StartSpot(this.x, this.height);
  final double x, height;

  @override
  bool operator ==(Object other) => other is StartSpot && other.x == x && other.height == height;

  @override
  int get hashCode => Object.hash(x, height);

  @override
  String toString() => 'StartSpot(${x.toStringAsFixed(1)}, ${height.toStringAsFixed(1)})';
}
