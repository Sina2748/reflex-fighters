import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';

const dt = 1 / 60;
const floor = 600.0;
/// The rules are tested in the old one-screen arena (v0.9.0 to v0.10.0): a
/// paper screen in the middle, two high ledges and a step between them. The
/// real, bigger world is tested in world_test.dart.
const arena = ArenaLayout(
  barriers: [Barrier(centreX: 640, width: 24, height: 80)],
  ledges: [
    Ledge(centreX: 430, width: 240, height: 240),
    Ledge(centreX: 850, width: 240, height: 240),
    Ledge(centreX: 640, width: 120, height: 120),
  ],
);
final barrier = arena.barriers.single;
final leftLedge = arena.ledges[0]; // high, at mid-screen height
final stepLedge = arena.ledges[2]; // the small low one over the screen

Fighter make(double x, {bool facingRight = true, ArenaLayout layout = arena}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, floor),
    arena: layout);

/// Step [f] for [seconds]; the opponent stands still far away unless given.
void run(Fighter f, double seconds, {Fighter? opponent}) {
  final other = opponent ?? make(1200, facingRight: false);
  for (var t = 0.0; t < seconds; t += dt) {
    f.step(dt, other);
  }
}

/// Jump and step until the fighter lands again (holding whatever keys are pressed).
void jumpAndLand(Fighter f, {Fighter? opponent}) {
  f.input.jumpPressed = true;
  run(f, dt, opponent: opponent);
  while (f.isAirborne) {
    run(f, dt, opponent: opponent);
  }
}

