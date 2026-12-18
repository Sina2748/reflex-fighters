import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'bomb.dart';
import 'dart.dart';
import 'fighter.dart';
import 'hazards.dart';
import 'pickup.dart';

// Stations (Tasks 6.2 and 6.4): small paper booths in an arena. Stand in
// front of one and hold S / Down for a moment to get in; inside, your keys
// drive what it sends out (a guided missile, a little robot, or a grenade
// catapult) for [Stations.useTime] seconds. Then you pop out and it
// recharges. The booth takes the hits meant for you while you're inside, and
// breaks after [Stations.strikesToBreak] of them: that knocks you out. Only
// rules here; the game draws them (the match does the hits on fighters).

/// A guided paper missile from a missile station, launched by a press of
/// attack. It flies at a steady [speed]; it turns towards the screen direction held (the keys' 8 ways, or a stick's
/// any way), and with nothing held curves gently towards the other fighter (see [Stations.missileAssist]). It explodes
/// on touching anything (see [Stations.explodeMissile]): a shield doesn't stop it.
class Missile {
  Missile(this.sender, this.x, this.y, this.angle);

  // --- Tuning numbers ---
  static const double speed = 350; // pixels per second, always
  static const double turnRate = pi; // radians per second (180°) while it turns towards the direction held
  static const double blastRadius = 150; // its blast: bigger than a grenade's (Bomb.blastRadius, 112.5)
  static const double radius = 9; // the part that hits (a circle round its middle)
  static const double length = 34; // how long it is drawn

  /// The fighter steering it (it can't hurt them).
  final Fighter sender;

  /// Its middle, and which way its nose points (radians, 0 = right, growing clockwise on screen).
  double x, y, angle;

  /// Seconds since it was fired.
  double age = 0;

  Offset get centre => Offset(x, y);

  /// The box that hits.
  Rect get box => Rect.fromCircle(center: centre, radius: radius);

  /// Which way it is flying, at its speed.
  Offset get velocity => Offset(cos(angle), sin(angle)) * speed;

  /// Turn towards the heading [towards] (radians; null: straight on) at [rate] radians a second, the shorter way
  /// round and never past it (Task 8.5: you point it where you want it to go), and fly for [dt].
  void fly(double dt, {double? towards, double rate = turnRate}) {
    if (towards != null) {
      final off = (towards - angle + pi) % (2 * pi) - pi; // -pi..pi (+: clockwise)
      final step = rate * dt;
      angle += off.abs() <= step ? off : step * off.sign;
    }
    x += cos(angle) * speed * dt;
    y += sin(angle) * speed * dt;
    age += dt;
  }
}

/// A small paper robot from a robot station: it walks (faster than a
/// fighter), hops, and shoots a dart for each press of attack. One hit of anything breaks it.
class Robot {
  Robot(this.sender, this.x, this.y, {required this.facingRight});

  // --- Tuning numbers ---
  static const double width = 40;
  static const double height = Fighter.bodyHeight / 2; // half a fighter tall (60)
  static const double walkFactor = 1.2; // it walks at 120% of a fighter's speed
  static const double hopHeight = 160; // up: a hop this high
  static final double hopSpeed = sqrt(2 * Fighter.gravity * hopHeight);
  static const double shootEvery = 0.15; // one dart per press of attack, at most this often

  /// The fighter driving it (its darts can't hurt them).
  final Fighter sender;

  /// The middle of its feet.
  double x, y;
  bool facingRight;
  double vy = 0;
  bool airborne = false;
  bool walking = false;
  double shootCooldown = 0;

  /// Seconds since it came out (for the walk drawing).
  double age = 0;

  /// Its station's time is up (or the round ended): it and its darts are gone.
  bool gone = false;

  static const double antenna = 16; // its antenna sticks up this far: hits count on it too (a punch comes in at chest height)

  Rect get body => Rect.fromLTWH(x - width / 2, y - height, width, height);

  /// What a punch, swing, dart, missile or blast has to touch to break it: its body and antenna.
  Rect get hitBox => Rect.fromLTWH(x - width / 2, y - height - antenna, width, height + antenna);
}

/// A missile's explosion, for the match to do (see [Stations.blasts]):
/// everyone within [Missile.blastRadius] of [centre] is knocked out, except
/// its [sender] (inside the station that fired it).
class MissileBlast {
  const MissileBlast(this.centre, this.sender);

  final Offset centre;
  final Fighter sender;

  /// Does the blast touch the rectangle [r]?
  bool reaches(Rect r) => Bomb.blastAt(centre, r, radius: Missile.blastRadius);
}

