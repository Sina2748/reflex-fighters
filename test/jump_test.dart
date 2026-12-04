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

/// Step until the fighter is at the top of its jump.
void toTop(Fighter f) {
  final other = make(1200, facingRight: false);
  f.step(dt, other); // take off
  while (f.verticalSpeed < 0) {
    f.step(dt, other);
  }
}

void main() {
  test('a jump goes up about 150 px and lands in about 0.6 s, ending in idle', () {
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
    expect(time, closeTo(0.6, 0.05));
    expect(highest, closeTo(150, 10));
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
    run(f, 0.1);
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

  test('air punch: an attack in the air uses the same timings and can hit a jumping fighter', () {
    final f = make(400);
    final target = make(520, facingRight: false);
    f.input.jumpPressed = true;
    target.input.jumpPressed = true;
    f.step(dt, target);
    target.step(dt, f);
    f.input.attackPressed = true;
    f.step(dt, target);
    target.step(dt, f);
    expect(f.state, FighterState.attacking);
    expect(f.isAirborne, isTrue);
    for (var t = 0.0; t < Fighter.windupTime; t += dt) {
      f.step(dt, target);
      target.step(dt, f);
    }
    expect(f.isAttackActive, isTrue);
    expect(f.attackBox.overlaps(target.body), isTrue); // both up in the air: still chest height

    // The punch ends (in the air or after landing) and the fighter is back on the floor in idle.
    run(f, 1, opponent: target);
    expect(f.position.y, floor);
    expect(f.state, FighterState.idle);
  });

  test('a ground punch misses a fighter at the top of a jump, and hits one on the ground', () {
    final puncher = make(400);
    final jumper = make(520, facingRight: false);
    jumper.input.jumpPressed = true;
    toTop(jumper);
    expect(jumper.body.overlaps(puncher.attackBox), isFalse);

    final stander = make(520, facingRight: false);
    expect(stander.body.overlaps(puncher.attackBox), isTrue);
  });

  test('in a match, a punch thrown at a fighter at the top of a jump misses', () {
    final p1 = make(600), p2 = make(720, facingRight: false);
    final m = MatchController(p1, p2)..start(GameMode.twoPlayer);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    p2.input.jumpPressed = true;
    for (var i = 0; i < 12; i++) {
      m.update(dt); // p2 is now high up
    }
    p1.input.attackPressed = true;
    for (var i = 0; i < 20; i++) {
      m.update(dt);
    }
    expect(m.phase, MatchPhase.fighting); // nobody was hit
    expect(p2.state, isNot(FighterState.defeated));
  });

  test('a fighter hit in the air falls to the floor', () {
    final p1 = make(600), p2 = make(720, facingRight: false);
    final m = MatchController(p1, p2)..start(GameMode.twoPlayer);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    p2.input.jumpPressed = true;
    m.update(dt);
    m.update(dt); // only just off the ground: still at punch height
    p1.input.attackPressed = true;
    for (var i = 0; i < 12 && m.phase == MatchPhase.fighting; i++) {
      m.update(dt);
    }
    expect(m.lastRoundWinner, 1);
    expect(p2.state, FighterState.defeated);
    expect(p2.isAirborne, isTrue);

    for (var i = 0; i < 60; i++) {
      m.update(dt); // during the round-over pause
    }
    expect(p2.isAirborne, isFalse);
    expect(p2.position.y, floor);
    expect(p2.state, FighterState.defeated);
  });

  test('a round reset puts an airborne fighter back on the floor', () {
    final f = make(400);
    f.input.jumpPressed = true;
    run(f, 0.2);
    expect(f.isAirborne, isTrue);
    f.reset();
    expect(f.isAirborne, isFalse);
    expect(f.position.y, floor);
    expect(f.verticalSpeed, 0);
    expect(f.state, FighterState.idle);
  });

  group('CPU jumping', () {
    /// A Survival match whose CPU only reacts to attacks (never starts anything).
    MatchController survival({required double jumpChance}) {
      final level = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 130, aggression: 0, jumpChance: jumpChance);
      final m = MatchController(make(600), make(720, facingRight: false),
          cpu: CpuBrain(level, random: Random(1)), levelFor: (_) => level)
        ..start(GameMode.survival);
      for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
        m.update(dt);
      }
      return m;
    }

    test('with jumpChance 1 it jumps at an incoming attack', () {
      final m = survival(jumpChance: 1);
      m.p1.input.attackPressed = true;
      var jumped = false;
      for (var i = 0; i < 20; i++) {
        m.update(dt);
        jumped |= m.p2.isAirborne;
      }
      expect(jumped, isTrue);
    });

    test('with jumpChance 0 it never jumps, at attacks or otherwise', () {
      final m = survival(jumpChance: 0);
      var jumped = false;
      for (var round = 0; round < 3; round++) {
        m.p1.input.attackPressed = true;
        for (var i = 0; i < 60; i++) {
          m.update(dt);
          jumped |= m.p2.isAirborne;
        }
      }
      expect(jumped, isFalse);
    });

    test('jumpChance is 0 for opponent 1 and rises evenly to the hardest level', () {
      expect(CpuLevel.forOpponent(1).jumpChance, 0);
      for (var n = 1; n < CpuLevel.maxOpponent; n++) {
        expect(CpuLevel.forOpponent(n + 1).jumpChance, greaterThan(CpuLevel.forOpponent(n).jumpChance));
      }
      expect(CpuLevel.forOpponent(CpuLevel.maxOpponent).jumpChance, closeTo(0.25, 1e-9));
      expect(CpuLevel.forOpponent(40).jumpChance, closeTo(0.25, 1e-9));
    });
  });
}
