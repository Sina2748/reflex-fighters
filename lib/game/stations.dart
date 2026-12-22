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
// drive what it sends out (a guided missile, a little drone, or an air
// strike: Task 10.4) for [Stations.useTime] seconds. Then you pop out and it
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

/// Task 10.4: an air strike called from an air strike station: [xs].length dumb missiles fall from the top of the
/// arena, each at its x (picked at the call, within [Stations.airStrikeSpread] of the bullseye) with its slant, the
/// first hitting [Stations.airStrikeImpact] seconds after the call and the rest one every [Stations.airStrikeStagger]
/// after it: each starts falling early enough for how far it has to fall ([dropAt]). Once called it comes, even if
/// the caller is knocked out; only the round's end cancels it.
class AirStrike {
  AirStrike(this.caller, this.station, this.target, this.spot, this.xs, this.slants, this.dropAt) : _sent = List.filled(xs.length, false);

  /// Who called it (its blasts can catch them too).
  final Fighter caller;

  /// The booth it was called from.
  final StationState station;

  /// The bullseye's point (world) and the surface under it, where the marker sits.
  final Offset target, spot;

  /// Each missile's x as it starts falling, its sideways speed (pixels per second), and when (seconds after the call)
  /// it starts falling, so that it hits on time.
  final List<double> xs, slants, dropAt;

  final List<bool> _sent;

  /// Seconds since it was called.
  double age = 0;

  /// Seconds of the warning left: until the first missile hits (0 from then on).
  double get warningLeft => max(0, Stations.airStrikeImpact - age);

  /// Missile [i] has started falling.
  bool sent(int i) => _sent[i];
  void markSent(int i) => _sent[i] = true;

  /// Missiles sent so far.
  int get dropped => _sent.where((b) => b).length;

  /// Every missile has been sent.
  bool get allDropped => !_sent.contains(false);
}

/// One of an air strike's dumb missiles: it falls straight down (a slight slant), fast, and blows up on the first thing
/// it touches: a fighter (the caller too), a ledge, a lift, a wall or block top, a branch, a booth, a drone or the floor.
/// Over the sea or lava it splashes and fizzles.
class StrikeMissile {
  StrikeMissile(this.strike, this.x, this.y, this.vx);

  static const double speed = 1100; // pixels per second, falling
  static const double radius = 9; // the part that hits (a circle round its nose)
  static const double length = 34; // how long it is drawn

  final AirStrike strike;
  double x, y; // its nose
  final double vx;
  double age = 0;

  Offset get nose => Offset(x, y);
  Rect get box => Rect.fromCircle(center: nose, radius: radius);

  /// Which way its nose points (radians: pi / 2 is straight down).
  double get angle => atan2(speed, vx);
}

/// A strike missile's explosion, for the match to do: a grenade's blast ([Bomb.blastRadius]) at [centre]; it can catch
/// anyone, its [caller] too.
class StrikeBlast {
  const StrikeBlast(this.centre, this.caller);

  final Offset centre;
  final Fighter caller;

  /// Does the blast touch the rectangle [r]?
  bool reaches(Rect r) => Bomb.blastAt(centre, r);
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

  /// The air strike station (Task 10.4): its bullseye's point ([targetX], [targetY], world; moved in 2D, the marker
  /// sits on the surface under it, see [Stations.strikeSpot]), and how long the direction keys have been left alone
  /// (after [Stations.strikeFollowDelay] the bullseye drifts after the nearest enemy).
  double targetX = 0;
  double targetY = 0;
  double targetIdle = 0;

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
  static const int blastStrikes = 3; // ...a grenade's, a missile's or a strike missile's blast three
  static const double sawStrikeEvery = Hazards.sawHitEvery;
  static const double crumbleTime = 0.6; // a broken booth's scraps settle over this long (it stays crumpled)
  static const int missileBlastHits = 3; // a missile's blast is this many hits on a paper or brick wall or floor block (it breaks both)
  static const double missileRelaunch = 1; // after a missile explodes, the next can be launched (attack) this long later at the soonest
  // --- The air strike station (Task 10.4) ---
  static const int airStrikeMissiles = 5; // one call sends this many dumb missiles...
  static const double airStrikeImpact = 2.5; // ...the first hitting this long after the call (the warning)...
  static const double airStrikeSpread = 150; // ...each at a random x up to this far either side of the bullseye...
  static const double airStrikeStagger = 0.12; // ...the others one this long after the other...
  static const double airStrikeSlant = 70; // ...each with a sideways speed up to this (pixels per second): a slight slant
  static const double strikeBoothClear = 8; // the bullseye reaches the whole arena, wall to wall, floor to top, except where a missile's blast could come this close to its own booth...
  static const double strikeAboveTop = 200; // ...(no ceiling: up to this far over the highest surface)...
  static const double strikeTargetSpeed = 900; // ...moved this fast (pixels per second, any way: up and down too) with the direction keys or stick...
  static const double strikeFollowDelay = 0.5; // ...and left alone this long, it drifts after the nearest enemy...
  static const double strikeFollow = 250; // ...this fast (pixels per second; 0: it stays put)
  static const double strikeStartBelowCeiling = 20; // missiles start this far under a roofed arena's ceiling (no ceiling: the world's top)
  static const double strikeSampleStep = 15; // the scatter is checked every this many pixels (its own booth, a fighter's cover)
  static double missileAssist = 0.25; // a missile with no direction held curves towards the other fighter at this part of its turn rate (0: straight; a var so it can be tried off)
  static const double hintTime = 2; // the hint over the booth ("Steer with the arrows"...) shows this long after getting in
  static const double missileStartAbove = 14; // the missile starts this far above the booth's top
  static const double ledgeThickness = 20; // a missile pops on a ledge this thick (its drawn top and face)

