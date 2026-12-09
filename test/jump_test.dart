import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/scale.dart';

/// Close enough for a punch to reach (a punch reaches body width + reach = 112.5 apart).
const near = 120 * fighterScale;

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
  test('a jump goes up about 195 px and lands in about 0.70 s, ending in idle', () {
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
    expect(time, closeTo(0.70, 0.05));
    expect(highest, closeTo(260 * fighterScale, 10)); // 195 at fighterScale 0.75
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

  test('no double jump and no dash in the air; the shield works (steering at half speed), and you can steer', () {
    final f = make(400);
    f.input.jumpPressed = true;
    run(f, 0.05);
    final speedBefore = f.verticalSpeed;

    f.input.jumpPressed = true; // second jump: ignored
    run(f, dt);
    expect(f.verticalSpeed, greaterThan(speedBefore)); // still slowing down, not pushed up again

    f.input.block = true;
    run(f, dt);
    expect((f.isBlocking, f.isAirborne), (true, true)); // an air block
    final bx = f.position.x;
    f.input.right = true;
    run(f, 0.05);
    expect(f.position.x - bx, closeTo(Fighter.airSpeed * Fighter.airBlockSteer * 0.05, 4)); // half the air speed
    f.input
      ..right = false
      ..block = false;

    f.input.dashPressed = true;
    run(f, dt);
    expect(f.state, FighterState.jumping);

    final x = f.position.x;
    f.input.right = true;
    run(f, 0.1);
    expect(f.position.x, closeTo(x + Fighter.airSpeed * 0.1, 10));
  });

  test('one attack per jump: pressing on every frame of a jump gives a single air attack', () {
    final f = make(400);
    final target = make(400 + 600, facingRight: false); // (out of reach: nothing is hit)
    f.input.jumpPressed = true;
    runBoth(f, target, dt);
    var starts = 0;
    var was = false;
    while (f.isAirborne) {
      f.input.attackPressed = true; // pressed on every frame of the jump
      runBoth(f, target, dt);
      final now = f.isAirborne && f.state == FighterState.attacking;
      if (now && !was) starts++;
      was = now;
    }
    expect(starts, 1);
  });

  test('an attack pressed in the air is not saved up for the landing', () {
    final f = make(400);
    f.input.jumpPressed = true;
    run(f, 0.2);
    f.input.attackPressed = true;
    run(f, dt);
    while (f.isAirborne) {
      run(f, dt);
    }
    run(f, dt);
    expect(f.state, FighterState.idle);
  });

  test('a ground punch misses a fighter at the top of a jump, and hits one on the ground', () {
    final puncher = make(400);
    final jumper = make(400 + near, facingRight: false);
    toTop(jumper);
    expect(jumper.body.overlaps(puncher.attackBox), isFalse);

    final stander = make(400 + near, facingRight: false);
    expect(stander.body.overlaps(puncher.attackBox), isTrue);
  });

  test('in a match, a ground punch thrown just after the other jumps passes underneath', () {
    final m = fight(600, 600 + near);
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
    final m = fight(600, 600 + near);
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
      final a = make(600), b = make(600 + Fighter.bodyWidth, facingRight: false); // side by side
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

  test('landing on the other\'s head slides you off over a few frames (at most ~12 px a frame), apart within 0.15 s', () {
    for (final offset in [3.0, -3.0, 20.0]) {
      final stander = make(600, facingRight: false);
      final jumper = make(300);
      toTop(jumper, opponent: stander);
      jumper.position.x = 600 + offset; // right above the other's head
      var overlapTime = 0.0, biggestStep = 0.0;
      for (var t = 0.0; t < 1.5; t += dt) {
        final before = jumper.position.x;
        runBoth(jumper, stander, dt);
        biggestStep = max(biggestStep, (jumper.position.x - before).abs());
        if (jumper.body.overlaps(stander.body)) overlapTime += dt;
      }
      expect(biggestStep, lessThanOrEqualTo((Fighter.unstickSpeed + Fighter.airSpeed) * dt + 1e-6), reason: 'offset $offset');
      expect(overlapTime, lessThanOrEqualTo(0.15 + 1e-9), reason: 'offset $offset');
      expect(jumper.body.overlaps(stander.body), isFalse);
      expect(stander.position.x, 600); // the one on the ground doesn't move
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

  test('on open floor the CPU never jumps (not to approach, not in reply to attacks)', () {
    for (final level in [CpuLevel.forOpponent(1), CpuLevel.hardest]) {
      final human = make(500), cpu = make(700, facingRight: false);
      final brain = CpuBrain(level, random: Random(3));
      var jumped = false;
      for (var t = 0.0; t < 10; t += dt) {
        if ((t * 60).round() % 40 == 0) human.input.attackPressed = true; // keeps attacking
        brain.think(dt, cpu, human);
        human.step(dt, cpu);
        cpu.step(dt, human);
        jumped |= cpu.isAirborne;
        if (human.state == FighterState.defeated || cpu.state == FighterState.defeated) {
          human.reset();
          cpu.reset();
          brain.reset();
        }
      }
      expect(jumped, isFalse);
    }
  });
}
