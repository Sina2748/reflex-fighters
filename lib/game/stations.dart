import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'arenas.dart' show Arena;
import 'bomb.dart';
import 'dart.dart';
import 'fighter.dart';
import 'follow_camera.dart';
import 'hazards.dart';
import 'pickup.dart';

// Stations (Tasks 6.2 and 6.4): small paper booths in an arena. Stand in
// front of one and hold S / Down for a moment to get in; inside, your keys
// drive what it sends out (a guided missile, a little drone, or a grenade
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

/// A small folded-paper quadcopter from a quadcopter station (Task 8.6: it replaced the robot). It takes off from the
/// top of the booth and flies with the four directions: sideways at about a fighter's speed (speeding up and drifting
/// to a stop, so it feels like flying), up and down, and with nothing held it hovers where it is (no gravity). It
/// bumps and stops at the ceiling and the world's edges (a little in from them, see [Stations.droneEdgeRoom]). Attack shoots a dart the
/// way it faces. It flies through thin ledges, branches and lifts both ways (Task 8.6 follow-up), but not walls, floor
/// blocks, trunks or booths. One hit of anything breaks it; so do the sea, lava, tacks and spikes.
class Drone {
  Drone(this.sender, this.x, this.y, {required this.facingRight}) : takeOff = Offset(x, y);

  // --- Tuning numbers ---
  static const double width = 36; // rotor tip to rotor tip: about half a fighter wide
  static const double height = 16; // body and rotors
  static const double flySpeed = Fighter.walkSpeed; // sideways, at full speed...
  static const double climbSpeed = 300; // ...up and down...
  static const double accel = 2200; // ...speeding up this fast (pixels per second, each second)...
  static const double drag = 1500; // ...and drifting to a stop this fast with nothing held
  static const double stickDeadZone = 0.2; // a controller's stick pushed less than this: nothing held
  static const double maxTilt = 0.25; // it tilts towards the way it flies, up to this (radians, at full speed)
  static const double shootEvery = 0.15; // one dart per press of attack, at most this often
  static const double windFactor = 1; // a fan pushes it like a thrown dart (Hazards.thrownNudge): a little
  static const double takeOffAbove = 6; // it starts this far over the top of its booth
  static const double edgeSlack = 20; // it keeps this much more than the camera's room from the world's top and sides (the camera glides)

  /// The fighter flying it (its darts can't hurt them).
  final Fighter sender;

  /// The middle of its bottom (where it rests on a surface).
  double x, y;

  /// Where it took off (the edge room never keeps it from there: a booth high up near the top of the world).
  final Offset takeOff;
  bool facingRight;
  double vx = 0, vy = 0;
  double shootCooldown = 0;

  /// Seconds since it took off (for the rotors).
  double age = 0;

  /// Its station's time is up (or the round ended): it and its darts are gone.
  bool gone = false;

  /// Resting on a surface (pushed down onto it).
  bool resting = false;

  /// How far it leans (radians, + clockwise: towards the right when flying right).
  double get tilt => (vx / flySpeed).clamp(-1.0, 1.0) * maxTilt;

  Rect get body => Rect.fromLTWH(x - width / 2, y - height, width, height);

  /// What a punch, swing, dart, missile or blast has to touch to break it.
  Rect get hitBox => body;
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

  /// What it sent out this use (missile or drone; null: none, or gone).
  Missile? missile;
  Drone? drone;

  /// This use's drone after it broke (its darts in the air fly on until the time is up).
  Drone? brokenDrone;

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
  static const double launcherSpread = 80; // a launcher's grenade comes down somewhere up to this far either side of its target (Task 9.0)...
  static const int launcherSpreadTries = 5; // ...(a spot whose blast would reach its own booth: up to this many more picks)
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

  /// The dice for where a launcher's grenades come down (the match's, so a test can repeat it).
  Random random = Random();

  /// The arena's walls, floor blocks and platforms right now (the match sets this).
  Hazards? hazards;

  /// Grenades from launchers, still in the air (or landed this frame; the match bursts them).
  final bombs = <Bomb>[];

  /// Darts drones shot this frame: the match takes them into its own list (they fly like any dart).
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
  void Function(Drone r)? onDroneBroken;
  void Function(Drone r)? onDroneShoot;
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
    s.drone?.gone = true;
    s.brokenDrone?.gone = true;
    s.drone = s.brokenDrone = null;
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

  /// The drones out right now.
  List<Drone> get drones => [for (final s in all) ?s.drone];

