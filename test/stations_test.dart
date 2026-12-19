import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_builder.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/follow_camera.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/stations.dart';

// Tasks 6.2 and 6.4: stations (guided missile, robot, launcher).

const dt = 1 / 60;
const floor = 1230.0; // an arena 1350 high: its floor
const width = 2400.0;

Arena arenaOf(List<Piece> pieces) => Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
      ...pieces,
      if (!pieces.any((p) => p.kind == Pieces.p1)) Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
      if (!pieces.any((p) => p.kind == Pieces.p2)) Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
    ]);

ArenaLayout layoutOf(List<Piece> pieces) => arenaOf(pieces).layout;

Piece station(PieceKind kind, double x, {double height = 0}) => Piece(kind, {'x': x, 'height': height});
Piece wall(double x, String material) => Piece(Pieces.wall, {'x': x, 'material': material});

Fighter make(ArenaLayout layout, double x, {bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor), arena: layout);

/// A 2 PLAYERS match in [layout], fighters at [x1] and [x2], skipped to "FIGHT!", nothing dropping.
MatchController fight(ArenaLayout layout, double x1, double x2) {
  final m = MatchController(make(layout, x1), make(layout, x2, facingRight: false), random: Random(1))..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    m.update(dt);
  }
}

/// [f] holds S / Down for [seconds] (in the match [m]).
void holdDown(MatchController m, Fighter f, double seconds) {
  run(m, seconds, each: () => f.input.down = true);
  f.input.down = false;
}

/// p1 gets into the (only) station at its feet.
StationState getIn(MatchController m) {
  holdDown(m, m.p1, Stations.enterHoldTime + 2 * dt);
  final s = m.stations.stateOf(m.p1);
  expect(s, isNotNull, reason: 'p1 should be inside');
  return s!;
}

/// p1 gets into the (only) missile station at its feet and launches a missile (a press of attack).
StationState getInAndLaunch(MatchController m) {
  final s = getIn(m);
  m.p1.input.attackPressed = true;
  run(m, dt);
  expect(s.missile, isNotNull, reason: 'a missile should be up');
  return s;
}

/// Punch [times] times with [f], waiting for each punch to finish.
void punch(MatchController m, Fighter f, int times) {
  for (var i = 0; i < times; i++) {
    f.input.attackPressed = true;
    run(m, 0.6);
  }
}

