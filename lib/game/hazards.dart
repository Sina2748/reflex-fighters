import 'dart:math';
import 'dart:ui';

import 'arena.dart';

/// Which way the Test Lab makes the fans blow.
enum FanMode { normal, alwaysLeft, alwaysRight }

/// What the hazards in an [ArenaLayout] are doing right now: how damaged
/// each breakable wall is, which springs just fired (and who may not use
/// them again yet), and which fan is blowing. The match owns one and hands
/// it to both fighters (and through them to bombs and darts). Only rules
/// here; the game draws them.
class Hazards {
  Hazards(this.arena) : platformLedges = [for (final p in arena.platforms) PlatformLedge(p)];

  /// The arena whose walls, springs, fans and pits these are (see [useArena]).
  ArenaLayout arena;

  /// A new arena (between matches only): every wall whole, springs ready, fans calm.
  /// The Test Lab's on/off switches stay as they are.
  void useArena(ArenaLayout layout) {
    arena = layout;
    platformLedges = [for (final p in layout.platforms) PlatformLedge(p)];
    startRound();
  }

  // --- Test Lab switches (all on in the real game) ---
  bool wallsOn = true;
  bool springsOn = true;
  bool fansOn = true;
  bool pitsOn = true;
  bool seaOn = true; // the sea (or lava) on the floor
  FanMode fanMode = FanMode.normal;

  // --- Breakable walls and floor blocks (see WallMaterial: paper 1 hit, brick 3, cement never) ---
  static const double crumbleTime = 0.5; // a broken wall's scraps fade out over this long
  static const double sawHitEvery = 0.25; // a running chainsaw touching a wall or block hits it this often

  final _hits = <Object, int>{}; // hits each wall or block has taken
  final _brokenAge = <Object, double>{}; // seconds since each broke
  final _sawTouch = <Object, double>{}; // seconds a chainsaw has been touching each (for its next hit)
  final _brokenBlocks = <Ledge>{};
  final _blocksToComeBack = <Ledge>{}; // broken last round: back as soon as nobody is in their space

  /// Called when a wall takes a hit (with whether that broke it), so the game can play a sound.
  void Function(Barrier wall, bool broke)? onWallHit;

  /// Called when a floor block takes a hit (with whether that broke it).
  void Function(SolidLedge block, bool broke)? onBlockHit;

  /// How many hits [part] (a wall or a floor block) has taken.
  int hitsOf(Object part) => _hits[part] ?? 0;

  /// Is [wall] still standing (and walls switched on)? A wall on a broken floor block isn't.
  bool isStanding(Barrier wall) => wallsOn && !_brokenAge.containsKey(wall) && !_onBrokenBlock(wall);

  /// Is the spike wall [w] still there (not on a broken floor block)?
  bool isSpikeWallStanding(Barrier w) => !_brokenAge.containsKey(w) && !_onBrokenBlock(w);

  /// The walls that block fighters, darts and bombs right now (any material).
  List<Barrier> get standingWalls => [for (final w in arena.walls) if (isStanding(w)) w];

  /// The spike walls there right now.
  List<Barrier> get standingSpikeWalls => [for (final w in arena.spikeWalls) if (isSpikeWallStanding(w)) w];

  /// The floor block each raised wall or spike wall stands on (only those on one), for this arena.
  Map<Barrier, SolidLedge> get _supports {
    if (!identical(_supportsOf, arena)) {
      _supportsOf = arena;
      _supportsCache = {
        for (final w in arena.raisedWalls) w: ?arena.blockUnder(w),
      };
    }
    return _supportsCache;
  }

  ArenaLayout? _supportsOf;
  Map<Barrier, SolidLedge> _supportsCache = const {};

  bool _onBrokenBlock(Barrier w) => _brokenBlocks.isNotEmpty && _brokenBlocks.contains(_supports[w]);

  /// The floor blocks that are broken right now (nothing stands on them; see ArenaLayout.landingLedge).
  Set<Ledge> get brokenBlocks => _brokenBlocks;

