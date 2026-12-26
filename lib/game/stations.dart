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
// drive what it sends out (a guided missile, a little drone, or an air
// strike: Task 10.4) for [Stations.useTime] seconds. Then you pop out and it
// recharges. The booth takes the hits meant for you while you're inside, and
// breaks after [Stations.strikesToBreak] of them: that knocks you out. Only
// rules here; the game draws them (the match does the hits on fighters).

/// A guided paper missile from a missile station, launched by a press of attack (one per visit, Task 10.9: when it
/// blows up its pilot pops out). It always flies at its steady [speed], never stopping. The direction held (the keys'
/// 8 ways, or a stick's any way) sets where it heads, as the air strike's crosshair: it turns there quickly but
/// smoothly, at [turnRate] (a quarter turn in about 0.12 s). Nothing held: on the way it was going. No homing. It
/// explodes on touching anything (see [Stations.explodeMissile]): a shield doesn't stop it.
class Missile {
  Missile(this.sender, this.x, this.y, this.angle);

  // --- Tuning numbers ---
  static const double speed = 350; // pixels per second, always
  static const double turnRate = (pi / 2) / 0.12; // radians per second it turns towards the direction held: a quarter turn in 0.12 s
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

  /// It turns towards the direction held [towards] (radians; null: none, straight on) at [turnRate], the shorter way
  /// round and never past it; then it flies for [dt].
  void fly(double dt, {double? towards}) {
    if (towards != null) {
      final off = (towards - angle + pi) % (2 * pi) - pi; // -pi..pi (+: clockwise)
      final step = turnRate * dt;
      angle += off.abs() <= step ? off : step * off.sign;
    }
    x += cos(angle) * speed * dt;
    y += sin(angle) * speed * dt;
    age += dt;
  }
}

/// A small folded-paper quadcopter from a quadcopter station (Task 8.6: it replaced the robot). It takes off beside the
/// booth (Task 10.7: [Stations.droneLaunchSide] to the side of its pilot's nearest enemy, at roof height) and flies with
/// the four directions: sideways a little slower than a walking fighter, so one can outrun it (speeding up and drifting to a stop, so it feels like
/// flying), up and down, and with nothing held it hovers where it is (no gravity). Flying down it stops [hoverAbove] over
/// whatever is under it. It bumps and stops at the ceiling and the world's edges ([Drone.edgeGap] in from them, see
/// [Stations.droneEdgeRoom]; the camera just stops at the world's edge, as for the fighters). It explodes (a grenade's blast) on touching anything else: a fighter other than its pilot, a
/// ledge, a lift, a wall or block, a booth, the floor. Attack shoots a dart the way it faces: [Stations.quadDarts] per
/// flight, in bursts of [Stations.quadBurst] with a [Stations.quadReload] wait after each. One hit of a punch, dart,
/// missile or blast breaks it.
class Drone {
  Drone(this.sender, this.x, this.y, {required this.facingRight}) : takeOff = Offset(x, y);

  // --- Tuning numbers ---
  static const double width = 36; // rotor tip to rotor tip: about half a fighter wide
  static const double height = 16; // body and rotors
  static const double flySpeed = 340; // sideways, at full speed (slower than a walking fighter, 440: one can outrun it)...
  static const double climbSpeed = 240; // ...up and down...
  static const double accel = 2200; // ...speeding up this fast (pixels per second, each second)...
  static const double drag = 1500; // ...and drifting to a stop this fast with nothing held
  static const double stickDeadZone = 0.2; // a controller's stick pushed less than this: nothing held
  static const double maxTilt = 0.25; // it tilts towards the way it flies, up to this (radians, at full speed)
  static const double shootEvery = 0.15; // one dart per press of attack, at most this often
  static const double windFactor = 1; // a fan pushes it like a thrown dart (Hazards.thrownNudge): a little
  static const double hoverAbove = 30; // flying down, it stops this far over the surface under it (holding Down never crashes it)
  static const double edgeGap = 0; // it keeps this far from the world's side walls and top (its body: it flies right up to them, touching)

  /// The fighter flying it (its darts can't hurt them).
  final Fighter sender;

  /// The middle of its bottom (where it rests on a surface).
  double x, y;

  /// Where it took off (the edge room never keeps it from there: a booth high up near the top of the world).
  final Offset takeOff;
  bool facingRight;
  double vx = 0, vy = 0;
  double shootCooldown = 0;

  /// Darts left this flight, darts fired in this burst, and seconds of the reload after a burst still to go.
  int dartsLeft = Stations.quadDarts;
  int burstFired = 0;
  double reloadLeft = 0;

  /// Seconds since it took off (for the rotors).
  double age = 0;

  /// Its station's time is up (or the round ended): it and its darts are gone.
  bool gone = false;

  /// At its lowest: [hoverAbove] over the surface under it (Down can't take it lower).
  bool resting = false;

  /// How far it leans (radians, + clockwise: towards the right when flying right).
  // --- After the round (drawing only: its body stays where it is; see [Stations.afterRound]) ---
  static const double danceBeat = 0.48; // it bobs up and down once in this long (the winner's hops are this far apart)...
  static const double danceHeight = 26; // ...this high...
  static const double danceTilt = 0.22; // ...rocking from side to side this much (radians), one side each bob