void main() {
  // (Grenades land exactly where they are aimed here, as before Task 9.0: the spread has its own tests, grenade_zone_test.dart.)
  setUp(() => Bomb.grenadeSpreadOn = false);
  tearDown(() => Bomb.grenadeSpreadOn = true);

  group('getting in and out', () {
    test('hold S / Down 0.2 s in front of a station: in; let go sooner: still out', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2100);
      holdDown(m, m.p1, Stations.enterHoldTime - 3 * dt);
      expect(m.p1.inStation, isNull);
      run(m, dt);
      expect(m.stations.enterHeldBy(m.p1), 0); // (letting go starts the count again)
      final s = getIn(m);
      expect((m.p1.inStation, s.user), (s.station, m.p1));
      expect(Stations.enterHoldTime, 0.2);
    });

    test('at a station S / Down never throws your item away (it stays in the hand, unused, inside too)', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      m.p1.pickUpStick();
      m.p1.input
        ..throwAwayPressed = true
        ..down = true;
      run(m, dt);
      expect(m.p1.holdsStick, isTrue);
      getIn(m);
      expect(m.p1.holdsStick, isTrue);
      expect(m.p1.stickUses, Fighter.stickUsesPerPickup);
      // ...and away from a station it throws it away as before.
      final m2 = fight(layoutOf([station(Pieces.quadcopter, 600)]), 900, 2100);
      m2.p1
        ..pickUpStick()
        ..input.throwAwayPressed = true;
      run(m2, dt);
      expect(m2.p1.holdsStick, isFalse);
    });

    test('inside the missile or launcher station S / Down steers (it doesn\'t get you out)', () {
      for (final kind in [Pieces.missile, Pieces.launcher]) {
        final m = fight(layoutOf([station(kind, 600)]), 600, 2100);
        final s = getIn(m);
        m.p1.input
          ..throwAwayPressed = true
          ..down = true;
        run(m, 0.3);
        expect(s.user, m.p1, reason: kind.id);
      }
    });

    test('inside: no moving; in the quadcopter station S / Down flies it down (it doesn\'t get you out)', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final s = getIn(m);
      m.p1.input.right = true;
      run(m, 0.5);
      expect(m.p1.position.x, 600);
      m.p1.input.right = false;
      run(m, 1);
      final y = s.drone!.y;
      m.p1.input
        ..throwAwayPressed = true
        ..down = true;
      run(m, 0.2);
      expect((m.p1.inStation, s.user), (s.station, m.p1));
      expect(s.drone!.y, greaterThan(y)); // down
    });

    test('20 s of use, then popped out; 10 s of recharging, when nobody can get in; then ready again', () {
      final m = fight(layoutOf([station(Pieces.launcher, 600)]), 600, 2100);
      final s = getIn(m);
      var t = s.usedFor; // (already used a frame or two)
      while (m.p1.inStation != null && t < 22) {
        run(m, dt);
        t += dt;
      }
      expect(t, closeTo(Stations.useTime, 2 * dt));
      expect(s.rechargeLeft, greaterThan(Stations.rechargeTime - 3 * dt));
      run(m, 0.5); // (landed from the pop)
      m.p1.position.x = 600;
      holdDown(m, m.p1, 1);
      expect(m.p1.inStation, isNull, reason: 'it is recharging');
      run(m, Stations.rechargeTime);
      expect(s.ready, isTrue);
      getIn(m);
      expect((Stations.useTime, Stations.rechargeTime), (20, 10));
    });

    test('one fighter at a time', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 620);
      final s = getIn(m);
      m.p2.position.x = 600;
      holdDown(m, m.p2, 1);
      expect((s.user, m.p2.inStation), (m.p1, null));
    });

    test('not from the air, nor from a ledge above it', () {
      final m = fight(
          layoutOf([station(Pieces.missile, 600), Piece(Pieces.ledge, {'x': 600.0, 'height': 150.0, 'width': 240.0})]), 600, 2100);
      m.p1.position.y = floor - 150; // on the ledge over it
      holdDown(m, m.p1, 1);
      expect(m.p1.inStation, isNull);
    });
  });

  group('strikes and breaking', () {
    test('punches and stick swings on someone inside hit the station instead (they are safe)', () {
      final m = fight(layoutOf([station(Pieces.launcher, 600)]), 600, 2100);
      final s = getIn(m);
      m.p2.position.x = 600 + Fighter.bodyWidth + 20;
      punch(m, m.p2, 2);
      m.p2.pickUpStick();
      punch(m, m.p2, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      expect(s.strikes, 3);
    });

    test('7 strikes break it (a grenade blast is 3); whoever is inside is knocked out ("booth"); broken until the next round', () {
      final m = fight(layoutOf([station(Pieces.launcher, 600)]), 600, 2100);
      final s = getIn(m);
      m.bomb = Bomb.droppedAt(m.p2, 600, floor - 10);
      run(m, dt);
      expect(s.strikes, Stations.blastStrikes);
      expect(m.p1.state, isNot(FighterState.defeated)); // (inside, the booth takes the blast)
      m.bomb = Bomb.droppedAt(m.p2, 600, floor - 10);
      run(m, dt);
      m.p2.position.x = 600 + Fighter.bodyWidth + 20;
      expect(s.strikes, Stations.strikesToBreak - 1); // (6 of 7)
      expect((s.broken, m.p1.inStation), (false, s.station));
      m.p2.input.attackPressed = true;
      var t = 0.0;
      while (!s.broken && t < 1) {
        run(m, dt);
        t += dt;
      }
      expect(s.broken, isTrue);
      expect(m.p1.inStation, isNull);
      expect((m.p1.state, m.p1.koCause), (FighterState.defeated, KoCause.booth));
      m.stations.startRound();
      expect((s.broken, s.strikes, s.ready), (false, 0, true));
      expect((Stations.strikesToBreak, Stations.blastStrikes), (7, 3));
    });

    test('a dart at someone inside is a strike on the station; an empty booth lets darts through', () {
      final m = fight(layoutOf([station(Pieces.missile, 1000)]), 1000, 1400);
      final s = getIn(m);
      m.p2
        ..pickUpDarts()
        ..input.attackPressed = true;
      run(m, 1);
      expect(s.strikes, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      // Empty: a dart flies past it at the other fighter.
      final m2 = fight(layoutOf([station(Pieces.missile, 900)]), 700, 1100);
      m2.p2
        ..pickUpDarts()
        ..input.attackPressed = true;
      run(m2, 1);
      expect(m2.p1.koCause, KoCause.dart);
      expect(m2.stations.all.single.strikes, 0);
    });

    test('a running chainsaw on someone inside: a strike every 0.25 s on the booth, never a KO', () {
      final m = fight(layoutOf([station(Pieces.launcher, 600)]), 600, 2100);
      final s = getIn(m);
      m.p2
        ..position.x = 600 + Fighter.bodyWidth / 2 + Station.width / 2
        ..facingRight = false
        ..pickUpSaw()
        ..input.attack = true;
      run(m, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      expect(s.strikes, inInclusiveRange(3, 5));
    });

    test('a punch that misses but touches an empty booth is a strike on it', () {
      final m = fight(layoutOf([station(Pieces.missile, 700)]), 600, 2100);
      punch(m, m.p1, 2);
      expect(m.stations.all.single.strikes, 2);
    });

    test('a station on a floor block breaks when the block breaks, and whoever is inside is knocked out ("booth")', () {
      final m = fight(
          layoutOf([station(Pieces.launcher, 600, height: 150), Piece(Pieces.floor, {'x': 600.0, 'height': 150.0, 'material': 'paper'})]),
          300,
          2100);
      final s = m.stations.all.single;
      m.p1.position.setValues(600, floor - 150);
      run(m, 0.1);
      getIn(m);
      m.hazards.hit(m.p1.arena.blocks.single);
      run(m, dt);
      expect(s.broken, isTrue);
      expect(m.p1.koCause, KoCause.booth);
    });
  });

  group('missile station', () {
    test('no missile until you press attack; then one, from the booth\'s top, the way you faced; the booth shows ready', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2300);
      final s = getIn(m);
      run(m, 2);
      expect(s.missile, isNull);
      expect(m.stations.missiles, isEmpty);
      expect(s.missileReady, isTrue);
      m.p1.input.attackPressed = true;
      run(m, dt);
      final missile = s.missile!;
      expect(s.missileReady, isFalse);
      expect(missile.angle, 0); // p1 faced right
      expect(missile.y, lessThan(s.station.rect(floor).top));
      // Only one in the air: pressing again does nothing.
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(m.stations.missiles, [missile]);
    });

    test('it flies at a steady 350 px/s, straight on with nothing held (assist off)', () {
      Stations.missileAssist = 0;
      addTearDown(() => Stations.missileAssist = 0.25);
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2300);
      final s = getInAndLaunch(m);
      final missile = s.missile!;
      final x0 = missile.x, y0 = missile.y;
      run(m, 0.3);
      expect(missile.x - x0, closeTo(Missile.speed * 0.3, 4));
      expect(missile.y, y0);
      expect(missile.velocity.distance, closeTo(Missile.speed, 1e-6));
      expect((Missile.speed, Missile.turnRate, Missile.blastRadius), (350, pi, 150));
    });

    test('point it where you want it to go: holding Up turns it till it flies straight up, then it keeps flying up', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2300);
      final s = getInAndLaunch(m);
      final missile = s.missile!..y = floor - 250; // (room to climb without reaching the top of the world)
      m.p1.input.up = true;
      run(m, 0.25);
      expect(missile.angle, closeTo(-pi / 4, 0.05)); // turning up at 180° a second (from heading right)...
      run(m, 0.35);
      expect(missile.angle, closeTo(-pi / 2, 1e-9)); // ...till it points up: no further
      final x = missile.x;
      run(m, 0.3);
      expect(missile.angle, closeTo(-pi / 2, 1e-9));
      expect(missile.x, closeTo(x, 1e-6)); // flying straight up
      // Up + Right: the diagonal (45° away: 0.25 s).
      m.p1.input.right = true;
      run(m, 0.3);
      expect(s.missile, same(missile));
      expect(missile.angle, closeTo(-pi / 4, 1e-9));
    });

    test('Left from heading up-right turns it the short way round (over the top) to head left', () {
      final mi = Missile(make(ArenaLayout.empty, 600), 1000, 500, -pi / 4);
      var passedUp = false;
      for (var t = 0.0; t < 1; t += dt) {
        mi.fly(dt, towards: pi);
        if ((mi.angle + pi / 2).abs() < 0.06) passedUp = true;
      }
      expect(cos(mi.angle), closeTo(-1, 1e-6)); // heading left
      expect(passedUp, isTrue); // the short way: anticlockwise through straight up, not round underneath
      // (135° at 180° a second: 0.75 s)
      final m2 = Missile(make(ArenaLayout.empty, 600), 1000, 500, -pi / 4);
      for (var i = 0; i < 40; i++) { // 0.67 s: 120° of the 135°
        m2.fly(dt, towards: pi);
      }
      expect(cos(m2.angle), greaterThan(-0.999)); // not there yet just before
    });

    test('a stick points it any way (not just 8)', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2300);
      final s = getInAndLaunch(m);
      final missile = s.missile!..y = floor - 900;
      final want = atan2(-1.0, 3.0); // a shallow climb to the right
      run(m, 0.6, each: () => m.p1.input.stick = Offset(cos(want), sin(want)));
      expect(missile.angle, closeTo(want, 1e-9));
    });

    test('with nothing held it curves gently towards the other fighter (a quarter of the turn rate); assist off: straight', () {
      expect(Stations.missileAssist, 0.25);
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 1700);
      final s = getInAndLaunch(m);
      final missile = s.missile!..y = floor - 700; // (they are well below it: it has a long way to turn)
      final a0 = missile.angle;
      run(m, 0.2);
      expect(missile.angle - a0, closeTo(Missile.turnRate * Stations.missileAssist * 0.2, 0.02)); // down towards them (clockwise)
      // Holding a direction overrides it.
      missile.angle = 0;
      m.p1.input.up = true;
      run(m, 0.1);
      expect(missile.angle, lessThan(0));
      m.p1.input.up = false;

      Stations.missileAssist = 0;
      addTearDown(() => Stations.missileAssist = 0.25);
      final m2 = fight(layoutOf([station(Pieces.missile, 600)]), 600, 1700);
      final s2 = getInAndLaunch(m2);
      run(m2, 0.3);
      expect(s2.missile!.angle, 0); // straight on
    });

    test('touching the other fighter it explodes and knocks them out ("missile"): a shield doesn\'t stop it', () {
      for (final blocking in [false, true]) {
        final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 1000);
        m.p2.input.block = blocking;
        final s = getInAndLaunch(m);
        s.missile!.y = m.p2.body.center.dy; // (level with their chest)
        run(m, 1.5, each: () => m.p2.input.block = blocking);
        expect(m.p2.koCause, KoCause.missile, reason: 'blocking $blocking');
        expect(m.p1.state, isNot(FighterState.defeated));
      }
    });

    test('it explodes on a wall, a ledge, the floor, a booth or the edge: a 150 px blast that knocks out the other fighter but not its sender', () {
      expect(Missile.blastRadius, 150);
      expect(Missile.blastRadius, greaterThan(Bomb.blastRadius));
      // Into the floor, 140 px from the other fighter's body: caught.
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 1300);
      final s = getInAndLaunch(m);
      var blasts = 0;
      m.stations.onMissileBlast = (_) => blasts++;
      s.missile!
        ..x = 1300 - Fighter.bodyWidth / 2 - 140
        ..y = floor - 20
        ..angle = pi / 2;
      run(m, 0.2);
      expect(blasts, 1);
      expect(m.p2.koCause, KoCause.missile);
      // 160 px away: safe.
      final m2 = fight(layoutOf([station(Pieces.missile, 600)]), 600, 1300);
      final s2 = getInAndLaunch(m2);
      s2.missile!
        ..x = 1300 - Fighter.bodyWidth / 2 - 160
        ..y = floor - 20
        ..angle = pi / 2;
      run(m2, 0.2);
      expect(m2.p2.state, isNot(FighterState.defeated));
      // Steered back into its own sender's booth area: it doesn't explode on its own booth, and its blast never hurts them.
      final m3 = fight(layoutOf([station(Pieces.missile, 600), Piece(Pieces.ledge, {'x': 900.0, 'height': 110.0, 'width': 240.0})]), 600, 2100);
      getInAndLaunch(m3);
      var blasts3 = 0;
      m3.stations.onMissileBlast = (_) => blasts3++;
      run(m3, 1.5);
      expect(blasts3, greaterThan(0)); // (it hit the ledge)
      expect(m3.p1.state, isNot(FighterState.defeated));
      // Another booth in the way: it explodes on it (3 strikes).
      final m4 = fight(layoutOf([station(Pieces.missile, 600), station(Pieces.quadcopter, 1000)]), 600, 2100);
      getInAndLaunch(m4).missile!.y = floor - Station.boothHeight / 2; // (level with the other booth)
      run(m4, 1.5);
      expect(m4.stations.all[1].strikes, Stations.blastStrikes);
    });

    test('its blast is 3 hits on a paper or brick wall or floor block (it breaks them), 3 strikes on booths (its own too)', () {
      for (final material in ['paper', 'brick', 'cement']) {
        final l = layoutOf([station(Pieces.missile, 600), wall(900, material)]);
        final m = fight(l, 600, 2100);
        final s = getInAndLaunch(m);
        run(m, 1.2);
        expect(m.hazards.isStanding(l.walls.single), material == 'cement', reason: material);
        expect(s.strikes, 0, reason: material); // (300 px away: its own booth is out of the blast)
      }
      expect(Stations.missileBlastHits, 3);
      // Exploding right by its own booth: 3 strikes on it.
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2100);
      final s = getInAndLaunch(m);
      s.missile!.angle = pi / 2; // straight down
      run(m, 0.5);
      expect(s.strikes, Stations.blastStrikes);
      expect(m.p1.state, isNot(FighterState.defeated)); // (inside: safe, the booth took it)
    });

    test('after it explodes, the next one launches with another press of attack, but not sooner than 1 s after the blast', () {
      final m = fight(layoutOf([station(Pieces.missile, 1200)]), 1200, 2300);
      final s = getInAndLaunch(m);
      s.missile!.angle = pi / 2;
      var t = 0.0;
      while (s.missile != null && t < 1) {
        run(m, dt);
        t += dt;
      }
      expect(s.missile, isNull);
      expect(s.missileReady, isFalse);
      run(m, Stations.missileRelaunch - 3 * dt, each: () => m.p1.input.attackPressed = true); // pressing too soon: nothing
      expect(s.missile, isNull);
      run(m, 3 * dt);
      expect(s.missile, isNull, reason: 'none by itself');
      expect(s.missileReady, isTrue);
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(s.missile, isNotNull);
      expect(Stations.missileRelaunch, 1);
      m.p1.input.down = true; // round and round in circles
      run(m, Stations.useTime);
      expect(s.missile, isNull);
      expect(m.stations.missiles, isEmpty);
      expect(m.p1.inStation, isNull);
    });
  });

  group('quadcopter station', () {
    /// p1 gets in and holds [keys] for [seconds] (then lets go).
    void hold(MatchController m, double seconds, {bool up = false, bool down = false, bool left = false, bool right = false}) {
      m.p1.input.down = false;
      run(m, dt); // (S / Down from getting in let go: it steers from now on)
      run(m, seconds, each: () {
        m.p1.input
          ..up = up
          ..down = down
          ..left = left
          ..right = right;
      });
      m.p1.input
        ..up = false
        ..down = false
        ..left = false
        ..right = false;
    }

    test('it takes off from the top of the booth; Up rises, Down goes down, nothing held: it hovers there (no gravity)', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final s = getIn(m);
      final r = s.drone!;
      expect(r.x, 600);
      expect(r.y, closeTo(floor - Station.boothHeight - Drone.takeOffAbove, 1e-9));
      final y0 = r.y;
      hold(m, 0.5, up: true);
      expect(r.y, lessThan(y0 - Drone.climbSpeed * 0.3)); // up
      run(m, 0.5); // (drifting to a stop)
      final hover = r.y;
      run(m, 2);
      expect(r.y, closeTo(hover, 1)); // hovers: within 1 px over 2 s
      hold(m, 0.5, down: true);
      expect(r.y, greaterThan(hover + Drone.climbSpeed * 0.3)); // down
      expect((Drone.climbSpeed, Drone.flySpeed), (300, Fighter.walkSpeed));
    });

    test('Left / Right fly it sideways at about a fighter\'s speed (speeding up, then drifting to a stop), facing that way; diagonals work', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final s = getIn(m);
      final r = s.drone!;
      final x0 = r.x;
      hold(m, 1, right: true);
      expect(r.vx, closeTo(Drone.flySpeed, 1e-9)); // full speed
      expect(r.x - x0, closeTo(Drone.flySpeed * 1 - Drone.flySpeed * Drone.flySpeed / (2 * Drone.accel), 10)); // (the speeding up)
      expect(r.facingRight, isTrue);
      expect(r.tilt, greaterThan(0)); // leaning into it
      final x1 = r.x;
      run(m, 1);
      expect(r.vx, 0);
      expect(r.x - x1, inInclusiveRange(10, Drone.flySpeed * Drone.flySpeed / Drone.drag)); // it drifted on a bit
      hold(m, 0.3, left: true);
      expect(r.facingRight, isFalse);
      run(m, 1);
      final (x2, y2) = (r.x, r.y);
      hold(m, 0.6, up: true, right: true); // diagonal
      expect(r.x, greaterThan(x2 + 100));
      expect(r.y, lessThan(y2 - 80));
    });

    test('it can\'t fly through a wall, a floor block, a tree trunk or a booth; it stops a little in from the ceiling and the world\'s edges', () {
      // A cement wall to its right.
      var m = fight(layoutOf([station(Pieces.quadcopter, 600), wall(800, 'cement')]), 600, 2100);
      var r = getIn(m).drone!;
      hold(m, 1.5, right: true);
      expect(r.body.right, closeTo(800 - ArenaLayout.wallWidth / 2, 0.01));
      expect(r.vx, 0); // stopped, no bounce
      // A floor block from the side.
      m = fight(layoutOf([station(Pieces.quadcopter, 600), Piece(Pieces.floor, {'x': 900.0, 'height': 100.0, 'material': 'cement'})]), 600, 2100);
      r = getIn(m).drone!;
      hold(m, 0.25, right: true); // (off its own booth's roof)
      run(m, 0.4);
      hold(m, 0.12, down: true); // (down to the block's height)
      run(m, 0.5);
      expect(r.body.bottom, greaterThan(floor - 100));
      expect(r.body.top, lessThan(floor - 100 + SolidLedge.thickness));
      hold(m, 1.5, right: true);
      expect(r.body.right, closeTo(900 - SolidLedge.blockWidth / 2, 0.01));
      // A tree trunk.
      m = fight(layoutOf([station(Pieces.quadcopter, 600), Piece(Pieces.tree, {'x': 900.0, 'flip': true})]), 600, 2100);
      r = getIn(m).drone!;
      hold(m, 1.5, right: true);
      expect(r.body.right, closeTo(900 - Tree.trunkWidth / 2, 0.01));
      // Another booth, from the side, and down onto its roof.
      m = fight(layoutOf([station(Pieces.quadcopter, 600), station(Pieces.missile, 900)]), 600, 2100);
      r = getIn(m).drone!;
      hold(m, 0.2, right: true); // (off its own booth's roof)
      run(m, 0.4);
      hold(m, 0.12, down: true);
      run(m, 0.5);
      hold(m, 1.5, right: true);
      expect(r.body.right, closeTo(900 - Station.width / 2, 0.01));
      hold(m, 0.5, up: true);
      hold(m, 0.15, right: true);
      hold(m, 1.5, down: true);
      expect((r.y, r.resting), (floor - Station.boothHeight, true));
      // The ceiling and the edges: it keeps [Stations.droneEdgeRoom] from them (so the camera can show room round it).
      m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      r = getIn(m).drone!;
      final room = m.stations.droneEdgeRoom;
      expect(room, closeTo(FollowCamera.extraRoom / FollowCamera.lowestZoomFor(width, 1350) + Drone.edgeSlack, 1e-9)); // (170 px here)
      hold(m, 6, up: true);
      expect(r.body.top, closeTo(floor - m.p1.arena.ceiling + room, 0.01));
      hold(m, 3, left: true);
      expect(r.body.left, closeTo(room, 0.01));
      hold(m, 7, right: true);
      expect(r.body.right, closeTo(width - room, 0.01));
    });

    test('the Mall: from its booth high up near the top of the world down to Ember on the floor and a KO, in under 5 s', () {
      final arena = Arenas.all.firstWhere((a) => a.id == 'mall');
      Fighter mk(double x, bool right) =>
          Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, arena.floorY), arena: arena.layout);
      final m = MatchController(mk(1090, true), mk(1550, false), random: Random(1))
        ..setArena(arena)
        ..start(GameMode.twoPlayer);
      run(m, MatchController.countdownTime + dt);
      m.items.clear();
      expect(m.stations.labEnter(m.p1, StationKind.quadcopter), isTrue);
      final r = m.stations.drones.single;
      expect(arena.floorY - r.y, greaterThan(1100)); // (up there, by the top of the world)
      var t = 0.0;
      void fly(double seconds, {bool right = false, bool down = false}) {
        for (var k = 0.0; k < seconds - 1e-9; k += dt) {
          m.p1.input
            ..right = right
            ..down = down;
          m.update(dt);
          t += dt;
        }
      }

      fly(dt);
      fly(0.35, right: true); // off the booth's roof...
      fly(2.1, right: true, down: true); // ...down and across, through the ledges and lifts...
      fly(1.7, down: true); // ...down beside Ember
      m.p1.input.attackPressed = true;
      fly(0.5);
      expect(m.p2.koCause, KoCause.drone);
      expect(t, lessThan(5));
    });

    test('it flies through thin ledges, branches and lifts, up and down (like a fighter jumping up through a ledge)', () {
      final m = fight(
          layoutOf([
            station(Pieces.quadcopter, 600),
            Piece(Pieces.ledge, {'x': 600.0, 'height': 300.0, 'width': 240.0}),
            Piece(Pieces.tree, {'x': 1200.0, 'flip': false}),
            Piece(Pieces.liftV, {'x': 1700.0, 'from': 250.0, 'to': 260.0, 'width': 200.0, 'speed': 10.0}),
          ]),
          600,
          2300);
      final r = getIn(m).drone!;
      final tree = m.p1.arena.trees.single;
      for (final (what, x, h) in [('ledge', 600.0, 300.0), ('branch', tree.branches.first.centreX, tree.branches.first.height), ('lift', 1700.0, 250.0)]) {
        r
          ..x = x
          ..y = floor - h + 60 // under it
          ..vx = 0
          ..vy = 0;
        hold(m, 1, up: true);
        expect(r.body.bottom, lessThan(floor - h - 20), reason: '$what: up through it');
        hold(m, 1.5, down: true);
        expect(r.body.top, greaterThan(floor - h + 20), reason: '$what: down through it');
      }
    });

    test('one dart per press of attack, at most one every 0.15 s, the way it faces; a hit is a KO ("drone"); darts can be blocked', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2300);
      getIn(m);
      var shots = 0;
      m.stations.onDroneShoot = (_) => shots++;
      run(m, 0.5, each: () => m.p1.input.attackPressed = true); // pressed every frame: one each 0.15 s
      expect(shots, 4); // at 0, 0.15, 0.3 and 0.45 s
      shots = 0;
      m.p1.input.attack = true; // held, not pressed
      run(m, 0.5);
      expect(shots, 0);
      m.p1.input.attack = false;
      expect(Drone.shootEvery, 0.15);
      // Flown down to chest height: a KO, or blocked.
      for (final block in [false, true]) {
        final m2 = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 1000);
        m2.p2.input.block = block;
        final r = getIn(m2).drone!;
        hold(m2, 0.25, down: true);
        run(m2, 0.3);
        expect(r.y - Drone.height / 2, inInclusiveRange(m2.p2.body.top, m2.p2.body.bottom));
        m2.p1.input.attackPressed = true;
        run(m2, dt);
        expect(m2.darts.single.goingRight, isTrue);
        run(m2, 1);
        expect(m2.p2.koCause, block ? isNull : KoCause.drone);
      }
    });

    test('one punch breaks it when it is low; flying high, a fighter on the floor can\'t punch it; a dart breaks it; then its pilot pops out', () {
      // Low (down at P2's chest), right in front of P2: one punch.
      var m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      var s = getIn(m);
      var r = s.drone!;
      hold(m, 0.25, right: true); // (off its own booth's roof)
      run(m, 0.4);
      hold(m, 0.15, down: true);
      run(m, 0.5);
      m.p2.position.x = r.x + Fighter.bodyWidth / 2 + Drone.width / 2 + 10;
      m.p2.facingRight = false;
      run(m, dt);
      punch(m, m.p2, 1);
      expect(s.drone, isNull);
      expect(s.strikes, 0); // (the quadcopter took it, not the booth)
      expect((s.user, m.p1.inStation), (null, null));
      expect(m.p1.state, isNot(FighterState.defeated));
      expect(s.rechargeLeft, greaterThan(Stations.rechargeTime - 1));
      // High over P2's head: the punch can't reach it.
      m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      s = getIn(m);
      r = s.drone!;
      m.p2.position.x = r.x + Fighter.bodyWidth / 2 + Drone.width / 2 + 10;
      m.p2.facingRight = false;
      run(m, dt);
      expect(r.body.bottom, lessThan(m.p2.position.y - Fighter.bodyHeight * 0.75)); // (over the fist)
      punch(m, m.p2, 2);
      expect(s.drone, r);
      // A dart breaks it.
      m.p2.facingRight = true;
      m.darts.add(Dart.thrownBy(m.p2));
      r
        ..x = m.p2.position.x + 200
        ..y = m.p2.position.y - Fighter.bodyHeight * 0.625 + Drone.height / 2;
      run(m, 0.5);
      expect(s.drone, isNull);
      expect(m.p1.inStation, isNull);
    });

    test('the sea, lava, tacks and spikes break it (and its pilot pops out)', () {
      for (final hazard in [
        Piece(Pieces.sea, {'from': 700.0, 'to': 1000.0}),
        Piece(Pieces.lava, {'from': 700.0, 'to': 1000.0}),
        Piece(Pieces.pit, {'x': 850.0, 'width': 150.0}),
        Piece(Pieces.spikes, {'x': 760.0}),
      ]) {
        final m = fight(layoutOf([station(Pieces.quadcopter, 600), hazard]), 600, 2100);
        final s = getIn(m);
        hold(m, 0.65, right: true);
        hold(m, 1.5, down: true);
        expect(s.drone, isNull, reason: hazard.kind.id);
        expect(m.p1.inStation, isNull, reason: hazard.kind.id);
      }
    });

    test('when the 20 s are up it is gone (its darts too) and its pilot pops out', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final s = getIn(m);
      final r = s.drone!;
      run(m, Stations.useTime - 0.5);
      expect(m.p1.inStation, isNotNull);
      run(m, 0.6, each: () => m.p1.input.attackPressed = true);
      expect(m.p1.inStation, isNull);
      expect(m.stations.drones, isEmpty);
      expect(r.gone, isTrue);
      expect(m.darts.where((d) => d.drone == r), isEmpty);
    });
  });

  group('launcher station', () {
    test('one grenade per press of attack, at most one every 0.3 s; nothing without pressing', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      final s = getIn(m);
      var launched = 0;
      m.stations.onLaunch = (_) => launched++;
      run(m, 1);
      expect(launched, 0);
      run(m, 1, each: () => m.p1.input.attackPressed = true); // pressed every frame: one each 0.3 s
      expect(launched, 4); // at 0, 0.3, 0.6 and 0.9 s
      expect(s.shotsFired, 4);
      expect(Stations.launcherEvery, 0.3);
    });

    test('the target starts on the other fighter\'s feet and moves any way with the keys at 900 px/s (up and down too); the cross sits on the surface under it', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200), Piece(Pieces.ledge, {'x': 1700.0, 'height': 300.0, 'width': 240.0})]), 1200, 1900);
      final s = getIn(m);
      expect((s.targetX, s.targetY), (1900, floor)); // on their feet
      expect(m.stations.launcherSpot(s), const Offset(1900, floor));
      expect(s.facingRight, isTrue);
      m.p1.input.up = true; // W: up
      run(m, 0.1);
      expect(floor - s.targetY, closeTo(Stations.launcherTargetSpeed * 0.1, 15));
      expect(m.stations.launcherSpot(s), Offset(s.targetX, floor)); // up in the air: it drops onto the floor under it
      m.p1.input
        ..up = false
        ..left = true; // A: over the ledge (1580-1820), still under its top
      run(m, 0.2);
      expect(s.targetX, inInclusiveRange(1600, 1800));
      expect(m.stations.launcherSpot(s).dy, floor); // (under the ledge: the floor)
      m.p1.input
        ..left = false
        ..up = true;
      run(m, 0.3); // up past the ledge's top: now it drops onto the ledge
      expect(s.targetY, lessThan(floor - 300));
      expect(m.stations.launcherSpot(s), Offset(s.targetX, floor - 300));
      m.p1.input
        ..up = false
        ..attackPressed = true;
      Bomb? b;
      m.stations.onLaunch = (x) => b = x;
      run(m, dt);
      expect(b!.landingSpot.dx, closeTo(s.targetX, 10));
      expect(b!.landingSpot.dy + BombPickup.size / 2, closeTo(floor - 300, 1)); // on the ledge
      // A diagonal is no faster than straight.
      final before = Offset(s.targetX, s.targetY);
      m.p1.input
        ..right = true
        ..down = true;
      run(m, 0.1);
      expect((Offset(s.targetX, s.targetY) - before).distance, closeTo(Stations.launcherTargetSpeed * 0.1, 15));
      expect(Stations.launcherTargetSpeed, 900);
    });

    test('it reaches the whole arena: near, far, high above the booth and low, wall to wall; the grenade lands on the spot (within 10 px)', () {
      final m = fight(
          layoutOf([
            station(Pieces.launcher, 1200),
            Piece(Pieces.ledge, {'x': 400.0, 'height': 950.0, 'width': 240.0}), // far up, left
            Piece(Pieces.ledge, {'x': 1250.0, 'height': 700.0, 'width': 240.0}), // right over the booth
            Piece(Pieces.tree, {'x': 1750.0, 'flip': false}),
            Piece(Pieces.floor, {'x': 2100.0, 'height': 150.0, 'material': 'cement'}), // a floor block
          ]),
          1200,
          2300);
      final s = getIn(m);
      final tree = m.p1.arena.trees.single;
      final branch = tree.branches.first, l = m.p1.arena.minX, r = m.p1.arena.maxX;
      final spots = <String, Offset>{
        'far left, at the wall': Offset(l + 1, floor),
        'far right, at the wall': Offset(r - 1, floor),
        'near (just clear of its booth)': const Offset(1365, floor),
        'high up, far left': const Offset(400, floor - 950),
        'right over the booth': const Offset(1300, floor - 700),
        'a floor block': const Offset(2100, floor - 150),
        'a branch': Offset(branch.centreX, floor - branch.height),
        'the top of a tree': Offset(tree.x, floor - tree.top.height),
        'low, on the floor past the ledge over the booth': const Offset(1450, floor),
      };
      for (final MapEntry(key: what, value: spot) in spots.entries) {
        final p = m.stations.clampTarget(s, spot - const Offset(0, 1), floorY: floor); // (just over it: it drops onto it)
        expect(p, spot - const Offset(0, 1), reason: '$what: reachable');
        s
          ..targetX = p.dx
          ..targetY = p.dy
          ..launchCooldown = 0
          ..targetIdle = -100; // (no drifting off after the other fighter)
        expect(m.stations.launcherSpot(s), spot, reason: what);
        final b = m.stations.launchFor(s); // (flown on its own, frame by frame as in the match: nobody gets knocked out)
        var top = b.y;
        for (var i = 0; i < 400 && !b.landed; i++) {
          b.update(dt);
          top = min(top, b.y);
        }
        expect(b.landed, isTrue, reason: what);
        expect(b.x, closeTo(spot.dx, 10), reason: what);
        expect(b.y + BombPickup.size / 2, closeTo(spot.dy, 10), reason: what);
        if (what.contains('high') || what.contains('over the booth')) expect(top, lessThan(spot.dy - BombPickup.size), reason: '$what: it comes down onto it from above');
        expect(Bomb.blastAt(b.centre, s.station.rect(floor)), isFalse, reason: '$what: its own booth untouched');
      }
    });

    test('something in the way: the cross shows where it really lands (under a long low ledge, on the ledge)', () {
      final m = fight(layoutOf([station(Pieces.launcher, 600), Piece(Pieces.ledge, {'x': 1500.0, 'height': 60.0, 'width': 1200.0})]), 600, 2300);
      final s = getIn(m);
      s
        ..targetX = 1500
        ..targetY = floor - 10 // on the floor under the ledge's middle
        ..targetIdle = -100;
      expect(m.stations.launcherSpot(s), const Offset(1500, floor));
      final b = m.stations.launchFor(s);
      expect(b.landingSpot.dy + BombPickup.size / 2, closeTo(floor - 60, 1)); // it can only come down on the ledge...
      expect(b.pathAhead.last, b.landingSpot); // ...and that's where the drawn arc and cross end
    });

    test('a target under the booth\'s own ledge (no arc gets there): it never throws onto its own booth', () {
      final m = fight(
          layoutOf([
            Piece(Pieces.ledge, {'x': 1200.0, 'height': 600.0, 'width': 240.0}),
            station(Pieces.launcher, 1200, height: 600),
            Piece(Pieces.ledge, {'x': 1200.0, 'height': 300.0, 'width': 400.0}),
          ]),
          600,
          2300);
      final s = m.stations.all.single;
      expect(m.stations.labEnter(m.p1, StationKind.launcher), isTrue);
      for (final x in [1110.0, 1200.0, 1250.0, 1300.0]) {
        s
          ..targetX = x
          ..targetY = floor - 310 // on the lower ledge, under the booth's own
          ..targetIdle = -100
          ..launchCooldown = 0;
        expect(m.stations.launcherSpot(s).dy, floor - 300);
        final land = m.stations.launchFor(s).landingSpot;
        final hitsBooth = Bomb.blastAt(land, s.station.rect(floor));
        expect(m.stations.launcherBlocked(s), hitsBooth);
        final before = m.stations.bombs.length;
        m.p1.input.attackPressed = true;
        run(m, dt);
        // (Task 9.0: when the target's own arc would hit the booth it may still throw, at the nearest safe spot in its zone.)
        expect(m.stations.bombs.length, hitsBooth ? inInclusiveRange(before, before + 1) : before + 1, reason: 'x $x');
        run(m, 2);
        expect(s.strikes, 0, reason: 'x $x: its own booth hit');
      }
    });

    test('the target never goes where its blast would reach its own booth: pushed in, it hops over to the other side', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 1700);
      final s = getIn(m);
      final booth = s.station.rect(floor);
      bool clear() => !Bomb.blastAt(m.stations.launcherSpot(s) - const Offset(0, BombPickup.size / 2), booth);
      m.p1.input.left = true; // all the way from the right, past the booth, to the left wall
      final xs = <double>[];
      run(m, 3, each: () {
        expect(clear(), isTrue, reason: 'target at ${s.targetX}');
        xs.add(s.targetX);
      });
      expect(xs.any((x) => x > 1200) && xs.any((x) => x < 1200), isTrue); // over to the other side
      expect(s.targetX, m.p1.arena.minX + 1); // the whole way to the wall
      expect(s.facingRight, isFalse); // the booth faces its target
      expect(Stations.launcherBoothClear, 8);
    });

    test('left alone for 0.5 s, the target drifts after the other fighter, onto ledges too', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200), Piece(Pieces.ledge, {'x': 1900.0, 'height': 300.0, 'width': 240.0})]), 1200, 1900);
      m.p2.position.y = floor - 300; // on the ledge
      run(m, dt);
      final s = getIn(m);
      expect(m.stations.launcherSpot(s), const Offset(1900, floor - 300)); // starts on them, up there
      m.p1.input.down = true;
      run(m, dt);
      m.p1.input.down = false; // (let go of the S / Down from getting in)
      m.p1.input.left = true;
      run(m, 0.3); // moved away from them
      m.p1.input.left = false;
      final moved = Offset(s.targetX, s.targetY);
      expect(moved.dx, lessThan(1900 - 200));
      run(m, Stations.launcherFollowDelay - 0.1);
      expect(Offset(s.targetX, s.targetY), moved); // not yet
      run(m, 0.5);
      expect((Offset(s.targetX, s.targetY) - moved).distance, greaterThan(Stations.launcherFollow * 0.3)); // following, at its own pace
      run(m, 4);
      expect(Offset(s.targetX, s.targetY), Offset(m.p2.position.x, m.p2.position.y)); // on them again
      expect(m.stations.launcherSpot(s).dy, floor - 300);
    });

    test('the hint over the booth: the player\'s own keys (P1 W A S D, P2 the arrows, a controller the stick), for 2 s', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200), station(Pieces.missile, 600)]), 1200, 2300);
      final s = getIn(m);
      expect(FighterGame.stationHint(s, pad: false, player: 1), 'Move the target with W A S D, attack to throw');
      expect(FighterGame.stationHint(s, pad: false, player: 2), 'Move the target with the arrows, attack to throw');
      expect(FighterGame.stationHint(s, pad: true, player: 1), 'Move the target with the stick, attack to throw');
      final missile = m.stations.all.firstWhere((x) => x.station.kind == StationKind.missile);
      expect(FighterGame.stationHint(missile, pad: false, player: 1), 'Steer with W A S D');
      expect(FighterGame.stationHint(missile, pad: false, player: 2), 'Steer with the arrows');
      expect(FighterGame.stationHint(missile, pad: true, player: 2), 'Steer with the stick');
      run(m, Stations.hintTime);
      expect(FighterGame.stationHint(s, pad: false, player: 1), isNull);
    });

    test('its grenades never hurt the fighter inside (nor after they pop out), but they do strike its booth; they hurt the other fighter', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      final s = getIn(m);
      m.stations.bombs.add(Bomb.launched(m.p1, 1200, floor - 300, 0, 0)); // straight down onto its own booth
      run(m, 1);
      expect(s.strikes, Stations.blastStrikes);
      expect(m.p1.state, isNot(FighterState.defeated));
      // Thrown as close as the target goes: the blast just misses its own booth.
      final m2 = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      final s2 = getIn(m2);
      final near = m2.stations.clampTarget(s2, const Offset(1200, floor), floorY: floor); // pushed out to the nearest clear spot
      s2
        ..targetX = near.dx
        ..targetY = near.dy
        ..targetIdle = -100;
      expect((near.dx - 1200).abs(), closeTo(Station.width / 2 + Bomb.blastRadius + Stations.launcherBoothClear, 4));
      m2.p1.input.attackPressed = true;
      run(m2, 2);
      expect(s2.strikes, 0);
      // Enough strikes break it: that's a KO ("booth").
      m2.stations.strike(s2, Stations.strikesToBreak);
      expect(m2.p1.koCause, KoCause.booth);
      // A launcher's grenade does hurt the other fighter.
      final m3 = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 1600);
      getIn(m3);
      m3.p1.input.attackPressed = true;
      run(m3, 2);
      expect(m3.p2.koCause, KoCause.bomb);
    });

    test('everything a station sent out is gone when the round ends', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      getIn(m);
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(m.stations.bombs, isNotEmpty);
      m.labEndRound(1);
      expect([m.stations.bombs.length, m.stations.missiles.length, m.stations.drones.length], [0, 0, 0]);
    });
  });

  group('arenas', () {
    test('each station is one piece: in the palette, saved and loaded as JSON (old arenas still load)', () {
      expect([Pieces.missile.label, Pieces.quadcopter.label, Pieces.launcher.label], ['Missile station', 'Quadcopter station', 'Launcher station']);
      final a = arenaOf([station(Pieces.missile, 500), station(Pieces.quadcopter, 900, height: 150), station(Pieces.launcher, 1300),
          Piece(Pieces.ledge, {'x': 900.0, 'height': 150.0, 'width': 240.0})]);
      final back = Arena.parse(a.toJsonText());
      expect([for (final s in back.layout.stations) (s.kind, s.x, s.height)],
          [(StationKind.missile, 500, 0), (StationKind.quadcopter, 900, 150), (StationKind.launcher, 1300, 0)]);
      expect(back.toJsonText(), a.toJsonText());
      for (final game in Arenas.all) {
        final kinds = [for (final s in Arena.parse(game.toJsonText()).layout.stations) s.kind];
        // The arenas added from the builder have one station each: test 001 a missile one, Tree House a launcher, the Mall a
        // quadcopter one (it was a robot one); Task 8.7's three have two each, every pair once.
        expect(kinds, switch (game.id) {
          'test001' => [StationKind.missile],
          'treehouse' => [StationKind.launcher],
          'mall' => [StationKind.quadcopter],
          'harbour' => [StationKind.missile, StationKind.quadcopter],
          'jadesteps' => [StationKind.quadcopter, StationKind.launcher],
          'keep' => [StationKind.launcher, StationKind.missile],
          _ => isEmpty,
        }, reason: game.id);
      }
      expect(Station.width, 80);
      expect(Station.boothHeight, 100);
    });

    test('an arena saved with a robot station (before Task 8.6) loads with a quadcopter station there, and saves it as one', () {
      final text = arenaOf([station(Pieces.quadcopter, 900)]).toJsonText();
      expect(text, contains('"quadcopter"'));
      final old = text.replaceAll('"quadcopter"', '"robot"');
      final a = Arena.parse(old);
      expect([for (final s in a.layout.stations) (s.kind, s.x)], [(StationKind.quadcopter, 900)]);
      expect(a.toJsonText(), text);
      expect(Pieces.byId('robot'), Pieces.quadcopter);
    });

    test('the builder sits a station on top of what it is dropped on (floor, ledge, floor block, branch)', () {
      final b = ArenaBuilder();
      b.add(Pieces.ledge, 1000, 300);
      b.add(Pieces.floor, 1600, 200);
      b.add(Pieces.tree, 400, 0);
      final onLedge = b.add(Pieces.missile, 1000, 320);
      final onBlock = b.add(Pieces.quadcopter, 1600, 185); // let go a little below its top: still on it
      final onFloor = b.add(Pieces.launcher, 1300, 250);
      final branch = Arena.fromPieces(id: 'x', name: 'x', width: 2400, height: 1350, pieces: b.pieces).layout.trees.single.branches.first;
      final onBranch = b.add(Pieces.missile, branch.centreX, branch.height + 60);
      expect([for (final i in [onLedge, onBlock, onFloor, onBranch]) b.pieces[i].num_('height')], [300, 200, 0, branch.height]);
      expect(b.warnings().where((w) => w.text.contains('station')), isEmpty);
    });

    test('the builder warns about a floating station and one whose front is blocked', () {
      final b = ArenaBuilder();
      b.pieces.add(Piece(Pieces.quadcopter, {'x': 1000.0, 'height': 250.0}));
      b.pieces.add(Piece(Pieces.missile, {'x': 1400.0, 'height': 0.0}));
      b.pieces.add(Piece(Pieces.wall, {'x': 1400.0, 'material': 'brick'}));
      final texts = [for (final w in b.warnings()) w.text];
      expect(texts, contains('station floating: Quadcopter station at x 1000'));
      expect(texts, contains("station's front is blocked: Missile station at x 1400"));
    });
  });

  group('CPU', () {
    MatchController cpuMatch(ArenaLayout l, double humanX, double cpuX, {CpuLevel level = CpuLevel.hardest}) {
      final m = MatchController(make(l, humanX), make(l, cpuX, facingRight: false),
          cpu: CpuBrain(level, random: Random(3)), levelFor: (_) => level, random: Random(1))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      return m;
    }

    test('it walks to a free, charged station close by (the player far from it), gets in and steers the missile at the player', () {
      final l = layoutOf([station(Pieces.missile, 1700)]);
      final m = cpuMatch(l, 1050, 1800);
      var got = false;
      for (var t = 0.0; t < 12 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
        got |= m.p2.inStation != null;
      }
      expect(got, isTrue);
      expect(m.p1.koCause, KoCause.missile);
    });

    test('Test Lab: "Put P1 in a station" puts them in this arena\'s station of that kind (none: nothing happens)', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1700, height: 0)]), 600, 2300);
      expect(m.stations.labEnter(m.p1, StationKind.missile), isFalse);
      expect(m.stations.labEnter(m.p1, StationKind.launcher), isTrue);
      expect(m.stations.stateOf(m.p1)?.station.kind, StationKind.launcher);
      expect(m.p1.position.x, 1700);
    });

    test('in a quadcopter it flies to the player\'s height, off to the side, and shoots them ("drone")', () {
      final l = layoutOf([station(Pieces.quadcopter, 1700)]);
      final m = cpuMatch(l, 1050, 1800);
      var got = false, high = 0.0;
      for (var t = 0.0; t < 12 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
        got |= m.p2.inStation != null;
        final r = m.stations.drones.firstOrNull;
        if (r != null) high = max(high, floor - r.y);
      }
      expect(got, isTrue);
      expect(m.p1.koCause, KoCause.drone);
      expect(high, greaterThan(Fighter.bodyHeight * 0.5)); // (flying, not on the floor)
    });

    test('in a launcher it moves the target cross onto the player and throws: the grenades land on them', () {
      final l = layoutOf([station(Pieces.launcher, 1700)]);
      final m = cpuMatch(l, 1050, 1800);
      final landings = <double>[];
      m.stations.onLaunch = (b) => landings.add(b.landingX);
      var got = false;
      for (var t = 0.0; t < 12 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
        got |= m.p2.inStation != null;
      }
      expect(got, isTrue);
      expect(landings, isNotEmpty, reason: 'it threw');
      expect(m.p1.koCause, KoCause.bomb);
    });

    test('in a launcher it moves the target up onto a player standing on a ledge and knocks them out there', () {
      final l = layoutOf([station(Pieces.launcher, 1700), Piece(Pieces.ledge, {'x': 900.0, 'height': 450.0, 'width': 320.0})]);
      final m = cpuMatch(l, 900, 1800);
      m.p1.position.y = floor - 450; // up on the ledge, standing still
      run(m, dt);
      // (In it from the start: since Task 8.8 a CPU under a player up on a ledge climbs up to them rather than waiting
      // about, so whether it walks into the booth first is up to the dice.)
      expect(m.stations.labEnter(m.p2, StationKind.launcher), isTrue);
      var got = false;
      for (var t = 0.0; t < 15 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
        got |= m.p2.inStation != null;
      }
      expect(got, isTrue);
      expect(m.p1.koCause, KoCause.bomb);
      expect(m.p1.heightAboveFloor, closeTo(450, 1)); // (knocked out up there)
    });

    test('it gets out of the way of a missile coming at it level (jumps over it; it can\'t block one)', () {
      final l = layoutOf([station(Pieces.missile, 600)]);
      const keen = CpuLevel(reactionTime: 0.05, blockChance: 1, attackRange: 100, aggression: 0);
      final m = cpuMatch(l, 600, 1300, level: keen);
      final s = getInAndLaunch(m);
      s.missile!.y = m.p2.body.center.dy; // straight at its chest
      var blocked = false, jumped = false;
      for (var t = 0.0; t < 6 && s.missile != null && m.p2.koCause == null; t += dt) {
        m.update(dt);
        blocked |= m.p2.isBlocking;
        jumped |= m.p2.isAirborne;
      }
      expect((blocked, jumped), (false, true));
      expect(m.p2.koCause, isNot(KoCause.missile));
    });

    test('it goes and breaks a booth with the player inside (a KO)', () {
      final l = layoutOf([station(Pieces.launcher, 600)]);
      const keen = CpuLevel(reactionTime: 0.1, blockChance: 0, attackRange: 100, aggression: 1);
      final m = cpuMatch(l, 600, 1300, level: keen);
      getIn(m);
      for (var t = 0.0; t < Stations.useTime - 0.5 && m.p1.koCause == null; t += dt) {
        m.update(dt);
      }
      expect(m.p1.koCause, KoCause.booth);
    });

    test('about 1 round in 4 it heads straight for a station at the start of the round', () {
      // The station 400 px away (out of its usual reach), the player the other way.
      final l = layoutOf([station(Pieces.missile, 2200)]);
      var rushed = 0;
      const rounds = 40;
      for (var seed = 0; seed < rounds; seed++) {
        final m = MatchController(make(l, 1000), make(l, 1800, facingRight: false),
            cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed)), levelFor: (_) => CpuLevel.forOpponent(1), random: Random(1))
          ..start(GameMode.survival);
        run(m, MatchController.countdownTime + dt);
        for (final item in m.items) {
          item
            ..dropWeight = 0
            ..reset();
        }
        var inside = false;
        for (var t = 0.0; t < 3 && !inside; t += dt) {
          m.update(dt);
          inside = m.p2.inStation != null;
        }
        if (inside) rushed++;
      }
      // ignore: avoid_print
      print('headed for the station at the start in $rushed of $rounds rounds');
      expect(rushed, inInclusiveRange(4, 18));
      expect(CpuBrain.stationRushChance, 0.25);
    });

    test('it punches a quadcopter that comes close and low', () {
      final l = layoutOf([station(Pieces.quadcopter, 600)]);
      const keen = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 0);
      final m = cpuMatch(l, 600, 1000, level: keen);
      final s = getIn(m);
      run(m, dt); // (S / Down from getting in let go)
      run(m, 0.15, each: () => m.p1.input.right = true); // (off its own booth's roof)
      run(m, 0.15, each: () => m.p1.input
        ..down = true
        ..right = true); // down to the CPU's chest, flying at it (it is on its way to the booth)
      m.p1.input.down = false;
      run(m, 2, each: () => m.p1.input.right = true);
      expect(s.drone, isNull);
      expect(m.p2.state, isNot(FighterState.defeated));
    });
  });
}