  /// Everything to stand on that isn't there right now: the broken floor
  /// blocks and the tops of walls that are down (see [WallTop]).
  Set<Ledge> get goneLedges {
    final tops = [for (final t in arena.wallTops) if (!isStanding(t.wall)) t];
    return tops.isEmpty ? _brokenBlocks : {..._brokenBlocks, ...tops};
  }

  /// The floor blocks still there.
  List<SolidLedge> get intactBlocks => [for (final b in arena.blocks) if (!_brokenBlocks.contains(b)) b];

  /// Everything solid right now that fighters can't walk through.
  List<Solid> get solids => [...arena.barriers, for (final t in arena.trees) t.base, ...standingSpikeWalls, ...standingWalls, ...intactBlocks];

  /// Everything solid right now that stops darts and grenades.
  List<Solid> get projectileSolids => [...arena.barriers, for (final t in arena.trees) t.trunk, ...standingSpikeWalls, ...standingWalls, ...intactBlocks];

  /// Seconds since [part] broke, while its scraps are still fading (null otherwise).
  double? crumbleAge(Object part) {
    final age = _brokenAge[part];
    return age != null && age < crumbleTime && (part is! Barrier || wallsOn) ? age : null;
  }

  static WallMaterial _material(Object part) => part is SolidLedge ? part.material : (part as Barrier).material;

  /// A hit on [part] (a standing wall or an intact floor block): one more hit,
  /// or with [blast] (a grenade) enough to break it at once. Cement never
  /// breaks. Returns true if that broke it.
  bool hit(Object part, {bool blast = false}) {
    final standing = part is SolidLedge ? !_brokenBlocks.contains(part) : isStanding(part as Barrier);
    if (!standing) return false;
    final need = _material(part).hitsToBreak;
    var broke = false;
    if (need != null) {
      final now = blast ? need : min(need, hitsOf(part) + 1);
      _hits[part] = now;
      broke = now >= need;
    }
    if (broke) {
      _brokenAge[part] = 0;
      _sawTouch.remove(part);
      if (part is SolidLedge) _brokenBlocks.add(part);
    }
    if (part is SolidLedge) {
      onBlockHit?.call(part, broke);
      if (broke) _crumbleWallsOn(part);
    } else {
      onWallHit?.call(part as Barrier, broke);
    }
    return broke;
  }

  /// [block] just broke: the walls and spike walls standing on it crumble with it (they come back with it).
  void _crumbleWallsOn(SolidLedge block) {
    for (final MapEntry(key: w, value: b) in _supports.entries) {
      if (b != block) continue;
      final wasStanding = !_brokenAge.containsKey(w);
      _brokenAge[w] = 0; // (its scraps fade like a broken wall's)
      _sawTouch.remove(w);
      if (wasStanding && arena.walls.contains(w)) onWallHit?.call(w, true);
    }
  }

  /// A hit on [wall] (see [hit]).
  bool hitWall(Barrier wall, {bool blast = false}) => hit(wall, blast: blast);

  /// A running chainsaw has been touching [part] for another [dt]: it hits it
  /// straight away, then every [sawHitEvery]. Returns true if that broke it.
  bool sawTouch(Object part, double dt) {
    final t = _sawTouch[part];
    if (t == null) {
      _sawTouch[part] = 0;
      return _sawHit(part);
    }
    final now = t + dt;
    if (now < sawHitEvery - 1e-9) {
      _sawTouch[part] = now;
      return false;
    }
    _sawTouch[part] = now - sawHitEvery;
    return _sawHit(part);
  }

  /// True while a chainsaw's hit is being dealt (so [onWallHit] and [onBlockHit] know it was a saw).
  bool sawing = false;

  bool _sawHit(Object part) {
    sawing = true;
    try {
      return hit(part);
    } finally {
      sawing = false;
    }
  }

  /// The chainsaw stopped touching [part] (its next touch hits at once again).
  void sawLeft(Object part) => _sawTouch.remove(part);