/// What one station is doing right now.
class StationState {
  StationState(this.station, this.supports);

  final Station station;

  /// The ledges it stands on (none: the floor). If they are all broken floor blocks, it breaks too.
  final List<Ledge> supports;

  /// The fighter inside (null: empty).
  Fighter? user;

  /// Seconds since [user] got in.
  double usedFor = 0;

  /// Seconds of recharging left (it can't be used until 0).
  double rechargeLeft = 0;

  /// Strikes taken (it breaks at [Stations.strikesToBreak]).
  int strikes = 0;

  /// Seconds since it broke (null: whole).
  double? brokenAge;

  /// Seconds a running chainsaw has been touching it (for its next strike).
  double? sawTouch;

  /// What it sent out this use (missile or robot; null: none, or gone).
  Missile? missile;
  Robot? robot;

  /// This use's robot after it broke (its darts in the air fly on until the time is up).
  Robot? brokenRobot;

  /// The missile station: seconds until the next missile can be launched (after a blast; 0: it can).
  double missileWait = 0;

  /// The missile station has someone inside who can launch one now (a press of attack): the booth shows "ready".
  bool get missileReady => station.kind == StationKind.missile && user != null && missile == null && missileWait <= 1e-9;

  /// The launcher (Task 8.5): which way the booth faces (towards its target), its target point ([targetX],
  /// [targetY], world; moved in 2D, the cross sits on the surface under it, see [Stations.launcherSpot]), how long the
  /// direction keys have been left alone (after [Stations.launcherFollowDelay] the target drifts after the other
  /// fighter), the wait before it can throw again, and grenades thrown this use.
  bool facingRight = true;
  double targetX = 0;
  double targetY = 0;
  double targetIdle = 0;

  /// The last throw worked out (see [Stations.launchFor]): for a grenade coming down at [aimFor], this flight time
  /// ([aimMiss]: no arc gets there, this is the flat one).
  Offset? aimFor;
  double aimTime = 0;
  bool aimMiss = false;
  double launchCooldown = 0;
  int shotsFired = 0;

  /// S / Down still held from getting in: it doesn't steer until let go once.
  bool downFromEntering = false;

  bool get broken => brokenAge != null;
  bool get inUse => user != null;

  /// Free, charged and whole: someone can get in.
  bool get ready => !broken && user == null && rechargeLeft <= 0;

  /// Seconds of use left (while someone is inside).
  double get useLeft => max(0, Stations.useTime - usedFor);
}

/// Every station in the arena and what they are doing. The match owns one
/// (see match.dart): it lets fighters in and out, drives what the stations
/// send out, and moves it; the match does the hits on fighters.
class Stations {
  Stations(ArenaLayout layout) {
    useLayout(layout);
  }

  // --- Tuning numbers ---
  static const double useTime = 20; // seconds inside, then you're popped out...
  static const double rechargeTime = 10; // ...and it recharges this long
  static const double enterHoldTime = 0.2; // hold S / Down this long in front of it to get in
  static const int strikesToBreak = 7; // a punch, stick swing, dart, missile or 0.25 s of running saw is one strike...
  static const int blastStrikes = 3; // ...a grenade's or a missile's blast three
  static const double sawStrikeEvery = Hazards.sawHitEvery;
  static const double crumbleTime = 0.6; // a broken booth's scraps settle over this long (it stays crumpled)
  static const int missileBlastHits = 3; // a missile's blast is this many hits on a paper or brick wall or floor block (it breaks both)
  static const double missileRelaunch = 1; // after a missile explodes, the next can be launched (attack) this long later at the soonest
  static const double launcherEvery = 0.3; // the launcher throws one grenade per press of attack, at most this often
  static const double launcherBoothClear = 8; // its target reaches the whole arena, wall to wall, floor to top, except where the blast would come this close to its own booth...
  static const double launcherAboveTop = 200; // ...(no ceiling: up to this far over the highest surface)...
  static const double launcherTargetSpeed = 900; // ...moved this fast (pixels per second, any way: up and down too) with the direction keys or stick...
  static const double launcherFollowDelay = 0.5; // ...and left alone this long, it drifts after the other fighter...
  static const double launcherFollow = 250; // ...this fast (pixels per second; 0: it stays put)
  static const double launcherAimSlack = 6; // an arc counts as getting there if it comes down this close to the spot...
  static const double launcherDropOnto = 40; // ...falling at least this far onto it (a high target: the arc goes over it first)...
  static const double launcherMinFlight = 0.35; // ...and in the air at least this long (seconds)
  static double missileAssist = 0.25; // a missile with no direction held curves towards the other fighter at this part of its turn rate (0: straight; a var so it can be tried off)
  static const double hintTime = 2; // the hint over the booth ("Steer with the arrows"...) shows this long after getting in
  static const double missileStartAbove = 14; // the missile starts this far above the booth's top
  static const double ledgeThickness = 20; // a missile pops on a ledge this thick (its drawn top and face)