  /// Dancing with its pilot, the round's winner: how high it is lifted now, and how far it rocks.
  double danceLift = 0, danceRock = 0;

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

/// Task 10.4: an air strike called from an air strike station: [offsets].length dumb missiles fly in on straight lines
/// [Stations.airStrikeAngle] from the vertical, all from the same side ([fromLeft]), each aimed through the crosshair
/// [target] moved sideways (across its line) by its offset (within [Stations.airStrikeSpread]). The first hits
/// [Stations.airStrikeImpact] seconds after the call and the rest one every [Stations.airStrikeStagger] after it: each
/// starts early enough for how far it has to fly ([dropAt]). Once called it comes, even if the caller is knocked out;
/// only the round's end cancels it.
class AirStrike {
  AirStrike(this.caller, this.station, this.target, {required this.fromLeft, required this.offsets, required this.dropAt})
      : _sent = List.filled(offsets.length, false);

  /// Who called it (its blasts can catch them too).
  final Fighter caller;

  /// The booth it was called from.
  final StationState station;

  /// The crosshair's centre when it was called (world): every missile's line goes through it, give or take its offset.
  final Offset target;

  /// The missiles come in from the left (flying down and right), or from the right.
  final bool fromLeft;

  /// Each missile's offset across its line (pixels; see [Stations.strikeAcross]) and when (seconds after the call) it
  /// starts flying, so that it hits on time.
  final List<double> offsets, dropAt;

  final List<bool> _sent;

  /// Seconds since it was called.
  double age = 0;

  /// The way its missiles fly (length 1).
  Offset get direction => Stations.strikeDirection(fromLeft);

  /// A point on missile [i]'s line (the crosshair moved by its offset).
  Offset through(int i) => target + Stations.strikeAcross(fromLeft) * offsets[i];

  /// The warning band's strength: it builds up through the warning, stays full until the last missile lands, then fades
  /// out over [Stations.strikeBandFade].
  double get bandStrength => landed ? max(0, 1 - sinceLanded / Stations.strikeBandFade) : 1 - warningLeft / Stations.airStrikeImpact;

  /// Seconds of the warning left: until the first missile hits (0 from then on).
  double get warningLeft => max(0, Stations.airStrikeImpact - age);

  /// Missile [i] has started flying.
  bool sent(int i) => _sent[i];
  void markSent(int i) => _sent[i] = true;

  /// Missiles sent so far.
  int get dropped => _sent.where((b) => b).length;

  /// Every missile has been sent.
  bool get allDropped => !_sent.contains(false);

  /// Its missiles flying now (sent, not yet landed).
  int flying = 0;

  /// Every missile has landed (sent and blown up or fizzled): it is over; its band fades out ([sinceLanded]).
  bool get landed => allDropped && flying == 0;

  /// Seconds since its last missile landed (the band's fade).
  double sinceLanded = 0;
}

/// One of an air strike's dumb missiles: it flies in on a straight slanted line, fast, and blows up on the first thing
/// it touches: a fighter (the caller too), a ledge, a lift, a wall or block, a branch, a booth, a drone or the floor.
/// Down on the sea or lava it splashes and fizzles.
class StrikeMissile {
  StrikeMissile(this.strike, this.x, this.y);

  static const double speed = 1100; // pixels per second, along its line
  static const double radius = 9; // the part that hits (a circle round its nose)
  static const double length = 34; // how long it is drawn

  final AirStrike strike;
  double x, y; // its nose
  double age = 0;

  Offset get nose => Offset(x, y);
  Rect get box => Rect.fromCircle(center: nose, radius: radius);

  /// Which way its nose points (radians, 0 = right, pi / 2 = straight down).
  double get angle => atan2(strike.direction.dy, strike.direction.dx);
}

/// A strike missile's explosion, for the match to do: a grenade's blast ([Bomb.blastRadius]) at [centre]; it can catch
/// anyone, its [caller] too.
class StrikeBlast {
  const StrikeBlast(this.centre, this.caller, {this.cause = KoCause.airStrike, this.radius = Bomb.blastRadius, this.boothStrikes = Stations.blastStrikes});

  final Offset centre;
  final Fighter caller;

  /// What its KOs count as: an air strike, or a quadcopter crashing (Task 10.7: "drone").
  final KoCause cause;

  /// How far it reaches (a grenade's; a quadcopter's is smaller, Task 10.9: [Stations.quadBlastRadius]) and how many
  /// strikes a booth it reaches takes.
  final double radius;
  final int boothStrikes;

  /// Does the blast touch the rectangle [r]?
  bool reaches(Rect r) => Bomb.blastAt(centre, r, radius: radius);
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

  /// The missile station has someone inside who can launch one now (a press of attack): the booth shows "ready". (One
  /// per visit: when it blows up, they pop out.)
  bool get missileReady => station.kind == StationKind.missile && user != null && missile == null;

