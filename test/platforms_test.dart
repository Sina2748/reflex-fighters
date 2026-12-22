import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/gas.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';

// Lifts and ferries: they move by the round clock, carry what stands on
// them smoothly, never squash anyone, and the CPU rides them.

const dt = 1 / 60;
const floor = 600.0;

/// A ferry 100 above the floor from x 400 to x 800 at 160 px/s (2.5 s each way), and a lift at x 1100 from 80 up to 400.
const ferry = MovingPlatform(fromX: 400, fromHeight: 100, toX: 800, toHeight: 100, width: 200, speed: 160);
const lift = MovingPlatform(fromX: 1100, fromHeight: 80, toX: 1100, toHeight: 400, width: 200, speed: 160);
const layout = ArenaLayout(width: 1600, ceiling: floor, platforms: [ferry, lift]);

Fighter make(double x, {ArenaLayout world = layout, Hazards? hazards, double height = 0}) {
  final f = Fighter(
      color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(x, floor), arena: world)
    ..hazards = hazards;
  f.position.y = floor - height;
  return f;
}

/// Step [f] for [seconds] (the hazards' clock moves the platforms first, as in a match).
void run(Fighter f, Hazards h, double seconds, {void Function()? each}) {
  final other = make(f.arena.maxX, world: f.arena);
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    h.update(dt);
    f.step(dt, other);
    each?.call();
  }
}

