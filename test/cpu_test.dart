import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/scale.dart';

const dt = 1 / 60;

/// Player 1 (human) on the left at x 600, the CPU on the right.
({Fighter human, Fighter cpu}) fighters({double gap = 120 * fighterScale}) => (
      human: Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 600)),
      cpu: Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(600 + gap, 600)),
    );

/// A level that always does something, so tests don't depend on dice rolls.
const keen = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 130 * fighterScale, aggression: 1);

/// Run the CPU and both fighters for a while, without the match.
void run(CpuBrain brain, Fighter cpu, Fighter human, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    brain.think(dt, cpu, human);
    human.step(dt, cpu);
    cpu.step(dt, human);
  }
}

/// A Survival match where the CPU never starts anything itself (aggression 0).
MatchController survival(double blockChance, {double reactionTime = 0.05}) {
  final f = fighters();
  final level = CpuLevel(reactionTime: reactionTime, blockChance: blockChance, attackRange: 130 * fighterScale, aggression: 0);
  return MatchController(f.human, f.cpu, cpu: CpuBrain(level, random: Random(1)), levelFor: (_) => level)
    ..start(GameMode.survival);
}

void main() {
  test('walks towards a far-away opponent', () {
    final f = fighters(gap: 400);
    final brain = CpuBrain(keen, random: Random(1));
    brain.think(dt, f.cpu, f.human);
    expect(f.cpu.input.left, isTrue); // the human is to the left
    expect(f.cpu.input.right, isFalse);
    run(brain, f.cpu, f.human, 0.5);
    expect(f.cpu.position.x, lessThan(1000));
  });

  test('stops and attacks once in range', () {
    final f = fighters();
    final brain = CpuBrain(keen, random: Random(1));
    brain.think(dt, f.cpu, f.human);
    expect(f.cpu.input.attackPressed, isTrue);
    f.cpu.step(dt, f.human);
    expect(f.cpu.state, FighterState.attacking);
    expect(f.cpu.position.x, 600 + 120 * fighterScale); // didn't walk while starting the attack
  });

  test('in a Survival match it walks in and wins against a player who does nothing', () {
    final f = fighters(gap: 400);
    final m = MatchController(f.human, f.cpu, cpu: CpuBrain(keen, random: Random(1)), levelFor: (_) => keen)
      ..start(GameMode.survival);
    for (var t = 0.0; t < MatchController.countdownTime + 3 && m.phase != MatchPhase.roundOver; t += dt) {
      m.update(dt);
    }
    expect(m.phase, MatchPhase.roundOver);
    expect(m.lastRoundWinner, 2);
  });

  test('with blockChance 1 it blocks an incoming attack, but only after reactionTime', () {
    final m = survival(1, reactionTime: 0.05);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    m.p1.input.attackPressed = true;
    m.update(dt); // human starts the attack
    m.update(dt); // CPU sees it
    expect(m.p2.state, isNot(FighterState.blocking)); // not yet: still reacting
    for (var i = 0; i < 4; i++) {
      m.update(dt);
    }
    expect(m.p2.state, FighterState.blocking);
    for (var i = 0; i < 10; i++) {
      m.update(dt);
    }
    expect(m.p1.state, FighterState.stunned); // the attack was blocked
    expect(m.phase, MatchPhase.fighting);
  });

  test('with blockChance 0 it never blocks', () {
    final m = survival(0);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    m.p1.input.attackPressed = true;
    var blocked = false;
    for (var i = 0; i < 30 && m.phase == MatchPhase.fighting; i++) {
      m.update(dt);
      blocked |= m.p2.state == FighterState.blocking;
    }
    expect(blocked, isFalse);
    expect(m.lastRoundWinner, 1);
  });

  test('forOpponent: opponent 1 is the old easy level', () {
    final one = CpuLevel.forOpponent(1);
    expect(one.reactionTime, CpuLevel.easy.reactionTime);
    expect(one.blockChance, CpuLevel.easy.blockChance);
    expect(one.attackRange, CpuLevel.easy.attackRange);
    expect(one.aggression, CpuLevel.easy.aggression);
  });

  test('forOpponent: harder each step up to the max, then never harder', () {
    for (var n = 1; n < CpuLevel.maxOpponent; n++) {
      final a = CpuLevel.forOpponent(n);
      final b = CpuLevel.forOpponent(n + 1);
      expect(b.reactionTime, lessThanOrEqualTo(a.reactionTime));
      expect(b.blockChance, greaterThan(a.blockChance));
      expect(b.attackRange, greaterThan(a.attackRange));
      expect(b.aggression, greaterThan(a.aggression));
    }
    for (final n in [CpuLevel.maxOpponent, CpuLevel.maxOpponent + 1, 50]) {
      final l = CpuLevel.forOpponent(n);
      expect(l.reactionTime, closeTo(CpuLevel.hardest.reactionTime, 1e-9));
      expect(l.blockChance, closeTo(CpuLevel.hardest.blockChance, 1e-9));
      expect(l.attackRange, closeTo(CpuLevel.hardest.attackRange, 1e-9));
      expect(l.aggression, closeTo(CpuLevel.hardest.aggression, 1e-9));
    }
  });

  test('every opponent reacts in time to block a point-blank punch (with blockChance 1)', () {
    /// Does a CPU with this reaction time (and blockChance 1) block a point-blank attack?
    bool blocks(double reactionTime) {
      final m = survival(1, reactionTime: reactionTime);
      for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
        m.update(dt);
      }
      m.p1.input.attackPressed = true;
      for (var i = 0; i < 30 && m.phase == MatchPhase.fighting; i++) {
        m.update(dt);
      }
      return m.phase == MatchPhase.fighting; // nobody was hit
    }

    for (var n = 1; n <= CpuLevel.maxOpponent; n++) {
      expect(blocks(CpuLevel.forOpponent(n).reactionTime), isTrue, reason: 'opponent $n');
      expect(CpuLevel.forOpponent(n).reactionTime, lessThan(CpuLevel.blockLimit));
    }
    expect(blocks(CpuLevel.blockLimit + 0.02), isFalse); // a slower reaction is too late
  });

  test('harder opponents block more punches', () {
    /// Out of 200 point-blank punches, how many does opponent [n] block (it never attacks back here)?
    int blocked(int n) {
      final l = CpuLevel.forOpponent(n);
      final level = CpuLevel(reactionTime: l.reactionTime, blockChance: l.blockChance, attackRange: 130 * fighterScale, aggression: 0);
      var count = 0;
      for (var seed = 0; seed < 200; seed++) {
        final f = fighters();
        final m = MatchController(f.human, f.cpu, cpu: CpuBrain(level, random: Random(seed)), levelFor: (_) => level)
          ..start(GameMode.survival);
        for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
          m.update(dt);
        }
        m.onBlock = (_) => count++;
        m.p1.input.attackPressed = true;
        for (var i = 0; i < 30 && m.phase == MatchPhase.fighting; i++) {
          m.update(dt);
        }
      }
      return count;
    }

    final first = blocked(1), last = blocked(CpuLevel.maxOpponent);
    expect(first, inInclusiveRange(40, 80)); // about 30%
    expect(last, inInclusiveRange(120, 160)); // about 70%
  });

  test('a new round lets go of every CPU key', () {
    final m = survival(0);
    m.p2.input
      ..left = true
      ..block = true;
    m.restart();
    expect(m.p2.input.left || m.p2.input.block, isFalse);
  });

  group('the demo level', () {
    test('its numbers: fast, blocks a lot, attacks rarely, grabs items, waits 1.5 s', () {
      const d = CpuLevel.demo;
      expect((d.reactionTime, d.blockChance, d.aggression), (0.06, 0.8, 0.75)); // (0.35, then 0.45 with the hazards, 0.75 with the Task 4.5 items)
      expect(d.attackRange, inInclusiveRange(CpuLevel.easy.attackRange, CpuLevel.hardest.attackRange)); // normal reach
      expect((d.alwaysFetchItems, d.firstAttackDelay), (true, 1.5));
      expect(d.reactionTime, lessThan(CpuLevel.blockLimit)); // fast enough to block in time
    });

    test('Survival opponents keep their old levels: no item rush, no wait', () {
      for (var n = 1; n <= 12; n++) {
        final l = CpuLevel.forOpponent(n);
        expect((l.alwaysFetchItems, l.firstAttackDelay), (false, 0));
      }
      expect((CpuLevel.easy.reactionTime, CpuLevel.easy.blockChance, CpuLevel.easy.aggression), (0.07, 0.3, 0.5));
      expect((CpuLevel.hardest.reactionTime, CpuLevel.hardest.blockChance, CpuLevel.hardest.aggression), (0.04, 0.7, 0.85));
    });

    test('never attacks in the first 1.5 s of a round, even right next to the other fighter', () {
      const eager = CpuLevel(
          reactionTime: 0.06, blockChance: 0, attackRange: 130 * fighterScale, aggression: 1, firstAttackDelay: 1.5);
      final f = fighters();
      final brain = CpuBrain(eager, random: Random(1));
      var attacked = false;
      for (var t = 0.0; t < 1.5 - dt; t += dt) {
        brain.think(dt, f.cpu, f.human);
        attacked |= f.cpu.input.attackPressed;
        f.cpu.step(dt, f.human);
      }
      expect(attacked, isFalse);
      for (var t = 0.0; t < 0.5; t += dt) {
        brain.think(dt, f.cpu, f.human);
        attacked |= f.cpu.input.attackPressed;
        f.cpu.step(dt, f.human);
      }
      expect(attacked, isTrue); // and soon after, it does
      brain.reset(); // a new round waits again
      f.cpu.reset();
      brain.think(dt, f.cpu, f.human);
      expect(f.cpu.input.attackPressed, isFalse);
    });

    test('goes for an item even when it is nearer the other fighter (a Survival CPU leaves it)', () {
      final items = [500.0]; // 100 from the human at 600, 190 from the CPU at 690
      for (final (level, wantsIt) in [(CpuLevel.demo, true), (keen, false)]) {
        final f = fighters();
        final brain = CpuBrain(level, random: Random(1));
        final start = f.cpu.position.x;
        for (var t = 0.0; t < 0.5; t += dt) {
          brain.think(dt, f.cpu, f.human, items: items);
          f.cpu.step(dt, f.human);
        }
        expect(f.cpu.position.x < start - 20, wantsIt, reason: wantsIt ? 'walks left to the item' : 'stays to fight');
      }
    });

    test('in a demo match, an item on a high ledge gets climbed to and picked up', () {
      Fighter make(double x, bool right) => Fighter(
          color: const Color(0xFF000000),
          input: PlayerInput(),
          facingRight: right,
          startPosition: Vector2(x, 600),
          arena: ArenaLayout.standard);
      final m = MatchController(make(300, true), make(980, false),
          random: Random(1), cpu: CpuBrain(CpuLevel.easy, random: Random(2)), p1Cpu: CpuBrain(CpuLevel.easy, random: Random(3)))
        ..startDemo();
      for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
        m.update(dt);
      }
      final high = ArenaLayout.standard.ledges.reduce((a, b) => a.height >= b.height ? a : b);
      m.stick.place(high.centreX, ledge: high);
      var t = 0.0;
      while (!m.p1.holdsStick && !m.p2.holdsStick && t < 6) {
        for (final other in m.items.where((i) => i != m.stick && i.onFloor)) {
          other.reset(); // only the stick, so it's the one they go for
        }
        m.update(dt);
        t += dt;
      }
      expect(m.p1.holdsStick || m.p2.holdsStick, isTrue, reason: 'nobody climbed up for the stick in 6 s');
    });
  });


  group('throwing its item away for a better one', () {
    const calm = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 130 * fighterScale, aggression: 0);

    /// The CPU at 900 holding [held], the player at [humanX]; one [kind] item lies at [itemX].
    /// Thinks (without moving anyone) for [seconds]; returns when it threw its item away (each time
    /// it is handed [held] again).
    List<double> swaps(void Function(Fighter) held, {double humanX = 300, double itemX = 1050, ItemKind kind = ItemKind.stick, double seconds = 1, Fighter? humanFighter}) {
      final cpu = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(900, 600), arena: const ArenaLayout(width: 2400));
      final human = humanFighter ?? Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(humanX, 600), arena: const ArenaLayout(width: 2400));
      final brain = CpuBrain(calm, random: Random(1));
      held(cpu);
      final times = <double>[];
      for (var t = 0.0; t < seconds; t += dt) {
        brain.think(dt, cpu, human, items: [itemX], itemKinds: {itemX: kind});
        if (cpu.input.throwAwayPressed) {
          times.add(t);
          cpu.throwAway();
          cpu.input.throwAwayPressed = false;
          held(cpu); // (handed the same again, to see when it would do it next)
        }
      }
      return times;
    }

    test('bins a mine pack or a gas can for a stick or a bomb 250 px away, when not fighting', () {
      for (final held in <void Function(Fighter)>[(f) => f.pickUpMine(), (f) => f.pickUpGasCan(), (f) => f.pickUpJetpack()]) {
        for (final kind in [ItemKind.stick, ItemKind.bomb]) {
          expect(swaps(held, kind: kind), hasLength(1), reason: '$kind');
        }
      }
      expect(CpuBrain.swapReach, 250);
      expect(swaps((f) => f.pickUpMine(), itemX: 900 + 249), hasLength(1));
      expect(swaps((f) => f.pickUpMine(), itemX: 900 + 251), isEmpty); // too far
    });

    test('only for something worth more: never a stick for darts, nor a mine for a gas can', () {
      expect(swaps((f) => f.pickUpStick(), kind: ItemKind.darts), isEmpty);
      expect(swaps((f) => f.pickUpStick(), kind: ItemKind.bomb), isEmpty);
      expect(swaps((f) => f.pickUpMine(), kind: ItemKind.gasCan), isEmpty);
      expect(swaps((f) => f.pickUpGasCan(), kind: ItemKind.mine), isEmpty);
    });

    test('never in the middle of a fight: the player close, or attacking', () {
      expect(swaps((f) => f.pickUpMine(), humanX: 900 - CpuBrain.swapFightRange + 10), isEmpty);
      final attacker = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(300, 600))
        ..state = FighterState.attacking;
      expect(swaps((f) => f.pickUpMine(), humanFighter: attacker), isEmpty);
    });

    test('never more than once every 4 s', () {
      expect(CpuBrain.swapEvery, 4);
      final times = swaps((f) => f.pickUpMine(), seconds: 10);
      expect(times, hasLength(3)); // at the start, after ~4 s and after ~8 s
      for (var i = 1; i < times.length; i++) {
        expect(times[i] - times[i - 1], greaterThanOrEqualTo(CpuBrain.swapEvery - 1e-9));
        // (its decisions come 70-130% of thinkEvery apart, and one after the player starts a move waits a little: see CpuBrain.reactionDelayMax)
        expect(times[i] - times[i - 1], lessThan(CpuBrain.swapEvery + CpuBrain.thinkEvery * (1 + CpuBrain.thinkJitter) + CpuBrain.reactionDelayMax + 0.05));
      }
    });

    test('in a match: it throws the mine pack away and comes back holding the stick', () {
      final human = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(300, 600), arena: const ArenaLayout(width: 2400));
      final cpu = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(900, 600), arena: const ArenaLayout(width: 2400));
      final m = MatchController(human, cpu, random: Random(1), cpu: CpuBrain(calm, random: Random(2)), levelFor: (_) => calm)
        ..start(GameMode.survival);
      for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
        m.update(dt);
      }
      for (final item in m.items) {
        item.dropWeight = 0; // (nothing else drops)
        item.reset();
      }
      final thrown = <ItemKind>[];
      cpu.onThrowAway = thrown.add;
      cpu.pickUpMine();
      m.stick.place(1100);
      for (var t = 0.0; t < 2 && !cpu.holdsStick; t += dt) {
        m.update(dt);
      }
      expect(thrown, [ItemKind.mine]);
      expect(cpu.holdsStick, isTrue);
      expect(m.mines, isEmpty); // it didn't set any down first
    });
  });

  test('with a mine pack it sets its 3 mines down spaced out between itself and the player, backing off after each', () {
    final human = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(200, 600), arena: const ArenaLayout(width: 2400));
    final cpu = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(1000, 600), arena: const ArenaLayout(width: 2400));
    const level = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 130 * fighterScale, aggression: 0);
    final m = MatchController(human, cpu, random: Random(1), cpu: CpuBrain(level, random: Random(2)), levelFor: (_) => level)
      ..start(GameMode.survival);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    for (final item in m.items) {
      item.dropWeight = 0;
      item.reset();
    }
    cpu.pickUpMine();
    human.input.right = true; // walks towards it, then stops well short
    var down = 0;
    for (var t = 0.0; t < 20 && cpu.holdsMine; t += dt) {
      if (human.position.x >= 500) human.input.right = false;
      m.update(dt);
      expect(m.mines.length, greaterThanOrEqualTo(down)); // (none set off by anyone)
      down = m.mines.length;
    }
    for (var t = 0.0; t < CpuBrain.mineRetreatTime + 0.1; t += dt) {
      m.update(dt); // it backs off after the last one too
    }
    expect(m.mines, hasLength(3));
    expect(m.phase, MatchPhase.fighting);
    final xs = [for (final x in m.mines) x.x]..sort();
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i] - xs[i - 1], greaterThanOrEqualTo(Fighter.mineSpacing));
    }
    // All between the two, and it is out of reach of its own blasts.
    expect(xs.first, greaterThan(human.position.x));
    expect(xs.last, lessThan(cpu.position.x));
    for (final mine in m.mines) {
      expect(mine.reaches(cpu.body), isFalse);
    }
  });
}