  /// The arena's stations, in its layout's order.
  List<StationState> all = const [];

  /// The arena they are in.
  ArenaLayout layout = ArenaLayout.empty;

  /// The arena's walls, floor blocks and platforms right now (the match sets this).
  Hazards? hazards;

  /// Grenades from launchers, still in the air (or landed this frame; the match bursts them).
  final bombs = <Bomb>[];

  /// Darts robots shot this frame: the match takes them into its own list (they fly like any dart).
  final shotDarts = <Dart>[];

  /// Missiles that exploded this frame: the match does their blasts (see [MissileBlast]).
  final blasts = <MissileBlast>[];

  final _enterHeld = <Fighter, double>{}; // how long each fighter has held S / Down in front of a station

  // --- Callbacks (sounds and drawing) ---
  void Function(Fighter f, StationState s)? onEnter;
  void Function(Fighter f, StationState s)? onLeave;
  void Function(StationState s, bool broke)? onStrike;
  void Function(Missile m)? onMissileBlast;
  void Function(Missile m)? onMissileLaunch;

  /// The booth [s] broke with [f] inside: they're knocked out (the match does the KO: hit stop, sound).
  void Function(Fighter f, StationState s)? onBoothKo;
  void Function(Robot r)? onRobotBroken;
  void Function(Robot r)? onRobotShoot;
  void Function(Bomb b)? onLaunch;

  /// Called when a station's recharge is over and it can be used again.
  void Function(StationState s)? onReady;

  /// A new arena: every station whole, empty and charged.
  void useLayout(ArenaLayout l) {
    layout = l;
    all = [
      for (final s in l.stations)
        StationState(s, [for (final e in l.ledges) if ((e.height - s.height).abs() < 0.5 && e.isOver(s.x)) e]),
    ];
    startRound();
  }

  /// A new round: every station whole, empty and charged; nothing out.
  void startRound() {
    for (final s in all) {
      s.user?.inStation = null;
      s
        ..user = null
        ..usedFor = 0
        ..rechargeLeft = 0
        ..strikes = 0
        ..brokenAge = null
        ..sawTouch = null
        ..shotsFired = 0;
      _clearOut(s);
    }
    bombs.clear();
    shotDarts.clear();
    blasts.clear();
    _enterHeld.clear();
  }

  /// The round is over: everything the stations sent out is gone.
  void endRound() {
    for (final s in all) {
      _clearOut(s);
    }
    bombs.clear();
  }

  void _clearOut(StationState s) {
    s.missile = null;
    s.missileWait = 0;
    s.robot?.gone = true;
    s.brokenRobot?.gone = true;
    s.robot = s.brokenRobot = null;
  }

  /// The station [f] is inside (null: none).
  StationState? stateOf(Fighter f) {
    for (final s in all) {
      if (s.user == f) return s;
    }
    return null;
  }

  /// The whole station [f] stands in front of (on what it stands on, the middle of the body over the booth), or null.
  StationState? at(Fighter f) {
    if (f.isAirborne || f.inStation != null || f.state == FighterState.defeated) return null;
    for (final s in all) {
      if (s.broken) continue;
      final st = s.station;
      if ((f.position.y - st.surfaceY(f.floorY)).abs() < 1 && (f.position.x - st.x).abs() <= Station.width / 2) return s;
    }
    return null;
  }

  /// The missiles flying right now.
  List<Missile> get missiles => [for (final s in all) ?s.missile];

  /// The robots out right now.
  List<Robot> get robots => [for (final s in all) ?s.robot];

  /// What the camera frames besides the fighters while it is out (see
  /// FollowCamera.frame): each missile, each robot, and each launcher grenade
  /// in the air with the spot it will land on (its cross). Empty with no station in use.
  List<Rect> get cameraTargets => [
        for (final m in missiles) m.box,
        for (final r in robots) r.hitBox,
        for (final b in bombs)
          if (!b.landed) ...[
            Rect.fromCircle(center: Offset(b.x, b.y), radius: BombPickup.size / 2),
            Rect.fromCircle(center: b.landingSpot, radius: BombPickup.size / 2),
          ],
      ];

  /// How long [f] has held S / Down in front of a station so far (0: not).
  double enterHeldBy(Fighter f) => _enterHeld[f] ?? 0;

