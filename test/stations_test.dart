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
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/follow_camera.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/stations.dart';

// Tasks 6.2 and 6.4: stations (guided missile, robot, launcher; Task 10.4: the launcher is now an air strike).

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

    test('inside the missile or air strike station S / Down steers (it doesn\'t get you out)', () {
      for (final kind in [Pieces.missile, Pieces.airStrike]) {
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
      final m = fight(layoutOf([station(Pieces.airStrike, 600)]), 600, 2100);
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
      final m = fight(layoutOf([station(Pieces.airStrike, 600)]), 600, 2100);
      final s = getIn(m);
      m.p2.position.x = 600 + Fighter.bodyWidth + 20;
      punch(m, m.p2, 2);
      m.p2.pickUpStick();
      punch(m, m.p2, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      expect(s.strikes, 3);
    });

    test('7 strikes break it (a grenade blast is 3); whoever is inside is knocked out ("booth"); broken until the next round', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 600)]), 600, 2100);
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
      final m = fight(layoutOf([station(Pieces.airStrike, 600)]), 600, 2100);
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
          layoutOf([station(Pieces.airStrike, 600, height: 150), Piece(Pieces.floor, {'x': 600.0, 'height': 150.0, 'material': 'paper'})]),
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

  group('air strike station (Task 10.4)', () {
    /// p1 inside the air strike station at its feet, the S / Down from getting in let go.
    StationState inStrike(MatchController m) {
      final s = getIn(m);
      m.p1.input.down = false;
      run(m, dt);
      return s;
    }

    /// Run [m] until every air strike has come down (or [limit] seconds).
    void untilOver(MatchController m, {double limit = 8}) {
      for (var t = 0.0; t < limit && (m.stations.airStrikes.isNotEmpty || m.stations.strikeMissiles.isNotEmpty); t += dt) {
        m.update(dt);
      }
    }

    test('the numbers', () {
      expect((Stations.airStrikeMissiles, Stations.airStrikeImpact, Stations.airStrikeSpread, Stations.airStrikeStagger), (5, 2.5, 150, 0.12));
      expect((StrikeMissile.speed, Stations.strikeTargetSpeed, Stations.useTime, Stations.rechargeTime, Stations.strikesToBreak), (1100, 900, 20, 10, 7));
    });

    test('in, aim (the bullseye starts on the nearest enemy, moves any way at 900 px/s, over the whole arena); one strike per visit: attack calls it, you pop out, it recharges 10 s', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 1200), Piece(Pieces.ledge, {'x': 1700.0, 'height': 300.0, 'width': 240.0})]), 1200, 1900);
      final s = inStrike(m);
      expect((s.targetX, s.targetY), (1900, floor)); // on their feet
      expect(m.stations.strikeSpot(s), const Offset(1900, floor));
      m.p1.input.up = true;
      run(m, 0.1);
      expect(floor - s.targetY, closeTo(Stations.strikeTargetSpeed * 0.1, 15));
      expect(m.stations.strikeSpot(s), Offset(s.targetX, floor)); // up in the air: the marker sits on the floor under it
      m.p1.input
        ..up = false
        ..left = true;
      run(m, 0.2);
      expect(s.targetX, inInclusiveRange(1600, 1800));
      m.p1.input
        ..left = false
        ..up = true;
      run(m, 0.3); // up past the ledge's top: the marker sits on the ledge
      expect(m.stations.strikeSpot(s), Offset(s.targetX, floor - 300));
      m.p1.input.up = false;
      // The whole arena: wall to wall, floor to top.
      final l = m.p1.arena.minX, r = m.p1.arena.maxX;
      for (final spot in [Offset(l + 1, floor), Offset(r - 1, floor), Offset(400, floor - m.stations.strikeTargetTop)]) {
        expect(m.stations.clampTarget(s, spot, floorY: floor), spot);
      }
      // Attack: the strike is called on the bullseye; p1 pops out at once; the booth recharges.
      var called = 0;
      m.stations.onAirStrikeCalled = (_) => called++;
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect((called, m.stations.airStrikes.length, s.user, m.p1.inStation), (1, 1, null, null));
      expect(s.rechargeLeft, closeTo(Stations.rechargeTime, 2 * dt));
      expect(s.ready, isFalse);
      m.p1.input.attackPressed = true; // (out now: just a punch)
      run(m, dt);
      expect(called, 1);
      run(m, Stations.rechargeTime);
      expect(s.ready, isTrue);
    });

    test('20 s with no strike called: popped out, no strike', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 1200)]), 1200, 2300);
      final s = inStrike(m);
      run(m, Stations.useTime);
      expect((s.user, m.stations.airStrikes.length, m.stations.strikeMissiles.length), (null, 0, 0));
    });

    test('the bullseye never goes where a missile anywhere in its reach (scatter and slant) could reach its own booth: pushed in, it hops over to the other side', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 1200)]), 1200, 1900);
      final s = inStrike(m);
      final booth = s.station.rect(floor);
      bool clear() => !m.stations.strikeCouldReach(s.targetX, booth, floor);
      m.p1.input.left = true; // all the way from the right, past the booth, to the left wall
      final xs = <double>[];
      run(m, 3, each: () {
        expect(clear(), isTrue, reason: 'bullseye at ${s.targetX}');
        xs.add(s.targetX);
      });
      expect(xs.any((x) => x > 1200) && xs.any((x) => x < 1200), isTrue); // over to the other side
      expect(s.targetX, m.p1.arena.minX + 1);
      final near = m.stations.clampTarget(s, const Offset(1200, floor), floorY: floor);
      expect((near.dx - 1200).abs(), closeTo(Station.width / 2 + Bomb.blastRadius + Stations.strikeBoothClear + m.stations.strikeReach(floor), 16)); // (its scatter and its slant's drift)
    });

    test('called: the first missile HITS 2.5 s later (on the floor or up on a high ledge), the others 0.12 s apart; 5, each inside the scatter (the match\'s dice: the same every time)', () {
      List<double> strike(int seed, {double height = 0}) {
        final pieces = [station(Pieces.airStrike, 600), if (height > 0) Piece(Pieces.ledge, {'x': 1500.0, 'height': height, 'width': 800.0})];
        final m = MatchController(make(layoutOf(pieces), 300), make(layoutOf(pieces), 2300, facingRight: false), random: Random(seed))..start(GameMode.twoPlayer);
        run(m, MatchController.countdownTime + dt);
        final hits = <double>[];
        var t = 0.0;
        m.onStrikeBlast = (b, _) => hits.add(t);
        m.stations.labCallStrike(m.p1, 1500, floor - height);
        final a = m.stations.airStrikes.single;
        for (; t < 5 && (m.stations.airStrikes.isNotEmpty || m.stations.strikeMissiles.isNotEmpty); t += dt) {
          m.update(dt);
        }
        expect(hits.length, Stations.airStrikeMissiles, reason: 'height $height');
        expect(hits.first, closeTo(Stations.airStrikeImpact, 2 * dt), reason: 'height $height');
        for (var i = 1; i < hits.length; i++) {
          expect(hits[i] - hits[i - 1], closeTo(Stations.airStrikeStagger, 2.5 * dt), reason: 'height $height');
        }
        expect(a.xs.every((x) => (x - 1500).abs() <= Stations.airStrikeSpread), isTrue);
        expect(a.slants.every((v) => v.abs() <= Stations.airStrikeSlant), isTrue);
        return a.xs;
      }

      expect(strike(3), strike(3));
      expect(strike(3), isNot(strike(4)));
      strike(5, height: 600);
    });

    test('dumb missiles stop at the first thing: under a wide high ledge a fighter survives a strike aimed at them; on open floor they don\'t', () {
      final covered = fight(layoutOf([station(Pieces.airStrike, 300), Piece(Pieces.ledge, {'x': 1500.0, 'height': 300.0, 'width': 1000.0})]), 300, 1500);
      final blasts = <Offset>[];
      covered.onStrikeBlast = (b, _) => blasts.add(b.centre);
      covered.stations.labCallStrike(covered.p1, 1500, floor);
      untilOver(covered);
      expect(blasts.length, Stations.airStrikeMissiles);
      expect(blasts.every((c) => (c.dy - (floor - 300)).abs() < 25), isTrue, reason: '$blasts'); // all on the ledge
      expect(covered.p2.state, isNot(FighterState.defeated));
      final open = fight(layoutOf([station(Pieces.airStrike, 300)]), 300, 1500);
      open.stations.labCallStrike(open.p1, 1500, floor);
      untilOver(open);
      expect(open.p2.koCause, KoCause.airStrike);
      expect(open.p2.koBy, open.p1);
    });

    test('it hits the caller too if they stand in it; over the sea or lava it splashes and fizzles (no blast)', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 300)]), 1500, 2300);
      m.stations.labCallStrike(m.p1, 1500, floor);
      untilOver(m);
      expect(m.p1.koCause, KoCause.airStrike);
      expect(m.p1.koBy, isNull); // (their own)
      for (final kind in [Pieces.sea, Pieces.lava]) {
        final w = fight(layoutOf([station(Pieces.airStrike, 300), Piece(kind, {'from': 1100.0, 'to': 1900.0})]), 300, 2300);
        var fizzled = 0, blasted = 0;
        w.stations.onStrikeFizzle = (_, {required lava}) => fizzled++;
        w.onStrikeBlast = (_, _) => blasted++;
        w.stations.labCallStrike(w.p1, 1500, floor);
        untilOver(w);
        expect((fizzled, blasted), (Stations.airStrikeMissiles, 0), reason: kind.id);
      }
    });

    test('its missiles break walls, strike booths, set off mines and light gasoline', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 300), wall(1500, 'brick'), station(Pieces.missile, 1900)]), 300, 2300);
      final walls = m.hazards.standingWalls.length;
      m.stations.labCallStrike(m.p1, 1500, floor); // (5 blasts on a brick wall: 3 break it)
      untilOver(m);
      expect(m.hazards.standingWalls.length, walls - 1);
      final booth = fight(layoutOf([station(Pieces.airStrike, 300), station(Pieces.missile, 1500)]), 300, 2300);
      booth.stations.labCallStrike(booth.p1, 1500, floor);
      untilOver(booth);
      expect(booth.stations.all.last.broken, isTrue); // (5 blasts at 3 strikes each)
      final mines = fight(layoutOf([station(Pieces.airStrike, 300)]), 1500, 2300);
      mines.mines.add(Mine.placedBy(mines.p1)..age = Mine.armTime + 1);
      mines.p1.position.x = 300;
      run(mines, dt);
      expect(mines.mines, isNotEmpty);
      mines.stations.labCallStrike(mines.p2, 1500, floor);
      untilOver(mines);
      expect(mines.mines, isEmpty);
    });

    test('the round ending before it lands cancels it: nothing left over (2 PLAYERS: the caller knocked out ends the round)', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 1200)]), 1200, 1900);
      final s = inStrike(m);
      expect(s.targetX, 1900);
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(m.stations.airStrikes, isNotEmpty);
      run(m, 1); // (mid-warning)
      m.p1.takeHit(cause: KoCause.punch, by: m.p2);
      run(m, dt);
      expect(m.phase, MatchPhase.roundOver);
      expect([m.stations.airStrikes.length, m.stations.strikeMissiles.length, m.stations.strikeBlasts.length], [0, 0, 0]);
      run(m, 4);
      expect(m.p2.state, isNot(FighterState.defeated)); // (it never came)
      final m2 = fight(layoutOf([station(Pieces.airStrike, 1200)]), 2300, 1900);
      m2.stations.labCallStrike(m2.p1, 1900, floor);
      run(m2, Stations.airStrikeImpact + 0.3); // (some falling)
      m2.labEndRound(1);
      expect([m2.stations.airStrikes.length, m2.stations.strikeMissiles.length, m2.stations.strikeBlasts.length], [0, 0, 0]);
    });

    test('in 4 PLAYERS the caller knocked out mid-warning: the strike still lands on the others', () {
      final layout = layoutOf([station(Pieces.airStrike, 300)]);
      final fs = [for (var i = 0; i < 4; i++) make(layout, 300.0 + 500 * i)];
      final m = MatchController(fs[0], fs[1], more: fs.sublist(2), random: Random(1))..startParty(fs);
      run(m, MatchController.countdownTime + dt);
      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      for (final (i, x) in [300.0, 1500.0, 2000.0, 2300.0].indexed) {
        fs[i].position.x = x; // (the caller far off; the second right under it)
      }
      m.stations.labCallStrike(fs[0], 1500, floor);
      fs[0].takeHit(); // the caller is out (the round goes on: three left)
      untilOver(m);
      expect(m.phase, MatchPhase.fighting);
      expect(fs[1].koCause, KoCause.airStrike);
      expect(fs[1].koBy, fs[0]);
    });

    test('on every arena with one: 25 strikes at random bullseyes; every missile comes down within its reach of the bullseye, and none ever reaches its own booth', () {
      final withStrike = Arenas.all.where((a) => a.layout.stations.any((s) => s.kind == StationKind.airStrike)).toList();
      expect(withStrike.map((a) => a.id), ['treehouse', 'jadesteps', 'keep']);
      for (final arena in withStrike) {
        final st = Stations(arena.layout)..random = Random(5);
        final f = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(0, arena.floorY), arena: arena.layout);
        final s = st.all.firstWhere((s) => s.station.kind == StationKind.airStrike);
        final booth = s.station.rect(arena.floorY), reach = st.strikeReach(arena.floorY);
        final spots = Random(9);
        var called = 0, blasts = 0;
        for (var i = 0; i < 25; i++) {
          expect(st.labEnter(f, StationKind.airStrike), isTrue);
          final p = st.clampTarget(s, Offset(arena.layout.minX + spots.nextDouble() * (arena.layout.maxX - arena.layout.minX), arena.floorY - spots.nextDouble() * 700),
              floorY: arena.floorY);
          s
            ..targetX = p.dx
            ..targetY = p.dy;
          if (st.strikeBlocked(s)) continue;
          final a = st.callStrike(s);
          called++;
          for (var t = 0.0; t < 6 && (st.airStrikes.isNotEmpty || st.strikeMissiles.isNotEmpty); t += dt) {
            st.update(dt);
            for (final b in st.strikeBlasts) {
              blasts++;
              expect(Bomb.blastAt(b.centre, booth), isFalse, reason: '${arena.id} strike $i: its own booth');
              expect((b.centre.dx - a.target.dx).abs(), lessThanOrEqualTo(reach + 1), reason: '${arena.id} strike $i');
            }
            st.strikeBlasts.clear();
          }
          s.rechargeLeft = 0;
        }
        expect(called, greaterThan(20), reason: arena.id);
        expect(blasts, called * Stations.airStrikeMissiles, reason: arena.id); // (none in the sea on these)
      }
    });

    test('the hint over the booth: the player\'s own keys, for 2 s', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 1200), station(Pieces.missile, 600)]), 1200, 2300);
      final s = getIn(m);
      expect(FighterGame.stationHint(s, pad: false, player: 1), 'Aim with W A S D, attack to call the strike');
      expect(FighterGame.stationHint(s, pad: true, player: 2), 'Aim with the stick, attack to call the strike');
      final missile = m.stations.all.firstWhere((x) => x.station.kind == StationKind.missile);
      expect(FighterGame.stationHint(missile, pad: false, player: 2), 'Steer with the arrows');
      run(m, Stations.hintTime);
      expect(FighterGame.stationHint(s, pad: false, player: 1), isNull);
    });

    test('the camera frames a called strike\'s zone through its warning and impact', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 300)]), 300, 600);
      expect(m.stations.cameraTargets, isEmpty);
      m.stations.labCallStrike(m.p1, 2000, floor);
      expect(m.stations.cameraTargets.single, m.stations.strikeZoneRect(m.stations.airStrikes.single));
      run(m, Stations.airStrikeImpact + 0.2); // (the first hit, some still falling)
      expect(m.stations.cameraTargets, isNotEmpty);
      run(m, 2);
      expect(m.stations.cameraTargets, isEmpty);
    });
  });

  group('arenas', () {
    test('each station is one piece: in the palette, saved and loaded as JSON (old arenas still load)', () {
      expect([Pieces.missile.label, Pieces.quadcopter.label, Pieces.airStrike.label], ['Missile station', 'Quadcopter station', 'Air strike station']);
      final a = arenaOf([station(Pieces.missile, 500), station(Pieces.quadcopter, 900, height: 150), station(Pieces.airStrike, 1300),
          Piece(Pieces.ledge, {'x': 900.0, 'height': 150.0, 'width': 240.0})]);
      final back = Arena.parse(a.toJsonText());
      expect([for (final s in back.layout.stations) (s.kind, s.x, s.height)],
          [(StationKind.missile, 500, 0), (StationKind.quadcopter, 900, 150), (StationKind.airStrike, 1300, 0)]);
      expect(back.toJsonText(), a.toJsonText());
      for (final game in Arenas.all) {
        final kinds = [for (final s in Arena.parse(game.toJsonText()).layout.stations) s.kind];
        // The arenas added from the builder have one station each: test 001 a missile one, Tree House a launcher, the Mall a
        // quadcopter one (it was a robot one); Task 8.7's three have two each, every pair once.
        expect(kinds, switch (game.id) {
          'test001' => [StationKind.missile],
          'treehouse' => [StationKind.airStrike],
          'mall' => [StationKind.quadcopter],
          'harbour' => [StationKind.missile, StationKind.quadcopter],
          'jadesteps' => [StationKind.quadcopter, StationKind.airStrike],
          'keep' => [StationKind.airStrike, StationKind.missile],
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

    test('Task 10.4: an arena saved with a launcher station loads with an air strike station there (every arena that had one), and saves it as "airstrike"', () {
      final text = arenaOf([station(Pieces.airStrike, 900)]).toJsonText();
      expect(text, contains('"airstrike"'));
      final a = Arena.parse(text.replaceAll('"airstrike"', '"launcher"'));
      expect([for (final s in a.layout.stations) (s.kind, s.x)], [(StationKind.airStrike, 900)]);
      expect(a.toJsonText(), text);
      expect(Pieces.byId('launcher'), Pieces.airStrike);
      // The game's arenas as they were saved before (with "launcher"): the same stations, in the same places.
      for (final game in Arenas.all) {
        final now = game.toJsonText();
        final before = Arena.parse(now.replaceAll('"airstrike"', '"launcher"'));
        expect([for (final s in before.layout.stations) (s.kind, s.x, s.height)], [for (final s in game.layout.stations) (s.kind, s.x, s.height)], reason: game.id);
        expect(before.toJsonText(), now, reason: game.id);
      }
      expect([for (final g in Arenas.all) if (g.layout.stations.any((s) => s.kind == StationKind.airStrike)) g.id], ['treehouse', 'jadesteps', 'keep']);
    });

    test('the builder sits a station on top of what it is dropped on (floor, ledge, floor block, branch)', () {
      final b = ArenaBuilder();
      b.add(Pieces.ledge, 1000, 300);
      b.add(Pieces.floor, 1600, 200);
      b.add(Pieces.tree, 400, 0);
      final onLedge = b.add(Pieces.missile, 1000, 320);
      final onBlock = b.add(Pieces.quadcopter, 1600, 185); // let go a little below its top: still on it
      final onFloor = b.add(Pieces.airStrike, 1300, 250);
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
    MatchController cpuMatch(ArenaLayout l, double humanX, double cpuX, {CpuLevel level = CpuLevel.hardest, int seed = 3}) {
      final m = MatchController(make(l, humanX), make(l, cpuX, facingRight: false),
          cpu: CpuBrain(level, random: Random(seed)), levelFor: (_) => level, random: Random(1))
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
      final m = fight(layoutOf([station(Pieces.airStrike, 1700, height: 0)]), 600, 2300);
      expect(m.stations.labEnter(m.p1, StationKind.missile), isFalse);
      expect(m.stations.labEnter(m.p1, StationKind.airStrike), isTrue);
      expect(m.stations.stateOf(m.p1)?.station.kind, StationKind.airStrike);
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

    test('in an air strike station it puts the bullseye on the player, calls the strike and pops out; it knocks them out', () {
      final l = layoutOf([station(Pieces.airStrike, 1700)]);
      final m = cpuMatch(l, 1050, 1800);
      expect(m.stations.labEnter(m.p2, StationKind.airStrike), isTrue);
      AirStrike? called;
      m.stations.onAirStrikeCalled = (a) => called = a;
      for (var t = 0.0; t < 3 && called == null; t += dt) {
        m.update(dt);
      }
      expect(called, isNotNull, reason: 'it called one');
      expect((called!.target.dx - 1050).abs(), lessThanOrEqualTo(CpuBrain.strikeCallRange + 1));
      expect(m.p2.inStation, isNull); // (popped out)
      for (var t = 0.0; t < 6 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
      }
      expect(m.p1.koCause, KoCause.airStrike);
    });

    test('in an air strike station it puts the bullseye up on a player standing on a ledge and knocks them out there', () {
      final l = layoutOf([station(Pieces.airStrike, 1700), Piece(Pieces.ledge, {'x': 900.0, 'height': 450.0, 'width': 320.0})]);
      final m = cpuMatch(l, 900, 1800);
      m.p1.position.y = floor - 450; // up on the ledge, standing still
      run(m, dt);
      expect(m.stations.labEnter(m.p2, StationKind.airStrike), isTrue);
      for (var t = 0.0; t < 10 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
      }
      expect(m.p1.koCause, KoCause.airStrike);
      expect(m.p1.heightAboveFloor, closeTo(450, 1)); // (knocked out up there)
    });

    test('a strike marked on it: it never notices before 0.4 s after the call (by 0.9 s if it is still in it), then gets out (12 tries: most survive)', () {
      final l = layoutOf([station(Pieces.airStrike, 300)]);
      var survived = 0;
      for (var seed = 1; seed <= 12; seed++) {
        final m = cpuMatch(l, 2300, 1200, seed: seed);
        m.stations.labCallStrike(m.p1, 1200, floor);
        double? noticed;
        var t = 0.0;
        for (; t < 5 && (m.stations.airStrikes.isNotEmpty || m.stations.strikeMissiles.isNotEmpty); t += dt) {
          m.update(dt);
          if (noticed == null && m.cpu.thought.contains('air strike')) noticed = t;
        }
        // (It may walk out by itself before it notices: chasing the player. Then it never needs to dodge.)
        if (noticed != null) expect(noticed, inInclusiveRange(CpuBrain.strikeNoticeMin, CpuBrain.strikeNoticeMax + 2 * dt), reason: 'seed $seed');
        if (m.p2.state != FighterState.defeated) survived++;
      }
      expect(survived, greaterThanOrEqualTo(7));
      expect((CpuBrain.strikeNoticeMin, CpuBrain.strikeNoticeMax, CpuBrain.strikeMisjudgeChance), (0.4, 0.9, 0.3));
    });

    test('a strike marked on it with a wall behind: it takes cover under a high ledge that catches the missiles (most of 10 tries)', () {
      final l = layoutOf([
        station(Pieces.airStrike, 2200),
        wall(380, 'cement'), // (no way out to the left: too tall to jump)
        Piece(Pieces.ledge, {'x': 1300.0, 'height': 300.0, 'width': 1100.0}), // 750-1850
      ]);
      var covered = 0;
      for (var seed = 1; seed <= 10; seed++) {
        final m = cpuMatch(l, 200, 600, seed: seed); // (the player behind the wall: it can't get to them)
        m.stations.labCallStrike(m.p1, 600, floor);
        for (var t = 0.0; t < 5 && (m.stations.airStrikes.isNotEmpty || m.stations.strikeMissiles.isNotEmpty); t += dt) {
          m.update(dt);
        }
        if (m.p2.state != FighterState.defeated && m.p2.position.x >= 750 && m.p2.position.x <= 1850 && m.p2.heightAboveFloor < 1) covered++;
      }
      expect(covered, greaterThanOrEqualTo(4)); // (a misjudging one doesn't think of cover)
    });

    test('in an air strike station it strikes an enemy inside a booth first (its blasts break it: a KO)', () {
      final l = layoutOf([station(Pieces.airStrike, 400), station(Pieces.missile, 1700)]);
      final m = cpuMatch(l, 1700, 400);
      holdDown(m, m.p1, Stations.enterHoldTime + 2 * dt); // the player gets into the missile booth
      expect(m.p1.inStation, isNotNull);
      expect(m.stations.labEnter(m.p2, StationKind.airStrike), isTrue);
      AirStrike? called;
      m.stations.onAirStrikeCalled = (a) => called = a;
      for (var t = 0.0; t < 3 && called == null; t += dt) {
        m.update(dt);
      }
      expect((called!.target.dx - 1700).abs(), lessThanOrEqualTo(CpuBrain.strikeCallRange + 1));
      for (var t = 0.0; t < 4 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
      }
      expect(m.p1.koCause, KoCause.booth);
    });

    test('in an air strike station it leads a moving enemy by about 0.6 s', () {
      final l = layoutOf([station(Pieces.airStrike, 2200)]);
      final m = cpuMatch(l, 300, 2200, level: const CpuLevel(reactionTime: 0.3, blockChance: 0, attackRange: 100, aggression: 0, aimError: 0));
      expect(m.stations.labEnter(m.p2, StationKind.airStrike), isTrue);
      AirStrike? called;
      m.stations.onAirStrikeCalled = (a) => called = a;
      for (var t = 0.0; t < 3 && called == null; t += dt) {
        m.p1.input.right = true; // the player walks right at full speed (towards the booth)
        m.update(dt);
      }
      expect(called, isNotNull);
      final ahead = called!.target.dx - m.p1.position.x;
      expect(ahead, inInclusiveRange(Fighter.walkSpeed * CpuBrain.strikeLead - 120, Fighter.walkSpeed * CpuBrain.strikeLead + 60));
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
      final l = layoutOf([station(Pieces.airStrike, 600)]);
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
