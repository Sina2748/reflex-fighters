import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'bomb.dart';
import 'dart.dart';
import 'fighter.dart';
import 'hazards.dart';
import 'pickup.dart';

// Stations (Task 6.2): small paper booths in an arena. Stand in front of one
// and hold S / Down for a moment to get in; inside, your keys drive what it
// sends out (a guided missile, a little robot, or a grenade catapult) for
// [Stations.useTime] seconds. Then you pop out and it recharges. The booth
// takes the hits meant for you while you're inside, and breaks after
// [Stations.strikesToBreak] of them. Only rules here; the game draws them.

/// A guided paper missile from a missile station. It flies at a steady
/// [speed]; left / right turn it (right: clockwise on screen). It pops on
/// anything solid, and knocks out the other fighter unless they block.
class Missile {
  Missile(this.sender, this.x, this.y, this.angle);

  // --- Tuning numbers ---
  static const double speed = 350; // pixels per second, always
  static const double turnRate = pi; // radians per second (180°) while left or right is held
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

  /// Turn ([turn]: -1 anticlockwise, 1 clockwise, 0 straight on) and fly for [dt].
  void fly(double dt, int turn) {
    angle += turn * turnRate * dt;
    x += cos(angle) * speed * dt;
    y += sin(angle) * speed * dt;
    age += dt;
  }
}

/// A small paper robot from a robot station: it walks (slower than a
/// fighter), hops, and shoots darts. One hit of anything breaks it.
class Robot {
  Robot(this.sender, this.x, this.y, {required this.facingRight});

  // --- Tuning numbers ---
  static const double width = 40;
  static const double height = Fighter.bodyHeight / 2; // half a fighter tall (60)
  static const double walkFactor = 0.7; // it walks at 70% of a fighter's speed
  static const double hopHeight = 100; // up: a small hop this high
  static final double hopSpeed = sqrt(2 * Fighter.gravity * hopHeight);
  static const double shootEvery = 0.5; // a dart at most this often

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

  /// The launcher: grenades thrown so far this use, and how far left (-) or right (+) the aim was pushed.
  int shotsFired = 0;
  double aimShift = 0;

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
  static const double useTime = 3; // seconds inside, then you're popped out...
  static const double rechargeTime = 10; // ...and it recharges this long
  static const double enterHoldTime = 0.3; // hold S / Down this long in front of it to get in
  static const int strikesToBreak = 10; // a punch, stick swing, dart or 0.25 s of running saw is one strike...
  static const int blastStrikes = 3; // ...a grenade blast three
  static const double sawStrikeEvery = Hazards.sawHitEvery;
  static const double brokenStun = 0.3; // breaking with you inside: popped out, unable to act this long
  static const double crumbleTime = 0.6; // a broken booth's scraps settle over this long (it stays crumpled)
  static const int launcherShots = 6; // the launcher throws this many grenades...
  static const double launcherEvery = 0.5; // ...one this often, from the moment you get in
  static const double aimSpeed = 700; // left / right push the launcher's aim this fast (pixels per second)
  static const List<double> launcherSpread = [0.1, 0.9, 0.35, 0.65, 0.2, 0.8]; // where its grenades go across the arena, in turn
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

  final _enterHeld = <Fighter, double>{}; // how long each fighter has held S / Down in front of a station