  /// The arena's stations, in its layout's order.
  List<StationState> all = const [];

  /// The arena they are in.
  ArenaLayout layout = ArenaLayout.empty;

  /// The dice for where an air strike's missiles fall (the match's, so a test can repeat it).
  Random random = Random();

  /// The arena's walls, floor blocks and platforms right now (the match sets this).
  Hazards? hazards;

  /// Air strikes called and not over yet (warning, or missiles still to send).
  final airStrikes = <AirStrike>[];

  /// Strike missiles falling right now.
  final strikeMissiles = <StrikeMissile>[];

  /// Strike missiles that blew up this frame: the match does their blasts (see [StrikeBlast]).
  final strikeBlasts = <StrikeBlast>[];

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

  /// An air strike was called (the warning starts) / one of its missiles starts falling / one fizzled in the sea or
  /// lava (no blast).
  void Function(AirStrike a)? onAirStrikeCalled;
  void Function(StrikeMissile m)? onStrikeMissileDrop;
  void Function(StrikeMissile m, {required bool lava})? onStrikeFizzle;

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
        ..sawTouch = null;
      _clearOut(s);
    }
    _clearStrikes();
    shotDarts.clear();
    blasts.clear();
    _enterHeld.clear();
  }

  /// The round is over: everything the stations sent out is gone (an air strike still to land too).
  void endRound() {
    for (final s in all) {
      _clearOut(s);
    }
    _clearStrikes();
  }

  void _clearStrikes() {
    airStrikes.clear();
    strikeMissiles.clear();
    strikeBlasts.clear();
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
  /// FollowCamera.frame): each missile, each drone, and each called air strike's target zone (through its warning
  /// and until its last missile has blown up). Empty with no station in use.
  List<Rect> get cameraTargets => [
        for (final m in missiles) m.box,
        for (final r in drones) r.hitBox,
        for (final a in airStrikes) strikeZoneRect(a),
        for (final m in strikeMissiles)
          if (!airStrikes.contains(m.strike)) strikeZoneRect(m.strike), // (its last missiles still falling)
      ];

  /// An air strike's target zone for the camera: the scatter either side of the marker, a blast high.
  Rect strikeZoneRect(AirStrike a) =>
      Rect.fromLTRB(a.spot.dx - airStrikeSpread, a.spot.dy - Bomb.blastRadius, a.spot.dx + airStrikeSpread, a.spot.dy);

  /// How long [f] has held S / Down in front of a station so far (0: not).
  double enterHeldBy(Fighter f) => _enterHeld[f] ?? 0;

  /// Before the fighters move: in front of a station, S / Down gets you in
  /// (held [enterHoldTime]) instead of throwing your item away. (Inside, Down
  /// steers: the missile and the air strike's bullseye, and the quadcopter flies down.)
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

  /// The fighters (from [controls]): a missile curves towards, and an air strike's bullseye starts on, the user's
  /// nearest enemy; a strike missile blows up on any of them.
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
      ..targetIdle = 0
      ..downFromEntering = true;
    // The air strike's bullseye starts on the nearest enemy's feet (as near as it can reach).
    _floorY = f.floorY;
    final start = them != null ? Offset(them.position.x, them.position.y) : Offset(s.station.x + (f.facingRight ? 1 : -1) * 500, s.station.surfaceY(f.floorY));
    _setTarget(s, clampTarget(s, start, floorY: f.floorY));
    final right = f.facingRight;
    f.enterStation(s.station);
    final st = s.station, floorY = f.floorY;
    switch (st.kind) {
      case StationKind.missile:
        break; // a press of attack launches one (see [update])
      case StationKind.quadcopter:
        // It takes off from the top of the booth, facing the way its pilot did.
        s.drone = Drone(f, st.x, st.rect(floorY).top - Drone.takeOffAbove, facingRight: right);
      case StationKind.airStrike:
        break; // a press of attack calls the strike (see [update])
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
  /// out if [ko]), what it sent out is gone (an air strike already called still comes), and it recharges.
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
  /// drones walk, air strikes are called and fall; time runs out; broken ones settle.
  void update(double dt) {
    final h = hazards;
    _updateStrikes(dt);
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
        case StationKind.airStrike:
          // Move the bullseye (any way: the keys' 8, or the stick's); left alone a moment, it drifts after the nearest
          // enemy's feet (onto ledges too).
          final floorY = u.floorY;
          var move = stick ?? Offset(dir.toDouble(), -upDown.toDouble());
          if (stick != null && stick.distance < 0.2) move = Offset.zero;
          if (move.distance > 1) move = move / move.distance; // (diagonals no faster)
          final here = Offset(s.targetX, s.targetY);
          if (move != Offset.zero) {
            s.targetIdle = 0;
            _setTarget(s, clampTarget(s, here + move * strikeTargetSpeed * dt, from: here, floorY: floorY));
          } else {
            s.targetIdle += dt;
            final them = opponentOf(u);
            if (them != null && strikeFollow > 0 && s.targetIdle >= strikeFollowDelay) {
              final want = clampTarget(s, Offset(them.position.x, them.position.y), floorY: floorY);
              final step = strikeFollow * dt, gap = want - here;
              _setTarget(s, gap.distance <= step ? want : here + gap / gap.distance * step);
            }
          }
          if (input.attackPressed && !strikeBlocked(s)) {
            input.attackPressed = false;
            callStrike(s); // (one per visit: they pop out)
            continue;
          }
      }
      input.attackPressed = false; // (used by the station: the fighter is frozen inside)
      if (s.user == null) continue; // (its drone was destroyed: popped out)
      s.usedFor += dt;
      if (s.usedFor >= useTime - 1e-9) _finish(s);
    }
  }

  /// Where the air strike [s]'s marker sits: on the surface under its bullseye point (the floor, a ledge, a floor
  /// block, a branch, a wall's top, a lift).
  Offset strikeSpot(StationState s) => surfaceUnder(s.targetX, s.targetY, s.user?.floorY ?? _floorY);

  /// The floor line the stations were last used with (for a spot when nobody is inside).
  double _floorY = 0;

  /// The first surface at or below ([x], [y]): its top, at [x] (the floor if there is nothing else).
  Offset surfaceUnder(double x, double y, double floorY) =>
      Offset(x, layout.groundBelow(x, y, floorY, moving: hazards?.platformLedges ?? const [], gone: hazards?.goneLedges ?? const {}));

  /// How high the bullseye point can go: up to the ceiling, or (no ceiling) a little over the highest surface.
  double get strikeTargetTop {
    if (layout.ceiling.isFinite) return layout.ceiling - BombPickup.size;
    var top = 0.0;
    for (final l in layout.surfaces) {
      top = max(top, l.height);
    }
    for (final p in layout.platforms) {
      top = max(top, max(p.fromHeight, p.toHeight));
    }
    return top + strikeAboveTop;
  }

  /// Where strike missiles start falling (y): just under a roofed arena's ceiling, or the world's top.
  double strikeTopY(double floorY) => layout.ceiling.isFinite ? floorY - layout.ceiling + strikeStartBelowCeiling : 0;

  /// Where a strike missile falling straight down at [x] would blow up: the first thing it would touch from the top
  /// (a ledge, a lift, a wall or block top, a branch, a whole booth, or the floor; [body]: a fighter there too).
  Offset strikeLandingAt(double x, double floorY, {Rect? body}) {
    var y = layout.groundBelow(x, strikeTopY(floorY), floorY, moving: hazards?.platformLedges ?? const [], gone: hazards?.goneLedges ?? const {});
    for (final b in hazards?.solids ?? layout.fixedSolids) {
      final r = b.rect(floorY);
      if (x >= r.left && x <= r.right && r.top < y) y = r.top;
    }
    for (final st in all) {
      if (st.broken) continue;
      final r = st.station.rect(floorY);
      if (x >= r.left && x <= r.right && r.top < y) y = r.top;
    }
    if (body != null && x >= body.left && x <= body.right && body.top < y) y = body.top;
    return Offset(x, y);
  }

  /// How far from the bullseye a strike missile can come down: its scatter, plus what its slant carries it sideways on
  /// the longest fall (from the top to the floor).
  double strikeReach(double floorY) => airStrikeSpread + airStrikeSlant * (floorY - strikeTopY(floorY)) / StrikeMissile.speed;

  /// Could any missile of a strike aimed at [x] (anywhere in its reach, see [strikeReach]) blow up where its blast
  /// reaches [r] ([margin] more)? [body]: [r] is a fighter's body, which the missiles can hit themselves.
  bool strikeCouldReach(double x, Rect r, double floorY, {double margin = 0, bool body = false}) {
    final reach = strikeReach(floorY);
    for (var d = -reach; d <= reach + 1e-9; d += strikeSampleStep) {
      final at = strikeLandingAt((x + d).clamp(layout.minX + 1, layout.maxX - 1).toDouble(), floorY, body: body ? r : null);
      if (Bomb.blastAt(at, r, margin: margin)) return true;
    }
    return false;
  }

  /// Would a strike aimed at [x] reach [s]'s own booth (with [strikeBoothClear]'s margin)?
  bool _nearOwnBooth(StationState s, double x, double floorY) => strikeCouldReach(x, s.station.rect(floorY), floorY, margin: strikeBoothClear);

  /// [p] as a bullseye point for [s]: anywhere in the arena, from wall to wall and from the floor up to
  /// [strikeTargetTop], except where a missile's blast could reach its own booth. Moved towards the booth from
  /// [from], it hops over that zone to the other side.
  Offset clampTarget(StationState s, Offset p, {Offset? from, required double floorY}) {
    var x = p.dx.clamp(layout.minX + 1, layout.maxX - 1).toDouble();
    final y = p.dy.clamp(floorY - strikeTargetTop, floorY).toDouble();
    if (!_nearOwnBooth(s, x, floorY)) return Offset(x, y);
    final c = s.station.x;
    var side = (from?.dx ?? x) >= c ? 1.0 : -1.0;
    if (from != null && (x - from.dx) * side < 0) side = -side; // pushed in towards the booth: over to the other side
    for (var tries = 0; tries < 2; tries++, side = -side) {
      // Out to the nearest x that side where it is clear (in steps: what's under it may change on the way).
      for (var d = 0.0; d <= layout.width; d += 8) {
        final cx = c + side * d;
        if (cx < layout.minX + 1 || cx > layout.maxX - 1) break;
        if (!_nearOwnBooth(s, cx, floorY)) return Offset(cx, y);
      }
    }
    return Offset(x, y); // (nowhere clear: leave it)
  }

  /// The bullseye of [s] is where a strike could reach its own booth (nowhere clear to put it): attack calls nothing.
  bool strikeBlocked(StationState s) {
    final u = s.user;
    return u != null && _nearOwnBooth(s, s.targetX, u.floorY);
  }

  void _setTarget(StationState s, Offset p) {
    s
      ..targetX = p.dx
      ..targetY = p.dy;
  }

  /// [s]'s user calls the strike on its bullseye: the missiles' xs and slants are picked now (the match's dice); the
  /// warning starts; the caller pops out (one per visit) and the booth recharges.
  AirStrike callStrike(StationState s) {
    final a = _newStrike(s.user!, s, s.targetX, s.targetY);
    airStrikes.add(a);
    onAirStrikeCalled?.call(a);
    _finish(s);
    return a;
  }

  /// A strike by [caller] from [s] on ([x], [y]): each missile's x and slant (the match's dice), and when it must start
  /// falling to hit on time: from the top down to where it will come down (its slant counted), at [StrikeMissile.speed].
  AirStrike _newStrike(Fighter caller, StationState s, double x, double y) {
    final floorY = caller.floorY;
    final xs = [
      for (var i = 0; i < airStrikeMissiles; i++)
        (x + (2 * random.nextDouble() - 1) * airStrikeSpread).clamp(layout.minX + StrikeMissile.radius, layout.maxX - StrikeMissile.radius).toDouble(),
    ];
    final slants = [for (var i = 0; i < airStrikeMissiles; i++) (2 * random.nextDouble() - 1) * airStrikeSlant];
    final top = strikeTopY(floorY);
    final dropAt = [
      for (var i = 0; i < airStrikeMissiles; i++) max(0.0, airStrikeImpact + i * airStrikeStagger - _fallTime(xs[i], slants[i], top, floorY)),
    ];
    return AirStrike(caller, s, Offset(x, y), surfaceUnder(x, y, floorY), xs, slants, dropAt);
  }

  /// How long a strike missile starting at ([x], [top]) with sideways speed [vx] takes to come down on what is there
  /// now (the floor at most). (Steps along its line, as it really falls.)
  double _fallTime(double x, double vx, double top, double floorY) {
    const step = 1 / 120;
    var t = 0.0, px = x, py = top;
    while (py < floorY) {
      final land = strikeLandingAt(px, floorY).dy;
      if (py >= land) break;
      t += step;
      px = (px + vx * step).clamp(layout.minX + 1, layout.maxX - 1).toDouble();
      py += StrikeMissile.speed * step;
    }
    return t;
  }

  /// Test Lab: an air strike on ([x], [y]) now, as if [caller] had called it from the first air strike station (or
  /// none: from nowhere, the first station's state standing in). False if the arena has no air strike station.
  bool labCallStrike(Fighter caller, double x, double y) {
    final s = all.where((s) => s.station.kind == StationKind.airStrike).firstOrNull;
    if (s == null) return false;
    _floorY = caller.floorY;
    final a = _newStrike(caller, s, x, y);
    airStrikes.add(a);
    onAirStrikeCalled?.call(a);
    return true;
  }

  /// The air strikes: each warning runs; each missile starts falling at its time; each falling missile moves and
  /// blows up on the first thing it touches (see [StrikeMissile]).
  void _updateStrikes(double dt) {
    if (airStrikes.isEmpty && strikeMissiles.isEmpty) return;
    for (final a in [...airStrikes]) {
      final floorY = a.caller.floorY;
      for (var i = 0; i < a.xs.length; i++) {
        if (a.sent(i) || a.age < a.dropAt[i] - 1e-9) continue;
        a.markSent(i);
        final m = StrikeMissile(a, a.xs[i], strikeTopY(floorY), a.slants[i]);
        strikeMissiles.add(m);
        onStrikeMissileDrop?.call(m);
      }
      a.age += dt;
      if (a.allDropped) airStrikes.remove(a);
    }
    for (final m in [...strikeMissiles]) {
      final floorY = m.strike.caller.floorY;
      // Two half steps a frame (18 px each at 60 fps): it never skips a thin ledge.
      for (var k = 0; k < 2; k++) {
        m
          ..x = (m.x + m.vx * dt / 2).clamp(layout.minX + 1, layout.maxX - 1).toDouble()
          ..y += StrikeMissile.speed * dt / 2
          ..age += dt / 2;
        if (_strikeMissileTouches(m, floorY)) break;
      }
    }
  }

  /// Does [m] touch something now? Then it blows up there ([strikeBlasts]) or, down on the sea or lava, fizzles; it is gone.
  bool _strikeMissileTouches(StrikeMissile m, double floorY) {
    final box = m.box;
    final h = hazards;
    var hit = m.y >= floorY; // the floor (or the sea)
    if (!hit) {
      hit = _fighters.any((f) => !f.isOut && f.state != FighterState.defeated && f.inStation == null && box.overlaps(f.body)) ||
          boothTouching(box, floorY, fromX: m.x) != null ||
          droneTouching(box) != null ||
          (h?.solids ?? layout.fixedSolids).any((b) => box.overlaps(b.rect(floorY)));
    }
    if (!hit) {
      final gone = h?.goneLedges ?? const {};
      for (final l in [...layout.surfaces, ...?h?.platformLedges]) {
        if (gone.contains(l) || !l.isOver(m.x)) continue;
        final top = l.top(floorY);
        if (m.y >= top && m.y - StrikeMissile.speed / 60 <= top + ledgeThickness) {
          hit = true;
          break;
        }
      }
    }
    if (!hit) return false;
    strikeMissiles.remove(m);
    final sea = m.y >= floorY ? (h?.seaUnder(m.x) ?? (h == null ? layout.seaUnder(m.x) : null)) : null;
    if (sea != null) {
      onStrikeFizzle?.call(m, lava: sea.lava);
      return true;
    }
    strikeBlasts.add(StrikeBlast(Offset(m.x, min(m.y, floorY)), m.strike.caller));
    return true;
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
