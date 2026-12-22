import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/scale.dart';

const dt = 1 / 60;
const floor = 600.0;

Fighter make(double x, {bool facingRight = true, ArenaLayout layout = ArenaLayout.empty}) => Fighter(
    color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor), arena: layout);

/// A 2 PLAYERS match with p1 at [x1] and p2 at [x2], skipped to "FIGHT!".
MatchController fight(double x1, double x2, {int seed = 1}) {
  final m = MatchController(make(x1), make(x2, facingRight: false), random: Random(seed))..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  return m;
}

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    m.update(dt);
  }
}

/// Put an item on the floor at [x], as if it had just appeared.
void drop(FloorPickup s, double x) {
  s.x = x;
  s.timeLeft = FloorPickup.lifeTime;
}

/// Seconds until the next item lands on the floor of [s].
double waitFor(FloorPickup s, Fighter a, Fighter b, {bool inUse = false}) {
  var t = 0.0;
  while (!s.onFloor && t < 30) {
    s.update(dt, [a, b], inUse: inUse);
    t += dt;
  }
  return t;
}

/// A grenade let go of just above the floor at [x] (it bursts on the next frame or two), as if [thrower] threw it.
Bomb landingAt(Fighter thrower, double x, {double above = 1}) =>
    Bomb.droppedAt(thrower, x, thrower.floorY - BombPickup.size / 2 - above);

/// [f] presses attack, holds it [hold] seconds and lets go (in match [m]). Returns the grenade thrown.
Bomb throwIn(MatchController m, Fighter f, double hold) {
  f.input
    ..attackPressed = true
    ..attack = true;
  m.update(dt); // the press: winding up starts
  while (f.throwHold < hold - 1e-6) {
    m.update(dt);
  }
  f.input.attack = false;
  m.update(dt); // let go: it leaves the hand...
  m.update(dt); // ...and starts flying
  return m.bomb!;
}

/// Fly [b] by itself until it touches the ground; returns the seconds it took and whether update() said "burst".
(double, bool) flyToGround(Bomb b, {double limit = 5}) {
  var t = 0.0;
  var burst = false;
  while (!b.landed && t < limit) {
    burst = b.update(dt);
    t += dt;
  }
  return (t, burst);
}

/// Seconds of fight until the bomb bursts (or [limit]), and who it caught.
(double, List<Fighter>) untilBurst(MatchController m, {double limit = 3}) {
  List<Fighter>? caught;
  m.onBurst = (_, c) => caught = c;
  var t = 0.0;
  while (caught == null && t < limit) {
    m.update(dt);
    t += dt;
  }
  return (t, caught ?? const []);
}

