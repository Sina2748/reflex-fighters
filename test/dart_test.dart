import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/scale.dart';

const dt = 1 / 60;
const floor = 600.0;

Fighter make(double x, {bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor));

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

void step(Fighter f, double seconds, Fighter other) {
  for (var t = 0.0; t < seconds; t += dt) {
    f.step(dt, other);
  }
}

/// Put an item on the floor at [x], as if it had just appeared.
void drop(FloorPickup s, double x) {
  s.x = x;
  s.timeLeft = FloorPickup.lifeTime;
}

/// Seconds until the next item lands on the floor of [s].
double waitFor(FloorPickup s, Fighter a, Fighter b) {
  var t = 0.0;
  while (!s.onFloor && t < 30) {
    s.update(dt, [a, b]);
    t += dt;
  }
  return t;
}

/// p1 throws one dart (p1 must hold darts).
void throwDart(MatchController m) {
  m.p1.input.attackPressed = true;
  run(m, dt);
}

void main() {
  group('spawning', () {
    test("the round's first bundle appears after 5 to 8 s", () {
      for (var seed = 0; seed < 20; seed++) {
        final s = DartPickup(random: Random(seed));
        expect(waitFor(s, make(100), make(1200)), inInclusiveRange(DartPickup.minWait, DartPickup.maxWait + dt));
      }
    });

    test('later bundles take 8 to 12 s after the last one went away or was used up', () {
      for (var seed = 0; seed < 20; seed++) {
        final s = DartPickup(random: Random(seed));
        final a = make(100), b = make(1200);
        waitFor(s, a, b);
        while (s.onFloor) {
          s.update(dt, [a, b]); // nobody picks it up: it goes after 8 s
        }
        expect(waitFor(s, a, b), inInclusiveRange(DartPickup.laterMinWait, DartPickup.laterMaxWait + dt));

        a.pickUpDarts(); // picked up: no new bundle while darts are left
        s.x = null;
        for (var t = 0.0; t < 20; t += dt) {
          s.update(dt, [a, b]);
          expect(s.onFloor, isFalse);
        }
        a.dartsLeft = 0; // the last dart is thrown: the long wait starts now
        expect(waitFor(s, a, b), inInclusiveRange(DartPickup.laterMinWait, DartPickup.laterMaxWait + dt));
      }
    });

    test('the stick, the bomb and the darts can lie on the floor at once, 150 px apart', () {
      final m = fight(100, 1200);
      run(m, DartPickup.maxWait + 0.1);
      final xs = m.itemsOnFloor;
      expect([m.stick.onFloor, m.bombPickup.onFloor, m.dartPickup.onFloor], [true, true, true]);
      expect(xs.length, greaterThanOrEqualTo(3)); // (a jetpack or mine may be out by now too)
      for (final a in xs) {
        for (final b in xs) {
          if (a != b) expect((a - b).abs(), greaterThanOrEqualTo(FloorPickup.itemGap));
        }
      }
    });

    test('walking over a bundle picks up 3 darts, but not with another item in hand', () {
      final m = fight(300, 1000);
      drop(m.dartPickup, 300);
      run(m, dt);
      expect(m.p1.dartsLeft, Fighter.dartsPerBundle);

      final n = fight(300, 1000);
      n.p1.pickUpStick();
      drop(n.dartPickup, 300);
      run(n, dt);
      expect(n.p1.holdsDarts, isFalse);
      expect(n.dartPickup.onFloor, isTrue); // still there for the other player

      final o = fight(300, 1000);
      o.p1.pickUpDarts();
      drop(o.bombPickup, 300);
      run(o, dt);
      expect(o.p1.holdsBomb, isFalse);
    });
  });

  group('throwing', () {
    test('3 throws, then attack is a punch again', () {
      final f = make(300)..pickUpDarts();
      final far = make(1200, facingRight: false);
      for (var i = 0; i < 3; i++) {
        f.input.attackPressed = true;
        f.step(dt, far);
        expect(f.state, FighterState.throwing);
        expect(f.threwDart, isTrue);
        f.threwDart = false;
        expect(f.dartsLeft, 2 - i);
        step(f, 0.5, far);
      }
      f.input.attackPressed = true;
      f.step(dt, far);
      expect(f.state, FighterState.attacking);
    });

    test("a throw takes 0.10 s, and the next can't come for 0.25 s more", () {
      final f = make(300)..pickUpDarts();
      final far = make(1200, facingRight: false);
      f.input.attackPressed = true;
      f.step(dt, far);
      step(f, Fighter.dartThrowTime, far);
      expect(f.state, FighterState.idle);
      f.input.attackPressed = true; // too soon
      f.step(dt, far);
      expect(f.dartsLeft, 2);
      expect(f.state, isNot(FighterState.attacking)); // and no punch either
      step(f, Fighter.dartCooldown, far);
      f.input.attackPressed = true;
      f.step(dt, far);
      expect(f.dartsLeft, 1);
    });

    test('one dart can be thrown in the air (the jump\'s air attack), straight forward at chest height', () {
      final f = make(300)..pickUpDarts();
      final far = make(1200, facingRight: false);
      f.input.jumpPressed = true;
      f.step(dt, far);
      step(f, 0.1, far);
      f.input.attackPressed = true;
      f.step(dt, far);
      expect((f.dartsLeft, f.threwDart, f.airAttackUsed), (Fighter.dartsPerBundle - 1, true, true));
      final d = Dart.thrownBy(f);
      expect(d.y, closeTo(f.position.y - f.size.y * 0.625, 0.01)); // from where it is in the air
      f.threwDart = false;
      step(f, Fighter.dartThrowTime + Fighter.dartCooldown + dt, far);
      expect(f.isAirborne, isTrue);
      f.input.attackPressed = true; // a second one in the same jump: no
      f.step(dt, far);
      expect(f.dartsLeft, Fighter.dartsPerBundle - 1);
    });

    test('it leaves the front hand at chest height, flies level for 0.25 s, then drops', () {
      final f = make(300);
      final d = Dart.thrownBy(f);
      expect(d.x, 300 + f.size.x / 2 + Dart.width / 2);
      expect(d.box.center.dy, closeTo(f.attackBox.center.dy, 0.01)); // where the punch box is
      final startY = d.y;
      while (d.age < Dart.straightTime - dt / 2) {
        d.update(dt);
        expect(d.y, startY);
      }
      d.update(dt);
      d.update(dt);
      expect(d.y, greaterThan(startY));
      expect(d.angle, greaterThan(0)); // nose tilts down (to the right)
    });

    test('it lands about 500-550 px from the hand, lies there, then is gone', () {
      expect((Dart.width, Dart.height), (24 * fighterScale, 8 * fighterScale)); // 18 x 6 at fighterScale 0.75
      for (final facingRight in [true, false]) {
        final d = Dart.thrownBy(make(640, facingRight: facingRight));
        final start = d.x;
        while (!d.landed) {
          d.update(dt);
        }
        expect((d.x - start).abs(), inInclusiveRange(500, 550));
        expect(d.dangerous, isFalse);
        var t = 0.0;
        while (!d.done) {
          d.update(dt);
          t += dt;
        }
        expect(t, closeTo(Dart.landedTime + Dart.fadeTime, dt));
      }
    });

    test('a dart that reaches the world wall stops there, drops harmlessly and fades', () {
      final thrower = make(1150);
      final d = Dart.thrownBy(thrower);
      for (var t = 0.0; t < 0.2; t += dt) {
        d.update(dt);
      }
      expect(d.x, closeTo(thrower.arena.width - Dart.width / 2, 0.001)); // at the wall, not past it
      expect(d.dangerous, isFalse);
      for (var t = 0.0; t < 3 && !d.done; t += dt) {
        d.update(dt);
      }
      expect((d.landed, d.done), (true, true));
    });
  });

  group('hitting', () {
    test('it knocks out a standing opponent in range', () {
      final m = fight(300, 700);
      Fighter? hit;
      m.onHit = (f) => hit = f;
      m.p1.pickUpDarts();
      throwDart(m);
      run(m, 0.6);
      expect(hit, m.p2);
      expect(m.lastRoundWinner, 1);
      expect(m.darts, isEmpty);
    });

    test('it misses an opponent beyond where it lands', () {
      final m = fight(300, 1000);
      m.p1.pickUpDarts();
      throwDart(m);
      run(m, 0.7);
      expect(m.darts.single.landed, isTrue);
      run(m, 1);
      expect(m.phase, MatchPhase.fighting);
      expect(m.darts, isEmpty);
    });

    test('a landed dart hits nobody', () {
      final m = fight(300, 1000);
      final d = Dart.thrownBy(m.p1);
      while (!d.landed) {
        d.update(dt);
      }
      m.darts.add(d);
      m.p2.position.x = d.x; // standing right on it
      run(m, 0.1);
      expect(m.p2.state, isNot(FighterState.defeated));
    });

    test("it never hits the thrower", () {
      final m = fight(300, 1000);
      m.darts.add(Dart.thrownBy(m.p1)..x = m.p1.position.x); // inside the thrower's body
      run(m, 0.1);
      expect(m.p1.state, isNot(FighterState.defeated));
    });

    test('blocking facing it: the dart bounces off and falls, with no stun or push', () {
      final m = fight(300, 700);
      Offset? spark;
      m.onBlock = (at) => spark = at;
      m.p2.input.block = true;
      m.p1.pickUpDarts();
      throwDart(m);
      run(m, 0.5);
      expect(spark!.dx, m.p2.body.left); // on the side the dart came from
      expect(m.p2.state, FighterState.blocking);
      expect(m.p2.position.x, 700);
      expect(m.p1.state, isNot(FighterState.stunned));
      expect(m.darts.single.blocked, isTrue);
      run(m, 1.5);
      expect(m.darts, isEmpty); // fell, lay there and faded
      expect(m.phase, MatchPhase.fighting);
    });

    test('blocking with a dart coming from behind: the fighter turns to face it and blocks it (since the 6.4 follow-up)', () {
      final m = fight(900, 600); // p2 faces right, towards p1
      m.p2.input.block = true;
      run(m, dt);
      m.p1.facingRight = true; // a dart flying right, coming at p2 from behind
      m.darts.add(Dart.thrownBy(m.p1)..x = 520);
      var blocks = 0;
      m.onBlock = (_) => blocks++;
      run(m, 0.2); // (block held: input.block stays set)
      expect((m.p2.state, blocks), (FighterState.blocking, 1)); // it turned to the dart and the shield stopped it
      expect(m.p2.facingRight, isTrue); // ...and turned back to its opponent once nothing was coming
      // Not blocking: still hit from behind.
      final m2 = fight(900, 600);
      m2.p1.facingRight = true;
      m2.darts.add(Dart.thrownBy(m2.p1)..x = 520);
      run(m2, 0.2);
      expect(m2.p2.state, FighterState.defeated);
    });

    test('a fighter high in a jump is missed', () {
      final m = fight(300, 700);
      m.p1.pickUpDarts();
      m.p1.input.attackPressed = true;
      m.p2.input.jumpPressed = true; // up as the dart comes
      run(m, 1.2);
      expect(m.p2.state, isNot(FighterState.defeated));
      expect(m.phase, MatchPhase.fighting);
    });

    test('a held bundle disappears when the holder is knocked out', () {
      final m = fight(600, 600 + 120 * fighterScale);
      m.p2.pickUpDarts();
      m.p1.input.attackPressed = true;
      run(m, 0.3);
      expect(m.lastRoundWinner, 1);
      expect(m.p2.dartsLeft, 0);
    });

    test('the end of a round and a new round clear every dart and bundle', () {
      final m = fight(600, 600 + 120 * fighterScale);
      m.darts.add(Dart.thrownBy(m.p2));
      m.p1.input.attackPressed = true;
      run(m, 0.3);
      expect(m.phase, MatchPhase.roundOver);
      expect(m.darts, isEmpty);

      m.p1.pickUpDarts();
      drop(m.dartPickup, 300);
      m.darts.add(Dart.thrownBy(m.p2));
      m.restart();
      expect(m.p1.holdsDarts, isFalse);
      expect(m.dartPickup.onFloor, isFalse);
      expect(m.darts, isEmpty);
      expect(m.dartPickup.waitLeft, inInclusiveRange(DartPickup.minWait, DartPickup.maxWait));
    });
  });

  group('CPU', () {
    const keen = CpuLevel(reactionTime: 0.06, blockChance: 1, attackRange: 130, aggression: 1);

    test('with darts it throws when the player is up to 520 px away (point-blank too), in front and not blocking', () {
      for (final (gap, blocking, throws) in [(400.0, false, true), (400.0, true, false), (150.0, false, true), (60.0, false, true), (700.0, false, false)]) {
        final human = make(200), cpu = make(200 + gap, facingRight: false)..pickUpDarts();
        human.input.block = blocking;
        if (blocking) human.step(dt, cpu);
        CpuBrain(keen, random: Random(1)).think(dt, cpu, human);
        expect(cpu.input.attackPressed, throws, reason: 'gap $gap, blocking $blocking');
        if (gap == 700) expect(cpu.input.left, isTrue); // too far: walks in
      }
    });

    test('it blocks a dart coming at it (blockChance 1), after its reaction time', () {
      final human = make(300), cpu = make(800, facingRight: false);
      final brain = CpuBrain(keen, random: Random(1));
      final dart = Dart.thrownBy(human)..x = 560; // within 300 px, coming right
      brain.think(dt, cpu, human, darts: [dart]);
      expect(cpu.input.block, isFalse); // not yet: it takes reactionTime to react
      for (var t = 0.0; t < keen.reactionTime + dt; t += dt) {
        brain.think(dt, cpu, human, darts: [dart]);
      }
      expect(cpu.input.block, isTrue);
    });

    test('in a Survival match it blocks the dart and survives', () {
      const blocker = CpuLevel(reactionTime: 0.06, blockChance: 1, attackRange: 130, aggression: 0);
      final m = MatchController(make(300), make(700, facingRight: false),
          cpu: CpuBrain(blocker, random: Random(1)), levelFor: (_) => blocker, random: Random(1))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      m.p1.pickUpDarts();
      throwDart(m);
      run(m, 1);
      expect(m.p2.state, isNot(FighterState.defeated));
      expect(m.phase, MatchPhase.fighting);
    });

    test('it fetches a bundle that is closer to it than to the player', () {
      final human = make(300), cpu = make(800, facingRight: false);
      CpuBrain(keen, random: Random(1)).think(dt, cpu, human, items: [1050]);
      expect(cpu.input.right, isTrue);
    });
  });
}