  /// Before the fighters move: in front of a station, S / Down gets you in
  /// (held [enterHoldTime]) instead of throwing your item away; inside the
  /// robot station (where Down does nothing else), a press of S / Down gets
  /// you out early. (In the missile and launcher stations Down steers.)
  void controls(double dt, List<Fighter> fighters) {
    _fighters = fighters;
    for (final f in fighters) {
      final mine = stateOf(f);
      if (mine != null) {
        if (f.input.throwAwayPressed && mine.station.kind == StationKind.robot) _finish(mine);
        f.input.throwAwayPressed = false;
        continue;
      }
      final s = at(f);
      if (s == null) {
        _enterHeld.remove(f);
        continue;
      }
      f.input.throwAwayPressed = false; // (at a station S / Down never throws your item away)
      if (s.ready && f.input.down && f.canEnterStation) {
        final held = (_enterHeld[f] ?? 0) + dt;
        if (held >= enterHoldTime - 1e-9) {
          _enterHeld.remove(f);
          _enter(f, s);
        } else {
          _enterHeld[f] = held;
        }
      } else {
        _enterHeld.remove(f);
      }
    }
  }

  /// The fighters (from [controls]): a missile curves towards, and a launcher's target starts on, the user's opponent.
  List<Fighter> _fighters = const [];

  /// The other fighter than [f] (null: none, or knocked out).
  Fighter? opponentOf(Fighter f) {
    for (final o in _fighters) {
      if (!identical(o, f)) return o.state == FighterState.defeated ? null : o;
    }
    return null;
  }

  /// Test Lab: put [f] on this arena's first [kind] station (recharged, whole) and in it. False if there is none.
  bool labEnter(Fighter f, StationKind kind) {
    final s = all.where((s) => s.station.kind == kind).firstOrNull;
    if (s == null || f.state == FighterState.defeated || stateOf(f) != null) return false;
    if (s.user != null) _finish(s);
    s
      ..brokenAge = null
      ..strikes = 0
      ..rechargeLeft = 0;
    f.position.setValues(s.station.x, s.station.surfaceY(f.floorY));
    _enter(f, s);
    return true;
  }

  void _enter(Fighter f, StationState s) {
    final them = opponentOf(f);
    s
      ..user = f
      ..usedFor = 0
      ..shotsFired = 0
      ..facingRight = f.facingRight
      ..targetIdle = 0
      ..launchCooldown = 0
      ..downFromEntering = true;
    // The launcher's target starts on the other fighter's feet (as near as it can reach).
    _floorY = f.floorY;
    final start = them != null ? Offset(them.position.x, them.position.y) : Offset(s.station.x + (f.facingRight ? 1 : -1) * 500, s.station.surfaceY(f.floorY));
    _setTarget(s, clampTarget(s, start, floorY: f.floorY));
    s
      ..aimFor = null
      ..facingRight = s.targetX >= s.station.x;
    final right = f.facingRight;
    f.enterStation(s.station);
    final st = s.station, floorY = f.floorY;
    switch (st.kind) {
      case StationKind.missile:
        break; // a press of attack launches one (see [update])
      case StationKind.robot:
        final reach = Station.width / 2 + Robot.width / 2 + 4;
        double spot(bool r) => (st.x + (r ? reach : -reach)).clamp(Robot.width / 2, layout.width - Robot.width / 2);
        bool clear(double x) => !(hazards?.solids ?? layout.fixedSolids)
            .any((b) => Rect.fromLTWH(x - Robot.width / 2, st.surfaceY(floorY) - Robot.height, Robot.width, Robot.height).overlaps(b.rect(floorY)));
        final side = clear(spot(right)) || !clear(spot(!right)) ? right : !right;
        s.robot = Robot(f, spot(side), st.surfaceY(floorY), facingRight: side);
      case StationKind.launcher:
        break; // one grenade per press of attack (see [update])
    }
    onEnter?.call(f, s);
  }

  /// A new missile from the top of [s]'s booth, flying the way its user faces.
  void _launchMissile(StationState s) {
    final f = s.user!, st = s.station;
    s.missile = Missile(f, st.x, st.rect(f.floorY).top - missileStartAbove, f.facingRight ? 0 : pi);
    onMissileLaunch?.call(s.missile!);
  }

  /// [f]'s use of [s] is over (time up, S / Down in the robot station, its
  /// robot destroyed, or the booth broke: then [ko]): they pop out (knocked
  /// out if [ko]), what it sent out is gone (a launcher's grenades in the air fly on), and it recharges.
  void _finish(StationState s, {bool ko = false}) {
    final f = s.user;
    if (f == null) return;
    s.user = null;
    f.leaveStation();
    s.rechargeLeft = s.broken ? 0 : rechargeTime;
    s.missile = null; // (time up: it's gone, no blast)
    breakRobot(s);
    _clearOut(s);
    onLeave?.call(f, s);
    if (ko) onBoothKo?.call(f, s);
  }

