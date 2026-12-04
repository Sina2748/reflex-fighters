import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

const dt = 1 / 60;
const floor = 600.0;

Fighter make(double x, {bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor));

/// Step [f] for [seconds] (the opponent stands still far away unless given).
void run(Fighter f, double seconds, {Fighter? opponent}) {
  final other = opponent ?? make(1200, facingRight: false);
  for (var t = 0.0; t < seconds; t += dt) {
    f.step(dt, other);
  }
}

/// Step both fighters together, like the match does.
void runBoth(Fighter a, Fighter b, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    a.step(dt, b);
    b.step(dt, a);
  }
}

/// Take off, then step until the fighter is at the top of its jump.
void toTop(Fighter f, {Fighter? opponent}) {
  final other = opponent ?? make(1200, facingRight: false);
  f.input.jumpPressed = true;
  f.step(dt, other);
  while (f.verticalSpeed < 0) {
    f.step(dt, other);
  }
}

/// A 2 PLAYERS match with p1 at [x1] and p2 at [x2], skipped to "FIGHT!".
MatchController fight(double x1, double x2) {
  final m = MatchController(make(x1), make(x2, facingRight: false))..start(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  return m;
}

void main() {
  test('a jump goes up about 180 px and lands in about 0.43 s, ending in idle', () {
    final f = make(400);
    f.input.jumpPressed = true;
    run(f, dt);
    expect(f.state, FighterState.jumping);
    expect(f.isAirborne, isTrue);

    var time = dt;
    var highest = 0.0;
    final other = make(1200, facingRight: false);
    while (f.isAirborne && time < 2) {
      f.step(dt, other);
      time += dt;
      highest = max(highest, f.heightAboveFloor);
    }
    expect(time, closeTo(0.43, 0.04));
    expect(highest, closeTo(180, 10));
    expect(f.position.y, floor);
    expect(f.state, FighterState.idle);
  });

  test('you can jump from walking and blocking', () {
    final walker = make(400)..input.right = true;
    run(walker, 0.1);
    expect(walker.state, FighterState.walking);
    walker.input.jumpPressed = true;
    run(walker, dt);
    expect(walker.isAirborne, isTrue);

    final blocker = make(400)..input.block = true;
    run(blocker, 0.1);
    expect(blocker.state, FighterState.blocking);
    blocker.input.jumpPressed = true;
    run(blocker, dt);
    expect(blocker.isAirborne, isTrue);
  });

  test('no double jump, no block and no dash in the air, but you can steer', () {
    final f = make(400);
    f.input.jumpPressed = true;
    run(f, 0.05);
    final speedBefore = f.verticalSpeed;

    f.input.jumpPressed = true; // second jump: ignored
    run(f, dt);
    expect(f.verticalSpeed, greaterThan(speedBefore)); // still slowing down, not pushed up again

    f.input.block = true;
    run(f, dt);
    expect(f.isBlocking, isFalse);
    f.input.block = false;

    f.input.dashPressed = true;
    run(f, dt);
    expect(f.state, FighterState.jumping);

    final x = f.position.x;
    f.input.right = true;
    run(f, 0.1);
    expect(f.position.x, closeTo(x + Fighter.walkSpeed * 0.1, 6));
  });

  group('dive punch', () {
    /// p1 jumps towards a standing p2 and punches as it starts coming down.
    MatchController jumpIn({bool p2Blocks = false}) {
      final m = fight(600, 760);
      m.p2.input.block = p2Blocks;
      m.p1.input
        ..jumpPressed = true
        ..right = true;
      m.update(dt);
      while (m.p1.verticalSpeed < 0) {
        m.update(dt);
      }
      m.p1.input.attackPressed = true;
      for (var i = 0; i < 20 && m.phase == MatchPhase.fighting; i++) {
        m.update(dt);
      }
      return m;
    }

    test('in the air the attack box sits low in front of the feet', () {
      final f = make(400);
      toTop(f);
      final box = f.attackBox;
      expect(box.top, f.position.y - Fighter.diveBoxAbove);
      expect(box.bottom, f.position.y + Fighter.diveBoxBelow);
      expect(box.left, f.body.right); // same reach as the ground punch
      expect(box.width, Fighter.attackReach);
    });

    test('a dive punch hits a standing opponent in front', () {
      final m = jumpIn();
      expect(m.lastRoundWinner, 1);
      expect(m.p2.state, FighterState.defeated);
    });

    test('a dive punch can be blocked', () {
      final m = jumpIn(p2Blocks: true);
      expect(m.phase, MatchPhase.fighting);
      expect(m.p1.state, FighterState.stunned);
    });

    test('landing during an air punch cuts it short', () {
      final f = make(400);
      f.input.jumpPressed = true;
      run(f, dt);
      while (f.heightAboveFloor > 60 || f.verticalSpeed < 0) {
        run(f, dt); // coming down, about two frames above the floor
      }
      f.input.attackPressed = true;
      run(f, dt);
      expect(f.isAirborne, isTrue);
      expect(f.attackPhase, AttackPhase.windup);
      var activeOnGround = false;
      while (f.isAirborne) {
        run(f, dt);
      }
      expect(f.state, FighterState.attacking);
      expect(f.attackPhase, AttackPhase.recovery); // straight to recovery on landing
      for (var i = 0; i < 30; i++) {
        run(f, dt);
        activeOnGround |= f.isAttackActive;
      }
      expect(activeOnGround, isFalse); // the dive punch never reaches along the floor
      expect(f.state, FighterState.idle);
    });
  });

  test('a ground punch misses a fighter at the top of a jump, and hits one on the ground', () {
    final puncher = make(400);
    final jumper = make(520, facingRight: false);
    toTop(jumper);
    expect(jumper.body.overlaps(puncher.attackBox), isFalse);

    final stander = make(520, facingRight: false);
    expect(stander.body.overlaps(puncher.attackBox), isTrue);
  });

  test('in a match, a ground punch thrown just after the other jumps passes underneath', () {
    final m = fight(600, 720);
    m.p2.input.jumpPressed = true;
    for (var i = 0; i < 6; i++) {
      m.update(dt); // p2 is on the way up
    }
    m.p1.input.attackPressed = true;
    for (var i = 0; i < 20; i++) {
      m.update(dt);
    }
    expect(m.phase, MatchPhase.fighting); // nobody was hit
  });

  test('a fighter hit in the air falls to the floor', () {
    final m = fight(600, 720);
    m.p1.input.attackPressed = true;
    for (var i = 0; i < 3; i++) {
      m.update(dt);
    }
    m.p2.input.jumpPressed = true; // jumps too late: only just off the ground when the punch lands
    for (var i = 0; i < 12 && m.phase == MatchPhase.fighting; i++) {
      m.update(dt);
    }
    expect(m.lastRoundWinner, 1);
    expect(m.p2.state, FighterState.defeated);
    expect(m.p2.isAirborne, isTrue);

    for (var i = 0; i < 60; i++) {
      m.update(dt); // during the round-over pause
    }
    expect(m.p2.isAirborne, isFalse);
    expect(m.p2.position.y, floor);
    expect(m.p2.state, FighterState.defeated);
  });

  group('jumping over', () {
    test('a fighter who dashes under a jump swaps sides, and both turn round', () {
      final a = make(600), b = make(680, facingRight: false);
      a.input.jumpPressed = true;
      runBoth(a, b, 0.15); // a is now above b's head
      b.input.dashPressed = true;
      b.input.left = true;
      runBoth(a, b, dt);
      b.input.left = false;
      while (a.isAirborne) {
        runBoth(a, b, dt);
      }
      runBoth(a, b, 0.3);
      expect(a.position.x, greaterThan(b.position.x)); // sides swapped
      expect(a.facingRight, isFalse);
      expect(b.facingRight, isTrue);
      expect(a.body.overlaps(b.body), isFalse);
    });

    test('facing keeps updating in the air', () {
      final a = make(600), b = make(900, facingRight: false);
      a.input.jumpPressed = true;
      runBoth(a, b, 0.1);
      b.position.x = 300; // the other one is suddenly behind
      runBoth(a, b, dt);
      expect(a.isAirborne, isTrue);
      expect(a.facingRight, isFalse);
    });

    for (final (name, standX, jumperX, expectRight) in [
      ('in the middle, slightly right of centre', 600.0, 610.0, true),
      ('in the middle, slightly left of centre', 600.0, 590.0, false),
      ('against the left wall', Fighter.minX, Fighter.minX, true),
      ('against the right wall', Fighter.maxX, Fighter.maxX, false),
    ]) {
      test('landing on top of the other never leaves them stuck inside each other ($name)', () {
        final stander = make(standX, facingRight: false);
        final jumper = make(standX - 300);
        toTop(jumper, opponent: stander);
        jumper.position.x = jumperX; // right above the other's head
        while (jumper.isAirborne) {
          runBoth(jumper, stander, dt);
        }
        runBoth(jumper, stander, dt);
        expect(jumper.body.overlaps(stander.body), isFalse);
        expect(stander.position.x, standX); // the one on the ground doesn't move
        expect(jumper.position.x > stander.position.x, expectRight);
        expect(jumper.position.x, inInclusiveRange(Fighter.minX, Fighter.maxX));
      });
    }
  });

  test('a round reset puts an airborne fighter back on the floor', () {
    final f = make(400);
    f.input.jumpPressed = true;
    run(f, 0.1);
    expect(f.isAirborne, isTrue);
    f.reset();
    expect(f.isAirborne, isFalse);
    expect(f.position.y, floor);
    expect(f.verticalSpeed, 0);
    expect(f.state, FighterState.idle);
  });

  group('CPU jump-ins', () {
    /// The CPU on the right at [gap] from a player who does nothing (unless the test says).
    ({Fighter human, Fighter cpu, CpuBrain brain}) setup(CpuLevel level, {double gap = 200}) {
      final human = make(500), cpu = make(500 + gap, facingRight: false);
      return (human: human, cpu: cpu, brain: CpuBrain(level, random: Random(1)));
    }

    void think(({Fighter human, Fighter cpu, CpuBrain brain}) s, double seconds, void Function() each) {
      for (var t = 0.0; t < seconds; t += dt) {
        s.brain.think(dt, s.cpu, s.human);
        s.human.step(dt, s.cpu);
        s.cpu.step(dt, s.human);
        each();
      }
    }

    test('it never jumps in reply to an attack', () {
      // Never starts anything itself, always tries to react, and would always jump in if it approached.
      const level = CpuLevel(reactionTime: 0.05, blockChance: 1, attackRange: 130, aggression: 0, jumpInChance: 1);
      final s = setup(level, gap: 120);
      var jumped = false;
      for (var i = 0; i < 5; i++) {
        s.human.input.attackPressed = true;
        think(s, 0.6, () => jumped |= s.cpu.isAirborne);
      }
      expect(jumped, isFalse);
    });

    test('with jumpInChance 1 at the right distance it jumps in and attacks on the way down', () {
      const level = CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 130, aggression: 1, jumpInChance: 1);
      final s = setup(level, gap: 200);
      var jumped = false, attackedRising = false, attackedFalling = false, reached = false;
      think(s, 0.6, () {
        jumped |= s.cpu.isAirborne;
        reached |= s.cpu.isAttackActive && s.cpu.attackBox.overlaps(s.human.body);
        if (s.cpu.state == FighterState.attacking && s.cpu.isAirborne) {
          if (s.cpu.attackPhase == AttackPhase.windup && s.cpu.verticalSpeed <= 0) attackedRising = true;
          attackedFalling = true;
        }
      });
      expect(jumped, isTrue);
      expect(attackedFalling, isTrue);
      expect(attackedRising, isFalse);
      expect(reached, isTrue); // the dive punch reached the player (the match would count the hit)
    });

    test('it only jumps in from between attackRange and jumpInRange', () {
      const level = CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 130, aggression: 1, jumpInChance: 1);
      final far = setup(level, gap: CpuBrain.jumpInRange + 100);
      far.brain.think(dt, far.cpu, far.human);
      expect(far.cpu.input.jumpPressed, isFalse); // too far: walks in
    });

    test('with jumpInChance 0 it never jumps', () {
      const level = CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 130, aggression: 1);
      final s = setup(level, gap: 200);
      var jumped = false;
      think(s, 3, () => jumped |= s.cpu.isAirborne);
      expect(jumped, isFalse);
    });

    test('jumpInChance is 0 for opponent 1 and rises evenly to 0.25 at the hardest level', () {
      expect(CpuLevel.forOpponent(1).jumpInChance, 0);
      for (var n = 1; n < CpuLevel.maxOpponent; n++) {
        expect(CpuLevel.forOpponent(n + 1).jumpInChance, greaterThan(CpuLevel.forOpponent(n).jumpInChance));
      }
      expect(CpuLevel.forOpponent(CpuLevel.maxOpponent).jumpInChance, closeTo(0.25, 1e-9));
      expect(CpuLevel.forOpponent(40).jumpInChance, closeTo(0.25, 1e-9));
    });
  });
}
