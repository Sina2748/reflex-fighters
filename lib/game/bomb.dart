import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'fighter.dart';
import 'pickup.dart';
import 'scale.dart';

/// A thrown paper grenade (the code still calls it a bomb). Holding attack
/// winds the throw up: the aim slides out and back while it is held, and letting
/// go throws at the distance shown (see [distanceFor]). It flies in an arc and bursts the moment it touches the
/// ground: the floor, a ledge top (a moving one too), or the top of a paper
/// screen. Walls, the sides of screens and the world's edges bounce it back;
/// so does the ceiling (one-way ledges it flies up through, like a fighter).
/// There is no fuse, and it flies past fighters without touching them.
/// Every fighter whose body touches the blast circle is knocked out: the
/// thrower too, and blocking doesn't help. One that comes down in the sea
/// (or lava) fizzles with no blast. Only rules here; the game draws it.
class Bomb {
  /// Thrown by [thrower] towards the way they face, after holding attack for
  /// [hold] seconds. It starts at the thrower's feet (at its resting height
  /// above what they stand on), so on flat ground it lands [distanceFor] ahead,
  /// give or take its spread (Task 9.0): with [random], a distance picked at
  /// random within [spreadFor] of that (one clean arc, just a little stronger
  /// or weaker); without, exactly there.
  Bomb.thrownBy(Fighter thrower, {double hold = 0, Random? random}) : this.thrownAt(thrower, throwDistance(hold, random));

  /// Thrown by [thrower] so that on flat ground it lands [distance] ahead.
  Bomb.thrownAt(this.thrower, double distance)
      : floorY = thrower.floorY,
        arena = thrower.arena,
        x = thrower.position.x,
        y = thrower.position.y - BombPickup.size / 2,
        _speedX = (thrower.facingRight ? 1 : -1) * speedForDistance(distance),
        _speedY = -speedForDistance(distance) * steepness,
        fromStation = false;

  /// Let go of (no speed) with its middle at ([x], [y]), as if [thrower] threw it (tests).
  Bomb.droppedAt(this.thrower, this.x, this.y)
      : floorY = thrower.floorY,
        arena = thrower.arena,
        _speedX = 0,
        _speedY = 0,
        fromStation = false;

  /// Thrown by a launcher station that [thrower] is using, from ([x], [y]) at
  /// this speed. It can't hurt [thrower] (see [fromStation]).
  Bomb.launched(this.thrower, this.x, this.y, double speedX, double speedY)
      : floorY = thrower.floorY,
        arena = thrower.arena,
        _speedX = speedX,
        _speedY = speedY,
        fromStation = true;

  /// A copy of [b] in flight (to work out where it will land).
  Bomb._copy(Bomb b)
      : thrower = b.thrower,
        floorY = b.floorY,
        arena = b.arena,
        x = b.x,
        y = b.y,
        _speedX = b._speedX,
        _speedY = b._speedY,
        landed = b.landed,
        fromStation = b.fromStation;

  // --- Tuning numbers ---
  static const double tapDistance = 150; // a quick tap throws it this far (on flat ground)...
  static const double maxDistance = 1000; // ...holding attack for [fullHoldTime] this far...
  static const double fullHoldTime = 1.0; // ...then the aim slides back to [tapDistance] over the same time, out again, and so on
  static const double aimEase = 0.5; // how much the slide slows near both ends (0: none, 1: a full smoothstep), so the far end is catchable
  static const double steepness = 1.15; // it goes up 1.15 times as fast as it goes forward: a lob that clears the low ledges (a full throw peaks ~190 px up)
  static const double gravity = 2200; // gentler than a jump's, so it's a lob (a full throw is in the air ~0.9 s)
  static const double blastRadius = 150 * fighterScale; // pixels around the middle of the grenade (112.5)
  static const double floatTime = 1; // one that lands in the sea floats this long (no blast: it fizzled)...
  static const double sinkTime = 0.4; // ...then sinks out of sight over this long and is gone
  static const double wallBounce = 0.6; // bouncing off a wall keeps this much of its sideways speed (reversed)...
  static const double ceilingBounce = 0.6; // ...and off the ceiling this much of its upward speed (now downwards)
  static const double flightStep = 1 / 60; // the aiming arc and the CPU fly copies of it in steps this long (like a frame)
  static const int maxFlightSteps = 600; // (10 s: it always lands long before that)
  static const double spreadBase = 30; // a throw lands up to this far either way from the middle of its zone at the shortest throw...
  static const double spreadPerDistance = 0.12; // ...plus this much per pixel of throw (a tap: +-48)...
  static const double spreadMax = 120; // ...but never more than this either way (from a ~750 px throw on)
  static bool grenadeSpreadOn = true; // (off: exactly where it is aimed, as before Task 9.0; a variable so tests can switch it off)