  /// Every frame of the fight, before the fighters move (after [controls]):
  /// the stations in use do what their user's keys say, missiles fly,
  /// robots walk, launchers throw; time runs out; broken ones settle.
  void update(double dt) {
    final h = hazards;
    for (final s in all) {
      if (s.broken) {
        s.brokenAge = s.brokenAge! + dt;
        continue;
      }
      if (s.rechargeLeft > 0) {
        s.rechargeLeft = max(0, s.rechargeLeft - dt);
        if (s.rechargeLeft == 0 && s.user == null) onReady?.call(s);
      }
      if (h != null && s.supports.isNotEmpty && s.supports.every(h.goneLedges.contains)) {
        breakStation(s); // the floor block under it broke
        continue;
      }
      final u = s.user;
      if (u == null) continue;
      final input = u.input;
      final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
      if (!input.down && s.usedFor > 0) s.downFromEntering = false; // (not in the frame it got in: getting in clears the keys)
      final down = input.down && !s.downFromEntering; // (not the S / Down still held from getting in)
      final upDown = (input.up ? 1 : 0) - (down ? 1 : 0); // up / down held (W / S, or the arrows)
      final stick = input.stick;
      switch (s.station.kind) {
        case StationKind.missile:
          final m = s.missile;
          if (m != null) {
            // Point it where you want it to go: the direction held (a stick's, or the keys' 8 ways). Nothing held: a
            // gentle curve towards the other fighter.
            final held = stick ?? (dir != 0 || upDown != 0 ? Offset(dir.toDouble(), -upDown.toDouble()) : null);
            final them = opponentOf(u);
            if (held != null) {
              m.fly(dt, towards: atan2(held.dy, held.dx));
            } else if (them != null && missileAssist > 0) {
              final c = them.body.center;
              m.fly(dt, towards: atan2(c.dy - m.y, c.dx - m.x), rate: Missile.turnRate * missileAssist);
            } else {
              m.fly(dt);
            }
            if (_missileHitsWorld(m)) explodeMissile(s);
          } else {
            if (s.missileWait > 0) s.missileWait = max(0, s.missileWait - dt);
            if (input.attackPressed && s.missileReady) _launchMissile(s); // one at a time, by a press of attack
          }
        case StationKind.robot:
          final r = s.robot;
          if (r != null) _driveRobot(s, r, dt);
        case StationKind.launcher:
          // Move the target (any way: the keys' 8, or the stick's); left alone a moment, it drifts after the other
          // fighter's feet (onto ledges too).
          final floorY = u.floorY;
          var move = stick ?? Offset(dir.toDouble(), -upDown.toDouble());
          if (stick != null && stick.distance < 0.2) move = Offset.zero;
          if (move.distance > 1) move = move / move.distance; // (diagonals no faster)
          final here = Offset(s.targetX, s.targetY);
          if (move != Offset.zero) {
            s.targetIdle = 0;
            _setTarget(s, clampTarget(s, here + move * launcherTargetSpeed * dt, from: here, floorY: floorY));
          } else {
            s.targetIdle += dt;
            final them = opponentOf(u);
            if (them != null && launcherFollow > 0 && s.targetIdle >= launcherFollowDelay) {
              final want = clampTarget(s, Offset(them.position.x, them.position.y), floorY: floorY);
              final step = launcherFollow * dt, gap = want - here;
              _setTarget(s, gap.distance <= step ? want : here + gap / gap.distance * step);
            }
          }
          s.facingRight = s.targetX >= s.station.x; // the booth turns to face its target
          if (s.launchCooldown > 0) s.launchCooldown = max(0, s.launchCooldown - dt);
          if (input.attackPressed && s.launchCooldown <= 1e-9 && !launcherBlocked(s)) {
            final b = launchFor(s);
            s
              ..shotsFired += 1
              ..launchCooldown = launcherEvery;
            bombs.add(b);
            onLaunch?.call(b);
          }
      }
      input.attackPressed = false; // (used by the station: the fighter is frozen inside)
      if (s.user == null) continue; // (its robot was destroyed: popped out)
      s.usedFor += dt;
      if (s.usedFor >= useTime - 1e-9) _finish(s);
    }
  }

