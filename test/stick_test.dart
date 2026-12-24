import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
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
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  return m;
}

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    m.update(dt);
  }
}

/// Put a stick on the floor at [x], as if it had just appeared.
void drop(FloorPickup s, double x) {
  s.x = x;
  s.timeLeft = FloorPickup.lifeTime;
}

void main() {
  group('spawning', () {
    test("the round's first stick appears after 2 to 4 s of fighting", () {
      for (var seed = 0; seed < 20; seed++) {
        final s = StickPickup(random: Random(seed))..reset();
        final a = make(300), b = make(900, facingRight: false);
        var t = 0.0;
        while (!s.onFloor && t < 20) {
          s.update(dt, [a, b]);
          t += dt;
        }
        expect(t, inInclusiveRange(StickPickup.minWait, StickPickup.maxWait + dt));
      }
    });

    /// Seconds until the next stick lands on the floor of [s].
    double waitForStick(StickPickup s, Fighter a, Fighter b) {
      var t = 0.0;
      while (!s.onFloor && t < 30) {
        s.update(dt, [a, b]);
        t += dt;
      }
      return t;
    }

    test('after a stick goes away untouched, the next one takes 6 to 10 s', () {
      for (var seed = 0; seed < 20; seed++) {
        final s = StickPickup(random: Random(seed));
        final a = make(100), b = make(1200, facingRight: false); // too far away to pick it up
        waitForStick(s, a, b);
        while (s.onFloor) {
          s.update(dt, [a, b]);
        }
        expect(waitForStick(s, a, b), inInclusiveRange(StickPickup.laterMinWait, StickPickup.laterMaxWait + dt));
      }
    });

    test('after a stick is picked up and used up, the next one takes 6 to 10 s', () {
      for (var seed = 0; seed < 20; seed++) {
        final s = StickPickup(random: Random(seed));
        final a = make(100), b = make(1200, facingRight: false);
        waitForStick(s, a, b);
        a.pickUpStick();
        s.x = null; // as if a had walked over it
        for (var t = 0.0; t < 5; t += dt) {
          s.update(dt, [a, b]); // held: nothing new appears
          expect(s.onFloor, isFalse);
        }
        a.reset(); // the stick is gone
        expect(waitForStick(s, a, b), inInclusiveRange(StickPickup.laterMinWait, StickPickup.laterMaxWait + dt));
      }
    });

    test('it never appears near a fighter, and stays inside the arena', () {
      final s = StickPickup(random: Random(7));
      final r = Random(3);
      for (var i = 0; i < 500; i++) {
        final a = Fighter.minX + r.nextDouble() * (Fighter.maxX - Fighter.minX);
        final b = Fighter.minX + r.nextDouble() * (Fighter.maxX - Fighter.minX);
        final x = s.spawnX([a, b])!;
        expect((x - a).abs(), greaterThanOrEqualTo(FloorPickup.minDistance));
        expect((x - b).abs(), greaterThanOrEqualTo(FloorPickup.minDistance));
        expect(x, inInclusiveRange(Fighter.minX, Fighter.maxX));
      }
    });

    test('only one at a time: it stays put, then goes after 8 s, blinking for the last 2 s', () {
      final s = StickPickup(random: Random(1))..reset();
      final a = make(100), b = make(1200, facingRight: false); // it lands 200+ px away, so nobody picks it up
      while (!s.onFloor) {
        s.update(dt, [a, b]);
      }
      final x = s.x;
      var t = 0.0;
      var blinkedEarly = false;
      while (s.onFloor) {
        expect(s.x, x); // the same stick, no second one
        if (t < FloorPickup.lifeTime - FloorPickup.blinkTime - 0.05) blinkedEarly |= s.isBlinking;
        s.update(dt, [a, b]);
        t += dt;
      }
      expect(blinkedEarly, isFalse);
      expect(t, closeTo(FloorPickup.lifeTime, 0.05));
    });

    test('no new stick while someone holds one', () {
      final s = StickPickup(random: Random(1))..reset();
      final a = make(100)..pickUpStick(), b = make(1200, facingRight: false);
      for (var t = 0.0; t < 30; t += dt) {
        s.update(dt, [a, b]);
      }
      expect(s.onFloor, isFalse);
    });

    test('nothing appears outside the fight (title, countdown, round over)', () {
      final m = MatchController(make(300), make(900, facingRight: false), random: Random(1));
      run(m, 20); // title screen
      expect(m.stick.onFloor, isFalse);
      m.start(GameMode.twoPlayer);
      expect(m.phase, MatchPhase.countdown);
      run(m, MatchController.countdownTime - 0.1);
      expect(m.stick.onFloor, isFalse);
    });

    test('a new round clears the stick and restarts the wait', () {
      final m = fight(300, 900);
      drop(m.stick, 600);
      m.p1.pickUpStick();
      m.restart();
      expect(m.stick.onFloor, isFalse);
      expect(m.p1.holdsStick, isFalse);
      expect(m.stick.waitLeft, inInclusiveRange(StickPickup.minWait, StickPickup.maxWait));
    });
  });

  group('picking up', () {
    test('walking over it picks it up', () {
      final m = fight(300, 1000);
      drop(m.stick, 500);
      m.p1.input.right = true;
      run(m, 0.6);
      expect(m.p1.stickUses, Fighter.stickUsesPerPickup);
      expect(m.stick.onFloor, isFalse);
    });

    test('jumping over it does not', () {
      final m = fight(300, 1000);
      m.p1.input.jumpPressed = true;
      run(m, 0.1); // in the air
      drop(m.stick, m.p1.position.x); // right underneath
      run(m, dt);
      expect(m.p1.holdsStick, isFalse);
      expect(m.stick.onFloor, isTrue);
    });

    test('a fighter already holding one does not take a second', () {
      final m = fight(300, 1000);
      m.p1.pickUpStick();
      m.p1.stickUses = 2;
      drop(m.stick, 300);
      run(m, dt);
      expect(m.p1.stickUses, 2);
      expect(m.stick.onFloor, isTrue);
    });

    test('if both touch it on the same frame, player 1 gets it', () {
      final s = StickPickup(random: Random(1));
      final a = make(560), b = make(640, facingRight: false);
      drop(s, 600);
      expect(s.update(dt, [a, b]), a);
      expect(a.holdsStick, isTrue);
      expect(b.holdsStick, isFalse);
    });
  });

  group('swinging', () {
    test('the stick reaches 120 past the body: a hit at 115 px, a miss at 125 px', () {
      expect(Fighter.stickReach, 120);
      for (final (gap, hits) in [(115.0, true), (125.0, false)]) {
        final m = fight(600, 600 + Fighter.bodyWidth + gap); // [gap] between the two bodies
        m.p1.pickUpStick();
        m.p1.input.attackPressed = true;
        run(m, 0.5);
        expect(m.lastRoundWinner == 1, hits, reason: 'gap $gap');
      }
    });

    test('the stick reaches further than a punch (52.5): it hits where a punch would miss', () {
      // Centres 135 apart: a punch falls short, the stick gets there.
      final punch = fight(600, 600 + 180 * fighterScale);
      punch.p1.input.attackPressed = true;
      run(punch, 0.5);
      expect(punch.phase, MatchPhase.fighting);

      final swing = fight(600, 600 + 180 * fighterScale);
      swing.p1.pickUpStick();
      swing.p1.input.attackPressed = true;
      run(swing, 0.5);
      expect(swing.lastRoundWinner, 1);
    });

    test('a swing is a bit slower than a punch', () {
      final f = make(400)..pickUpStick();
      f.input.attackPressed = true;
      f.step(dt, make(1200));
      expect(f.isStickSwing, isTrue);
      expect(f.stateTimeLeft, Fighter.stickWindupTime);
      for (var t = 0.0; t < Fighter.windupTime + dt; t += dt) {
        f.step(dt, make(1200));
      }
      expect(f.isAttackActive, isFalse); // a punch would already be active
      for (var t = 0.0; t < Fighter.stickWindupTime - Fighter.windupTime; t += dt) {
        f.step(dt, make(1200));
      }
      expect(f.isAttackActive, isTrue);
    });

    test('a blocked swing pushes the blocker back and does not stun the swinger', () {
      final m = fight(600, 600 + 160 * fighterScale);
      m.p1.pickUpStick();
      m.p2.input.block = true;
      run(m, dt);
      m.p1.input.attackPressed = true;
      final start = m.p2.position.x;
      var biggestStep = 0.0;
      for (var i = 0; i < 40; i++) {
        final before = m.p2.position.x;
        m.update(dt);
        biggestStep = max(biggestStep, (m.p2.position.x - before).abs());
        expect(m.p1.state, isNot(FighterState.stunned));
      }
      expect(m.p2.position.x - start, closeTo(Fighter.stickBlockPush, 0.01)); // the whole push...
      expect(biggestStep, lessThan(Fighter.stickBlockPush / 4)); // ...as a slide over ~0.15 s, not one jump
      expect(m.phase, MatchPhase.fighting);
      expect(m.p2.state, FighterState.blocking);
    });

    test('${Fighter.stickUsesPerPickup} swings, hit or miss, then the stick crumples and attack is a punch again', () {
      final f = make(400)..pickUpStick();
      var breaks = 0;
      f.onStickBreak = () => breaks++;
      final far = make(1200, facingRight: false);
      for (var swing = 0; swing < Fighter.stickUsesPerPickup; swing++) {
        expect(f.holdsStick, isTrue);
        f.input.attackPressed = true;
        f.step(dt, far);
        expect(f.isStickSwing, isTrue);
        for (var t = 0.0; t < 1; t += dt) {
          f.step(dt, far);
        }
      }
      expect(breaks, 1);
      expect(f.holdsStick, isFalse);
      f.input.attackPressed = true;
      f.step(dt, far);
      expect(f.isStickSwing, isFalse);
      expect(f.currentReach, Fighter.attackReach);
    });

    test('being hit knocks the stick away', () {
      final m = fight(600, 600 + 120 * fighterScale); // close enough to punch
      m.p2.pickUpStick();
      var breaks = 0;
      m.p2.onStickBreak = () => breaks++;
      m.p1.input.attackPressed = true;
      run(m, 0.3);
      expect(m.lastRoundWinner, 1);
      expect(m.p2.holdsStick, isFalse);
      expect(breaks, 1);
    });
  });

  group('CPU', () {
    const keen = CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 130 * fighterScale, aggression: 1);

    test('it walks to a stick that is closer to it than to the player', () {
      final human = make(300), cpu = make(800, facingRight: false);
      final brain = CpuBrain(keen, random: Random(1));
      brain.think(dt, cpu, human, items: [1050]);
      expect(cpu.input.right, isTrue); // towards the stick, away from the player
      expect(cpu.input.left, isFalse);
    });

    test('it goes for the player when the stick is closer to the player', () {
      final human = make(300), cpu = make(800, facingRight: false);
      final brain = CpuBrain(keen, random: Random(1));
      brain.think(dt, cpu, human, items: [350]);
      expect(cpu.input.left, isTrue);
    });

    test('in a Survival match it picks the stick up, then attacks from further away', () {
      final m = MatchController(make(300), make(800, facingRight: false),
          cpu: CpuBrain(keen, random: Random(1)), levelFor: (_) => keen, random: Random(1))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      drop(m.stick, 1050);
      for (var t = 0.0; t < 2 && !m.p2.holdsStick; t += dt) {
        m.update(dt);
      }
      expect(m.p2.holdsStick, isTrue);
      expect(m.cpu.attackRangeFor(m.p2), keen.attackRange + Fighter.stickReach - Fighter.attackReach);
    });
  });
}
