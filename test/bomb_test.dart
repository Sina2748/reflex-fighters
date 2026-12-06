import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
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

/// Put an item on the floor at [x], as if it had just appeared.
void drop(FloorPickup s, double x) {
  s.x = x;
  s.timeLeft = FloorPickup.lifeTime;
}

/// Seconds until the next item lands on the floor of [s].
double waitFor(FloorPickup s, Fighter a, Fighter b, {bool inUse = false}) {
  var t = 0.0;
  while (!s.onFloor && t < 30) {
    s.update(dt, a, b, inUse: inUse);
    t += dt;
  }
  return t;
}

/// A bomb thrown by [thrower] that has landed, then moved to [x] on the floor.
Bomb landedAt(Fighter thrower, double x) {
  final b = Bomb.thrownBy(thrower);
  while (!b.landed) {
    b.update(dt);
  }
  return b..x = x;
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
          s.update(dt, a, b); // nobody picks it up: it goes after 8 s
        }
        expect(waitFor(s, a, b), inInclusiveRange(BombPickup.laterMinWait, BombPickup.laterMaxWait + dt));

        a.pickUpBomb(); // picked up, held...
        s.x = null;
        for (var t = 0.0; t < 20; t += dt) {
          s.update(dt, a, b);
        }
        a.holdsBomb = false; // ...thrown, and flying for a while: still no new one
        for (var t = 0.0; t < 20; t += dt) {
          s.update(dt, a, b, inUse: true);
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
        final x = s.spawnX(a, b, others: [other]);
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

  group('throwing', () {
    test('attack throws the bomb instead of punching, and the thrower is busy for 0.12 s', () {
      final m = fight(300, 1000);
      Fighter? thrower;
      m.onThrow = (f) => thrower = f;
      m.p1.pickUpBomb();
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(m.p1.state, FighterState.throwing);
      expect(m.p1.holdsBomb, isFalse);
      expect(m.bomb, isNotNull);
      expect(thrower, m.p1);
      m.p1.input.right = true; // can't walk while throwing
      final x = m.p1.position.x;
      run(m, Fighter.throwTime - 2 * dt);
      expect(m.p1.position.x, x);
      run(m, 3 * dt);
      expect(m.p1.state, FighterState.walking);
    });

    test('it lands about 380 px ahead and stays there', () {
      for (final facingRight in [true, false]) {
        final f = make(640, facingRight: facingRight);
        final b = Bomb.thrownBy(f);
        var t = 0.0;
        while (!b.landed) {
          b.update(dt);
          t += dt;
        }
        expect((b.x - 640).abs(), closeTo(384, 12));
        expect(Bomb.thrownBy(f).landingX, closeTo(b.x, Bomb.throwSpeedX * dt)); // known from the throw (within one frame)
        expect(t, closeTo(0.59, 0.03));
        final x = b.x;
        b.update(dt);
        expect(b.x, x);
      }
    });

    test('it stops at the arena edge', () {
      final b = Bomb.thrownBy(make(1100));
      while (!b.landed) {
        b.update(dt);
      }
      expect(b.x, Fighter.maxX);
    });
  });

  group('fuse and burst', () {
    test('it bursts exactly 1.0 s after the throw', () {
      final m = fight(300, 1200);
      m.p1.pickUpBomb();
      m.p1.input.attackPressed = true;
      run(m, dt); // the throw
      final (t, _) = untilBurst(m);
      expect(t, closeTo(Bomb.fuseTime, dt / 2));
      expect(m.bomb, isNull);
    });

    test('...even while still in the air', () {
      final b = Bomb.thrownBy(make(300))..y -= 1000; // thrown from very high up
      var t = 0.0;
      var burst = false;
      while (!burst) {
        burst = b.update(dt);
        t += dt;
      }
      expect(t, closeTo(Bomb.fuseTime, dt / 2));
      expect(b.landed, isFalse);
    });

    test('it catches a fighter inside the blast (about 112 px) and misses one outside', () {
      expect(Bomb.blastRadius, 150 * fighterScale); // 112.5 at fighterScale 0.75
      final thrower = make(100);
      final f = make(700); // body from 670 to 730
      expect(landedAt(thrower, f.body.right + Bomb.blastRadius - 5).catches(f), isTrue);
      expect(landedAt(thrower, f.body.right + Bomb.blastRadius + 5).catches(f), isFalse);
    });

    test('a caught fighter is knocked out (with hit stop), and the round ends', () {
      final m = fight(200, 800);
      m.bomb = landedAt(m.p1, 880);
      final (_, caught) = untilBurst(m);
      expect(caught, [m.p2]);
      expect(m.p2.state, FighterState.defeated);
      expect(m.hitStopLeft, greaterThan(0));
      run(m, 0.2);
      expect(m.lastRoundWinner, 1);
    });

    test('it can catch the thrower: run into your own bomb and you lose', () {
      final m = fight(600, 1200);
      m.p1.pickUpBomb();
      m.p1.input.attackPressed = true;
      run(m, dt); // lands ~384 px ahead, near 984: p2 (from 1160) is just clear
      run(m, Fighter.throwTime + dt); // the throw is over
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
      m.bomb = landedAt(m.p1, 760);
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
      m.bomb = landedAt(m.p1, 800);
      final (_, caught) = untilBurst(m);
      expect(caught, [m.p2]);
    });

    test('a fighter high enough in a jump is not caught (one who stays down is)', () {
      for (final jump in [true, false]) {
        final m = fight(200, 800);
        m.bomb = landedAt(m.p1, 800)..age = Bomb.fuseTime - 0.25; // right underneath, 0.25 s to go
        m.p2.input.jumpPressed = jump; // at the top of the jump when it bursts
        final (_, caught) = untilBurst(m);
        expect(caught, jump ? isEmpty : [m.p2]);
      }
    });

    test('a holder punched before throwing is knocked out, and the bomb just disappears', () {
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

    test('a new round, the end of a round and the title screen remove every bomb', () {
      final m = fight(300, 1000);
      m.p1.pickUpBomb();
      drop(m.bombPickup, 600);
      m.bomb = Bomb.thrownBy(m.p2);
      m.restart();
      expect(m.p1.holdsBomb, isFalse);
      expect(m.bombPickup.onFloor, isFalse);
      expect(m.bomb, isNull);
      expect(m.bombPickup.waitLeft, inInclusiveRange(BombPickup.minWait, BombPickup.maxWait));

      // A bomb still flying when someone is punched goes away with the round.
      final n = fight(600, 600 + 120 * fighterScale);
      n.bomb = Bomb.thrownBy(n.p2);
      n.p1.input.attackPressed = true;
      run(n, 0.3);
      expect(n.phase, MatchPhase.roundOver);
      expect(n.bomb, isNull);
    });
  });

  group('CPU', () {
    const keen = CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 130, aggression: 1);

    test('with a bomb it throws when the player is 250-500 px away and in front', () {
      for (final (gap, throws) in [(400.0, true), (150.0, false), (700.0, false)]) {
        final human = make(200), cpu = make(200 + gap, facingRight: false)..pickUpBomb();
        CpuBrain(keen, random: Random(1)).think(dt, cpu, human);
        expect(cpu.input.attackPressed, throws, reason: 'gap $gap');
        if (gap == 150) expect(cpu.input.right, isTrue); // too close: steps back
        if (gap == 700) expect(cpu.input.left, isTrue); // too far: walks in
      }
    });

    test('it walks away from a bomb about to burst near it', () {
      final human = make(200), cpu = make(800, facingRight: false);
      final bomb = landedAt(human, 720);
      CpuBrain(keen, random: Random(1)).think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.right, isTrue);
      expect(cpu.input.attackPressed, isFalse);
    });

    test('it runs from where a flying bomb will land, not from where it is now', () {
      // The player throws from 200 towards the CPU at 450; it lands near 584, behind the CPU.
      final human = make(200), cpu = make(450, facingRight: false);
      final bomb = Bomb.thrownBy(human);
      for (var i = 0; i < 6; i++) {
        bomb.update(dt); // still flying, between the two
      }
      expect(bomb.x, lessThan(cpu.position.x));
      expect(bomb.landingX, closeTo(584, 12));
      CpuBrain(keen, random: Random(1)).think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.left, isTrue); // back towards the player, away from the landing spot
    });

    test('it ignores a bomb that is far away', () {
      final human = make(200), cpu = make(800, facingRight: false);
      final bomb = landedAt(human, 800 - Bomb.blastRadius - CpuBrain.dangerMargin - 20);
      CpuBrain(keen, random: Random(1)).think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.right, isFalse);
    });

    test('trapped against the edge, it jumps just before the burst', () {
      final human = make(400), cpu = make(Fighter.maxX, facingRight: false);
      final bomb = landedAt(human, Fighter.maxX - 60);
      final brain = CpuBrain(keen, random: Random(1));
      bomb.age = 0.1;
      brain.think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.jumpPressed, isFalse); // too early: it would land before the burst
      bomb.age = Bomb.fuseTime - 0.25;
      brain.think(dt, cpu, human, bomb: bomb);
      expect(cpu.input.jumpPressed, isTrue);
    });

    test('in a Survival match it picks up a bomb, throws it and runs from it', () {
      final m = MatchController(make(200), make(700, facingRight: false),
          cpu: CpuBrain(keen, random: Random(1)), levelFor: (_) => keen, random: Random(1))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      drop(m.bombPickup, 900);
      for (var t = 0.0; t < 3 && m.bomb == null; t += dt) {
        m.update(dt);
      }
      expect(m.bomb?.thrower, m.p2);
      final x = m.p2.position.x;
      run(m, 0.5);
      expect(m.p2.position.x, greaterThan(x)); // away from its bomb (thrown to the left)
    });
  });
}