  /// The air strike station (Task 10.4): its crosshair's centre (world; it glides freely in 2D while the keys or stick
  /// push it, speeding up and slowing to a stop: see [Stations.strikeTargetSpeed]) and how fast it moves now.
  double targetX = 0;
  double targetY = 0;
  Offset targetVelocity = Offset.zero;

  /// S / Down still held from getting in: it doesn't steer until let go once.
  bool downFromEntering = false;

  /// Which way the booth faces (its sign; the missile station launches this way, Task 10.8): the pilot's way when they
  /// got in, then towards their nearest enemy (see [Stations.sideTowards]).
  bool facingRight = true;

  /// Seconds the player inside has held S / Down while it had nothing to steer (at [Stations.exitHoldTime] they get out).
  double exitHeld = 0;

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
  static const double exitHoldTime = 0.5; // a player inside holds S / Down this long (while it has nothing to steer) to get out early
  // --- The air strike station (Task 10.4) ---
  static const int airStrikeMissiles = 8; // one call sends this many dumb missiles...
  static const double airStrikeImpact = 2.5; // ...the first hitting this long after the call (the warning)...
  static const double airStrikeAngle = 30; // ...flying in this many degrees from the vertical, all from one side (picked at the call)...
  static const double airStrikeSpread = 300; // ...each line up to this far either side of the crosshair (across the lines)...
  static const double airStrikeStagger = 0.28; // ...the others one this long after the other (8 over about 2 s)...
  static const double strikeBandFade = 0.5; // ...and the warning band fades out over this long after the last one lands

  /// When a strike's last missile is due to land (seconds after the call): the CPU waits it out until then.
  static double get airStrikeLastImpact => airStrikeImpact + (airStrikeMissiles - 1) * airStrikeStagger;
  // --- The quadcopter station (Task 10.7) ---
  static const double sideDeadZone = 20; // an enemy less than this to either side of a booth's middle: it keeps the side it faces
  static const double droneLaunchSide = 120; // it takes off this far to the side of its booth's middle, towards the nearest enemy, at roof height
  static const double quadBlastRadius = 50; // a quadcopter crashing blows up this far round it (a grenade's: 112.5); a booth takes 1 strike from it
  static const int quadDarts = 20; // darts per flight...
  static const int quadBurst = 5; // ...fired in bursts of this many...
  static const double quadReload = 3.0; // ...each followed by this long before the next can go

  static const double strikeAboveTop = 200; // the crosshair goes anywhere, wall to wall, floor to top (no ceiling: up to this far over the highest surface; its own booth too)...
  static const double strikeTargetSpeed = 900; // ...at up to this speed (pixels per second, any way; diagonals the same) with the direction keys or stick...
  static const double strikeSpeedUp = 0.15; // ...getting there over this long when a direction is held...
  static const double strikeSlowDown = 0.1; // ...and slowing to a stop over this long when let go
  static const double strikeStartBelowCeiling = 20; // missiles start this far under a roofed arena's ceiling (no ceiling: the world's top)
  static const double strikeSampleStep = 15; // the scatter is checked every this many pixels (its own booth, a fighter's cover, the warning's band)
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
  final _downFromExit = <Fighter>{}; // got out early holding S / Down: it does nothing (no throwing away, no getting back in) until let go

  /// Which fighters a CPU plays (the match sets this): they never get out early.
  bool Function(Fighter f) isCpu = _nobody;
  static bool _nobody(Fighter f) => false;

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

  /// Attack pressed with no darts left: a dry click.
  void Function(Drone r)? onDroneEmpty;

  /// The quadcopter crashed into something and blew up (the match does the blast, see [strikeBlasts]).
  void Function(Drone r)? onDroneCrash;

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
    _downFromExit.clear();
  }

  /// The round is over: missiles and air strikes (still to land too) are gone. A quadcopter whose pilot is still
  /// standing stays in the air until the next round (it can't hurt anyone now: see [afterRound]).
  void endRound() {
    for (final s in all) {
      final pilot = s.user, r = s.drone;
      final stays = r != null && pilot != null && pilot.state != FighterState.defeated;
      if (stays) {
        s.missile = null;
      } else {
        _clearOut(s);
      }
    }
    _clearStrikes();
  }

  /// Every frame while the round is over: a quadcopter still out drifts to a stop and hovers, its rotors turning; while
  /// its pilot dances (the round's winner) it dances too, bobbing up and down and rocking from side to side.
  void afterRound(double dt) {
    for (final s in all) {
      final r = s.drone, pilot = s.user;
      if (r == null || pilot == null) continue;
      r.age += dt;
      double slow(double v) => v.abs() <= Drone.drag * dt ? 0 : v - Drone.drag * dt * v.sign;
      r
        ..vx = slow(r.vx)
        ..vy = slow(r.vy);
      final floorY = r.sender.floorY, next = r.body.shift(Offset(r.vx * dt, r.vy * dt));
      if (next.left < 0 || next.right > layout.width || next.top < 0 || next.bottom > floorY - Drone.hoverAbove || droneObstacles(floorY).any(next.overlaps)) {
        r.vx = r.vy = 0; // (never into anything: it just stops there)
      } else {
        r
          ..x += r.vx * dt
          ..y += r.vy * dt;
      }
      final move = pilot.dance;
      if (move == null) {
        r.danceLift = r.danceRock = 0;
        continue;
      }
      final t = pilot.danceT, wave = sin(pi * t / Drone.danceBeat);
      final ease = min(1.0, max(0.0, min(t, move.length - t) / 0.2)); // (from its hover and back to it)
      r
        ..danceLift = min(Drone.danceHeight * wave.abs() * ease, max(0.0, r.y - Drone.height))
        ..danceRock = Drone.danceTilt * wave * ease;
    }
  }