  /// How far either way a throw of [distance] (on flat ground) can land from it (0 with the spread off).
  static double spreadFor(double distance) => grenadeSpreadOn ? min(spreadMax, spreadBase + spreadPerDistance * distance) : 0;

  /// The distance a throw after holding [hold] seconds really goes on flat ground: [distanceFor], moved by a random
  /// amount within [spreadFor] if [random] is given.
  static double throwDistance(double hold, Random? random) {
    final d = distanceFor(hold);
    return random == null ? d : d + (2 * random.nextDouble() - 1) * spreadFor(d);
  }

  /// How far a throw after holding attack [hold] seconds goes on flat ground: a ping-pong. From [tapDistance] for a
  /// tap out to [maxDistance] at [fullHoldTime], back to [tapDistance] at twice that, out again, and so on (slowing a
  /// little near both ends, see [aimEase]).
  static double distanceFor(double hold) => tapDistance + (maxDistance - tapDistance) * _eased(_slide(hold));

  /// The aim is on its way out (getting longer) after holding [hold] seconds.
  static bool aimGrowing(double hold) => max(0.0, hold) % (2 * fullHoldTime) < fullHoldTime;

  /// How long to hold attack for a throw of [distance] on flat ground: the first time the aim gets there, on its
  /// way out (the other way round from [distanceFor]).
  static double holdFor(double distance) {
    final want = ((distance - tapDistance) / (maxDistance - tapDistance)).clamp(0.0, 1.0);
    var lo = 0.0, hi = 1.0; // (_eased only grows on 0..1: halve the gap until it's exact)
    for (var i = 0; i < 50; i++) {
      final mid = (lo + hi) / 2;
      if (_eased(mid) < want) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return fullHoldTime * (lo + hi) / 2;
  }

  /// Where in its slide the aim is after holding [hold] seconds: 0 (shortest) to 1 (longest) and back, a triangle.
  static double _slide(double hold) {
    final t = max(0.0, hold) / fullHoldTime % 2;
    return t <= 1 ? t : 2 - t;
  }

  /// [u] (0..1) slowed a little near both ends: part straight line, part smoothstep.
  static double _eased(double u) => u + aimEase * (u * u * (3 - 2 * u) - u);

  /// The forward speed that lands it [distanceFor] ahead on flat ground. Up
  /// and back down to the same height takes 2 * vy / g, and vy = vx * [steepness],
  /// so the distance is 2 * steepness * vx² / g.
  static double speedXFor(double hold) => speedForDistance(distanceFor(hold));

  /// The forward speed that lands it [distance] ahead on flat ground.
  static double speedForDistance(double distance) => sqrt(max(0.0, distance) * gravity / (2 * steepness));

  final Fighter thrower;
  final double floorY;
  final ArenaLayout arena;

  /// Thrown by a launcher station: it can't hurt [thrower], nor their station.
  final bool fromStation;

  /// Where it might come down (Task 9.0): its zone, from the shortest landing to the longest (a launcher's: the
  /// target's surface either side). What the players see and the CPU fears, never the real landing. Null: no zone
  /// (one dropped by a test).
  Offset? zoneNear, zoneFar;

  /// A thrown grenade's shortest and longest arcs (from [preview] at the throw): the folded look fills the area
  /// between them, ahead of the grenade. Null for a launcher's (and one dropped by a test).
  List<Offset>? zoneShortPath, zoneLongPath;

  /// Would a blast anywhere in the zone from [a] to [b] (with its [blastRadius], and [margin] more) touch the
  /// rectangle [r]? (Checked every few pixels along it.)
  static bool zoneCatches(Offset a, Offset b, Rect r, {double margin = 0}) {
    final steps = max(1, ((b - a).distance / 10).ceil());
    for (var i = 0; i <= steps; i++) {
      if (blastAt(Offset.lerp(a, b, i / steps)!, r, margin: margin)) return true;
    }
    return false;
  }

  /// The middle of the grenade.
  double x;
  double y;
  double _speedX;
  double _speedY;

  /// Seconds since the throw.
  double age = 0;

  /// It has burst (the match then removes it).
  bool burst = false;

  /// It has touched the ground (it bursts on that frame, unless it is in the sea).
  bool landed = false;

  /// The ledge it landed on (null: the floor, a screen's top or the sea). A lift or ferry carries it (see the match).
  Ledge? onLedge;

  /// It landed in the sea (or lava): it fizzles out without a blast, floats for
  /// [floatTime] and sinks. (The match removes it once [sunkAway].)
  bool inSea = false;

  /// Seconds since it landed in the sea.
  double seaAge = 0;

  /// How far it has sunk: 0 while it floats, up to 1 when it is gone.
  double get sunk => inSea ? ((seaAge - floatTime) / sinkTime).clamp(0.0, 1.0) : 0;

  /// It fizzled in the sea and has sunk out of sight.
  bool get sunkAway => inSea && seaAge >= floatTime + sinkTime;

  /// Which way it is spinning (the way it was thrown).
  bool get goingRight => _speedX >= 0;

  Offset get centre => Offset(x, y);

  /// Where it will touch the ground (where it is, once it has): it flies a
  /// copy of itself forward, so bounces, ledges and wind are counted too.
  Offset get landingSpot => landed ? centre : _flyCopy().$1.centre;

  /// Where it will come down, sideways (see [landingSpot]).
  double get landingX => landingSpot.dx;

  /// Seconds until it touches the ground (0 once it has).
  double get timeToLand => landed ? 0 : _flyCopy().$2;

  /// Will it come down in the sea (and fizzle, no blast)?
  bool get landsInSea => landed ? inSea : _flyCopy().$1._inSeaNow;

  /// The rest of its flight: the points along it (one per [flightStep]), from here to where it lands.
  List<Offset> get pathAhead {
    final copy = Bomb._copy(this);
    final path = <Offset>[centre];
    for (var i = 0; i < maxFlightSteps && !copy.landed; i++) {
      copy._step(flightStep);
      path.add(copy.centre);
    }
    return path;
  }

  (Bomb, double) _flyCopy() {
    final copy = Bomb._copy(this);
    var t = 0.0;
    for (var i = 0; i < maxFlightSteps && !copy.landed; i++) {
      copy._step(flightStep);
      t += flightStep;
    }
    return (copy, t);
  }

  /// The arcs a throw by [thrower] after holding [hold] seconds could fly,
  /// from where they stand now: the middle one (the aim: the points along it,
  /// one per [flightStep], where it first touches the ground, and whether that
  /// is in the sea), and (Task 9.0, with [zone]) the shortest and the longest
  /// the spread allows: the landing zone. The same rules as a real throw
  /// (walls, ledges, the wind right now), for the aiming arcs on screen and for
  /// the CPU. (With ledges in the way the shortest and longest can land on
  /// different surfaces: the zone covers both.)
  static BombAim preview(Fighter thrower, double hold, {bool zone = true}) {
    (List<Offset>, Offset, bool) fly(double distance) {
      final b = Bomb.thrownAt(thrower, distance);
      final path = <Offset>[b.centre];
      for (var i = 0; i < maxFlightSteps && !b.landed; i++) {
        b._step(flightStep);
        path.add(b.centre);
      }
      return (path, b.centre, b._inSeaNow);
    }

    final d = distanceFor(hold), spread = zone ? spreadFor(d) : 0.0;
    final mid = fly(d);
    final short = spread > 0 ? fly(d - spread) : mid, long = spread > 0 ? fly(d + spread) : mid;
    return BombAim(path: mid.$1, landing: mid.$2, inSea: mid.$3, shortPath: short.$1, shortLanding: short.$2, longPath: long.$1, longLanding: long.$2);
  }

  /// Resting on the floor over the sea (or lava).
  bool get _inSeaNow => landed && onLedge == null && arena.seaUnder(x) != null && y >= floorY - BombPickup.size / 2 - 0.5;

  /// Move it along its arc. Returns true on the frame it bursts: the frame it
  /// touches the ground (never in the sea, where it fizzles instead).
  bool update(double dt) {
    if (burst) return false;
    age += dt;
    if (inSea) {
      seaAge += dt; // fizzled: it just floats and sinks
      return false;
    }
    if (landed) return false; // (only for a test that put it there by hand)
    _step(dt);
    if (!landed) return false;
    if (_inSeaNow) {
      inSea = true; // splash: no blast
      return false;
    }
    burst = true;
    return true;
  }

  /// One step of flight: the wind nudges it, then it flies.
  void _step(double dt) {
    x += (thrower.hazards?.nudgeAt(centre, floorY) ?? 0) * dt; // a fan nudges it a little...
    y += (thrower.hazards?.nudgeUpAt(centre, floorY) ?? 0) * dt; // ...up or down too
    _fly(dt);
  }

  void _fly(double dt) {
    const half = BombPickup.size / 2;
    final startX = x, startY = y;
    // The exact formula for constant gravity (like a jump), so the arc is the same at any frame rate.
    x += _speedX * dt;
    y += _speedY * dt + gravity * dt * dt / 2;
    _speedY += gravity * dt;
    // The world's sides: bounce back.
    if (x <= arena.minX || x >= arena.maxX) {
      x = x.clamp(arena.minX, arena.maxX);
      _speedX = -_speedX * wallBounce;
    }
    // The ceiling (only arenas that have one): bounce down.
    final top = floorY - arena.ceiling + half;
    if (y < top) {
      y = top;
      if (_speedY < 0) _speedY = -_speedY * ceilingBounce;
    }
    // Barriers, walls, trunks, spike walls and floor blocks: their sides bounce it back, their top is ground,
    // and the underside of a floor block bounces it back down.
    for (final b in thrower.projectileSolids) {
      final r = b.rect(floorY);
      if (!Rect.fromCenter(center: centre, width: BombPickup.size, height: BombPickup.size).overlaps(r)) continue;
      if (startY - half >= r.bottom - 0.5) {
        y = r.bottom + half; // came up into it from below
        if (_speedY < 0) _speedY = -_speedY * ceilingBounce;
        continue;
      }
      if (startY + half <= r.top + 0.5) {
        y = r.top - half; // came down on top of it: that's the ground
        _land(null);
        return;
      }
      final goLeft = startX + half <= b.left || (startX - half < b.right && startX < b.centreX);
      x = goLeft ? b.left - half : b.right + half;
      _speedX = -_speedX * wallBounce;
    }
    // Comes down onto a ledge (a moving one too), otherwise the floor.
    final ledge = _speedY > 0 ? arena.landingLedge(x, startY + half, y + half, floorY, moving: thrower.movingLedges, gone: thrower.goneLedges) : null;
    final restY = (ledge?.top(floorY) ?? floorY) - half;
    if (y >= restY) {
      y = restY;
      _land(ledge);
    }
  }

  void _land(Ledge? ledge) {
    _speedX = _speedY = 0;
    landed = true;
    onLedge = ledge;
  }

  /// Does the blast circle touch [f]'s body? (Closest point of the body
  /// rectangle to the grenade's middle, closer than [blastRadius].)
  bool catches(Fighter f) => reaches(f.body);

  /// Does the blast circle touch the rectangle [b] (a body, or a wall)?
  bool reaches(Rect b) => blastAt(centre, b);

  /// Would a blast at [at] touch the rectangle [b]? ([margin]: count it as
  /// this much wider; [radius]: a blast this big, e.g. a missile's.)
  static bool blastAt(Offset at, Rect b, {double margin = 0, double radius = blastRadius}) {
    final nearestX = at.dx.clamp(b.left, b.right);
    final nearestY = at.dy.clamp(b.top, b.bottom);
    final dx = at.dx - nearestX, dy = at.dy - nearestY;
    final r = radius + margin;
    return dx * dx + dy * dy <= r * r;
  }
}

/// A grenade throw's aim (see [Bomb.preview]): the middle arc and its landing, and the shortest and longest arcs the
/// spread allows (their landings are the ends of the landing zone).
class BombAim {
  const BombAim({
    required this.path,
    required this.landing,
    required this.inSea,
    required this.shortPath,
    required this.shortLanding,
    required this.longPath,
    required this.longLanding,
  });

  final List<Offset> path, shortPath, longPath;
  final Offset landing, shortLanding, longLanding;

  /// The middle arc comes down in the sea (or lava): it would fizzle.
  final bool inSea;
}