  /// Every wall whole again (each round, and the Test Lab's "Repair walls"); broken
  /// floor blocks come back as soon as nobody is in their space (see [comeBack]).
  void repairWalls() {
    _blocksToComeBack.addAll(_brokenBlocks);
    _hits.removeWhere((part, _) => part is! SolidLedge || !_brokenBlocks.contains(part));
    _brokenAge.removeWhere((part, _) => part is! SolidLedge);
    _sawTouch.clear();
  }

  /// Broken floor blocks waiting to come back do, unless one of [bodies] is in their space (then they wait).
  void comeBack(List<Rect> bodies, double floorY) {
    for (final b in [..._blocksToComeBack]) {
      final space = [(b as SolidLedge).rect(floorY), for (final e in _supports.entries) if (e.value == b) e.key.rect(floorY)]; // (with the walls on it)
      if (bodies.any((r) => space.any(r.overlaps))) continue;
      _blocksToComeBack.remove(b);
      _brokenBlocks.remove(b);
      _hits.remove(b);
      _brokenAge.remove(b);
    }
  }

  /// The standing wall the box [r] touches nearest to [fromX], if any.
  Barrier? wallTouching(Rect r, double floorY, {required double fromX}) {
    Barrier? best;
    for (final w in standingWalls) {
      if (!r.overlaps(w.rect(floorY))) continue;
      if (best == null || (w.centreX - fromX).abs() < (best.centreX - fromX).abs()) best = w;
    }
    return best;
  }

  /// The intact floor block the box [r] touches nearest to [fromX], if any.
  SolidLedge? blockTouching(Rect r, double floorY, {required double fromX}) {
    SolidLedge? best;
    for (final b in intactBlocks) {
      if (!r.overlaps(b.rect(floorY))) continue;
      if (best == null || (b.centreX - fromX).abs() < (best.centreX - fromX).abs()) best = b;
    }
    return best;
  }

  /// A standing wall between [a] and [b] (x positions), the one nearest [a]
  /// ([breakable]: not cement), that reaches down into the space of a body
  /// with its feet [feetHeight] above the floor (a raised wall overhead isn't in the way).
  Barrier? wallBetween(double a, double b, {bool breakable = false, double feetHeight = 0}) {
    Barrier? best;
    final lo = min(a, b), hi = max(a, b);
    for (final w in standingWalls) {
      if (w.right <= lo || w.left >= hi || !w.reachesDownTo(feetHeight)) continue;
      if (breakable && w.material.hitsToBreak == null) continue;
      if (best == null || (w.centreX - a).abs() < (best.centreX - a).abs()) best = w;
    }
    return best;
  }

  // --- Springs ---
  static const double springCooldown = 0.5; // seconds on the ground before the same spring throws you again
  static const double squashTime = 0.25; // a spring that fired squashes flat and springs back over this long

  final _cooldowns = <(Object, Spring), double>{};
  final _squashAge = <Spring, double>{};

  /// The spring under [x] with its plate at [feetHeight] above the floor (on
  /// the floor: 0), if springs are on and it is there (not on a broken floor block).
  Spring? springUnder(double x, {double feetHeight = 0}) {
    if (!springsOn) return null;
    for (final s in arena.springs) {
      if (s.isOver(x) && (s.baseHeight - feetHeight).abs() < 0.5 && isSpringThere(s)) return s;
    }
    return null;
  }

  /// Is [s] there (not on a floor block that is broken right now)?
  bool isSpringThere(Spring s) {
    if (!s.raised || _brokenBlocks.isEmpty) return true;
    final b = arena.blockUnderSpring(s);
    return b == null || !_brokenBlocks.contains(b);
  }

  /// [who] stands on [s]: may it throw them now? If so it fires (squashes)
  /// and they can't use it again until they've been back on the ground for [springCooldown].
  bool tryLaunch(Object who, Spring s) {
    if ((_cooldowns[(who, s)] ?? 0) > 0) return false;
    _cooldowns[(who, s)] = springCooldown;
    _squashAge[s] = 0;
    return true;
  }