  void _clearStrikes() {
    airStrikes.clear();
    strikeMissiles.clear();
    strikeBlasts.clear();
  }

  void _clearOut(StationState s) {
    s.missile = null;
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
        for (final a in airStrikes)
          if (!a.landed) strikeZoneRect(a),
        for (final m in strikeMissiles)
          if (!airStrikes.contains(m.strike)) strikeZoneRect(m.strike), // (its last missiles still falling)
      ];

  /// An air strike's target zone for the camera: the crosshair and where its outer and middle lines hit now.
  Rect strikeZoneRect(AirStrike a) {
    final floorY = a.caller.floorY, across = strikeAcross(a.fromLeft);
    var r = Rect.fromCircle(center: a.target, radius: 1);
    for (final o in [-airStrikeSpread, 0.0, airStrikeSpread]) {
      final through = a.target + across * o;
      r = r.expandToInclude(Rect.fromCircle(center: strikeHit(strikeStart(through, a.fromLeft, floorY), a.direction, floorY).$2, radius: 1));
    }
    return r;
  }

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
      if (_downFromExit.contains(f)) {
        if (f.input.down) {
          f.input.throwAwayPressed = false; // (the S / Down that got them out: it neither throws their item away nor puts them back in)
          _enterHeld.remove(f);
          continue;
        }
        _downFromExit.remove(f);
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
      ..exitHeld = 0
      ..downFromEntering = true;
    // The air strike's crosshair starts on the nearest enemy (as near as it can reach), once.
    final start = them != null ? them.body.center : Offset(s.station.x + (f.facingRight ? 1 : -1) * 500, s.station.surfaceY(f.floorY) - Fighter.bodyHeight / 2);
    _setTarget(s, clampTarget(s, start, floorY: f.floorY));
    s.targetVelocity = Offset.zero;
    s.facingRight = f.facingRight;
    f.enterStation(s.station);
    final st = s.station, floorY = f.floorY;
    switch (st.kind) {
      case StationKind.missile:
        break; // a press of attack launches one (see [update])
      case StationKind.quadcopter:
        // It takes off beside the booth, towards the nearest enemy (or the way its pilot faces), at roof height.
        final towardsRight = sideTowards(s, f);
        final at = droneLaunchSpot(st, floorY, towardsRight: towardsRight);
        s.drone = Drone(f, at.dx, at.dy, facingRight: towardsRight);
      case StationKind.airStrike:
        break; // a press of attack calls the strike (see [update])
    }
    onEnter?.call(f, s);
  }

  /// A new missile from the top of [s]'s booth, flying the way its user faces.
  void _launchMissile(StationState s) {
    final f = s.user!, st = s.station;
    _faceEnemy(s); // (the side is picked again for each missile, at the press)
    s.missile = Missile(f, st.x, st.rect(f.floorY).top - missileStartAbove, s.facingRight ? 0 : pi);
    onMissileLaunch?.call(s.missile!);
  }

  /// Which side of [s]'s booth something it sends out should go (Task 10.8; the missile's launch and the quadcopter's
  /// take-off): towards [user]'s nearest standing enemy; with none, or one within [sideDeadZone] of the booth's middle,
  /// the side the booth faces now.
  bool sideTowards(StationState s, Fighter user) {
    final them = opponentOf(user);
    if (them == null) return s.facingRight;
    final dx = them.position.x - s.station.x;
    return dx.abs() <= sideDeadZone ? s.facingRight : dx > 0;
  }