  /// What the camera frames besides the fighters while it is out (see
  /// FollowCamera.frame): each missile, each drone, and each launcher grenade
  /// in the air with the spot it will land on (its cross). Empty with no station in use.
  List<Rect> get cameraTargets => [
        for (final m in missiles) m.box,
        for (final r in drones) r.hitBox,
        for (final b in bombs)
          if (!b.landed) ...[
            Rect.fromCircle(center: Offset(b.x, b.y), radius: BombPickup.size / 2),
            for (final z in [?b.zoneNear, ?b.zoneFar]) Rect.fromCircle(center: z, radius: BombPickup.size / 2), // (its zone, not where it will really land)
          ],
      ];

  /// How long [f] has held S / Down in front of a station so far (0: not).
  double enterHeldBy(Fighter f) => _enterHeld[f] ?? 0;

  /// Before the fighters move: in front of a station, S / Down gets you in
  /// (held [enterHoldTime]) instead of throwing your item away. (Inside, Down
  /// steers: the missile and the launcher's target, and the quadcopter flies down.)
  void controls(double dt, List<Fighter> fighters) {
    _fighters = fighters;
    for (final f in fighters) {
      final mine = stateOf(f);
      if (mine != null) {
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

  /// [f]'s nearest enemy still standing (null: none). With two fighters: the other one, unless knocked out (Task
  /// 10.0: any number of fighters; nearest along the floor, the first in player order on a tie).
  Fighter? opponentOf(Fighter f) {
    Fighter? best;
    for (final o in _fighters) {
      if (identical(o, f) || o.isOut || o.state == FighterState.defeated) continue;
      if (best == null || (o.position.x - f.position.x).abs() < (best.position.x - f.position.x).abs()) best = o;
    }
    return best;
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
      case StationKind.quadcopter:
        // It takes off from the top of the booth, facing the way its pilot did.
        s.drone = Drone(f, st.x, st.rect(floorY).top - Drone.takeOffAbove, facingRight: right);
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

  /// [f]'s use of [s] is over (time up, S / Down in the drone station, its
  /// drone destroyed, or the booth broke: then [ko]): they pop out (knocked
  /// out if [ko]), what it sent out is gone (a launcher's grenades in the air fly on), and it recharges.
  void _finish(StationState s, {bool ko = false}) {
    final f = s.user;
    if (f == null) return;
    s.user = null;
    f.leaveStation();
    s.rechargeLeft = s.broken ? 0 : rechargeTime;
    s.missile = null; // (time up: it's gone, no blast)
    breakDrone(s);
    _clearOut(s);
    onLeave?.call(f, s);
    if (ko) onBoothKo?.call(f, s);
  }

  /// Every frame of the fight, before the fighters move (after [controls]):
  /// the stations in use do what their user's keys say, missiles fly,
  /// drones walk, launchers throw; time runs out; broken ones settle.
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
        case StationKind.quadcopter:
          final r = s.drone;
          if (r != null) _driveDrone(s, r, dt);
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
          final b = input.attackPressed && s.launchCooldown <= 1e-9 ? launchScattered(s) : null;
          if (b != null) {
            s
              ..shotsFired += 1
              ..launchCooldown = launcherEvery;
            bombs.add(b);
            onLaunch?.call(b);
          }
      }
      input.attackPressed = false; // (used by the station: the fighter is frozen inside)
      if (s.user == null) continue; // (its drone was destroyed: popped out)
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
  Bomb launchFor(StationState s, {Offset? at}) {
    final u = s.user!;
    final st = s.station, floorY = u.floorY;
    final x0 = st.x, y0 = st.rect(floorY).top - BombPickup.size;
    final spot = at ?? launcherSpot(s);
    final cached = at == null; // (only the target's own arc is remembered: the scattered ones are one-offs)
    final goal = Offset(spot.dx, spot.dy - BombPickup.size / 2); // the grenade's middle, resting there
    final dx = goal.dx - x0, dy = goal.dy + 0.5 - y0; // (+0.5: it crosses the surface on the frame it gets there)
    Bomb throwIn(double t) => Bomb.launched(u, x0, y0, dx / t, (dy - Bomb.gravity * t * t / 2) / t);
    bool gets(Bomb b) => (b.landingSpot - goal).distance <= launcherAimSlack;
    double frames(double t) => (t / Bomb.flightStep).ceil() * Bomb.flightStep; // (whole frames: it gets there on a frame)
    // The cached flight time for this spot, if it still gets there (lifts move, walls break).
    if (cached && s.aimFor != null && (s.aimFor! - goal).distance < 0.01) {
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
        if (cached) {
          s
            ..aimFor = goal
            ..aimTime = t
            ..aimMiss = false;
        }
        return b;
      }
      final land = b.landingSpot;
      final miss = (land - goal).distance + (Bomb.blastAt(land, st.rect(floorY), margin: launcherBoothClear) ? 1e6 : 0); // (never its own booth, if it can help it)
      if (miss < bestMiss) {
        best = t;
        bestMiss = miss;
      }
    }
    if (cached) {
      s
        ..aimFor = goal
        ..aimTime = best
        ..aimMiss = true; // (nothing gets there: the nearest, until the spot moves)
    }
    return throwIn(best);
  }

  /// The launcher [s]'s target zone (Task 9.0): the surface under its target point [launcherSpread] either side.
  (Offset, Offset) launcherZone(StationState s) {
    final floorY = s.user?.floorY ?? _floorY;
    Offset at(double x) => surfaceUnder(x.clamp(layout.minX + 1, layout.maxX - 1).toDouble(), s.targetY, floorY);
    return (at(s.targetX - launcherSpread), at(s.targetX + launcherSpread));
  }

  /// The launcher [s]'s next grenade (Task 9.0), coming down at a spot picked at random within [launcherSpread] of
  /// its target (sideways), on the surface under it, carrying the zone. A spot whose arc would come down near its own
  /// booth is picked again (up to [launcherSpreadTries] times), then the nearest safe spot to the target is used; null
  /// if there is none (nothing thrown: it never blows up its own booth).
  Bomb? launchScattered(StationState s) {
    final u = s.user!, floorY = u.floorY;
    final booth = s.station.rect(floorY);
    bool safe(Bomb b) => !Bomb.blastAt(b.landingSpot, booth, margin: launcherBoothClear);
    // (Each pick also has to really come down there: one whose arc is blocked is picked again, so the zone tells the truth.)
    bool gets(Bomb b, Offset spot) => (b.landingSpot - (spot - const Offset(0, BombPickup.size / 2))).distance <= launcherAimSlack + 4;
    Offset at(double x) => surfaceUnder(x.clamp(layout.minX + 1, layout.maxX - 1).toDouble(), s.targetY, floorY);
    final (near, far) = launcherZone(s);
    Bomb withZone(Bomb b) => b
      ..zoneNear = near
      ..zoneFar = far;
    if (Bomb.grenadeSpreadOn) {
      for (var i = 0; i <= launcherSpreadTries; i++) {
        final spot = at(s.targetX + (2 * random.nextDouble() - 1) * launcherSpread);
        final b = launchFor(s, at: spot);
        if (safe(b) && gets(b, spot)) return withZone(b);
      }
    }
    // The target itself, then out from it either way, in steps: one that gets there, or else any safe one.
    Bomb? fallback;
    for (var d = 0.0; d <= launcherSpread + 1e-9; d += 10) {
      for (final x in d == 0 ? [s.targetX] : [s.targetX - d, s.targetX + d]) {
        final spot = at(x);
        final b = x == s.targetX ? launchFor(s) : launchFor(s, at: spot);
        if (!safe(b)) continue;
        if (gets(b, spot)) return withZone(b);
        fallback ??= b;
      }
    }
    return fallback == null ? null : withZone(fallback);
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
  /// booth other than its own? (Fighters and drones: the match.)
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

  /// [s]'s drone breaks; its driver pops out (the booth starts recharging).
  void breakDrone(StationState s) {
    final r = s.drone;
    if (r == null) return;
    s.drone = null;
    s.brokenDrone = r;
    onDroneBroken?.call(r);
    if (s.user != null) _finish(s);
  }

  /// The station whose drone is [r] (null: none).
  StationState? dronesStation(Drone r) {
    for (final s in all) {
      if (s.drone == r) return s;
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

  /// A quadcopter flown by [r]'s user: fly (speed up, drift, hover), bump into what's solid, shoot; the sea, lava,
  /// tacks and spikes break it.
  void _driveDrone(StationState s, Drone r, double dt) {
    final input = s.user!.input, floorY = r.sender.floorY, h = hazards;
    r.age += dt;
    // Where it wants to go: the stick, or the keys (Down only once the S / Down from getting in is let go).
    final down = input.down && !s.downFromEntering;
    var want = Offset(((input.right ? 1 : 0) - (input.left ? 1 : 0)).toDouble(), ((down ? 1 : 0) - (input.up ? 1 : 0)).toDouble());
    final stick = input.stick;
    if (stick != null) want = stick.distance < Drone.stickDeadZone ? Offset.zero : stick / max(1.0, stick.distance);
    if (want.dx.abs() > 0.2) r.facingRight = want.dx > 0;
    double approach(double v, double target, double rate) => (target - v).abs() <= rate * dt ? target : v + rate * dt * (target - v).sign;
    r.vx = approach(r.vx, want.dx * Drone.flySpeed, want.dx == 0 ? Drone.drag : Drone.accel);
    r.vy = approach(r.vy, want.dy * Drone.climbSpeed, want.dy == 0 ? Drone.drag : Drone.accel);
    // A fan pushes it a little (like a thrown dart).
    final mid = Offset(r.x, r.y - Drone.height / 2);
    final windX = (h?.nudgeAt(mid, floorY) ?? 0) * Drone.windFactor, windY = (h?.nudgeUpAt(mid, floorY) ?? 0) * Drone.windFactor;
    // Fly, one way at a time: whatever is solid stops it at its side (no bounce).
    final solids = _droneSolids(floorY);
    final room = droneEdgeRoom;
    final top = layout.ceiling.isFinite ? min(floorY - layout.ceiling + room, r.takeOff.dy - Drone.height) : double.negativeInfinity;
    r.x += (r.vx + windX) * dt;
    for (final b in solids) {
      if (!r.body.overlaps(b)) continue;
      r.x = r.vx + windX > 0 ? b.left - Drone.width / 2 : b.right + Drone.width / 2;
      r.vx = 0;
    }
    final left = min(room + Drone.width / 2, r.takeOff.dx), right = max(layout.width - room - Drone.width / 2, r.takeOff.dx);
    if (r.x < left || r.x > right) {
      r.x = r.x.clamp(left, right).toDouble();
      r.vx = 0;
    }
    final dy = (r.vy + windY) * dt;
    r.y += dy;
    r.resting = false;
    for (final b in solids) {
      if (!r.body.overlaps(b)) continue;
      if (dy >= 0) {
        r.y = b.top; // down onto it: it rests there
        r.resting = true;
      } else {
        r.y = b.bottom + Drone.height;
      }
      r.vy = 0;
    }
    if (r.y >= floorY) {
      r.y = floorY;
      r.vy = 0;
      r.resting = true;
    }
    if (r.y - Drone.height < top) {
      r.y = top + Drone.height;
      r.vy = 0;
    }
    if (r.shootCooldown > 0) r.shootCooldown -= dt;
    if (input.attackPressed && r.shootCooldown <= 1e-9) {
      final dx = (r.facingRight ? 1 : -1) * (Drone.width / 2 + Dart.width / 2);
      shotDarts.add(Dart.shotBy(r.sender, r, r.x + dx, r.y - Drone.height / 2, right: r.facingRight));
      r.shootCooldown = Drone.shootEvery;
      onDroneShoot?.call(r);
    }
    // Spikes, and down on the sea, lava or tacks, break it.
    final spiked = (h?.standingSpikeWalls ?? layout.spikeWalls).any((w) => r.body.inflate(1).overlaps(w.rect(floorY)));
    final onFloor = r.y >= floorY - 0.001;
    if (spiked || (onFloor && (h?.seaUnder(r.x) != null || h?.pitUnder(r.x) != null))) breakDrone(s);
  }

  /// What a quadcopter can't fly through: walls, screens, trunks, spike walls and floor blocks standing now, and the
  /// booths. (Thin ledges, branches, lifts and ferries it flies through, up and down, like a fighter jumping up.)
  List<Rect> _droneSolids(double floorY) => [
        for (final b in hazards?.solids ?? layout.fixedSolids) b.rect(floorY),
        for (final s in all)
          if (!s.broken) s.station.rect(floorY),
      ];

  /// How far a quadcopter keeps from the top and the sides of the world: enough that the camera, fully zoomed out, can
  /// still show [FollowCamera.extraRoom] round it (the view can't go past the world's edges).
  double get droneEdgeRoom {
    final worldHeight = layout.ceiling.isFinite ? layout.ceiling + Arena.floorFromBottom : FollowCamera.viewHeight;
    return FollowCamera.extraRoom / FollowCamera.lowestZoomFor(layout.width, worldHeight) + Drone.edgeSlack;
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

  /// A drone [r] touches that isn't [except]'s own, or null.
  Drone? droneTouching(Rect r, {Fighter? except}) {
    for (final b in drones) {
      if (b.sender != except && r.overlaps(b.hitBox)) return b;
    }
    return null;
  }
}