  /// Where the launcher [s]'s grenade should come down (Task 8.5 follow-up): on the surface under its target point
  /// (the floor, a ledge, a floor block, a branch, a wall's top, a lift), where the cross is drawn.
  Offset launcherSpot(StationState s) => surfaceUnder(s.targetX, s.targetY, s.user?.floorY ?? _floorY);

  /// The floor line the stations were last used with (for a spot when nobody is inside).
  double _floorY = 0;

  /// The first surface at or below ([x], [y]): its top, at [x] (the floor if there is nothing else).
  Offset surfaceUnder(double x, double y, double floorY) =>
      Offset(x, layout.groundBelow(x, y, floorY, moving: hazards?.platformLedges ?? const [], gone: hazards?.goneLedges ?? const {}));

  /// How high a launcher's target point can go: up to the ceiling, or (no ceiling) a little over the highest surface.
  double get launcherTargetTop {
    if (layout.ceiling.isFinite) return layout.ceiling - BombPickup.size;
    var top = 0.0;
    for (final l in layout.surfaces) {
      top = max(top, l.height);
    }
    for (final p in layout.platforms) {
      top = max(top, max(p.fromHeight, p.toHeight));
    }
    return top + launcherAboveTop;
  }

  /// Would a grenade coming down at [spot] reach [s]'s own booth (with [launcherBoothClear]'s margin)?
  bool _nearOwnBooth(StationState s, Offset spot, double floorY) =>
      Bomb.blastAt(spot - const Offset(0, BombPickup.size / 2), s.station.rect(floorY), margin: launcherBoothClear);

  /// [p] as a target point for [s]: anywhere in the arena, from wall to wall and from the floor up to
  /// [launcherTargetTop], except where its grenade's blast would reach its own booth. Moved towards the booth from
  /// [from], it hops over that zone to the other side.
  Offset clampTarget(StationState s, Offset p, {Offset? from, required double floorY}) {
    var x = p.dx.clamp(layout.minX + 1, layout.maxX - 1).toDouble();
    final y = p.dy.clamp(floorY - launcherTargetTop, floorY).toDouble();
    if (!_nearOwnBooth(s, surfaceUnder(x, y, floorY), floorY)) return Offset(x, y);
    final c = s.station.x;
    var side = (from?.dx ?? x) >= c ? 1.0 : -1.0;
    if (from != null && (x - from.dx) * side < 0) side = -side; // pushed in towards the booth: over to the other side
    for (var tries = 0; tries < 2; tries++, side = -side) {
      // Out to the nearest x that side where it is clear (in steps: what's under it may change on the way).
      for (var d = 0.0; d <= layout.width; d += 4) {
        final cx = c + side * d;
        if (cx < layout.minX + 1 || cx > layout.maxX - 1) break;
        if (!_nearOwnBooth(s, surfaceUnder(cx, y, floorY), floorY)) return Offset(cx, y);
      }
    }
    return Offset(x, y); // (nowhere clear: leave it)
  }

  void _setTarget(StationState s, Offset p) {
    s
      ..targetX = p.dx
      ..targetY = p.dy;
  }

  /// The launcher [s]'s next grenade, leaving the top of its booth on an arc that comes down on its target spot (see
  /// [launcherSpot]), anywhere in the arena: far, near, high or low. It tries a flat arc first, then higher and
  /// steeper ones (and lower ones), and takes the first that really gets there past walls, ledges and the ceiling.
  /// If none does, the one that comes down nearest it without its blast reaching its own booth (the cross then shows
  /// where it really lands; see [launcherBlocked] for when every arc would hit its own booth).
  Bomb launchFor(StationState s) {
    final u = s.user!;
    final st = s.station, floorY = u.floorY;
    final x0 = st.x, y0 = st.rect(floorY).top - BombPickup.size;
    final spot = launcherSpot(s);
    final goal = Offset(spot.dx, spot.dy - BombPickup.size / 2); // the grenade's middle, resting there
    final dx = goal.dx - x0, dy = goal.dy + 0.5 - y0; // (+0.5: it crosses the surface on the frame it gets there)
    Bomb throwIn(double t) => Bomb.launched(u, x0, y0, dx / t, (dy - Bomb.gravity * t * t / 2) / t);
    bool gets(Bomb b) => (b.landingSpot - goal).distance <= launcherAimSlack;
    double frames(double t) => (t / Bomb.flightStep).ceil() * Bomb.flightStep; // (whole frames: it gets there on a frame)
    // The cached flight time for this spot, if it still gets there (lifts move, walls break).
    if (s.aimFor != null && (s.aimFor! - goal).distance < 0.01) {
      final b = throwIn(s.aimTime);
      if (s.aimMiss || gets(b)) return b;
    }
    // Coming down onto it (not still rising): at least [launcherDropOnto] of fall onto the spot.
    final va = sqrt(2 * Bomb.gravity * launcherDropOnto), disc = va * va - 2 * Bomb.gravity * dy;
    final lowest = max(launcherMinFlight, disc >= 0 ? (va + sqrt(disc)) / Bomb.gravity : 0.0);
    final flat = frames(max(lowest, (0.8 + dx.abs() / 2500).clamp(0.8, 1.6)));
    final tries = [
      flat,
      for (var k = 1; k <= 14; k++) frames(flat + k * 0.1), // higher and steeper
      for (var k = 1; flat - k * 0.1 >= lowest; k++) frames(flat - k * 0.1), // lower and flatter
    ];
    var best = flat, bestMiss = double.infinity;
    for (final t in tries) {
      final b = throwIn(t);
      if (gets(b)) {
        s
          ..aimFor = goal
          ..aimTime = t
          ..aimMiss = false;
        return b;
      }
      final land = b.landingSpot;
      final miss = (land - goal).distance + (Bomb.blastAt(land, st.rect(floorY), margin: launcherBoothClear) ? 1e6 : 0); // (never its own booth, if it can help it)
      if (miss < bestMiss) {
        best = t;
        bestMiss = miss;
      }
    }
    s
      ..aimFor = goal
      ..aimTime = best
      ..aimMiss = true; // (nothing gets there: the nearest, until the spot moves)
    return throwIn(best);
  }