  /// [s]'s booth and its pilot turn towards the side [sideTowards] says.
  void _faceEnemy(StationState s) {
    final u = s.user;
    if (u == null) return;
    s.facingRight = sideTowards(s, u);
    u.facingRight = s.facingRight;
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
            // The direction held (a stick's, or the keys' 8 ways) sets where it heads (Task 10.9); nothing held: on the
            // way it was going. It never stops.
            final held = stick != null ? (stick.distance < 0.2 ? null : stick) : (dir != 0 || upDown != 0 ? Offset(dir.toDouble(), -upDown.toDouble()) : null);
            m.fly(dt, towards: held == null ? null : atan2(held.dy, held.dx));
            if (_missileHitsWorld(m)) explodeMissile(s);
          } else {
            _faceEnemy(s); // (no missile up: the booth's sign and its pilot show the side the next one goes)
            if (input.attackPressed && s.missileReady) _launchMissile(s); // one per visit, by a press of attack
          }
        case StationKind.quadcopter:
          final r = s.drone;
          if (r != null) _driveDrone(s, r, dt);
        case StationKind.airStrike:
          // Move the crosshair (any way: the keys' 8, or the stick's): it speeds up to [strikeTargetSpeed] over
          // [strikeSpeedUp] while pushed and slows to a stop over [strikeSlowDown] when let go; only the arena's edges stop it.
          var move = stick ?? Offset(dir.toDouble(), -upDown.toDouble());
          if (stick != null && stick.distance < 0.2) move = Offset.zero;
          if (move.distance > 1) move = move / move.distance; // (diagonals no faster)
          _glideTarget(s, move, dt, u.floorY);
          if (input.attackPressed) {
            input.attackPressed = false;
            callStrike(s); // (one per visit: they pop out)
            continue;
          }
      }
      input.attackPressed = false; // (used by the station: the fighter is frozen inside)
      if (s.user == null) continue; // (its drone was destroyed: popped out)
      // Getting out early (a player, not a CPU): S / Down held [exitHoldTime] while it has nothing to steer: no missile
      // flying, the drone resting on something it can't go lower than, or the crosshair at the bottom of the arena.
      final free = down &&
          !isCpu(u) &&
          switch (s.station.kind) {
            StationKind.missile => s.missile == null,
            StationKind.quadcopter => s.drone?.resting ?? true,
            StationKind.airStrike => s.targetY >= u.floorY - 0.5,
          };
      s.exitHeld = free ? s.exitHeld + dt : 0;
      if (s.exitHeld >= exitHoldTime - 1e-9) {
        _downFromExit.add(u);
        _finish(s); // (as when the time is up: out in front, the drone gone, the booth recharging)
        continue;
      }
      s.usedFor += dt;
      if (s.usedFor >= useTime - 1e-9) _finish(s);
    }
  }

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

  /// Where strike missiles start (y): just under a roofed arena's ceiling, or the world's top.
  double strikeTopY(double floorY) => layout.ceiling.isFinite ? floorY - layout.ceiling + strikeStartBelowCeiling : 0;

  /// The way a strike's missiles fly (length 1): [airStrikeAngle] from straight down, rightwards if [fromLeft].
  static Offset strikeDirection(bool fromLeft) {
    final a = airStrikeAngle * pi / 180;
    return Offset((fromLeft ? 1 : -1) * sin(a), cos(a));
  }

  /// Across a strike's lines (length 1, at right angles to [strikeDirection]): its missiles' offsets go this way.
  static Offset strikeAcross(bool fromLeft) {
    final d = strikeDirection(fromLeft);
    return Offset(d.dy, -d.dx);
  }

  /// Where a missile whose line goes through [through] starts: back up its line to [strikeTopY].
  Offset strikeStart(Offset through, bool fromLeft, double floorY) {
    final d = strikeDirection(fromLeft);
    return through - d * ((through.dy - strikeTopY(floorY)) / d.dy);
  }

  /// What a strike missile's nose can hit, as boxes: ledges, lifts and wall tops (as thin as [ledgeThickness]), walls,
  /// blocks and spike walls, and whole booths (the solid ones a missile's radius bigger).
  List<Rect> _strikeObstacles(double floorY) {
    final h = hazards, gone = h?.goneLedges ?? const {};
    return [
      for (final l in [...layout.surfaces, ...?h?.platformLedges])
        if (!gone.contains(l)) Rect.fromLTWH(l.left, l.top(floorY), l.width, ledgeThickness),
      for (final b in h?.solids ?? layout.fixedSolids) b.rect(floorY).inflate(StrikeMissile.radius),
      for (final st in all)
        if (!st.broken) st.station.rect(floorY).inflate(StrikeMissile.radius),
    ];
  }

  /// Where the segment [a]-[b] first enters [r], as a part of the way (0..1); null if it doesn't. (Inside at [a]: 0.)
  static double? _entry(Offset a, Offset b, Rect r) {
    var t0 = 0.0, t1 = 1.0;
    final d = b - a;
    for (final (p, dp, lo, hi) in [(a.dx, d.dx, r.left, r.right), (a.dy, d.dy, r.top, r.bottom)]) {
      if (dp.abs() < 1e-12) {
        if (p < lo || p > hi) return null;
        continue;
      }
      var ta = (lo - p) / dp, tb = (hi - p) / dp;
      if (ta > tb) (ta, tb) = (tb, ta);
      t0 = max(t0, ta);
      t1 = min(t1, tb);
      if (t0 > t1) return null;
    }
    return t0;
  }

  /// Along the segment [a]-[b], the first thing a strike missile touches (the world's [_strikeObstacles], the boxes in
  /// [also], or the floor): how far along (0..1), and whether it is the floor. Null: nothing on the way.
  (double, bool)? _firstOnSegment(Offset a, Offset b, double floorY, List<Rect> obstacles, List<Rect> also) {
    (double, bool)? best;
    if (b.dy >= floorY && a.dy < floorY) best = ((floorY - a.dy) / (b.dy - a.dy), true);
    if (a.dy >= floorY) best = (0, true);
    for (final r in [...obstacles, ...also]) {
      final t = _entry(a, b, r);
      if (t != null && (best == null || t < best.$1)) best = (t, false);
    }
    return best;
  }

  /// A strike missile flying from [start] the way [direction] (length 1): where it first touches something (the floor
  /// at the latest; [also]: more boxes, a fighter's body say): the distance flown and the point.
  (double, Offset) strikeHit(Offset start, Offset direction, double floorY, {List<Rect> also = const []}) {
    final length = (floorY - start.dy) / direction.dy + 1;
    final end = start + direction * length;
    final hit = _firstOnSegment(start, end, floorY, _strikeObstacles(floorY), also);
    final t = hit?.$1 ?? 1;
    return (length * t, start + (end - start) * t);
  }

  /// Could any missile of a strike aimed at [target] from the left ([fromLeft] true), the right (false) or either
  /// (null) blow up where its blast reaches [r] ([margin] more)? [body]: [r] is a fighter's body, which the missiles
  /// can hit themselves.
  bool strikeCouldReach(Offset target, Rect r, double floorY, {bool? fromLeft, double margin = 0, bool body = false}) {
    for (final left in fromLeft == null ? const [true, false] : [fromLeft]) {
      final d = strikeDirection(left), across = strikeAcross(left);
      for (var o = -airStrikeSpread; o <= airStrikeSpread + 1e-9; o += strikeSampleStep) {
        final hit = strikeHit(strikeStart(target + across * o, left, floorY), d, floorY, also: body ? [r.inflate(StrikeMissile.radius)] : const []).$2;
        if (Bomb.blastAt(hit, r, margin: margin)) return true;
      }
    }
    return false;
  }

  /// The warning's band for [a]: where its missiles fly, from the top of the arena along their lines down to the first
  /// thing each would hit now (so cover shows): the two outer lines' starts, then the hits from one side to the other.
  List<Offset> strikeBand(AirStrike a) {
    final floorY = a.caller.floorY, d = a.direction, across = strikeAcross(a.fromLeft);
    final hits = <Offset>[];
    for (var o = -airStrikeSpread; o <= airStrikeSpread + 1e-9; o += strikeSampleStep) {
      hits.add(strikeHit(strikeStart(a.target + across * o, a.fromLeft, floorY), d, floorY).$2);
    }
    return [
      strikeStart(a.target - across * airStrikeSpread, a.fromLeft, floorY),
      strikeStart(a.target + across * airStrikeSpread, a.fromLeft, floorY),
      ...hits.reversed,
    ];
  }

  /// [p] kept inside the arena: wall to wall and from the floor up to [strikeTargetTop]. Nothing else stops the
  /// crosshair (its own booth neither: its strike can break it).
  Offset clampTarget(StationState s, Offset p, {required double floorY}) =>
      Offset(p.dx.clamp(layout.minX + 1, layout.maxX - 1).toDouble(), p.dy.clamp(floorY - strikeTargetTop, floorY).toDouble());

  /// Move [s]'s crosshair for [dt] with [move] held (length 0..1): its speed eases towards [move] times
  /// [strikeTargetSpeed] (speeding up over [strikeSpeedUp], slowing down over [strikeSlowDown]); at an edge it stops
  /// that way.
  void _glideTarget(StationState s, Offset move, double dt, double floorY) {
    final want = move * strikeTargetSpeed, gap = want - s.targetVelocity;
    final rate = strikeTargetSpeed / (move == Offset.zero ? strikeSlowDown : strikeSpeedUp);
    s.targetVelocity = gap.distance <= rate * dt ? want : s.targetVelocity + gap / gap.distance * (rate * dt);
    final wanted = Offset(s.targetX, s.targetY) + s.targetVelocity * dt, kept = clampTarget(s, wanted, floorY: floorY);
    if (kept.dx != wanted.dx) s.targetVelocity = Offset(0, s.targetVelocity.dy);
    if (kept.dy != wanted.dy) s.targetVelocity = Offset(s.targetVelocity.dx, 0);
    _setTarget(s, kept);
  }

  void _setTarget(StationState s, Offset p) {
    s
      ..targetX = p.dx
      ..targetY = p.dy;
  }

  /// [s]'s user calls the strike on its crosshair: the side it comes from and the missiles' offsets are picked now (the
  /// match's dice); the warning starts; the caller pops out (one per visit) and the booth recharges.
  AirStrike callStrike(StationState s) {
    final a = _newStrike(s.user!, s, Offset(s.targetX, s.targetY));
    airStrikes.add(a);
    onAirStrikeCalled?.call(a);
    _finish(s);
    return a;
  }

  /// A strike by [caller] from [s] on [target]: the side (the match's dice), each missile's offset, and when it must
  /// start to hit on time: from its start along its line to what it will hit, at [StrikeMissile.speed].
  AirStrike _newStrike(Fighter caller, StationState s, Offset target, {bool? fromLeft}) {
    final floorY = caller.floorY;
    final side = random.nextBool();
    fromLeft ??= side;
    // Spread evenly over the band: it is cut into [airStrikeMissiles] slices, one missile in each (at a random spot in
    // it), the slices taken in a random order: no big holes and no clumps.
    final slices = [for (var i = 0; i < airStrikeMissiles; i++) i]..shuffle(random);
    final slice = 2 * airStrikeSpread / airStrikeMissiles;
    final offsets = [for (final k in slices) -airStrikeSpread + (k + random.nextDouble()) * slice];
    final d = strikeDirection(fromLeft), across = strikeAcross(fromLeft);
    final dropAt = [
      for (var i = 0; i < airStrikeMissiles; i++)
        max(0.0, airStrikeImpact + i * airStrikeStagger - strikeHit(strikeStart(target + across * offsets[i], fromLeft, floorY), d, floorY).$1 / StrikeMissile.speed),
    ];
    return AirStrike(caller, s, target, fromLeft: fromLeft, offsets: offsets, dropAt: dropAt);
  }

  /// Test Lab: an air strike on [target] now, as if [caller] had called it from the first air strike station
  /// ([fromLeft]: the side it comes from; null: the dice). False if the arena has none.
  bool labCallStrike(Fighter caller, Offset target, {bool? fromLeft}) {
    final s = all.where((s) => s.station.kind == StationKind.airStrike).firstOrNull;
    if (s == null) return false;
    final a = _newStrike(caller, s, target, fromLeft: fromLeft);
    airStrikes.add(a);
    onAirStrikeCalled?.call(a);
    return true;
  }

  /// The air strikes: each warning runs; each missile starts at its time; each flying missile moves along its line and
  /// blows up on the first thing it touches (see [StrikeMissile]).
  void _updateStrikes(double dt) {
    if (airStrikes.isEmpty && strikeMissiles.isEmpty) return;
    for (final a in [...airStrikes]) {
      final floorY = a.caller.floorY;
      for (var i = 0; i < a.offsets.length; i++) {
        if (a.sent(i) || a.age < a.dropAt[i] - 1e-9) continue;
        a.markSent(i);
        final start = strikeStart(a.through(i), a.fromLeft, floorY);
        final m = StrikeMissile(a, start.dx, start.dy);
        a.flying++;
        strikeMissiles.add(m);
        onStrikeMissileDrop?.call(m);
      }
      a.age += dt;
      if (a.landed) a.sinceLanded += dt;
      if (a.landed && a.sinceLanded >= strikeBandFade) airStrikes.remove(a); // (its band stays until the last one lands, then fades)
    }
    if (strikeMissiles.isEmpty) return;
    final h = hazards;
    for (final m in [...strikeMissiles]) {
      final floorY = m.strike.caller.floorY;
      final from = m.nose, to = from + m.strike.direction * (StrikeMissile.speed * dt);
      final also = [
        for (final f in _fighters)
          if (!f.isOut && f.state != FighterState.defeated && f.inStation == null) f.body.inflate(StrikeMissile.radius),
        for (final r in drones) r.hitBox.inflate(StrikeMissile.radius),
      ];
      final hit = _firstOnSegment(from, to, floorY, _strikeObstacles(floorY), also);
      m.age += dt;
      if (hit == null) {
        m
          ..x = to.dx
          ..y = to.dy;
        continue;
      }
      final at = from + (to - from) * hit.$1;
      m
        ..x = at.dx
        ..y = at.dy;
      strikeMissiles.remove(m);
      m.strike.flying--;
      final sea = hit.$2 ? (h != null ? h.seaUnder(at.dx) : layout.seaUnder(at.dx)) : null;
      if (sea != null) {
        onStrikeFizzle?.call(m, lava: sea.lava);
      } else {
        strikeBlasts.add(StrikeBlast(Offset(at.dx, min(at.dy, floorY)), m.strike.caller));
      }
    }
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

  /// [s]'s missile explodes where it is: the match does the blast (see [blasts]). One per visit (Task 10.9): its pilot
  /// pops out at once and the booth recharges.
  void explodeMissile(StationState s) {
    final m = s.missile;
    if (m == null) return;
    s.missile = null;
    blasts.add(MissileBlast(m.centre, m.sender));
    onMissileBlast?.call(m);
    if (s.user != null) _finish(s);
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

  /// Where a quadcopter from [st] takes off (the middle of its bottom): [droneLaunchSide] to the right of the booth if
  /// [towardsRight] (else the left), its bottom at the booth's roof. Inside something there: the other side; both: the
  /// nearest free spot out from the booth either way (higher up, failing that). (A fighter standing there counts as in
  /// the way too: it would blow up at once.)
  Offset droneLaunchSpot(Station st, double floorY, {required bool towardsRight}) {
    final y = st.rect(floorY).top;
    final obstacles = [...droneObstacles(floorY), for (final f in _fighters) if (f.inStation == null && !f.isOut) f.body];
    bool free(double x) {
      final body = Rect.fromLTWH(x - Drone.width / 2, y - Drone.height, Drone.width, Drone.height);
      return x - Drone.width / 2 > layout.minX && x + Drone.width / 2 < layout.maxX && !obstacles.any(body.overlaps);
    }

    final first = towardsRight ? 1.0 : -1.0;
    for (final side in [first, -first]) {
      if (free(st.x + side * droneLaunchSide)) return Offset(st.x + side * droneLaunchSide, y);
    }
    for (var d = droneLaunchSide + 10; d <= layout.width; d += 10) {
      for (final side in [first, -first]) {
        if (free(st.x + side * d)) return Offset(st.x + side * d, y);
      }
    }
    return Offset(st.x + first * droneLaunchSide, y - Station.boothHeight); // (nowhere: over it)
  }

  /// What a quadcopter blows up on touching (besides fighters): walls, blocks and spike walls standing now,
  /// ledges, branches, wall tops and lifts (as thin as [ledgeThickness]), and the booths.
  List<Rect> droneObstacles(double floorY) {
    final h = hazards, gone = h?.goneLedges ?? const {};
    return [
      for (final b in h?.solids ?? layout.fixedSolids) b.rect(floorY),
      for (final l in [...layout.surfaces, ...?h?.platformLedges])
        if (!gone.contains(l) && l is! SolidLedge) Rect.fromLTWH(l.left, l.top(floorY), l.width, ledgeThickness),
      for (final s in all)
        if (!s.broken) s.station.rect(floorY),
    ];
  }

  /// A quadcopter flown by [r]'s user: fly (speed up, drift, hover, never lower than [Drone.hoverAbove] over what is
  /// under it), blow up on touching anything, shoot in bursts.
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
    final room = droneEdgeRoom;
    final top = layout.ceiling.isFinite ? min(floorY - layout.ceiling + room, r.takeOff.dy - Drone.height) : double.negativeInfinity;
    // Sideways (the world's edges stop it).
    r.x += (r.vx + windX) * dt;
    final left = min(room + Drone.width / 2, r.takeOff.dx), right = max(layout.width - room - Drone.width / 2, r.takeOff.dx);
    if (r.x < left || r.x > right) {
      r.x = r.x.clamp(left, right).toDouble();
      r.vx = 0;
    }
    // Up and down: never lower than [Drone.hoverAbove] over the surface under it (from where it was: a ledge it is
    // above stays under it); over a higher one it rises to its hover height at its climbing speed. The ceiling stops it.
    final ground = surfaceUnder(r.x, r.y, floorY).dy, lowest = ground - Drone.hoverAbove;
    final wasAbove = r.y <= lowest + 0.5;
    r.y += (r.vy + windY) * dt;
    if (r.y >= floorY - 0.001) {
      explodeDrone(s); // (down on the floor: pushed there, as its hover keeps it off)
      return;
    }
    if (r.y > lowest) {
      r.y = wasAbove ? lowest : max(lowest, r.y - (Drone.climbSpeed + max(0, r.vy + windY)) * dt);
      r.vy = min(0, r.vy);
    }
    r.resting = r.y >= lowest - 0.5;
    if (r.y - Drone.height < top) {
      r.y = top + Drone.height;
      r.vy = 0;
    }
    // Touching anything (a fighter but its pilot, a ledge, a lift, a wall or block, a booth, the floor): it blows up.
    final body = r.body;
    final hitsFighter = _fighters.any((f) => !identical(f, r.sender) && !f.isOut && f.state != FighterState.defeated && f.inStation == null && body.overlaps(f.body));
    if (hitsFighter || droneObstacles(floorY).any(body.overlaps)) {
      explodeDrone(s);
      return;
    }
    // Darts: one per press, at most every [Drone.shootEvery]; [quadDarts] a flight, in bursts of [quadBurst] with a
    // [quadReload] wait after each. With none left, a press only clicks.
    if (r.shootCooldown > 0) r.shootCooldown -= dt;
    if (r.reloadLeft > 0) r.reloadLeft = max(0, r.reloadLeft - dt);
    if (input.attackPressed) {
      if (r.dartsLeft <= 0) {
        onDroneEmpty?.call(r);
      } else if (r.reloadLeft <= 0 && r.shootCooldown <= 1e-9) {
        final dx = (r.facingRight ? 1 : -1) * (Drone.width / 2 + Dart.width / 2);
        shotDarts.add(Dart.shotBy(r.sender, r, r.x + dx, r.y - Drone.height / 2, right: r.facingRight));
        r
          ..shootCooldown = Drone.shootEvery
          ..dartsLeft -= 1
          ..burstFired += 1;
        if (r.burstFired >= quadBurst) {
          r.burstFired = 0;
          if (r.dartsLeft > 0) r.reloadLeft = quadReload;
        }
        onDroneShoot?.call(r);
      }
    }
  }

  /// [s]'s quadcopter blows up where it is (a grenade's blast: the match does it, see [strikeBlasts]); its pilot pops
  /// out and the booth recharges (its darts in the air fly on).
  void explodeDrone(StationState s) {
    final r = s.drone;
    if (r == null) return;
    s.drone = null;
    s.brokenDrone = r;
    strikeBlasts.add(StrikeBlast(r.body.center, r.sender, cause: KoCause.drone, radius: quadBlastRadius, boothStrikes: 1));
    onDroneCrash?.call(r);
    if (s.user != null) _finish(s);
  }

  /// How far a quadcopter's body keeps from the side walls and the top of the world: just [Drone.edgeGap] (it flies
  /// right up to them; the camera stops at the world's edge and still shows it whole). Never from where it took off.
  double get droneEdgeRoom => Drone.edgeGap;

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