void main() {
  group('how they move', () {
    test('wait 1 s at the start, move at their speed, wait 1 s at the end, come back', () {
      expect(ferry.travelTime, closeTo(2.5, 1e-9));
      expect(ferry.cycleTime, closeTo(7, 1e-9));
      expect(ferry.at(0), (400.0, 100.0));
      expect(ferry.at(0.99), (400.0, 100.0));
      expect(ferry.at(1 + 1.25).$1, closeTo(600, 1e-9)); // halfway after 1.25 s of moving
      expect(ferry.at(3.6).$1, closeTo(800, 1e-9)); // waiting at the end
      expect(ferry.at(3.5 + 1 + 1.25).$1, closeTo(600, 1e-9)); // halfway back
      expect(ferry.at(7 + 2.25), ferry.at(2.25)); // the same every trip
      expect(lift.at(2.25).$2, closeTo(80 + 160 * 1.25, 1e-9));
      expect((ferry.isFerry, lift.isLift), (true, true));
      expect((ferry.waitingAt(false, 0.5), ferry.waitingAt(true, 4), ferry.waitingAt(true, 2)), (true, true, false));
    });

    test('every round starts with them at the start and goes the same way (the round clock)', () {
      final h = Hazards(layout);
      final first = <double>[];
      for (var i = 0; i < 300; i++) {
        h.update(dt);
        first.add(h.platformLedges.first.centreX);
      }
      h.startRound();
      expect(h.platformLedges.first.centreX, ferry.fromX);
      for (var i = 0; i < 300; i++) {
        h.update(dt);
        expect(h.platformLedges.first.centreX, first[i]);
      }
    });
  });

  group('riding', () {
    test('a fighter standing on a ferry is carried smoothly, exactly as it moves, and can walk on it too', () {
      final h = Hazards(layout);
      final f = make(400, hazards: h, height: 100);
      var lastX = f.position.x;
      var biggest = 0.0;
      run(f, h, 3, each: () {
        biggest = max(biggest, (f.position.x - lastX).abs());
        lastX = f.position.x;
      });
      expect(f.standingLedge, isA<PlatformLedge>());
      expect(f.position.x, closeTo(400 + 160 * 2, 1)); // 2 s of moving
      expect(biggest, lessThanOrEqualTo(ferry.speed * dt + 1e-3)); // never a jump
      f.input.left = true;
      run(f, h, 0.2);
      expect(f.position.x, lessThan(800 - 50)); // walked back along it while it waits
      expect(f.standingLedge, isA<PlatformLedge>());
    });

    test('jumping off adds nothing: a jump from a moving ferry goes straight up', () {
      final h = Hazards(layout);
      final f = make(400, hazards: h, height: 100);
      run(f, h, 2); // moving right
      f.input.jumpPressed = true;
      run(f, h, dt); // (the frame it jumps it still rides)
      final x = f.position.x;
      run(f, h, 0.3);
      expect(f.isAirborne, isTrue);
      expect(f.position.x, closeTo(x, 1e-3));
    });

    test('a lift carries its rider up through a ledge above, never squashing them', () {
      const ledge = Ledge(centreX: 1100, width: 300, height: 250);
      const world = ArenaLayout(width: 1600, ceiling: floor, platforms: [lift], ledges: [ledge]);
      final h = Hazards(world);
      final f = make(1100, world: world, hazards: h, height: 80);
      run(f, h, 1 + lift.travelTime + 0.5);
      expect(f.standingLedge, isA<PlatformLedge>());
      expect(f.heightAboveFloor, closeTo(400, 0.01));
      expect(f.state, isNot(FighterState.defeated));
      run(f, h, lift.travelTime + 1);
      expect(f.heightAboveFloor, closeTo(80, 0.01)); // and back down through it
    });

    test('a ferry that would push its rider into a wall: they stay out of the wall and slide off, smoothly', () {
      const wall = Barrier(centreX: 900, width: 30, height: 220);
      // (A ferry going on well past the wall, so it slides out from under its rider even with the feet's edge grip.)
      const through = MovingPlatform(fromX: 400, fromHeight: 100, toX: 1150, toHeight: 100, width: 200, speed: 160);
      const world = ArenaLayout(width: 1600, ceiling: floor, platforms: [through], walls: [wall]);
      final h = Hazards(world);
      final f = make(480, world: world, hazards: h, height: 100); // near the ferry's leading end
      var lastX = f.position.x;
      var biggest = 0.0, furthest = 0.0;
      run(f, h, 1 + through.travelTime, each: () {
        biggest = max(biggest, (f.position.x - lastX).abs());
        lastX = f.position.x;
        furthest = max(furthest, f.position.x);
        expect(f.body.overlaps(wall.rect(floor).deflate(1)), isFalse);
      });
      expect(furthest, closeTo(wall.rect(floor).left - Fighter.bodyWidth / 2, 1)); // carried right up against the wall...
      expect(f.standingLedge, isNot(isA<PlatformLedge>())); // ...and it went on without them
      expect(f.state, isNot(FighterState.defeated));
      expect(biggest, lessThan(Fighter.unstickSpeed * dt + ferry.speed * dt + 1)); // never a teleport
    });

    test('the CPU rides a lift up to a ledge it could not jump to', () {
      const high = Ledge(centreX: 1300, width: 200, height: 400); // 1200-1400, beside the lift's top
      const world = ArenaLayout(width: 1600, ceiling: floor, platforms: [lift], ledges: [high]);
      final graph = LedgeGraph(world);
      expect(graph.canJump(null, high), isFalse);
      expect(graph.route(null, high)!.single.isRide, isTrue);
      expect(graph.route(null, high, rides: false), isNull);
      final h = Hazards(world);
      final me = make(700, world: world, hazards: h);
      final brain = CpuBrain(const CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 1), random: Random(1));
      var there = false;
      run(me, h, 15, each: () {
        there |= !me.isAirborne && me.standingLedge == high;
        if (!there) brain.travel(me, high.centreX, high);
      });
      expect(there, isTrue);
    });
  });

  group('what lies on them', () {
    test('a mine set down on a ferry, and gasoline poured on it, move with it', () {
      final m = MatchController(make(400), make(1500), random: Random(1));
      m.setArena(Arena(
          id: 'test',
          name: 'Test',
          width: 1600,
          height: floor + Arena.floorFromBottom,
          layout: layout,
          p1StartX: 200,
          p2StartX: 1450));
      m.start(GameMode.twoPlayer);
      for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
        m.update(dt);
      }
      // Back at the start of the clock, standing on the ferry.
      m.hazards.startRound();
      m.p1.position.setValues(400, floor - 100);
      m.update(dt);
      expect(m.p1.standingLedge, isA<PlatformLedge>());
      final mine = Mine.placedBy(m.p1);
      m.mines.add(mine);
      final x0 = mine.x;
      for (var t = 0.0; t < 2; t += dt) {
        m.p1.position.y = floor - 100; // (keeps them riding)
        m.update(dt);
      }
      final moved = m.hazards.platformLedges.first.centreX - 400;
      expect(moved, greaterThan(100));
      expect(mine.x - x0, closeTo(moved, 1e-6));
      expect(m.phase, MatchPhase.fighting);
    });

    test('gasoline poured on a ferry moves with it (and the pour carries on from where the feet are)', () {
      final h = Hazards(layout);
      final f = make(400, hazards: h, height: 100);
      run(f, h, dt);
      final trail = GasTrail.pouredBy(f);
      final lo0 = trail.segments.single.lo;
      final l = h.platformLedges.first;
      for (var t = 0.0; t < 2; t += dt) {
        h.update(dt);
        trail.carry(l);
        f.step(dt, make(1500));
        trail.pourAt(f);
      }
      final moved = l.centreX - 400;
      expect(trail.segments.first.lo - lo0, closeTo(moved, 1e-3));
      expect(trail.pouredLength, lessThan(1)); // standing still on it: no new gasoline from the carrying
    });

    test('items never appear on a moving platform', () {
      for (var i = 0; i < 40; i++) {
        final item = StickPickup(random: Random(i));
        final a = make(100), b = make(1500);
        for (var t = 0.0; t < 6 && !item.onFloor; t += dt) {
          item.update(dt, [a, b], arena: layout);
        }
        expect(item.ledge, isNot(isA<PlatformLedge>()));
      }
    });
  });

  group('the checks', () {
    Arena arena(ArenaLayout world) => Arena(
        id: 'test',
        name: 'Test',
        width: world.width,
        height: floor + Arena.floorFromBottom,
        layout: world,
        p1StartX: 200,
        p2StartX: 1450);

    test('each rule says what is wrong', () {
      String problems(MovingPlatform p, {List<Barrier> walls = const [], List<Ledge> ledges = const []}) => ArenaChecks.platformProblems(
          arena(ArenaLayout(width: 1600, ceiling: floor, platforms: [p], walls: walls, ledges: ledges))).join(' | ');
      expect(problems(const MovingPlatform(fromX: 600, fromHeight: 20, toX: 900, toHeight: 20)), contains('comes down to 20'));
      expect(problems(const MovingPlatform(fromX: 300, fromHeight: 100, toX: 600, toHeight: 100)), contains('passes over the start at 200'));
      expect(problems(const MovingPlatform(fromX: 800, fromHeight: 100, toX: 800, toHeight: 550)), contains('too close to the top'));
      expect(problems(ferry, walls: [const Barrier(centreX: 900, width: 30, height: 220)]), contains('runs into the wall at 900'));
      expect(problems(const MovingPlatform(fromX: 800, fromHeight: 300, toX: 1000, toHeight: 300)), contains('nobody can ride'));
      const dock = Ledge(centreX: 1100, width: 200, height: 100); // past the ferry's far end: it carries you there
      expect(problems(ferry), contains('nobody can ride')); // (floor to floor: no ride needed)
      expect(problems(ferry, ledges: [dock]), isEmpty);
    });

    test('every arena in the game passes them, and the CPU makes every ride in them (the full checks)', () {
      for (final a in Arenas.checked) {
        expect(ArenaChecks.platformProblems(a), isEmpty, reason: a.name);
      }
    });
  });
}
