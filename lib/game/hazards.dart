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

  // --- Breakable walls ---
  static const int wallStrength = 3; // damage that breaks a wall
  static const int punchDamage = 1;
  static const int stickDamage = 2;
  static const int dartDamage = 1;
  static const int bombDamage = 3; // a blast that reaches it breaks it at once
  static const double crumbleTime = 0.5; // a broken wall's scraps fade out over this long

  final _damage = <Barrier, int>{};
  final _brokenAge = <Barrier, double>{};

  /// Called when a wall takes damage (with whether that broke it), so the game can play a sound.
  void Function(Barrier wall, bool broke)? onWallHit;

  /// How much damage [wall] has taken (0 to [wallStrength]).
  int damageOf(Barrier wall) => _damage[wall] ?? 0;

  /// Is [wall] still standing (and walls switched on)?
  bool isStanding(Barrier wall) => wallsOn && damageOf(wall) < wallStrength;

  /// The walls that block fighters, darts and bombs right now.
  List<Barrier> get standingWalls => [for (final w in arena.walls) if (isStanding(w)) w];

  /// Seconds since [wall] broke, while its scraps are still fading (null otherwise).
  double? crumbleAge(Barrier wall) {
    final age = _brokenAge[wall];
    return age != null && age < crumbleTime && wallsOn ? age : null;
  }

  /// Hit [wall] for [amount]. Returns true if that broke it.
  bool damageWall(Barrier wall, int amount) {
    if (!isStanding(wall)) return false;
    final now = min(wallStrength, damageOf(wall) + amount);
    _damage[wall] = now;
    final broke = now >= wallStrength;
    if (broke) _brokenAge[wall] = 0;
    onWallHit?.call(wall, broke);
    return broke;
  }

  /// Every wall whole again (each round, and the Test Lab's "Repair walls").
  void repairWalls() {
    _damage.clear();
    _brokenAge.clear();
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

  /// A standing wall between [a] and [b] (x positions), the one nearest [a].
  Barrier? wallBetween(double a, double b) {
    Barrier? best;
    final lo = min(a, b), hi = max(a, b);
    for (final w in standingWalls) {
      if (w.right <= lo || w.left >= hi) continue;
      if (best == null || (w.centreX - a).abs() < (best.centreX - a).abs()) best = w;
    }
    return best;
  }

  // --- Springs ---
  static const double springCooldown = 0.5; // seconds on the ground before the same spring throws you again
  static const double squashTime = 0.25; // a spring that fired squashes flat and springs back over this long

  final _cooldowns = <(Object, Spring), double>{};
  final _squashAge = <Spring, double>{};

  /// The spring under [x], if springs are on.
  Spring? springUnder(double x) {
    if (!springsOn) return null;
    for (final s in arena.springs) {
      if (s.isOver(x)) return s;
    }
    return null;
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
  Pit? pitUnder(double x) {
    if (!pitsOn) return null;
    for (final p in arena.pits) {
      if (p.isOver(x)) return p;
    }
    return null;
  }

  // --- Sea ---

  /// The stretch of sea (or lava) under [x], if the sea is on.
  Sea? seaUnder(double x) => seaOn ? arena.seaUnder(x) : null;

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