  /// Every arc to [s]'s target would come down where its blast reaches its own booth (a target under the booth's own
  /// ledge, say): attack doesn't throw (the cross shows where it would land).
  bool launcherBlocked(StationState s) {
    final u = s.user;
    if (u == null) return false;
    return Bomb.blastAt(launchFor(s).landingSpot, s.station.rect(u.floorY), margin: launcherBoothClear);
  }

  /// Does [m] touch something solid: the world's edges, the floor, a wall or
  /// screen, a tree, a spike wall, a floor block, a ledge (any side), or a
  /// booth other than its own? (Fighters and robots: the match.)
  bool _missileHitsWorld(Missile m) {
    final floorY = m.sender.floorY, r = Missile.radius;
    if (m.x - r <= 0 || m.x + r >= layout.width || m.y + r >= floorY || m.y - r <= floorY - layout.ceiling) return true;
    final box = m.box;
    final h = hazards;
    if (m.sender.projectileSolids.any((b) => box.overlaps(b.rect(floorY)))) return true;
    if (boothTouching(box, floorY, fromX: m.x, except: m.sender) != null) return true;
    final gone = h?.brokenBlocks ?? const {};
    for (final l in [...layout.ledges, ...?h?.platformLedges]) {
      if (l is SolidLedge || gone.contains(l)) continue; // (floor blocks: above)
      if (box.overlaps(Rect.fromLTWH(l.left, l.top(floorY), l.width, ledgeThickness))) return true;
    }
    return false;
  }

  /// [s]'s missile explodes where it is: the match does the blast (see
  /// [blasts]); the next can be launched [missileRelaunch] later at the soonest.
  void explodeMissile(StationState s) {
    final m = s.missile;
    if (m == null) return;
    s
      ..missile = null
      ..missileWait = missileRelaunch;
    blasts.add(MissileBlast(m.centre, m.sender));
    onMissileBlast?.call(m);
  }

  /// [s]'s robot breaks; its driver pops out (the booth starts recharging).
  void breakRobot(StationState s) {
    final r = s.robot;
    if (r == null) return;
    s.robot = null;
    s.brokenRobot = r;
    onRobotBroken?.call(r);
    if (s.user != null) _finish(s);
  }

  /// The station whose robot is [r] (null: none).
  StationState? robotsStation(Robot r) {
    for (final s in all) {
      if (s.robot == r) return s;
    }
    return null;
  }

  /// The station whose missile is [m] (null: none).
  StationState? missilesStation(Missile m) {
    for (final s in all) {
      if (s.missile == m) return s;
    }
    return null;
  }