/// A 2 PLAYERS match in the standard arena, skipped to "FIGHT!".
MatchController fight(double x1, double x2) {
  final m = MatchController(make(x1), make(x2, facingRight: false), random: Random(1))..start(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  return m;
}

/// Always rolls low: a pickup with this always chooses a ledge (the first one).
class _LowRolls implements Random {
  @override
  double nextDouble() => 0.1;
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}

void main() {
  test('the layout: two high ledges at mid-screen height, a small step in the lower third, the screen in the middle', () {
    expect(leftLedge.top(floor), 360); // half of the 720 px screen
    expect(arena.ledges[1].top(floor), 360);
    expect(stepLedge.top(floor), 480); // the lower third starts at 480
    expect(stepLedge.width, lessThan(leftLedge.width));
    expect(stepLedge.isOver(barrier.centreX), isTrue);
  });

  test('two fighters on the same high ledge can punch each other; a floor punch cannot reach someone on a ledge', () {
    final m = fight(leftLedge.centreX - 45, leftLedge.centreX + 45);
    m.p1.position.y = m.p2.position.y = leftLedge.top(floor); // both up on the ledge
    m.p1.input.attackPressed = true;
    for (var i = 0; i < 20 && m.phase == MatchPhase.fighting; i++) {
      m.update(dt);
    }
    expect(m.lastRoundWinner, 1);

    final up = make(stepLedge.left + 20)..position.y = stepLedge.top(floor);
    final down = make(stepLedge.left - 60);
    expect(up.standingLedge, stepLedge);
    expect(CpuBrain.canPunchAcross(down, up), isFalse);
  });

  group('barrier', () {
    test('you cannot walk or dash through it', () {
      final walker = make(500)..input.right = true;
      run(walker, 1);
      expect(walker.position.x, barrier.left - Fighter.bodyWidth / 2);

      final dasher = make(barrier.left - 60)..input.dashPressed = true;
      run(dasher, 0.3);
      expect(dasher.position.x, barrier.left - Fighter.bodyWidth / 2);

      final fromRight = make(800, facingRight: false)..input.left = true;
      run(fromRight, 1, opponent: make(100));
      expect(fromRight.position.x, barrier.right + Fighter.bodyWidth / 2);
    });

    test('jumping over it from the floor works, from either side (you may land on the step above it)', () {
      for (final fromLeft in [true, false]) {
        final f = make(fromLeft ? barrier.left - 140 : barrier.right + 140, facingRight: fromLeft);
        f.input.right = fromLeft;
        f.input.left = !fromLeft;
        jumpAndLand(f, opponent: make(fromLeft ? 1200 : 80));
        expect(fromLeft ? f.position.x > barrier.right : f.position.x < barrier.left, isTrue);
        expect(f.standingLedge == null || f.standingLedge == stepLedge, isTrue);
      }
    });

    test('landing on top of it slides you off to the nearer side', () {
      // (In the standard arena the step ledge covers the screen, so you land on that instead.)
      final screenOnly = ArenaLayout(barriers: arena.barriers);
      for (final (offset, side) in [(4.0, 1), (-4.0, -1)]) {
        final f = make(400, layout: screenOnly);
        f.input.jumpPressed = true;
        run(f, dt);
        while (f.verticalSpeed < 0) {
          run(f, dt);
        }
        f.position.x = barrier.centreX + offset; // right above it
        while (f.isAirborne) {
          run(f, dt, opponent: make(1200, layout: screenOnly));
        }
        expect(f.position.x, barrier.centreX + side * (barrier.width / 2 + Fighter.bodyWidth / 2));
        expect(f.position.y, floor);
      }
    });

    test('sliding off the top of it takes a few frames, never one jump', () {
      final screenOnly = ArenaLayout(barriers: arena.barriers);
      final f = make(400, layout: screenOnly);
      f.input.jumpPressed = true;
      run(f, dt);
      while (f.verticalSpeed < 0) {
        run(f, dt);
      }
      f.position.x = barrier.centreX + 1; // right above the middle: the furthest to slide (~42 px)
      var biggestStep = 0.0;
      for (var t = 0.0; t < 1; t += dt) {
        final before = f.position.x;
        run(f, dt, opponent: make(1200, layout: screenOnly));
        biggestStep = max(biggestStep, (f.position.x - before).abs());
      }
      expect(f.position.x, barrier.centreX + barrier.width / 2 + Fighter.bodyWidth / 2);
      expect(biggestStep, lessThanOrEqualTo(Fighter.unstickSpeed * dt + 1e-6));
    });

    test('a dart stops at it and drops, so it cannot hit someone behind it', () {
      final m = fight(300, barrier.right + 40);
      m.p1.pickUpDarts();
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < 1.2; t += dt) {
        m.update(dt);
      }
      expect(m.phase, MatchPhase.fighting);
      expect(m.p2.state, isNot(FighterState.defeated));
      final dart = m.darts.single;
      expect(dart.landed, isTrue);
      expect(dart.x, lessThanOrEqualTo(barrier.left));
    });

    test('a bomb bounces off it (and the CPU knows where it will land)', () {
      final b = Bomb.thrownBy(make(300), hold: Bomb.holdFor(384)); // without the barrier it would land at ~684, past it
      final predicted = b.landingX;
      while (!b.landed) {
        b.update(dt);
      }
      expect(b.x, lessThan(barrier.left));
      expect(b.x, greaterThan(300));
      expect(predicted, closeTo(b.x, 10));
    });

    test('the blast reaches a fighter right behind it', () {
      final m = fight(200, barrier.right + Fighter.bodyWidth / 2);
      m.bomb = Bomb.droppedAt(m.p1, barrier.left - BombPickup.size / 2, floor - BombPickup.size / 2 - 1); // coming down against the other side
      for (var t = 0.0; t < 1 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
      }
      expect(m.lastRoundWinner, 1);
    });
  });

  group('ledges', () {
    test('you jump up through the step from below, and from the step up onto either high ledge', () {
      for (final (startX, goLeft, high) in [
        (stepLedge.left + 10, true, leftLedge), // under the step, just clear of the screen
        (stepLedge.right - 10, false, arena.ledges[1]),
      ]) {
        final f = make(startX);
        jumpAndLand(f);
        expect(f.position.y, stepLedge.top(floor));
        expect(f.standingLedge, stepLedge);
        expect(f.state, FighterState.idle);

        // Holding the direction for the whole jump, as a new player would: still lands on the high ledge.
        f.input
          ..left = goLeft
          ..right = !goLeft;
        jumpAndLand(f);
        expect(f.standingLedge, high, reason: goLeft ? 'left' : 'right');
        expect(f.position.y, high.top(floor));
      }
    });

    test('a high ledge is out of reach of a jump from the floor', () {
      final f = make(leftLedge.centreX);
      jumpAndLand(f);
      expect(f.position.y, floor);
    });

    test('walking off an end drops you to the floor', () {
      final f = make(stepLedge.left + 10);
      jumpAndLand(f);
      f.input.right = true;
      var fell = false;
      for (var t = 0.0; t < 1; t += dt) {
        run(f, dt);
        fell |= f.isAirborne;
      }
      expect(fell, isTrue);
      expect(f.position.y, floor);
      expect(f.position.x, greaterThan(stepLedge.right));
    });

    test('on the floor you walk under a ledge freely', () {
      final f = make(leftLedge.left - 60)..input.right = true;
      var airborne = false;
      for (var t = 0.0; t < 0.5; t += dt) {
        run(f, dt);
        airborne |= f.isAirborne;
      }
      expect(airborne, isFalse);
      expect(f.position.y, floor);
      expect(f.position.x, greaterThan(leftLedge.centreX));
    });

    test('an item can appear on a ledge, and only a fighter standing on that ledge picks it up', () {
      final s = StickPickup(random: _LowRolls());
      final a = make(100), b = make(1200, facingRight: false);
      while (!s.onFloor) {
        s.update(dt, [a, b], arena: arena);
      }
      expect(s.ledge, leftLedge);
      expect(s.x, inInclusiveRange(leftLedge.left, leftLedge.right));

      final under = make(s.x!); // standing on the floor right under it
      expect(s.update(dt, [under, b], arena: arena), isNull);

      final onTop = make(s.x!)..position.y = leftLedge.top(floor);
      expect(s.update(dt, [onTop, b], arena: arena), onTop);
      expect(onTop.holdsStick, isTrue);
    });

    test('an item never appears under the barrier', () {
      final s = StickPickup(random: Random(3));
      for (var i = 0; i < 500; i++) {
        final x = s.spawnX([100, 1200], barriers: arena.barriers)!;
        expect((x - barrier.centreX).abs(), greaterThanOrEqualTo(barrier.width / 2 + StickPickup.stickWidth / 2));
      }
    });

    test('a bomb that comes down onto a ledge lands on it', () {
      const low = Ledge(centreX: 484, width: 180, height: 48); // where a bomb thrown from x 100 comes down
      final b = Bomb.thrownBy(make(100, layout: const ArenaLayout(ledges: [low])), hold: Bomb.holdFor(384));
      while (!b.landed) {
        b.update(dt);
      }
      expect(low.isOver(b.x), isTrue);
      expect(b.y, low.top(floor) - BombPickup.size / 2);
    });
  });

  group('CPU', () {
    const keen = CpuLevel(reactionTime: 0.35, blockChance: 0, attackRange: 100, aggression: 1);

    test('it jumps the barrier on its way to the player', () {
      final cpu = make(300), human = make(1000, facingRight: false);
      final brain = CpuBrain(keen, random: Random(1));
      var jumpedAt = double.nan;
      for (var t = 0.0; t < 3 && cpu.position.x < barrier.right; t += dt) {
        brain.think(dt, cpu, human);
        if (cpu.input.jumpPressed && jumpedAt.isNaN) jumpedAt = barrier.left - (cpu.position.x + Fighter.bodyWidth / 2);
        cpu.step(dt, human);
        human.step(dt, cpu);
      }
      expect(cpu.position.x, greaterThan(barrier.right));
      expect(jumpedAt, inInclusiveRange(90, CpuBrain.barrierJumpDistance)); // gap between its body and the barrier
    });

    test('it reaches an item on a high ledge (onto the step first, then up)', () {
      final cpu = make(100), human = make(1200, facingRight: false);
      final brain = CpuBrain(keen, random: Random(1));
      final s = StickPickup(random: Random(1))
        ..x = leftLedge.centreX + 20
        ..ledge = leftLedge
        ..timeLeft = FloorPickup.lifeTime;
      for (var t = 0.0; t < 5 && !cpu.holdsStick; t += dt) {
        final spots = s.onFloor ? [s.x!] : <double>[];
        brain.think(dt, cpu, human, items: spots, ledgeItems: {for (final x in spots) x: leftLedge});
        cpu.step(dt, human);
        human.step(dt, cpu);
        s.update(dt, [human, cpu], arena: arena);
      }
      expect(cpu.holdsStick, isTrue); // (grabbed on the ledge, or jumping up through it)
      expect(cpu.position.y, lessThanOrEqualTo(leftLedge.top(floor) + 1)); // up at the ledge's height, not from below
    });

    /// Run [brain] for [cpu] against a [human] who stands still for [seconds];
    /// returns where the CPU was (and on which ledge) each time it threw something.
    List<(double, Ledge?)> throwsBy(CpuBrain brain, Fighter cpu, Fighter human, double seconds) {
      final spots = <(double, Ledge?)>[];
      for (var t = 0.0; t < seconds; t += dt) {
        brain.think(dt, cpu, human);
        cpu.step(dt, human);
        human.step(dt, cpu);
        if (cpu.threwDart || cpu.threwBomb) spots.add((cpu.position.x, cpu.standingLedge));
        cpu.threwDart = cpu.threwBomb = false;
      }
      return spots;
    }

    test('it throws darts only at a player on its own level, with no barrier in the way', () {
      // On the floor with the screen in between: it gets past the screen and back to the floor, then throws.
      final cpu = make(450)..pickUpDarts(), human = make(1150, facingRight: false);
      final spots = throwsBy(CpuBrain(keen, random: Random(1)), cpu, human, 4);
      expect(spots, isNotEmpty);
      for (final (x, ledge) in spots) {
        expect(x, greaterThan(barrier.right));
        expect(ledge, isNull);
      }

      // The player up on a high ledge: no darts from the floor.
      final low = make(900, facingRight: false)..pickUpDarts();
      final high = make(leftLedge.centreX)..position.y = leftLedge.top(floor);
      final brain = CpuBrain(keen, random: Random(1));
      for (var t = 0.0; t < 0.5; t += dt) {
        brain.think(dt, low, high);
        expect(low.input.attackPressed, isFalse);
        low.step(dt, high);
      }
      expect(CpuBrain.canThrowDartAt(low, high), isFalse);
    });

    test('it throws a bomb only at a player on its own height or lower', () {
      // From the step down at a player on the floor: throws.
      final up = make(stepLedge.centreX + 30)..position.y = stepLedge.top(floor);
      up.pickUpBomb();
      final below = make(stepLedge.centreX + 30 + 380, facingRight: false);
      expect(throwsBy(CpuBrain(keen, random: Random(1)), up, below, 1), isNotEmpty);

      // From the floor up at a player on a high ledge: holds on to it.
      final floorCpu = make(800, facingRight: false)..pickUpBomb();
      final onLedge = make(leftLedge.centreX)..position.y = leftLedge.top(floor);
      final brain = CpuBrain(keen, random: Random(1));
      for (var t = 0.0; t < 0.5; t += dt) {
        brain.think(dt, floorCpu, onLedge);
        expect(floorCpu.input.attackPressed, isFalse);
        floorCpu.step(dt, onLedge);
      }
      expect(floorCpu.holdsBomb, isTrue);
    });

    test('it climbs up to a player standing on a high ledge and punches them', () {
      final human = make(leftLedge.centreX), cpu = make(1000, facingRight: false);
      final m = MatchController(human, cpu, cpu: CpuBrain(keen, random: Random(1)), levelFor: (_) => keen, random: Random(1)) // (a fixed seed: the same arena and items every run)
        ..start(GameMode.survival);
      for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
        m.update(dt);
      }
      human.position.y = leftLedge.top(floor); // (the round start put it back on the floor)
      for (var t = 0.0; t < 6 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
      }
      expect(m.lastRoundWinner, 2);
    });
  });
}