void main() {
  // (Grenades land exactly where they are aimed here, as before Task 9.0: the spread has its own tests, grenade_zone_test.dart.)
  setUp(() => Bomb.grenadeSpreadOn = false);
  tearDown(() => Bomb.grenadeSpreadOn = true);

  group('spawning', () {
    test("the round's first bomb appears after 4 to 7 s", () {
      for (var seed = 0; seed < 20; seed++) {
        final s = BombPickup(random: Random(seed));
        expect(waitFor(s, make(100), make(1200)), inInclusiveRange(BombPickup.minWait, BombPickup.maxWait + dt));
      }
    });

    test('later bombs take 8 to 12 s after the last one went away or burst', () {
      for (var seed = 0; seed < 20; seed++) {
        final s = BombPickup(random: Random(seed));
        final a = make(100), b = make(1200);
        waitFor(s, a, b);
        while (s.onFloor) {
          s.update(dt, [a, b]); // nobody picks it up: it goes after 8 s
        }
        expect(waitFor(s, a, b), inInclusiveRange(BombPickup.laterMinWait, BombPickup.laterMaxWait + dt));

        a.pickUpBomb(); // picked up, held...
        s.x = null;
        for (var t = 0.0; t < 20; t += dt) {
          s.update(dt, [a, b]);
        }
        a.holdsBomb = false; // ...thrown, and flying for a while: still no new one
        for (var t = 0.0; t < 20; t += dt) {
          s.update(dt, [a, b], inUse: true);
          expect(s.onFloor, isFalse);
        }
        // Burst: the long wait starts now.
        expect(waitFor(s, a, b), inInclusiveRange(BombPickup.laterMinWait, BombPickup.laterMaxWait + dt));
      }
    });

    test('the stick and the bomb have their own timers and can both lie on the floor', () {
      final m = fight(100, 1200);
      run(m, BombPickup.maxWait + 0.1); // the stick came at 1-3 s and lasts 8 s
      expect(m.stick.onFloor, isTrue);
      expect(m.bombPickup.onFloor, isTrue);
      expect((m.stick.x! - m.bombPickup.x!).abs(), greaterThanOrEqualTo(FloorPickup.itemGap));
    });

    test('a new item keeps 150 px from an item on the floor (and 200 px from both fighters)', () {
      final s = BombPickup(random: Random(5));
      final r = Random(2);
      for (var i = 0; i < 500; i++) {
        double spot() => Fighter.minX + r.nextDouble() * (Fighter.maxX - Fighter.minX);
        final a = spot(), b = spot(), other = spot();
        final x = s.spawnX([a, b], others: [other]);
        if (x == null) continue; // no room this time: it tries again next frame
        expect((x - other).abs(), greaterThanOrEqualTo(FloorPickup.itemGap));
        expect((x - a).abs(), greaterThanOrEqualTo(FloorPickup.minDistance));
        expect((x - b).abs(), greaterThanOrEqualTo(FloorPickup.minDistance));
      }
    });

    test('one item at a time: with a stick you walk over the bomb, and the other way round', () {
      final m = fight(300, 1000);
      m.p1.pickUpStick();
      drop(m.bombPickup, 300);
      run(m, dt);
      expect(m.p1.holdsBomb, isFalse);
      expect(m.bombPickup.onFloor, isTrue); // still there for the other player

      final n = fight(300, 1000);
      n.p1.pickUpBomb();
      drop(n.stick, 300);
      run(n, dt);
      expect(n.p1.holdsStick, isFalse);
      expect(n.stick.onFloor, isTrue);
    });

    test('walking over a bomb picks it up', () {
      final m = fight(300, 1000);
      Fighter? picked;
      m.onPickup = (f) => picked = f;
      drop(m.bombPickup, 450);
      m.p1.input.right = true;
      run(m, 0.5);
      expect(m.p1.holdsBomb, isTrue);
      expect(picked, m.p1);
    });
  });

  group('throwing (hold attack to aim)', () {
    test('pressing attack winds up: no throw yet, half-speed walking, no jump, block or dash; letting go throws', () {
      final m = fight(300, 1000);
      Fighter? thrower;
      m.onThrow = (f) => thrower = f;
      m.p1.pickUpBomb();
      m.p1.input
        ..attackPressed = true
        ..attack = true;
      run(m, dt);
      expect((m.p1.isWindingUp, m.p1.holdsBomb, m.bomb), (true, true, null));
      m.p1.input
        ..right = true
        ..jumpPressed = true
        ..dashPressed = true;
      final x = m.p1.position.x;
      run(m, 0.25);
      expect(m.p1.position.x - x, closeTo(Fighter.walkSpeed * Fighter.windupWalkFactor * 0.25, 8)); // half speed
      expect((m.p1.isAirborne, m.p1.state), (false, FighterState.walking)); // no jump, no dash
      m.p1.input
        ..right = false
        ..block = true;
      run(m, dt);
      expect(m.p1.isBlocking, isFalse);
      expect(m.p1.facingRight, isTrue); // still facing the opponent
      m.p1.input
        ..block = false
        ..attack = false; // let go
      run(m, dt);
      expect((m.p1.state, m.p1.bombsLeft, m.p1.isWindingUp, thrower), (FighterState.throwing, Fighter.grenadesPerPickup - 1, false, m.p1)); // (the next of the pickup still in hand)
      run(m, dt);
      expect(m.bomb, isNotNull);
    });

    test('hold time sets the distance, a ping-pong: 150 px -> 1000 px (1 s) -> 150 px (2 s) -> 1000 px (3 s)...', () {
      expect((Bomb.tapDistance, Bomb.maxDistance, Bomb.fullHoldTime), (150, 1000, 1.0));
      // The slide: out to the far end, back, out again; slowing a little near both ends.
      for (final (hold, distance) in [(0.0, 150.0), (0.5, 575.0), (1.0, 1000.0), (1.5, 575.0), (2.0, 150.0), (2.5, 575.0), (3.0, 1000.0), (4.0, 150.0)]) {
        expect(Bomb.distanceFor(hold), closeTo(distance, 1e-6), reason: 'hold $hold');
      }
      expect(Bomb.distanceFor(0.1) - 150, lessThan(0.1 * 850)); // (eased: slower than a straight slide near the ends...)
      expect(Bomb.distanceFor(0.5) - Bomb.distanceFor(0.4), greaterThan(0.1 * 850)); // (...faster in the middle)
      var last = Bomb.distanceFor(0);
      for (var hold = dt; hold < 4; hold += dt) { // (it only grows on the way out, only shrinks on the way back)
        final d = Bomb.distanceFor(hold);
        expect(d >= last, Bomb.aimGrowing(hold - dt / 2), reason: 'hold $hold');
        expect(d, inInclusiveRange(150, 1000));
        last = d;
      }
      // holdFor: the first time on the way out.
      for (final distance in [150.0, 384.0, 700.0, 1000.0]) {
        final hold = Bomb.holdFor(distance);
        expect(hold, inInclusiveRange(0, Bomb.fullHoldTime));
        expect(Bomb.distanceFor(hold), closeTo(distance, 1e-6));
      }
      // Real flights land there (flat floor, both ways).
      for (final (hold, distance) in [(0.0, 150.0), (0.5, 575.0), (1.0, 1000.0), (1.5, 575.0), (2.0, 150.0)]) {
        for (final facingRight in [true, false]) {
          final from = facingRight ? 200.0 : 1150.0; // (room for 1000 px either way)
          final b = Bomb.thrownBy(make(from, facingRight: facingRight), hold: hold);
          final (_, burst) = flyToGround(b);
          expect(burst, isTrue);
          expect((b.x - from).abs(), closeTo(distance, 15), reason: 'hold $hold'); // (it starts a little above the feet: a 1000 px one ends ~10 px long)
        }
      }
      // ...and through the fighter in a match: letting go throws the distance shown at that moment.
      for (final (hold, distance) in [(0.0, 150.0), (1.0, 1000.0), (1.6, Bomb.distanceFor(1.6)), (2.0, 150.0)]) {
        final m = fight(200, 1250);
        m.p1.pickUpBomb();
        final b = throwIn(m, m.p1, hold);
        expect(m.p1.lastThrowHold, closeTo(hold, 1e-6));
        expect(b.landingX - 200, closeTo(distance, 15), reason: 'hold $hold'); // (a 1000 px one ends ~10 px long)
      }
    });

    test('no throw by itself: holding attack 5 s throws nothing (still winding up, walking at half speed)', () {
      final m = fight(200, 1250);
      m.p1.pickUpBomb();
      m.p1.input
        ..attackPressed = true
        ..attack = true; // and never let go
      run(m, 5);
      expect((m.bomb, m.p1.isWindingUp, m.p1.bombsLeft), (null, true, Fighter.grenadesPerPickup));
      expect(m.p1.throwHold, closeTo(5, 0.05));
      // Letting go now throws at what the aim shows (5 s: out, back, out, back, out: the far end).
      m.p1.input.attack = false;
      run(m, 2 * dt);
      expect(m.bomb, isNotNull);
      expect(m.bomb!.landingX - 200, closeTo(Bomb.distanceFor(m.p1.lastThrowHold), 15));
    });

    test('knocked out while aiming: nothing is thrown', () {
      final m = fight(300, 1250);
      m.p1.pickUpBomb();
      m.p1.input
        ..attackPressed = true
        ..attack = true;
      run(m, 0.5);
      expect(m.p1.isWindingUp, isTrue);
      m.p1.takeHit(cause: KoCause.punch);
      m.p1.input.attack = false;
      run(m, 0.5);
      expect(m.bomb, isNull);
    });

    test('the aiming arc ends where it really lands (within 10 px): on flat floor and on a ledge', () {
      // Flat floor, several holds.
      for (final hold in [0.0, 0.3, 0.6, 1.0]) {
        final f = make(400);
        final aim = Bomb.preview(f, hold);
        final b = Bomb.thrownBy(f, hold: hold);
        flyToGround(b);
        expect((aim.landing - b.centre).distance, lessThan(10), reason: 'hold $hold');
        expect(aim.path.first, Offset(400, floor - BombPickup.size / 2));
      }
      // Onto a low ledge in a real match: the arc's cross says the ledge, and it bursts there.
      const ledge = Ledge(centreX: 800, width: 240, height: 120);
      const layout = ArenaLayout(ledges: [ledge]);
      final p1 = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(400, floor), arena: layout);
      final p2 = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(1200, floor), arena: layout);
      final m = MatchController(p1, p2, random: Random(1))..start(GameMode.twoPlayer);
      run(m, MatchController.countdownTime + dt);
      m.hazards.fansOn = false;
      p1.pickUpBomb();
      const hold = 0.5; // ~460 px on flat ground: comes down on the ledge (680-920) on the way
      final aim = Bomb.preview(p1, hold);
      expect(aim.landing.dy, closeTo(floor - ledge.height - BombPickup.size / 2, 0.5));
      Bomb? burst;
      m.onBurst = (b, _) => burst = b;
      throwIn(m, p1, hold);
      run(m, 1.5);
      expect(burst, isNotNull);
      expect(burst!.onLedge, ledge);
      expect((burst!.centre - aim.landing).distance, lessThan(10));
    });
  });

  group('bursting on the ground', () {
    test('it bursts the moment it touches the floor, not before (no fuse)', () {
      final b = Bomb.thrownBy(make(300), hold: 0.5);
      final (t, burst) = flyToGround(b);
      expect(burst, isTrue);
      expect(b.burst, isTrue);
      expect(b.y, floor - BombPickup.size / 2);
      expect(t, greaterThan(0.3));
    });

    test('...on a ledge, on a lift or ferry, and on an island between stretches of sea', () {
      const ledge = Ledge(centreX: 640, width: 300, height: 100);
      final onLedge = Bomb.droppedAt(make(640, layout: const ArenaLayout(ledges: [ledge])), 640, floor - 300);
      expect(flyToGround(onLedge).$2, isTrue);
      expect(onLedge.onLedge, ledge);

      const lift = MovingPlatform(fromX: 640, fromHeight: 150, toX: 640, toHeight: 400);
      const liftLayout = ArenaLayout(platforms: [lift]);
      final rider = make(640, layout: liftLayout)..hazards = Hazards(liftLayout);
      final onLift = Bomb.droppedAt(rider, 640, floor - 600);
      expect(flyToGround(onLift).$2, isTrue);
      expect(onLift.onLedge, isA<PlatformLedge>());
      expect(onLift.y, closeTo(floor - 150 - BombPickup.size / 2, 0.5));

      const islands = ArenaLayout(sea: [Sea(fromX: 200, toX: 500), Sea(fromX: 900, toX: 1100)]);
      final onIsland = Bomb.droppedAt(make(700, layout: islands), 700, floor - 200);
      expect(flyToGround(onIsland).$2, isTrue);
      expect(onIsland.inSea, isFalse);
    });

    test('...and on top of a paper screen', () {
      const screen = Barrier(centreX: 640, width: 60, height: 120);
      final b = Bomb.droppedAt(make(400, layout: const ArenaLayout(barriers: [screen])), 640, floor - 400);
      expect(flyToGround(b).$2, isTrue);
      expect(b.y, closeTo(floor - 120 - BombPickup.size / 2, 0.5));
    });

    test('it fizzles in the sea and in lava: no blast', () {
      for (final lava in [false, true]) {
        final layout = ArenaLayout(sea: [Sea(fromX: 600, toX: 1000, lava: lava)]);
        final b = Bomb.droppedAt(make(400, layout: layout), 800, floor - 200);
        expect(flyToGround(b).$2, isFalse);
        expect((b.inSea, b.burst), (true, false), reason: 'lava $lava');
        expect(Bomb.preview(make(400, layout: layout), 0.4).inSea, isTrue); // the cross knows it too (~400 px: in the water)
      }
    });

    test('no timed burst: even 5 s in the air it hasn\'t gone off', () {
      final b = Bomb.droppedAt(make(300), 300, floor - 100000); // a very long way up
      for (var t = 0.0; t < 5; t += dt) {
        expect(b.update(dt), isFalse);
      }
      expect((b.burst, b.landed), (false, false));
    });

    test('it flies past a fighter without touching them: it only bursts on the ground beyond', () {
      final m = fight(300, 1250);
      m.p2.position.x = 500; // standing right in the path of a ~400 px throw
      m.p1.pickUpBomb();
      final b = throwIn(m, m.p1, Bomb.holdFor(400));
      Bomb? burst;
      m.onBurst = (bb, _) => burst = bb;
      run(m, 1.2);
      expect(burst, b);
      expect(b.x - 300, closeTo(400, 10)); // where it came down, not where p2 stood
      expect(m.p2.state, isNot(FighterState.defeated)); // (p2 at 500 is out of a blast at 700)
    });
  });

  group('bouncing', () {
    test('off the world\'s side: back with 60% of its speed, then it bursts on the floor', () {
      final b = Bomb.thrownBy(make(1000), hold: 0.8); // 650 px would end at 1650: the wall is at 1220
      final (_, burst) = flyToGround(b);
      expect(burst, isTrue);
      expect(Bomb.wallBounce, 0.6);
      expect(b.x, lessThan(Fighter.maxX - 100)); // came back off the wall
    });

    test('off a paper wall, a barrier\'s side and the ceiling, without bursting there', () {
      for (final layout in [
        const ArenaLayout(walls: [Barrier(centreX: 700, width: 40, height: 600)]),
        const ArenaLayout(barriers: [Barrier(centreX: 700, width: 60, height: 600)]),
      ]) {
        final f = make(400, layout: layout);
        if (layout.walls.isNotEmpty) f.hazards = Hazards(layout);
        final b = Bomb.thrownBy(f, hold: 0.8);
        var maxX = 0.0;
        while (!b.landed) {
          expect(b.update(dt) && !b.landed, isFalse); // never bursts in the air
          maxX = max(maxX, b.x);
        }
        expect(b.burst, isTrue);
        expect(maxX, lessThanOrEqualTo(700 - 20 - BombPickup.size / 2 + 0.5)); // stopped at the wall's side
        expect(b.x, lessThan(maxX)); // and came back
      }
      // A low ceiling: it bounces down off it, never above it, and bursts on the floor.
      const roofed = ArenaLayout(ceiling: 200);
      final b = Bomb.thrownBy(make(300, layout: roofed), hold: 0.8);
      var highest = double.infinity;
      while (!b.landed) {
        b.update(dt);
        highest = min(highest, b.y);
      }
      expect(highest, closeTo(floor - 200 + BombPickup.size / 2, 1));
      expect((b.burst, b.y), (true, floor - BombPickup.size / 2));
    });

    test('one-way ledges are flown up through from below', () {
      const ledge = Ledge(centreX: 450, width: 200, height: 60); // low, right over the start of the arc
      final b = Bomb.thrownBy(make(400, layout: const ArenaLayout(ledges: [ledge])), hold: Bomb.holdFor(650));
      flyToGround(b);
      expect(b.onLedge, isNull);
      expect(b.x - 400, closeTo(650, 10)); // as if the ledge wasn't there
    });
  });

  group('the blast', () {
    test('it catches a fighter inside the blast (about 112 px) and misses one outside', () {
      expect(Bomb.blastRadius, 150 * fighterScale); // 112.5 at fighterScale 0.75
      final thrower = make(100);
      final f = make(700); // body from 670 to 730
      final atFloor = floor - BombPickup.size / 2;
      expect(Bomb.droppedAt(thrower, f.body.right + Bomb.blastRadius - 5, atFloor).catches(f), isTrue);
      expect(Bomb.droppedAt(thrower, f.body.right + Bomb.blastRadius + 5, atFloor).catches(f), isFalse);
    });

    test('a caught fighter is knocked out (with hit stop), and the round ends', () {
      final m = fight(200, 800);
      m.bomb = landingAt(m.p1, 880);
      final (_, caught) = untilBurst(m);
      expect(caught, [m.p2]);
      expect(m.p2.state, FighterState.defeated);
      expect(m.hitStopLeft, greaterThan(0));
      run(m, 0.2);
      expect(m.lastRoundWinner, 1);
    });

    test('it can catch the thrower: dash after your own short throw and you lose', () {
      final m = fight(600, 1200);
      m.p1.pickUpBomb();
      throwIn(m, m.p1, 0); // ~150 px ahead (just clear of your own blast if you stay put)
      run(m, Fighter.throwTime);
      m.p1.input
        ..dashPressed = true // dash after it
        ..right = true;
      final (_, caught) = untilBurst(m);
      expect(caught, [m.p1]);
      run(m, 0.2);
      expect(m.lastRoundWinner, 2);
    });

    test('both caught on the same frame is a draw', () {
      final m = fight(700, 820);
      m.bomb = landingAt(m.p1, 760);
      final (_, caught) = untilBurst(m);
      expect(caught, [m.p1, m.p2]);
      run(m, 0.2);
      expect(m.phase, MatchPhase.roundOver);
      expect(m.lastRoundWinner, 0);
    });

    test('blocking does not protect', () {
      final m = fight(200, 800);
      m.p2.input.block = true;
      run(m, dt);
      expect(m.p2.isBlocking, isTrue);
      m.bomb = landingAt(m.p1, 800);
      final (_, caught) = untilBurst(m);
      expect(caught, [m.p2]);
    });

    test('a fighter high enough in a jump is not caught (one who stays down is)', () {
      for (final jump in [true, false]) {
        final m = fight(200, 800);
        m.bomb = landingAt(m.p1, 800, above: 135); // comes down right underneath in ~0.35 s: the top of a jump
        m.p2.input.jumpPressed = jump;
        final (_, caught) = untilBurst(m);
        expect(caught, jump ? isEmpty : [m.p2]);
      }
    });

    test('a holder punched before throwing is knocked out, and the grenade just disappears', () {
      final m = fight(600, 600 + 120 * fighterScale);
      m.p2.pickUpBomb();
      var bursts = 0;
      m.onBurst = (_, _) => bursts++;
      m.p1.input.attackPressed = true;
      run(m, 0.3);
      expect(m.lastRoundWinner, 1);
      expect(m.p2.holdsBomb, isFalse);
      expect(m.bomb, isNull);
      run(m, 3);
      expect(bursts, 0);
    });

    test('...the same while winding up: punched mid wind-up, it is lost with no burst', () {
      final m = fight(600, 600 + 120 * fighterScale);
      m.p2.pickUpBomb();
      m.p2.input
        ..attackPressed = true
        ..attack = true; // winding up...
      run(m, dt);
      expect(m.p2.isWindingUp, isTrue);
      var bursts = 0;
      m.onBurst = (_, _) => bursts++;
      m.p1.input.attackPressed = true; // ...and punched
      run(m, 0.3);
      expect((m.lastRoundWinner, m.p2.holdsBomb, m.p2.isWindingUp, m.bomb), (1, false, false, null));
      run(m, 3);
      expect(bursts, 0);
    });

    test('throwing it away (S / Down) while winding up cancels the throw: it is gone', () {
      final m = fight(300, 1000);
      m.p1.pickUpBomb();
      m.p1.input
        ..attackPressed = true
        ..attack = true;
      run(m, 0.3);
      m.p1.input.throwAwayPressed = true;
      run(m, dt);
      expect((m.p1.holdsBomb, m.p1.isWindingUp), (false, false));
      m.p1.input.attack = false; // letting go now throws nothing
      run(m, 2);
      expect(m.bomb, isNull);
    });

    test('a new round, the end of a round and the title screen remove every grenade', () {
      final m = fight(300, 1000);
      m.p1.pickUpBomb();
      drop(m.bombPickup, 600);
      m.bomb = Bomb.thrownBy(m.p2);
      m.restart();
      expect(m.p1.holdsBomb, isFalse);
      expect(m.bombPickup.onFloor, isFalse);
      expect(m.bomb, isNull);
      expect(m.bombPickup.waitLeft, inInclusiveRange(BombPickup.minWait, BombPickup.maxWait));

      // A grenade still flying when someone is punched goes away with the round.
      final n = fight(600, 600 + 120 * fighterScale);
      n.bomb = Bomb.thrownBy(n.p2, hold: 0.8);
      n.p1.input.attackPressed = true;
      run(n, 0.3);
      expect(n.phase, MatchPhase.roundOver);
      expect(n.bomb, isNull);
    });
  });

  group('CPU', () {
    const keen = CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 130, aggression: 1, aimError: 0);

    /// A Survival match: the player at [humanX] standing still, the CPU (at [level]) at [cpuX] holding a grenade.
    MatchController withGrenade(double humanX, double cpuX, CpuLevel level, {int seed = 1}) {
      final m = MatchController(make(humanX), make(cpuX, facingRight: false),
          cpu: CpuBrain(level, random: Random(seed)), levelFor: (_) => level, random: Random(seed))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      m.p2.pickUpBomb();
      return m;
    }

    test('it holds attack just long enough for the grenade to come down at the player, within its aim error', () {
      for (final error in [0.0, 60.0]) {
        final level = CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 130, aggression: 1, aimError: error);
        for (var seed = 1; seed <= 6; seed++) {
          for (final gap in [300.0, 450.0, 600.0]) {
            final m = withGrenade(1200 - gap, 1200, level, seed: seed);
            final humanX = m.p1.position.x;
            for (var t = 0.0; t < 3 && m.bomb == null; t += dt) {
              m.update(dt);
            }
            expect(m.bomb, isNotNull, reason: 'gap $gap seed $seed');
            final landing = m.bomb!.landingX;
            expect((landing - humanX).abs(), lessThanOrEqualTo(error + 12), reason: 'gap $gap seed $seed error $error');
          }
        }
      }
      // Early Survival opponents miss by more than later ones.
      expect(CpuLevel.forOpponent(1).aimError, greaterThan(CpuLevel.forOpponent(10).aimError));
    });

    test('too close it steps back, too far it walks in', () {
      for (final (gap, right) in [(150.0, true), (1050.0, false)]) { // (too far: past a full 1000 px throw)
        final human = make(200), cpu = make(200 + gap, facingRight: false)..pickUpBomb();
        CpuBrain(keen, random: Random(1)).think(dt, cpu, human);
        expect(cpu.input.attackPressed, isFalse, reason: 'gap $gap');
        expect(right ? cpu.input.right : cpu.input.left, isTrue, reason: 'gap $gap');
      }
    });

    test('it never throws where it would be caught in its own blast (a tall wall right in front)', () {
      const wall = Barrier(centreX: 900, width: 40, height: 2000);
      const layout = ArenaLayout(barriers: [wall]);
      final human = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, floor), arena: layout);
      final cpu = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(980, floor), arena: layout)
        ..pickUpBomb();
      final brain = CpuBrain(keen, random: Random(1));
      for (var t = 0.0; t < 1; t += dt) {
        brain.think(dt, cpu, human);
        expect(cpu.input.attackPressed, isFalse); // every throw would bounce back onto it
        cpu.input.clear();
      }
    });

    test('it runs from where a flying grenade will land, not from where it is now', () {
      // The player throws from 200 towards the CPU at 450; a 0.5 s hold lands near 670, behind the CPU.
      final human = make(200), cpu = make(450, facingRight: false);
      final bomb = Bomb.thrownBy(human, hold: 0.5);
      for (var i = 0; i < 6; i++) {
        bomb.update(dt); // still flying, between the two
      }
      expect(bomb.x, lessThan(cpu.position.x));
      expect(bomb.landingX, greaterThan(cpu.position.x));
      CpuBrain(keen, random: Random(1)).think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.left, isTrue); // back towards the player, away from the landing spot
    });

    test('it ignores a grenade coming down far away', () {
      final human = make(200), cpu = make(1100, facingRight: false);
      final bomb = Bomb.thrownBy(human, hold: 0.2); // ~250 px: lands near 450
      bomb.update(dt);
      CpuBrain(keen, random: Random(1)).think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.right, isFalse);
    });

    test('trapped against the edge, it jumps just before the grenade lands', () {
      final human = make(400), cpu = make(Fighter.maxX, facingRight: false);
      final bomb = Bomb.droppedAt(human, Fighter.maxX - 60, floor - 600); // coming down right by it
      bomb
        ..zoneNear = bomb.landingSpot // (its zone: just that spot, the spread being off here)
        ..zoneFar = bomb.landingSpot;
      final brain = CpuBrain(keen, random: Random(1));
      brain.think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.jumpPressed, isFalse); // too early: it would come back down before the blast
      while (bomb.timeToLand > CpuBrain.jumpWhenLandingIn - dt) {
        bomb.update(dt);
      }
      brain.think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.jumpPressed, isTrue);
    });

    test('it steps out of the player\'s landing cross while they wind up', () {
      final m = withGrenade(300, 700, const CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 130, aggression: 0));
      m.p2.holdsBomb = false; // (only the player has one)
      m.p1.pickUpBomb();
      m.p1.input
        ..attackPressed = true
        ..attack = true; // winding up: after ~0.4 s the cross is right on the CPU (~400 px)
      final start = m.p2.position.x;
      var moved = false;
      for (var t = 0.0; t < 0.9; t += dt) {
        m.update(dt);
        final aim = Bomb.preview(m.p1, m.p1.throwHold);
        if (Bomb.blastAt(aim.landing, m.p2.body)) continue; // (not under the cross yet)
        moved |= m.p2.position.x != start;
      }
      expect(m.p2.position.x, isNot(start));
      expect(moved || m.p2.position.x != start, isTrue);
      final aim = Bomb.preview(m.p1, m.p1.throwHold);
      expect(Bomb.blastAt(aim.landing, m.p2.body), isFalse); // out of it by now
    });

    test('in a Survival match it picks up a grenade, throws it and runs from it', () {
      final m = MatchController(make(200), make(700, facingRight: false),
          cpu: CpuBrain(keen, random: Random(1)), levelFor: (_) => keen, random: Random(1))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      drop(m.bombPickup, 900);
      for (var t = 0.0; t < 4 && m.bomb == null; t += dt) {
        m.update(dt);
      }
      expect(m.bomb?.thrower, m.p2);
      expect((m.bomb!.landingX - m.p1.position.x).abs(), lessThan(20));
    });
  });
}