  /// A robot driven by [r]'s user: walk, hop, shoot; fall, land, bump into
  /// walls; sea, lava, pits and spikes break it.
  void _driveRobot(StationState s, Robot r, double dt) {
    final input = s.user!.input, floorY = r.sender.floorY, h = hazards;
    final startX = r.x;
    r.age += dt;
    final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    r.x += dir * Fighter.walkSpeed * Robot.walkFactor * dt;
    r.walking = dir != 0;
    if (dir != 0) r.facingRight = dir > 0;
    if (input.jumpPressed && !r.airborne) {
      r.airborne = true;
      r.vy = -Robot.hopSpeed;
    }
    if (r.shootCooldown > 0) r.shootCooldown -= dt;
    if (input.attackPressed && r.shootCooldown <= 1e-9) {
      final dx = (r.facingRight ? 1 : -1) * (Robot.width / 2 + Dart.width / 2);
      shotDarts.add(Dart.shotBy(r.sender, r, r.x + dx, r.y - Robot.height * 0.55, right: r.facingRight));
      r.shootCooldown = Robot.shootEvery;
      onRobotShoot?.call(r);
    }
    // Falling (off a ledge's end too) and landing, like a fighter.
    final moving = h?.platformLedges ?? const <PlatformLedge>[];
    final gone = h?.goneLedges ?? const <Ledge>{};
    if (!r.airborne && r.y < floorY - 0.001 && layout.ledgeUnder(r.x, r.y, floorY, moving: moving, gone: gone) == null) {
      r.airborne = true;
      r.vy = 0;
    }
    if (r.airborne) {
      final before = r.y;
      final v = min(r.vy + Fighter.gravity * dt, Fighter.maxFallSpeed);
      r.y += (r.vy + v) / 2 * dt;
      r.vy = v;
      final ledge = r.vy > 0 ? layout.landingLedge(r.x, before, r.y, floorY, moving: moving, gone: gone) : null;
      final ground = ledge?.top(floorY) ?? floorY;
      if (r.y >= ground) {
        r.y = ground;
        r.vy = 0;
        r.airborne = false;
      }
    }
    // Walls, screens, trunks and floor blocks stop it (it can't climb them).
    for (final b in h?.solids ?? layout.fixedSolids) {
      if (!r.body.overlaps(b.rect(floorY))) continue;
      const half = Robot.width / 2;
      final fromSide = startX + half <= b.left || startX - half >= b.right;
      final goLeft = fromSide ? startX < b.centreX : r.x < b.centreX;
      r.x = goLeft ? b.left - half : b.right + half;
    }
    r.x = r.x.clamp(Robot.width / 2, layout.width - Robot.width / 2).toDouble();
    // Spikes, the sea, lava and pits break it.
    final onFloor = !r.airborne && r.y >= floorY - 0.001;
    final spiked = (h?.standingSpikeWalls ?? layout.spikeWalls).any((w) => r.body.inflate(1).overlaps(w.rect(floorY)));
    if (spiked || (onFloor && (h?.seaUnder(r.x) != null || h?.pitUnder(r.x) != null))) breakRobot(s);
  }

  /// [n] strikes on [s] (a punch, stick, dart, saw: 1; a grenade blast: [blastStrikes]).
  /// At [strikesToBreak] it breaks. Returns true if that broke it.
  bool strike(StationState s, [int n = 1]) {
    if (s.broken) return false;
    s.strikes = min(strikesToBreak, s.strikes + n);
    final broke = s.strikes >= strikesToBreak;
    if (broke) breakStation(s);
    onStrike?.call(s, broke);
    return broke;
  }

  /// [s] breaks: it crumples (until the next round); anyone inside is knocked out ("booth").
  void breakStation(StationState s) {
    if (s.broken) return;
    s
      ..brokenAge = 0
      ..sawTouch = null
      ..strikes = strikesToBreak;
    _finish(s, ko: true);
  }

  /// A running chainsaw has been touching [s] for another [dt]: a strike at once, then every [sawStrikeEvery].
  void sawTouch(StationState s, double dt) {
    final t = s.sawTouch;
    if (t == null) {
      s.sawTouch = 0;
      strike(s);
      return;
    }
    if (t + dt < sawStrikeEvery - 1e-9) {
      s.sawTouch = t + dt;
      return;
    }
    s.sawTouch = t + dt - sawStrikeEvery;
    strike(s);
  }

  /// The whole booth [r] touches (the nearest to [fromX]), not [except]'s own, or null. [occupied]: only one with someone inside.
  StationState? boothTouching(Rect r, double floorY, {required double fromX, Fighter? except, bool occupied = false}) {
    StationState? best;
    for (final s in all) {
      if (s.broken || (occupied && s.user == null) || (except != null && s.user == except)) continue;
      if (!r.overlaps(s.station.rect(floorY))) continue;
      if (best == null || (s.station.x - fromX).abs() < (best.station.x - fromX).abs()) best = s;
    }
    return best;
  }

  /// A robot [r] touches that isn't [except]'s own, or null.
  Robot? robotTouching(Rect r, {Fighter? except}) {
    for (final b in robots) {
      if (b.sender != except && r.overlaps(b.hitBox)) return b;
    }
    return null;
  }
}
