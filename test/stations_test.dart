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
    test('no missile until you press attack; then one, from the booth\'s top, towards the other fighter; the booth shows ready', () {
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
      expect(missile.angle, 0); // (the other fighter is to the right)
      expect(missile.y, lessThan(s.station.rect(floor).top));
      // Only one in the air: pressing again does nothing.
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(m.stations.missiles, [missile]);
    });

    test('Task 10.8: it launches flat towards the nearest standing enemy at the press (they crossed over after the pilot got in); the booth and pilot turn to show it; never re-aimed in flight; the next picks again', () {
      expect(Stations.sideDeadZone, 20);
      final m = fight(layoutOf([station(Pieces.missile, 1200)]), 1200, 1600);
      final s = getIn(m);
      expect(s.facingRight, isTrue);
      m.p2.position.x = 800; // crossed over to the left
      run(m, dt);
      expect((s.facingRight, m.p1.facingRight), (false, false)); // (shown before launch)
      m.p1.input.attackPressed = true;
      run(m, dt);
      final first = s.missile!;
      expect(cos(first.angle), closeTo(-1, 1e-9)); // flat, to the left
      expect(sin(first.angle), closeTo(0, 1e-9));
      m.p2.position.x = 1600; // they cross back during the flight: no turn
      run(m, 0.3);
      expect(cos(first.angle), closeTo(-1, 1e-9));
      expect(s.facingRight, isFalse); // (nor does the booth, while one is up)
      m.stations.explodeMissile(s); // (one per visit: out they pop)
      run(m, Stations.rechargeTime + 1);
      final again = getIn(m); // the next visit's picks its side again: right
      expect(again.facingRight, isTrue);
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(again.missile!.angle, 0);
    });

    test('Task 10.8: an enemy within 20 px of the booth\'s middle, or nobody standing: it keeps the side the booth faces', () {
      final m = fight(layoutOf([station(Pieces.missile, 1200)]), 1200, 1600);
      final s = getIn(m);
      m.p2.position.x = 800;
      run(m, dt);
      expect(s.facingRight, isFalse);
      m.p2.position.x = 1215; // just past the middle, within 20 px: no flip (no flicker)
      run(m, dt);
      expect(s.facingRight, isFalse);
      m.p2.position.x = 1225; // more than 20 px past it: it turns
      run(m, dt);
      expect(s.facingRight, isTrue);
      m.p2.position.x = 1190;
      run(m, dt);
      expect(s.facingRight, isTrue);
    });

    test('Task 10.8: with 4 fighters it launches towards the nearest one still standing (knocked-out ones don\'t count)', () {
      final layout = layoutOf([station(Pieces.missile, 1200)]);
      final fs = [for (var i = 0; i < 4; i++) make(layout, 300.0 + 500 * i)];
      final m = MatchController(fs[0], fs[1], more: fs.sublist(2), random: Random(1))..startParty(fs);
      run(m, MatchController.countdownTime + dt);
      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      for (final (i, x) in [1200.0, 1100.0, 1800.0, 2200.0].indexed) {
        fs[i].position.x = x; // (the pilot at the booth; the nearest one just to its left)
      }
      run(m, Stations.enterHoldTime + 2 * dt, each: () => fs[0].input.down = true);
      fs[0].input.down = false;
      final s = m.stations.stateOf(fs[0])!;
      fs[1].takeHit(); // the nearest is knocked out: the next nearest (to the right) counts
      run(m, dt);
      expect(s.facingRight, isTrue);
      fs[0].input.attackPressed = true;
      run(m, dt);
      expect(s.missile!.angle, 0);
    });

    test('it flies at a steady 350 px/s, straight on with nothing held: no homing, even with the other fighter well below it (Task 10.5)', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 1700);
      final s = getInAndLaunch(m);
      final missile = s.missile!..y = floor - 700; // (the other fighter far below: it doesn't curve towards them)
      final x0 = missile.x, y0 = missile.y;
      run(m, 0.6);
      expect(missile.x - x0, closeTo(Missile.speed * 0.6, 4));
      expect((missile.y, missile.angle), (y0, 0));
      expect(missile.velocity.distance, closeTo(Missile.speed, 1e-6));
      expect((Missile.speed, Missile.blastRadius), (350, 150));
      expect(Missile.turnRate, closeTo((pi / 2) / 0.12, 1e-9)); // (a quarter turn in 0.12 s)
    });

    test('Task 10.9: the keys set where it heads, all 8 ways (and back the way it came), turning there quickly but smoothly (a quarter turn in about 0.12 s); a stick any way', () {
      final m = fight(layoutOf([station(Pieces.missile, 1200)]), 1200, 2300);
      final s = getInAndLaunch(m);
      final missile = s.missile!;
      for (final (up, down, left, right, want) in [
        (true, false, false, false, -pi / 2),
        (true, false, true, false, -3 * pi / 4),
        (false, false, true, false, pi), // (straight back the way it came: no nudge limit any more)
        (false, true, true, false, 3 * pi / 4),
        (false, true, false, false, pi / 2),
        (false, true, false, true, pi / 4),
        (false, false, false, true, 0.0),
        (true, false, false, true, -pi / 4),
      ]) {
        missile
          ..x = 1200
          ..y = floor - 600; // (room every way)
        final before = missile.angle;
        m.p1.input
          ..up = up
          ..down = down
          ..left = left
          ..right = right;
        run(m, dt);
        final turned = ((missile.angle - before + pi) % (2 * pi) - pi).abs();
        expect(turned, lessThanOrEqualTo(Missile.turnRate * dt + 1e-9)); // (smooth: no instant snap)
        run(m, 0.3);
        expect(((missile.angle - want + pi) % (2 * pi) - pi).abs(), lessThan(1e-9), reason: 'up $up down $down left $left right $right');
        expect(missile.velocity.distance, closeTo(Missile.speed, 1e-6));
      }
      // A quarter turn takes about 0.12 s.
      missile.angle = 0;
      m.p1.input
        ..right = false
        ..up = true;
      run(m, 0.1);
      expect(missile.angle, greaterThan(-pi / 2)); // not there yet...
      run(m, 0.05);
      expect(missile.angle, closeTo(-pi / 2, 1e-9)); // ...by 0.15 s it is
      m.p1.input.up = false;
      // A stick: any angle.
      final want = atan2(-1.0, 3.0);
      run(m, 0.3, each: () => m.p1.input.stick = Offset(cos(want), sin(want)));
      expect(missile.angle, closeTo(want, 1e-9));
    });

    test('Task 10.9: with nothing held it keeps going the last way it had, at full speed: it never stops or hovers', () {
      final m = fight(layoutOf([station(Pieces.missile, 1200)]), 1200, 2300);
      final s = getInAndLaunch(m);
      final missile = s.missile!
        ..x = 1200
        ..y = floor - 700;
      m.p1.input.up = true;
      run(m, 0.3);
      m.p1.input.up = false;
      final at = missile.centre;
      run(m, 0.5);
      expect(missile.angle, closeTo(-pi / 2, 1e-9));
      expect((missile.centre - at).distance, closeTo(Missile.speed * 0.5, 1));
      expect(missile.velocity.distance, closeTo(Missile.speed, 1e-6));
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

    test('Task 10.9: one missile per visit: when it explodes the pilot pops out at once and the booth recharges 10 s; no second missile', () {
      final m = fight(layoutOf([station(Pieces.missile, 1200)]), 1200, 2300);
      final s = getInAndLaunch(m);
      s.missile!.angle = pi / 2; // straight down
      var t = 0.0;
      while (s.missile != null && t < 1) {
        run(m, dt);
        t += dt;
      }
      expect(s.missile, isNull);
      expect((s.user, m.p1.inStation), (null, null)); // out straight away
      expect(s.rechargeLeft, closeTo(Stations.rechargeTime, 2 * dt));
      run(m, 1, each: () => m.p1.input.attackPressed = true); // (pressing on: just punches)
      expect(m.stations.missiles, isEmpty);
      expect(s.missileReady, isFalse);
      // While it flies, a second press does nothing either.
      final m2 = fight(layoutOf([station(Pieces.missile, 1200)]), 1200, 2300);
      final s2 = getInAndLaunch(m2);
      final first = s2.missile!;
      run(m2, 0.2, each: () => m2.p1.input.attackPressed = true);
      expect(m2.stations.missiles, [first]);
    });
  });

  group('getting out early (hold S / Down 0.5 s while it has nothing to steer)', () {
    /// p1 inside the station at its feet, the S / Down from getting in let go.
    StationState inside(MatchController m) {
      final s = getIn(m);
      m.p1.input.down = false;
      run(m, dt);
      return s;
    }

    /// p1 holds S / Down for [seconds].
    void holdDownFor(MatchController m, double seconds) => run(m, seconds, each: () => m.p1.input.down = true);

    test('0.5 s gets you out of each station, 0.4 s doesn\'t; out in front, the booth recharging 10 s, the drone gone', () {
      expect(Stations.exitHoldTime, 0.5);
      for (final kind in [Pieces.missile, Pieces.quadcopter, Pieces.airStrike]) {
        final m = fight(layoutOf([station(kind, 600)]), 600, 2300);
        final s = inside(m);
        if (kind == Pieces.quadcopter) {
          holdDownFor(m, 0.4); // (it flies down onto its booth's top first: then it can't go lower)
          expect(s.drone!.resting, isTrue);
          m.p1.input.down = false;
          run(m, dt);
        }
        if (kind == Pieces.airStrike) {
          run(m, 0.15, each: () => m.p1.input.down = true); // (the crosshair down to the bottom first: it was on their middle)
          expect(s.targetY, floor);
          m.p1.input.down = false;
          run(m, dt);
        }
        holdDownFor(m, 0.4);
        expect(s.user, m.p1, reason: '${kind.id}: 0.4 s');
        m.p1.input.down = false;
        run(m, dt); // (let go: it starts from zero)
        expect(s.exitHeld, 0, reason: kind.id);
        holdDownFor(m, 0.5 + dt);
        expect((s.user, m.p1.inStation), (null, null), reason: '${kind.id}: 0.5 s');
        expect(s.rechargeLeft, closeTo(Stations.rechargeTime, 3 * dt), reason: kind.id);
        expect(s.drone, isNull, reason: kind.id);
        expect(m.p1.isAirborne, isTrue, reason: kind.id); // (popped out, as when the time is up)
      }
    });

    test('while Down still steers it only steers: a missile flying, the drone going down, the crosshair moving down', () {
      final missile = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2300);
      final ms = inside(missile);
      missile.p1.input.attackPressed = true;
      run(missile, dt);
      ms.missile!.y = floor - 900;
      holdDownFor(missile, 1);
      expect(ms.user, missile.p1);
      expect(ms.missile!.angle, greaterThan(0.5)); // (nudged down)
      final drone = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2300);
      final ds = inside(drone);
      ds.drone!.y = floor - 700; // (high up: a long way down)
      holdDownFor(drone, 1);
      expect(ds.user, drone.p1);
      expect(ds.drone!.resting, isFalse);
      final strike = fight(layoutOf([station(Pieces.airStrike, 600)]), 600, 2300);
      final ss = inside(strike);
      ss.targetY = floor - 1000; // (high up)
      holdDownFor(strike, 0.9);
      expect(ss.user, strike.p1);
      expect(ss.targetY, lessThan(floor));
    });

    test('the S / Down that got you in doesn\'t count: held on and on, you stay in', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2300);
      final s = getIn(m); // (S / Down still held)
      run(m, 3, each: () => m.p1.input.down = true);
      expect(s.user, m.p1);
      expect(s.exitHeld, 0);
    });

    test('your item is kept; holding on after getting out neither throws it away nor puts you back in', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2300);
      m.p1.pickUpStick();
      final s = inside(m);
      holdDownFor(m, 0.5 + dt);
      expect(s.user, isNull);
      run(m, Stations.rechargeTime + 1, each: () {
        m.p1.input
          ..down = true
          ..throwAwayPressed = true; // (as if the key repeated)
      });
      expect(m.p1.holdsStick, isTrue);
      expect(m.p1.inStation, isNull); // (charged again, and they stand in front of it: still not back in)
      expect(s.ready, isTrue);
    });

    test('a CPU never gets out early', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2300);
      m.stations.isCpu = (f) => identical(f, m.p1);
      final s = inside(m);
      holdDownFor(m, 2);
      expect(s.user, m.p1);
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

    test('it takes off beside the booth (120 px, towards the nearest enemy, at roof height), never on top of it; blocked: the other side, then the nearest free spot', () {
      expect(Stations.droneLaunchSide, 120);
      for (final (enemyX, side) in [(2100.0, 1), (200.0, -1)]) {
        final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, enemyX);
        final s = getIn(m);
        final r = s.drone!;
        final booth = s.station.rect(floor);
        expect((r.x, r.y), (600 + side * Stations.droneLaunchSide, booth.top), reason: 'enemy at $enemyX');
        expect(r.body.overlaps(booth), isFalse);
        expect(r.facingRight, side > 0);
      }
      // A wall where it would go (the enemy to the right): the left.
      var m = fight(layoutOf([station(Pieces.quadcopter, 600), wall(720, 'cement')]), 600, 2100);
      expect(getIn(m).drone!.x, 600 - Stations.droneLaunchSide);
      // Walls both sides: the nearest free spot out from the booth.
      m = fight(layoutOf([station(Pieces.quadcopter, 600), wall(720, 'cement'), wall(480, 'cement')]), 600, 2100);
      final r = getIn(m).drone!;
      expect((r.x - 600).abs(), greaterThan(Stations.droneLaunchSide));
      expect(m.stations.droneObstacles(floor).any(r.body.overlaps), isFalse);
    });

    test('Up rises, nothing held: it hovers (no gravity); Down sinks it to 50 px over what is under it and no lower: it never crashes; held 0.5 s more there, the pilot gets out (the drone gone, no blast)', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final s = getIn(m);
      final r = s.drone!;
      final y0 = r.y;
      hold(m, 0.5, up: true);
      expect(r.y, lessThan(y0 - Drone.climbSpeed * 0.3)); // up
      run(m, 0.5); // (drifting to a stop)
      final hover = r.y;
      run(m, 2);
      expect(r.y, closeTo(hover, 1)); // hovers: within 1 px over 2 s
      expect((Drone.climbSpeed, Drone.flySpeed, Drone.hoverAbove), (240, 340, 30));
      var blasts = 0;
      m.onStrikeBlast = (_, _) => blasts++;
      m.p1.input.down = false;
      run(m, dt);
      // Hold Down from up there: it sinks to its lowest...
      var t = 0.0;
      for (; t < 5 && !r.resting; t += dt) {
        m.p1.input.down = true;
        m.update(dt);
      }
      expect(r.y, closeTo(floor - Drone.hoverAbove, 0.01));
      expect(s.drone, r);
      // ...and held on 0.5 s there: out.
      run(m, Stations.exitHoldTime - 0.1, each: () => m.p1.input.down = true);
      expect(s.user, m.p1);
      run(m, 0.1 + dt, each: () => m.p1.input.down = true);
      expect((s.user, s.drone, blasts), (null, null, 0));
      expect(s.rechargeLeft, closeTo(Stations.rechargeTime, 3 * dt));
    });

    test('over a ledge it stops 50 px above the ledge', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600), Piece(Pieces.ledge, {'x': 1000.0, 'height': 200.0, 'width': 300.0})]), 600, 2100);
      final r = getIn(m).drone!
        ..x = 1000
        ..y = floor - 500;
      m.p1.input.down = false;
      run(m, dt);
      for (var t = 0.0; t < 3 && !r.resting; t += dt) {
        m.p1.input.down = true;
        m.update(dt);
      }
      expect(r.y, closeTo(floor - 200 - Drone.hoverAbove, 0.01));
      expect(m.stations.drones, [r]); // (no crash)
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

    test('it blows up on touching anything: a fighter, a wall, a ledge from below, a booth, a lift, the floor; a grenade\'s blast; its pilot pops out, the booth recharges', () {
      // Into the other fighter: a KO ("drone"), blocking or not.
      for (final block in [false, true]) {
        final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 1000);
        m.p2.input.block = block;
        final s = getIn(m);
        final r = s.drone!
          ..y = m.p2.body.center.dy + Drone.height / 2;
        Offset? at;
        m.onStrikeBlast = (b, _) => at = b.centre;
        hold(m, 1.5, right: true);
        expect(at, isNotNull, reason: 'into the fighter, blocking $block');
        expect(m.p2.koCause, KoCause.drone, reason: 'blocking $block');
        expect(m.p2.koBy, m.p1);
        expect((s.drone, s.user), (null, null));
        expect(s.rechargeLeft, greaterThan(Stations.rechargeTime - 1.5));
        expect(m.stations.drones, isEmpty);
        expect(r.body.overlaps(m.p2.body.inflate(20)), isTrue);
      }
      Offset? crash(List<Piece> pieces, void Function(MatchController m, Drone r) fly) {
        final m = fight(layoutOf([station(Pieces.quadcopter, 600), ...pieces]), 600, 2300);
        final s = getIn(m);
        Offset? at;
        m.onStrikeBlast = (b, _) => at = b.centre;
        fly(m, s.drone!);
        expect(s.user, at == null ? m.p1 : isNull);
        return at;
      }

      expect(crash([wall(900, 'cement')], (m, r) => hold(m, 1.5, right: true)), isNotNull, reason: 'a wall from the side');
      expect(crash([Piece(Pieces.ledge, {'x': 720.0, 'height': 300.0, 'width': 240.0})], (m, r) => hold(m, 1.5, up: true)), isNotNull, reason: 'a ledge from below');
      expect(crash([station(Pieces.missile, 950)], (m, r) {
        r.y += 10; // (a little under roof height: into its side)
        hold(m, 1.5, right: true);
      }), isNotNull, reason: 'another booth');
      expect(crash([Piece(Pieces.liftV, {'x': 720.0, 'from': 250.0, 'to': 260.0, 'width': 200.0, 'speed': 10.0})], (m, r) => hold(m, 1.5, up: true)), isNotNull, reason: 'a lift');
      expect(crash(const [], (m, r) {
        r.y = floor; // (it can't fly there: the floor counts all the same)
        run(m, dt);
      }), isNotNull, reason: 'the floor');
      expect(crash(const [], (m, r) => hold(m, 1, right: true)), isNull); // (nothing in the way: no blast)
    });

    test('Task 10.9: its blast is small (50 px): a fighter 60 px from where it blows up survives, one 40 px away doesn\'t; a booth takes 1 strike', () {
      expect(Stations.quadBlastRadius, 50);
      for (final (gap, ko) in [(60.0, false), (40.0, true)]) {
        final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2300);
        final s = getIn(m);
        final r = s.drone!;
        final c = r.body.center;
        m.p2.position.x = c.dx + Fighter.bodyWidth / 2 + gap; // (their body's near side this far from its middle)
        m.p2.position.y = floor;
        m.stations.explodeDrone(s);
        run(m, dt);
        expect(m.p2.state == FighterState.defeated, ko, reason: '$gap px');
        if (ko) expect(m.p2.koCause, KoCause.drone);
      }
      final m = fight(layoutOf([station(Pieces.quadcopter, 600), station(Pieces.missile, 900)]), 600, 2300);
      final s = getIn(m);
      s.drone!
        ..x = 900 - Station.width / 2 - Drone.width / 2 - 5
        ..y = floor - 50;
      m.stations.explodeDrone(s);
      run(m, dt);
      expect(m.stations.all[1].strikes, 1);
    });

    test('Task 10.10: while it flies, the other fighter faces it, not the pilot (standing and blocking); when it is gone, the enemy again; a missile the same', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 1200);
      final s = getIn(m);
      run(m, dt);
      final r = s.drone!
        ..x = 1900 // (on the far side of p2 from the booth, beyond a blocking fighter's threat range)
        ..y = floor - 400;
      run(m, dt);
      expect(m.p2.facingRight, isTrue); // the drone, not the pilot to its left
      m.p2.input.block = true;
      run(m, 0.2);
      expect((m.p2.isBlocking, m.p2.facingRight), (true, true)); // blocking: the drone too
      m.p2.input.block = false;
      run(m, 0.2);
      m.stations.explodeDrone(s); // (far from everyone)
      run(m, dt);
      expect(r.gone || m.stations.drones.isEmpty, isTrue);
      run(m, 0.2);
      expect(m.p2.facingRight, isFalse); // gone: back to the enemy (the pilot, popped out by the booth)
      // A missile in the air the same way.
      final mm = fight(layoutOf([station(Pieces.missile, 600)]), 600, 1200);
      final ms = getInAndLaunch(mm);
      ms.missile!
        ..x = 1900
        ..y = floor - 500
        ..angle = -pi / 2; // (flying up, away from everyone)
      run(mm, dt);
      expect(mm.p2.facingRight, isTrue);
    });

    test('it flies right up to the ceiling and the world\'s edges, touching them (its middle half its width from a wall)', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final r = getIn(m).drone!;
      final room = m.stations.droneEdgeRoom;
      expect(room, Drone.edgeGap);
      expect(Drone.edgeGap, 0);
      hold(m, 6, up: true);
      expect(r.body.top, closeTo(floor - m.p1.arena.ceiling + room, 0.01));
      hold(m, 3, left: true);
      expect(r.body.left, closeTo(room, 0.01));
      expect(r.x, closeTo(Drone.width / 2 + Drone.edgeGap, 0.01));
      hold(m, 8, right: true);
      expect(r.body.right, closeTo(width - room, 0.01));
      expect(r.x, closeTo(width - Drone.width / 2 - Drone.edgeGap, 0.01));
    });

    test('darts: one per press, at most every 0.15 s, the way it faces; 20 a flight, in bursts of 5 with a 3 s reload after each; empty, a press clicks and fires nothing', () {
      expect((Stations.quadDarts, Stations.quadBurst, Stations.quadReload, Drone.shootEvery), (20, 5, 3.0, 0.15));
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2300);
      final r = getIn(m).drone!;
      final shots = <double>[];
      var clicks = 0, t = 0.0;
      m.stations.onDroneShoot = (_) => shots.add(t);
      m.stations.onDroneEmpty = (_) => clicks++;
      for (; t < 15; t += dt) {
        m.p1.input.attackPressed = true; // pressed every frame
        m.update(dt);
      }
      expect(shots.length, Stations.quadDarts);
      expect(r.dartsLeft, 0);
      for (var burst = 0; burst < 4; burst++) {
        final b = shots.sublist(burst * 5, burst * 5 + 5);
        for (var i = 1; i < 5; i++) {
          expect(b[i] - b[i - 1], closeTo(Drone.shootEvery, 1.5 * dt)); // inside a burst: 0.15 s apart
        }
        if (burst > 0) expect(b.first - shots[burst * 5 - 1], closeTo(Stations.quadReload, 1.5 * dt)); // the reload
      }
      expect(clicks, greaterThan(0)); // (pressed on, empty: the click)
      final darts = m.darts.length;
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(m.darts.length, darts); // nothing fired
      m.p1.input.attack = true; // held, not pressed: nothing either
      run(m, 0.5);
      expect(m.darts.length, darts);
      // It still flies (and can be crashed into someone).
      final x = r.x;
      hold(m, 0.3, left: true);
      expect(r.x, lessThan(x));
    });

    test('a dart at chest height is a KO ("drone"); darts can be blocked', () {
      for (final block in [false, true]) {
        final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 1100);
        m.p2.input.block = block;
        final r = getIn(m).drone!;
        r.y = m.p2.body.center.dy + Drone.height / 2;
        m.p1.input.attackPressed = true;
        run(m, dt);
        expect(m.darts.single.goingRight, isTrue);
        run(m, 1);
        expect(m.p2.koCause, block ? isNull : KoCause.drone);
      }
    });

    test('one punch breaks it when it is low; a dart breaks it; then its pilot pops out', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final s = getIn(m);
      final r = s.drone!;
      hold(m, 1, down: true); // (down to its lowest: within a fist's reach)
      expect(r.resting, isTrue);
      m.p2.position.x = r.x + Fighter.bodyWidth / 2 + Drone.width / 2 + 10;
      m.p2.facingRight = false;
      run(m, dt);
      punch(m, m.p2, 1);
      expect(s.drone, isNull);
      expect(s.strikes, 0); // (the quadcopter took it, not the booth)
      expect((s.user, m.p1.inStation), (null, null));
      expect(m.p1.state, isNot(FighterState.defeated));
      final m2 = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final s2 = getIn(m2);
      final r2 = s2.drone!;
      m2.p2.facingRight = true;
      m2.darts.add(Dart.thrownBy(m2.p2));
      r2
        ..x = m2.p2.position.x + 200
        ..y = m2.p2.position.y - Fighter.bodyHeight * 0.625 + Drone.height / 2;
      run(m2, 0.5);
      expect(s2.drone, isNull);
      expect(m2.p1.inStation, isNull);
    });

    test('its dart wins the round: it stays out until the next round, hovering, and bobs up and down while its pilot dances', () {
      final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2100);
      final s = getIn(m);
      final r = s.drone!
        ..x = 1900
        ..y = floor - 40
        ..facingRight = true;
      run(m, dt);
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < 1 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
      }
      expect((m.p2.koCause, m.phase), (KoCause.drone, MatchPhase.roundOver));
      final x = r.x, y = r.y, age = r.age;
      var highest = 0.0, danced = false, downAgain = false;
      while (m.phase == MatchPhase.roundOver) {
        expect(m.stations.drones, [r]);
        expect(r.gone, isFalse);
        expect((r.x - x).abs() + (r.y - y).abs(), lessThan(60)); // (it drifts to a stop: only its drawing dances)
        danced |= m.p1.dancing;
        if (!m.p1.dancing) expect((r.danceLift, r.danceRock), (0, 0));
        highest = max(highest, r.danceLift);
        downAgain |= highest > 20 && m.p1.dancing && r.danceLift < 5;
        m.update(dt);
      }
      expect((danced, downAgain), (true, true));
      expect(highest, inInclusiveRange(20, Drone.danceHeight));
      expect(r.age, greaterThan(age + 1)); // (its rotors kept turning)
      expect(m.stations.drones, isEmpty); // the next round starts with none out
      expect((r.gone, m.p1.inStation), (true, null));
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
      expect(s.user, isNull);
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

    /// The angle of [v] from straight down, in degrees (+: leaning right).
    double fromVertical(Offset v) => atan2(v.dx, v.dy) * 180 / pi;

    test('the numbers', () {
      expect((Stations.airStrikeMissiles, Stations.airStrikeImpact, Stations.airStrikeAngle, Stations.airStrikeSpread, Stations.airStrikeStagger), (8, 2.5, 30, 300, 0.28));
      expect(Stations.airStrikeLastImpact, closeTo(4.46, 1e-9)); // (the 8 land over about 2 s)
      expect(Stations.strikeBandFade, 0.5);
      expect((StrikeMissile.speed, Stations.strikeTargetSpeed, Stations.useTime, Stations.rechargeTime, Stations.strikesToBreak), (1100, 900, 20, 10, 7));
      expect(fromVertical(Stations.strikeDirection(true)), closeTo(30, 1e-9));
      expect(fromVertical(Stations.strikeDirection(false)), closeTo(-30, 1e-9));
    });

    test('in, aim: the crosshair starts on the nearest enemy once, glides only while pushed (up to 900 px/s over 0.15 s, to a stop over 0.1 s; diagonals no faster), freely in 2D; one strike per visit: attack calls it, you pop out, it recharges 10 s', () {
      expect((Stations.strikeSpeedUp, Stations.strikeSlowDown), (0.15, 0.1));
      final m = fight(layoutOf([station(Pieces.airStrike, 1200), Piece(Pieces.ledge, {'x': 1700.0, 'height': 300.0, 'width': 240.0})]), 1200, 1900);
      final s = inStrike(m);
      expect(Offset(s.targetX, s.targetY), m.p2.body.center); // on them
      // No input: it never moves by itself (the enemy walks away; it stays).
      m.p2.position.x = 2200;
      final start = Offset(s.targetX, s.targetY);
      run(m, 3);
      expect(Offset(s.targetX, s.targetY), start);
      // Held: it speeds up over 0.15 s to 900 px/s...
      m.p1.input.up = true;
      run(m, 0.075);
      expect(s.targetVelocity.distance, closeTo(Stations.strikeTargetSpeed / 2, 70));
      run(m, 0.1);
      expect(s.targetVelocity.distance, closeTo(Stations.strikeTargetSpeed, 1e-6));
      final y = s.targetY;
      run(m, 0.1);
      expect(y - s.targetY, closeTo(Stations.strikeTargetSpeed * 0.1, 2));
      // ...let go: it slows to a stop over 0.1 s (about 45 px on), then stays.
      m.p1.input.up = false;
      final at = Offset(s.targetX, s.targetY);
      run(m, 0.1 + dt);
      expect(s.targetVelocity, Offset.zero);
      expect((at - Offset(s.targetX, s.targetY)).distance, closeTo(Stations.strikeTargetSpeed * 0.1 / 2, 10));
      final still = Offset(s.targetX, s.targetY);
      run(m, 1);
      expect(Offset(s.targetX, s.targetY), still); // (in the air: no snapping to a surface)
      // A diagonal is no faster than straight.
      run(m, 0.4, each: () {
        m.p1.input
          ..right = true
          ..down = true;
      });
      m.p1.input
        ..right = false
        ..down = false;
      expect(s.targetVelocity.distance, closeTo(Stations.strikeTargetSpeed, 1e-6));
      // Attack: called on the crosshair's centre; p1 pops out at once; the booth recharges.
      var called = 0;
      AirStrike? a;
      m.stations.onAirStrikeCalled = (x) {
        called++;
        a = x;
      };
      run(m, 0.3); // (stopped)
      final aim = Offset(s.targetX, s.targetY);
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect((called, a!.target, s.user, m.p1.inStation), (1, aim, null, null));
      expect(s.rechargeLeft, closeTo(Stations.rechargeTime, 2 * dt));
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

    test('the crosshair can go right over its own booth, and its own strike can hit and break its own booth', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 1200)]), 1200, 2300);
      final s = inStrike(m);
      final booth = s.station.rect(floor);
      expect(m.stations.clampTarget(s, booth.center, floorY: floor), booth.center); // (nothing pushes it away)
      // Glide it there: no invisible wall round the booth.
      for (var t = 0.0; t < 3 && (Offset(s.targetX, s.targetY) - booth.center).distance > 20; t += dt) {
        final off = booth.center - Offset(s.targetX, s.targetY);
        m.p1.input.stick = off / off.distance;
        m.update(dt);
      }
      m.p1.input.stick = null;
      run(m, 0.2); // (slowing to a stop on it)
      expect((Offset(s.targetX, s.targetY) - booth.center).distance, lessThan(60));
      m.p1.input.attackPressed = true;
      run(m, dt); // called: they pop out (and land back on the floor in front of it)
      expect(s.user, isNull);
      m.p1.position.x = 2000; // (out of the way)
      for (var t = 0.0; t < 6 && (m.stations.airStrikes.isNotEmpty || m.stations.strikeMissiles.isNotEmpty); t += dt) {
        m.update(dt);
      }
      expect(s.broken, isTrue); // (5 blasts at 3 strikes each: its own booth too)
    });

    test('the missiles fly 30 degrees from vertical, all from one side per strike (both sides happen), each line through the crosshair give or take the spread', () {
      final sides = <bool>{};
      for (var seed = 1; seed <= 8; seed++) {
        final m = MatchController(make(layoutOf([station(Pieces.airStrike, 300)]), 300), make(layoutOf([station(Pieces.airStrike, 300)]), 2300, facingRight: false), random: Random(seed))
          ..start(GameMode.twoPlayer);
        run(m, MatchController.countdownTime + dt);
        const target = Offset(1300, floor - 200);
        m.stations.labCallStrike(m.p1, target);
        final a = m.stations.airStrikes.single;
        sides.add(a.fromLeft);
        final last = <StrikeMissile, Offset>{};
        for (var t = 0.0; t < 5 && (m.stations.airStrikes.isNotEmpty || m.stations.strikeMissiles.isNotEmpty); t += dt) {
          for (final sm in m.stations.strikeMissiles) {
            final before = last[sm];
            if (before != null && before != sm.nose) {
              expect(fromVertical(sm.nose - before), closeTo(a.fromLeft ? 30 : -30, 0.01), reason: 'seed $seed');
            }
            last[sm] = sm.nose;
            // Its line passes within the spread of the crosshair (measured across the lines).
            final across = Stations.strikeAcross(a.fromLeft);
            final off = (sm.nose - target).dx * across.dx + (sm.nose - target).dy * across.dy;
            expect(off.abs(), lessThanOrEqualTo(Stations.airStrikeSpread + 0.01), reason: 'seed $seed');
          }
          m.update(dt);
        }
        expect(last.length, Stations.airStrikeMissiles);
      }
      expect(sides, {true, false});
    });

    test('called: the first missile HITS 2.5 s later (on the floor or up on a high ledge), the others 0.12 s apart, each where its slanted line first touches something (the match\'s dice: the same every time)', () {
      List<double> strike(int seed, {double height = 0}) {
        final pieces = [station(Pieces.airStrike, 300), if (height > 0) Piece(Pieces.ledge, {'x': 1500.0, 'height': height, 'width': 1200.0})];
        final m = MatchController(make(layoutOf(pieces), 300), make(layoutOf(pieces), 2350, facingRight: false), random: Random(seed))..start(GameMode.twoPlayer);
        run(m, MatchController.countdownTime + dt);
        final hits = <double>[], where = <Offset>[];
        var t = 0.0;
        m.onStrikeBlast = (b, _) {
          hits.add(t);
          where.add(b.centre);
        };
        m.stations.labCallStrike(m.p1, Offset(1500, floor - height - 1));
        final a = m.stations.airStrikes.single;
        final predicted = [
          for (var i = 0; i < a.offsets.length; i++) m.stations.strikeHit(m.stations.strikeStart(a.through(i), a.fromLeft, floor), a.direction, floor).$2,
        ];
        for (; t < 5 && (m.stations.airStrikes.isNotEmpty || m.stations.strikeMissiles.isNotEmpty); t += dt) {
          m.update(dt);
        }
        expect(hits.length, Stations.airStrikeMissiles, reason: 'height $height');
        expect(hits.first, closeTo(Stations.airStrikeImpact, 2 * dt), reason: 'height $height');
        for (var i = 1; i < hits.length; i++) {
          expect(hits[i] - hits[i - 1], closeTo(Stations.airStrikeStagger, 2.5 * dt), reason: 'height $height');
        }
        for (var i = 0; i < where.length; i++) {
          expect((where[i] - predicted[i]).distance, lessThan(2), reason: 'height $height missile $i');
          expect(where[i].dy, closeTo(floor - height, StrikeMissile.radius + 1), reason: 'height $height missile $i'); // (on the ledge, or the floor)
        }
        return a.offsets;
      }

      expect(strike(3), strike(3));
      expect(strike(3), isNot(strike(4)));
      strike(5, height: 600);
    });

    test('a ledge covers you only from the side the missiles come in from; on open floor they get you', () {
      // A ledge 300 up from 1100 to 1560; the player under its right end at 1500.
      final pieces = [station(Pieces.airStrike, 300), Piece(Pieces.ledge, {'x': 1330.0, 'height': 300.0, 'width': 460.0})];
      for (final left in [true, false]) {
        final m = fight(layoutOf(pieces), 300, 1500);
        m.stations.labCallStrike(m.p1, m.p2.body.center, fromLeft: left);
        untilOver(m);
        // From the left (over the ledge): covered. From the right (the open side): caught.
        expect(m.p2.state == FighterState.defeated, !left, reason: left ? 'from the left' : 'from the right');
        expect(m.stations.strikeCouldReach(m.p2.body.center, m.p2.body, floor, fromLeft: left, body: true), !left);
      }
      final open = fight(layoutOf([station(Pieces.airStrike, 300)]), 300, 1500);
      open.stations.labCallStrike(open.p1, open.p2.body.center);
      untilOver(open);
      expect(open.p2.koCause, KoCause.airStrike);
      expect(open.p2.koBy, open.p1);
    });

    test('it hits the caller too if they stand in it; down on the sea or lava it splashes and fizzles (no blast)', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 300)]), 1500, 2300);
      m.stations.labCallStrike(m.p1, m.p1.body.center);
      untilOver(m);
      expect(m.p1.koCause, KoCause.airStrike);
      expect(m.p1.koBy, isNull); // (their own)
      for (final kind in [Pieces.sea, Pieces.lava]) {
        final w = fight(layoutOf([station(Pieces.airStrike, 300), Piece(kind, {'from': 1000.0, 'to': 2000.0})]), 300, 2300);
        var fizzled = 0, blasted = 0;
        w.stations.onStrikeFizzle = (_, {required lava}) => fizzled++;
        w.onStrikeBlast = (_, _) => blasted++;
        w.stations.labCallStrike(w.p1, const Offset(1500, floor));
        untilOver(w);
        expect((fizzled, blasted), (Stations.airStrikeMissiles, 0), reason: kind.id);
      }
    });

    test('its missiles break walls, strike booths and set off mines', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 300), wall(1500, 'brick')]), 300, 2300);
      final walls = m.hazards.standingWalls.length;
      m.stations.labCallStrike(m.p1, const Offset(1500, floor - 110)); // (5 blasts on a brick wall: 3 break it)
      untilOver(m);
      expect(m.hazards.standingWalls.length, walls - 1);
      final booth = fight(layoutOf([station(Pieces.airStrike, 300), station(Pieces.missile, 1500)]), 300, 2300);
      booth.stations.labCallStrike(booth.p1, const Offset(1500, floor - 50));
      untilOver(booth);
      expect(booth.stations.all.last.broken, isTrue); // (5 blasts at 3 strikes each)
      final mines = fight(layoutOf([station(Pieces.airStrike, 300)]), 1500, 2300);
      mines.mines.add(Mine.placedBy(mines.p1)..age = Mine.armTime + 1);
      mines.p1.position.x = 300;
      run(mines, dt);
      expect(mines.mines, isNotEmpty);
      mines.stations.labCallStrike(mines.p2, const Offset(1500, floor));
      untilOver(mines);
      expect(mines.mines, isEmpty);
    });

    test('the round ending before it lands cancels it: nothing left over (2 PLAYERS: the caller knocked out ends the round)', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 1200)]), 1200, 1900);
      inStrike(m);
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
      m2.stations.labCallStrike(m2.p1, m2.p2.body.center);
      run(m2, Stations.airStrikeImpact - 0.3); // (some flying)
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
      for (final (i, x) in [300.0, 1200.0, 2000.0, 2300.0].indexed) {
        fs[i].position.x = x; // (the caller far off; the second right under it)
      }
      m.stations.labCallStrike(fs[0], fs[1].body.center);
      fs[0].takeHit(); // the caller is out (the round goes on: three left)
      untilOver(m);
      expect(m.phase, MatchPhase.fighting);
      expect(fs[1].koCause, KoCause.airStrike);
      expect(fs[1].koBy, fs[0]);
    });

    test('on every arena with one: the crosshair glides wall to wall and floor to top with no jumps (never over 20 px a frame), and stops only at the arena\'s edges', () {
      final withStrike = Arenas.all.where((a) => a.layout.stations.any((s) => s.kind == StationKind.airStrike)).toList();
      expect(withStrike.map((a) => a.id), ['treehouse', 'jadesteps', 'sphinx', 'stonegiants', 'tabletop', 'solsticestones', 'canyonedge', 'whitecaldera', 'foggate', 'cottonterraces', 'paintedhill', 'desertdrawings', 'sunrisecrater', 'caveoflight', 'forbiddencourt']);
      for (final arena in withStrike) {
        final st = Stations(arena.layout);
        final f = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(0, arena.floorY), arena: arena.layout);
        expect(st.labEnter(f, StationKind.airStrike), isTrue);
        final s = st.stateOf(f)!..downFromEntering = false; // (Down steers from the start here)
        final l = arena.layout, top = arena.floorY - st.strikeTargetTop;
        var last = Offset(s.targetX, s.targetY), biggest = 0.0;
        // Down to the floor, over to the left wall, up to the top, across to the right wall, down to the floor, and
        // back across the middle: a full sweep of the arena (its own booth included).
        for (final (dx, dy, seconds) in [(0, 1, 2.0), (-1, 0, 4.0), (0, -1, 2.0), (1, 0, 4.0), (0, 1, 2.0), (-1, -1, 5.0)]) { // (the diagonal: 5 s to cross the 2600 px Sphinx's Shadow)
          for (var t = 0.0; t < seconds; t += dt) {
            f.input
              ..left = dx < 0
              ..right = dx > 0
              ..up = dy < 0
              ..down = dy > 0;
            st.update(dt);
            if (s.user == null) {
              // (Out: the 20 s ran out, or holding Down at the floor got them out. Back in, the crosshair where it was.)
              final keep = Offset(s.targetX, s.targetY), v = s.targetVelocity;
              st.labEnter(f, StationKind.airStrike);
              s
                ..targetX = keep.dx
                ..targetY = keep.dy
                ..targetVelocity = v
                ..downFromEntering = false;
            }
            final now = Offset(s.targetX, s.targetY);
            biggest = max(biggest, (now - last).distance);
            last = now;
          }
          if (dx < 0) expect(s.targetX, l.minX + 1, reason: '${arena.id}: the left wall');
          if (dx > 0) expect(s.targetX, l.maxX - 1, reason: '${arena.id}: the right wall');
          if (dy < 0) expect(s.targetY, top, reason: '${arena.id}: the top');
          if (dy > 0 && dx == 0) expect(s.targetY, arena.floorY, reason: '${arena.id}: the floor');
        }
        expect(biggest, lessThanOrEqualTo(20), reason: arena.id);
        expect(biggest, closeTo(Stations.strikeTargetSpeed * dt, 0.5), reason: arena.id); // (full speed, never more)
      }
    });

    test('the hint over the booth: the player\'s own keys, for 2 s', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 1200), station(Pieces.missile, 600)]), 1200, 2300);
      final s = getIn(m);
      expect(FighterGame.stationHint(s, pad: false, player: 1), 'Aim with W A S D, attack to call the strike, hold S: get out');
      expect(FighterGame.stationHint(s, pad: true, player: 2), 'Aim with the stick, attack to call the strike, hold down: get out');
      final missile = m.stations.all.firstWhere((x) => x.station.kind == StationKind.missile);
      expect(FighterGame.stationHint(missile, pad: false, player: 2), 'Steer with the arrows, hold Down: get out');
      run(m, Stations.hintTime);
      expect(FighterGame.stationHint(s, pad: false, player: 1), isNull);
    });

    test('the warning band follows the slanted lines down to what they hit; the camera frames a called strike through its warning and impact', () {
      final m = fight(layoutOf([station(Pieces.airStrike, 300)]), 300, 600);
      expect(m.stations.cameraTargets, isEmpty);
      m.stations.labCallStrike(m.p1, const Offset(1800, floor - 100), fromLeft: true);
      final a = m.stations.airStrikes.single;
      final band = m.stations.strikeBand(a);
      expect(band.first.dx, lessThan(band.last.dx - 300)); // (it starts up and to the left, coming in from the left)
      expect(band.skip(2).every((p) => (p.dy - floor).abs() < 1), isTrue); // (open floor: every line ends on it)
      expect(m.stations.cameraTargets.single, m.stations.strikeZoneRect(a));
      expect(m.stations.strikeZoneRect(a).contains(a.target), isTrue);
      run(m, Stations.airStrikeImpact - 0.1); // (the crosshair still up, counting down)
      expect(m.stations.airStrikes, [a]);
      run(m, 0.3); // (the first hit, the rest still coming)
      expect(m.stations.airStrikes, [a]);
      expect(a.landed, isFalse);
      expect(m.stations.cameraTargets, isNotEmpty);
      run(m, Stations.airStrikeLastImpact - Stations.airStrikeImpact); // (the last one has landed: the band fades out)
      expect(a.landed, isTrue);
      expect(m.stations.cameraTargets, isEmpty);
      run(m, Stations.strikeBandFade + dt);
      expect(m.stations.airStrikes, isEmpty);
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
        // One station per arena (Task 10.5): test 001 a missile one, Tree House an air strike (it was a launcher), the Mall
        // a quadcopter one (it was a robot one); Task 8.7's three had two each, now one: Harbour the quadcopter, Jade Steps
        // the air strike, Paper Keep the missile.
        expect(kinds, switch (game.id) {
          'test001' => [StationKind.missile],
          'treehouse' => [StationKind.airStrike],
          'mall' => [StationKind.quadcopter],
          'harbour' => [StationKind.quadcopter],
          'jadesteps' => [StationKind.airStrike],
          'keep' => [StationKind.missile],
          'sphinx' => [StationKind.airStrike], // (Task 11.0)
          'chimes' => [StationKind.quadcopter],
          'dragonwall' => [StationKind.missile],
          'coathanger' => [StationKind.quadcopter],
          'serpentsteps' => [StationKind.missile],
          'cloudcity' => [StationKind.quadcopter],
          'lanternpalace' => [StationKind.quadcopter],
          'stonegiants' => [StationKind.airStrike],
          'longship' => [StationKind.missile],
          'tabletop' => [StationKind.airStrike],
          'clayarmy' => [StationKind.missile],
          'solsticestones' => [StationKind.airStrike],
          'canyonedge' => [StationKind.airStrike],
          'whitecaldera' => [StationKind.airStrike],
          'balloonvalley' => [StationKind.quadcopter],
          'rooftopcanal' => [StationKind.missile],
          'needlerock' => [StationKind.quadcopter],
          'forestofcolumns' => [StationKind.missile],
          'foggate' => [StationKind.airStrike],
          'doublewalls' => [StationKind.missile],
          'threesisters' => [StationKind.quadcopter],
          'pillarsofthesky' => [StationKind.quadcopter],
          'cottonterraces' => [StationKind.airStrike],
          'paintedhill' => [StationKind.airStrike],
          'ravensbridge' => [StationKind.quadcopter],
          'desertdrawings' => [StationKind.airStrike],
          'valleyofthemoon' => [StationKind.quadcopter],
          'ovalplaza' => [StationKind.missile],
          'sunrisecrater' => [StationKind.airStrike],
          'caveoflight' => [StationKind.airStrike],
          'roundhouses' => [StationKind.quadcopter],
          'thatchedvalley' => [StationKind.missile],
          'forbiddencourt' => [StationKind.airStrike],
          'twelveroads' => [StationKind.missile],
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
      expect([for (final g in Arenas.all) if (g.layout.stations.any((s) => s.kind == StationKind.airStrike)) g.id], ['treehouse', 'jadesteps', 'sphinx', 'stonegiants', 'tabletop', 'solsticestones', 'canyonedge', 'whitecaldera', 'foggate', 'cottonterraces', 'paintedhill', 'desertdrawings', 'sunrisecrater', 'caveoflight', 'forbiddencourt']);
      expect([for (final g in Arenas.all) g.layout.stations.length].every((n) => n <= 1), isTrue); // (one station per arena, Task 10.5)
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
        m.stations.labCallStrike(m.p1, const Offset(1200, floor - 60));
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

    test('a strike marked on it with a wall behind: it takes cover under a high ledge that catches the missiles, from either side (most of 10 tries each)', () {
      final l = layoutOf([
        station(Pieces.airStrike, 2200),
        wall(380, 'cement'), // (no way out to the left: too tall to jump)
        Piece(Pieces.ledge, {'x': 1300.0, 'height': 300.0, 'width': 1100.0}), // 750-1850
      ]);
      for (final left in [true, false]) {
        var survived = 0, covered = 0;
        for (var seed = 1; seed <= 10; seed++) {
          final m = cpuMatch(l, 200, 600, seed: seed); // (the player behind the wall: it can't get to them)
          m.stations.labCallStrike(m.p1, const Offset(600, floor - 60), fromLeft: left);
          for (var t = 0.0; t < 6 && (m.stations.airStrikes.any((a) => !a.landed) || m.stations.strikeMissiles.isNotEmpty); t += dt) {
            m.update(dt);
          }
          if (m.p2.state == FighterState.defeated) continue;
          survived++;
          if (m.p2.position.x >= 750 && m.p2.position.x <= 1850 && m.p2.heightAboveFloor < 1) covered++;
        }
        expect(survived, greaterThanOrEqualTo(6), reason: left ? 'from the left' : 'from the right'); // (a misjudging one may run the short way)
        expect(covered, greaterThanOrEqualTo(5), reason: left ? 'from the left' : 'from the right'); // (most under the ledge; a few others found a safe spot by the wall)
      }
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
      for (var t = 0.0; t < Stations.airStrikeLastImpact + 0.5 && m.phase == MatchPhase.fighting; t += dt) {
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
      final m = cpuMatch(l, 600, 1600, level: keen); // (far enough that the quadcopter is down at its fists' height when they meet)
      final s = getIn(m);
      run(m, dt); // (S / Down from getting in let go)
      run(m, 0.15, each: () => m.p1.input.right = true); // (off its own booth's roof)
      run(m, 0.1, each: () => m.p1.input.down = true); // down to the CPU's chest (it is on its way to the booth)...
      m.p1.input.down = false;
      run(m, 5, each: () => m.p1.input.right = true); // ...and flying at it
      expect(s.drone, isNull);
      expect(m.p2.state, isNot(FighterState.defeated));
      expect((m.phase, m.roundsStarted), (MatchPhase.fighting, 1)); // (still the same round: the quadcopter never reached it)
    });
  });
}