  /// [who] spent [dt] seconds on the ground: their spring cooldowns run down.
  void groundTime(Object who, double dt) {
    for (final key in _cooldowns.keys.where((k) => k.$1 == who).toList()) {
      _cooldowns[key] = _cooldowns[key]! - dt;
    }
  }

  /// How squashed [s] is: 1 just after it fired, back to 0 after [squashTime].
  double squash(Spring s) {
    final age = _squashAge[s];
    return age == null ? 0 : (1 - age / squashTime).clamp(0.0, 1.0);
  }

  // --- Fans ---
  static const double blowTime = 3; // a fan blows this long...
  static const double pauseTime = 2; // ...then both are still this long, then the other fan blows
  static const double warnTime = 1; // the blades spin up this long before a fan starts
  static const double cycleTime = 2 * (blowTime + pauseTime);
  static const double firstBlowAt = 2; // a round starts calm: the left fan warns at 1 s and blows at 2 s
  static const double groundPush = 220; // wind on a fighter on the ground (half of walking: you can walk against it)
  static const double airPush = 380; // ...and in the air
  static const double thrownNudge = 60; // ...and on a flying bomb or dart: a gentle nudge
  static const double thrownLift = 120; // an up (or down) fan nudges a flying bomb or dart this much

  /// Seconds of fighting this round (the fans' clock).
  double fanClock = 0;

  /// Where in the left-right cycle the fans are: 0-3 left blows, 3-5 still, 5-8 right blows, 8-10 still.
  double get _cyclePos => (fanClock - firstBlowAt) % cycleTime;

  /// The fans that take turns (the rest blow all the time): in the
  /// layout's order, the first, third... blow first (The Desk's left fan),
  /// the second, fourth... second.
  List<Fan> get _turnTakers => [for (final f in arena.fans) if (!f.alwaysOn) f];

  /// 0: blows in the first half of the cycle; 1: in the second.
  int _turn(Fan fan) => _turnTakers.indexOf(fan) % 2;

  /// Checks and tests: only the fans that blow all the time (no turn-takers), so nothing depends on the clock.
  bool onlySteadyFans = false;

  /// Is [fan] blowing right now?
  bool isBlowing(Fan fan) {
    if (!fansOn) return false;
    if (fan.alwaysOn) return true;
    if (onlySteadyFans) return false;
    switch (fanMode) {
      case FanMode.alwaysLeft:
        return _turn(fan) == 0;
      case FanMode.alwaysRight:
        return _turn(fan) == 1;
      case FanMode.normal:
        final p = _cyclePos;
        return _turn(fan) == 0 ? p < blowTime : p >= blowTime + pauseTime && p < 2 * blowTime + pauseTime;
    }
  }

  /// Every fan blowing right now.
  List<Fan> get blowingFans => [for (final f in arena.fans) if (isBlowing(f)) f];

  /// The sideways fan blowing right now (null while none is, or fans are off).
  Fan? get blowingFan => blowingFans.where((f) => !f.isVertical).firstOrNull;

  /// Is [fan] spinning up (the second before it blows)? (Fans that blow all the time never warn.)
  bool isWarning(Fan fan) {
    if (!fansOn || fanMode != FanMode.normal || fan.alwaysOn || onlySteadyFans) return false;
    final starts = _turn(fan) == 0 ? 0.0 : blowTime + pauseTime; // where it starts in the cycle
    final untilStart = (starts - _cyclePos) % cycleTime;
    return untilStart > 0 && untilStart <= warnTime;
  }

  /// Are [fan]'s blades turning (warning or blowing)?
  bool isSpinning(Fan fan) => isBlowing(fan) || isWarning(fan);

  /// Sideways wind speed (pixels per second, + = right) on a body [body] for a floor at [floorY].
  double windOn(Rect body, double floorY, {required bool airborne}) {
    var push = 0.0;
    for (final fan in blowingFans) {
      if (fan.isVertical || !body.overlaps(fan.zone(floorY))) continue;
      push += (fan.pushesRight ? 1 : -1) * (airborne ? airPush : groundPush) * arena.windScale;
    }
    return push;
  }