  // --- Callbacks (sounds and drawing) ---
  void Function(Fighter f, StationState s)? onEnter;
  void Function(Fighter f, StationState s)? onLeave;
  void Function(StationState s, bool broke)? onStrike;
  void Function(Missile m)? onMissilePop;
  void Function(Robot r)? onRobotBroken;
  void Function(Robot r)? onRobotShoot;
  void Function(Bomb b)? onLaunch;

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
        ..shotsFired = 0
        ..aimShift = 0;
      _clearOut(s);
    }
    bombs.clear();
    shotDarts.clear();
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

  /// How long [f] has held S / Down in front of a station so far (0: not).
  double enterHeldBy(Fighter f) => _enterHeld[f] ?? 0;

  /// Before the fighters move: in front of a station, S / Down gets you in
  /// (held [enterHoldTime]) instead of throwing your item away; inside, a
  /// press of S / Down gets you out early.
  void controls(double dt, List<Fighter> fighters) {
    for (final f in fighters) {
      final mine = stateOf(f);
      if (mine != null) {
        if (f.input.throwAwayPressed) _finish(mine);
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

  void _enter(Fighter f, StationState s) {
    s
      ..user = f
      ..usedFor = 0
      ..shotsFired = 0
      ..aimShift = 0;
    final right = f.facingRight;
    f.enterStation(s.station);
    final st = s.station, floorY = f.floorY;
    switch (st.kind) {
      case StationKind.missile:
        s.missile = Missile(f, st.x, st.rect(floorY).top - missileStartAbove, right ? 0 : pi); // the way you faced
      case StationKind.robot:
        final reach = Station.width / 2 + Robot.width / 2 + 4;
        double spot(bool r) => (st.x + (r ? reach : -reach)).clamp(Robot.width / 2, layout.width - Robot.width / 2);
        bool clear(double x) => !(hazards?.solids ?? layout.fixedSolids)
            .any((b) => Rect.fromLTWH(x - Robot.width / 2, st.surfaceY(floorY) - Robot.height, Robot.width, Robot.height).overlaps(b.rect(floorY)));
        final side = clear(spot(right)) || !clear(spot(!right)) ? right : !right;
        s.robot = Robot(f, spot(side), st.surfaceY(floorY), facingRight: side);
      case StationKind.launcher:
        break; // its first grenade goes this frame (see [update])
    }
    onEnter?.call(f, s);
  }

  /// [f]'s use of [s] is over (time up, S / Down, or the booth broke: then [stun]):
  /// they pop out, what it sent out is gone (a launcher's grenades in the air fly on), and it recharges.
  void _finish(StationState s, {double stun = 0}) {
    final f = s.user;
    if (f == null) return;
    s.user = null;
    f.leaveStation(stun: stun);
    s.rechargeLeft = s.broken ? 0 : rechargeTime;
    popMissile(s); // (with a puff)
    breakRobot(s);
    _clearOut(s);
    onLeave?.call(f, s);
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
      if (s.rechargeLeft > 0) s.rechargeLeft = max(0, s.rechargeLeft - dt);
      if (h != null && s.supports.isNotEmpty && s.supports.every(h.goneLedges.contains)) {
        breakStation(s); // the floor block under it broke
        continue;
      }
      final u = s.user;
      if (u == null) continue;
      final input = u.input;
      final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
      switch (s.station.kind) {
        case StationKind.missile:
          final m = s.missile;
          if (m != null) {
            m.fly(dt, dir);
            if (_missileHitsWorld(m)) popMissile(s);
          }
        case StationKind.robot:
          final r = s.robot;
          if (r != null) _driveRobot(s, r, dt);
        case StationKind.launcher:
          s.aimShift = (s.aimShift + dir * aimSpeed * dt).clamp(-layout.width, layout.width).toDouble();
          while (s.shotsFired < launcherShots && s.usedFor >= s.shotsFired * launcherEvery - 1e-9) {
            final b = launchFor(s, s.shotsFired);
            s.shotsFired++;
            bombs.add(b);
            onLaunch?.call(b);
          }
      }
      s.usedFor += dt;
      if (s.usedFor >= useTime - 1e-9) _finish(s);
    }
  }

  /// Where the launcher [s]'s grenade number [i] is aimed (across the arena, pushed by left / right).
  double launcherTarget(StationState s, int i) {
    final lo = layout.minX, hi = layout.maxX;
    return (lo + launcherSpread[i % launcherSpread.length] * (hi - lo) + s.aimShift).clamp(lo, hi).toDouble();
  }

  /// The launcher [s]'s grenade number [i], leaving the top of its booth on
  /// an arc that comes down on the floor at its target (see [launcherTarget]),
  /// unless something is in the way (a ledge, a wall). Longer throws fly a little longer.
  Bomb launchFor(StationState s, int i) {
    final u = s.user!;
    final st = s.station, floorY = u.floorY;
    final x0 = st.x, y0 = st.rect(floorY).top - BombPickup.size;
    final dx = launcherTarget(s, i) - x0;
    final t = (0.8 + dx.abs() / 2500).clamp(0.8, 1.5);
    final dy = floorY - BombPickup.size / 2 - y0;
    return Bomb.launched(u, x0, y0, dx / t, (dy - Bomb.gravity * t * t / 2) / t);
  }

  /// Does [m] touch something solid: the world's edges, the floor, a wall or
  /// screen (a paper or brick wall or floor block takes a hit), a tree, a
  /// spike wall, or a ledge (any side)?
  bool _missileHitsWorld(Missile m) {
    final floorY = m.sender.floorY, r = Missile.radius;
    if (m.x - r <= 0 || m.x + r >= layout.width || m.y + r >= floorY || m.y - r <= floorY - layout.ceiling) return true;
    final box = m.box;
    final h = hazards;
    for (final b in m.sender.projectileSolids) {
      if (!box.overlaps(b.rect(floorY))) continue;
      if (h != null && (b is SolidLedge || layout.walls.contains(b))) h.hit(b); // (1 hit: paper breaks, brick cracks, cement shrugs)
      return true;
    }
    final gone = h?.brokenBlocks ?? const {};
    for (final l in [...layout.ledges, ...?h?.platformLedges]) {
      if (l is SolidLedge || gone.contains(l)) continue; // (floor blocks: above)
      if (box.overlaps(Rect.fromLTWH(l.left, l.top(floorY), l.width, ledgeThickness))) return true;
    }
    return false;
  }

  /// [s]'s missile pops (a small puff, no blast).
  void popMissile(StationState s) {
    final m = s.missile;
    if (m == null) return;
    s.missile = null;
    onMissilePop?.call(m);
  }

  /// [s]'s robot breaks.
  void breakRobot(StationState s) {
    final r = s.robot;
    if (r == null) return;
    s.robot = null;
    s.brokenRobot = r;
    onRobotBroken?.call(r);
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
    if (input.attackPressed && r.shootCooldown <= 0) {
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

  /// [s] breaks: it crumples (until the next round); anyone inside pops out, unable to act for [brokenStun].
  void breakStation(StationState s) {
    if (s.broken) return;
    s
      ..brokenAge = 0
      ..sawTouch = null
      ..strikes = strikesToBreak;
    _finish(s, stun: brokenStun);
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