  /// Up or down wind on a body: the speed it is pushed at (negative = up:
  /// an updraft lifts it, on the ground too; positive = down: a down fan
  /// pushes it, only in the air), or 0.
  double verticalWindOn(Rect body, double floorY, {required bool airborne}) {
    var down = 0.0;
    for (final fan in blowingFans) {
      if (!fan.isVertical || !body.overlaps(fan.zone(floorY))) continue;
      if (fan.isUp) return -Fan.upSpeed * arena.windScale; // an updraft wins
      if (airborne) down = Fan.downSpeed * arena.windScale;
    }
    return down;
  }

  /// Sideways wind speed on a thrown bomb or dart at [p].
  double nudgeAt(Offset p, double floorY) {
    var push = 0.0;
    for (final fan in blowingFans) {
      if (!fan.isVertical && fan.zone(floorY).contains(p)) push += (fan.pushesRight ? 1 : -1) * thrownNudge * arena.windScale;
    }
    return push;
  }

  /// Up (negative) or down wind speed on a thrown bomb or dart at [p]: a little nudge.
  double nudgeUpAt(Offset p, double floorY) {
    var push = 0.0;
    for (final fan in blowingFans) {
      if (fan.isVertical && fan.zone(floorY).contains(p)) push += (fan.isUp ? -1 : 1) * thrownLift * arena.windScale;
    }
    return push;
  }

  /// Is [x] (on the floor) under a down fan that is blowing or about to (the CPU won't jump a pit there)?
  bool downDraftOver(double x, double floorY) => arena.fans.any((f) =>
      f.isDown && (isBlowing(f) || isWarning(f)) && x >= f.x - Fan.verticalWidth / 2 && x <= f.x + Fan.verticalWidth / 2);

  /// Is [x] (on the floor) under an updraft that blows all the time (a pit there is safe: you float over it)?
  bool steadyUpdraftOver(double x) => arena.fans.any((f) =>
      f.isUp && f.alwaysOn && f.height == 0 && fansOn && x >= f.x - Fan.verticalWidth / 2 && x <= f.x + Fan.verticalWidth / 2);

  // --- Pits ---

  /// The pit whose tacks are under [x], if pits are on.
  /// [grip]: only more than this far in from its edges (see Fighter.edgeGrip).
  Pit? pitUnder(double x, {double grip = 0}) {
    if (!pitsOn) return null;
    for (final p in arena.pits) {
      if (p.isOver(x, grip: grip)) return p;
    }
    return null;
  }

  // --- Sea ---

  /// The stretch of sea (or lava) under [x], if the sea is on.
  /// [grip]: only more than this far past the edge of dry ground (see Fighter.edgeGrip).
  Sea? seaUnder(double x, {double grip = 0}) => seaOn ? arena.seaUnder(x, grip: grip) : null;

  // --- Moving platforms ---

  /// Each lift and ferry as a ledge, where it is right now (moved every frame by the round clock, [fanClock]).
  List<PlatformLedge> platformLedges;

  /// The platform ledge that is [platform] right now.
  PlatformLedge platformLedgeOf(MovingPlatform platform) => platformLedges.firstWhere((l) => l.platform == platform);

  // --- Time ---

  /// Runs every frame of the fight.
  void update(double dt) {
    fanClock += dt;
    for (final l in platformLedges) {
      l.moveTo(fanClock);
    }
    for (final s in _squashAge.keys.toList()) {
      _squashAge[s] = _squashAge[s]! + dt;
    }
    for (final w in _brokenAge.keys.toList()) {
      _brokenAge[w] = _brokenAge[w]! + dt;
    }
  }

  /// A new round: walls whole, springs ready, fans back to the calm start.
  void startRound() {
    repairWalls();
    _cooldowns.clear();
    _squashAge.clear();
    fanClock = 0;
    for (final l in platformLedges) {
      l.reset();
    }
  }
}
