import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/follow_camera.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/test_lab.dart';

// Checks that run on every arena in Arenas.all, so a new arena is checked
// without writing new tests. (Things only true of one arena, such as The
// Desk's exact numbers, are tested in world_test.dart and hazards_test.dart.)

const dt = 1 / 60;

/// A keen CPU level, so tests don't wait on dice rolls.
const keen = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 1);

/// A fighter in [arena] on the floor at [x] (or standing on [on]), feeling [hazards].
Fighter make(Arena arena, double x, {Ledge? on, Hazards? hazards, bool facingRight = true}) {
  final f = Fighter(
      color: const Color(0xFF000000),
      input: PlayerInput(),
      facingRight: facingRight,
      startPosition: Vector2(x, arena.floorY),
      arena: arena.layout)
    ..hazards = hazards;
  if (on != null) f.position.setValues(x, arena.floorY - on.height); // standing on top of it
  return f;
}

/// Hazards in [arena] with only the kinds named switched on.
Hazards only(Arena arena, {bool walls = false, bool springs = false, bool fans = false, bool pits = false}) =>
    Hazards(arena.layout)
      ..wallsOn = walls
      ..springsOn = springs
      ..fansOn = fans
      ..pitsOn = pits;

/// Somewhere on the floor far from [x], for a fighter who should stay out of the way.
double farFrom(Arena arena, double x) => x < arena.width / 2 ? arena.layout.maxX : arena.layout.minX;

/// Let [brain] walk [me] towards [x] on [target] until it stands there (or [seconds] run out).
bool travelTo(Arena arena, CpuBrain brain, Fighter me, double x, Ledge? target, {double seconds = 8, Hazards? hazards}) {
  final other = make(arena, farFrom(arena, me.position.x));
  for (var t = 0.0; t < seconds; t += dt) {
    if (!me.isAirborne && me.standingLedge == target && (me.position.x - x).abs() < 40) return true;
    brain.travel(me, x, target);
    hazards?.update(dt);
    me.step(dt, other);
  }
  return false;
}

/// The arena's own ledge that [part] (a stretch of it beside a raised wall, from the route map) is on, or [part] itself.
Ledge whole(ArenaLayout world, Ledge part) => world.ledges.firstWhere(
    (l) => (l.height - part.height).abs() < 0.5 && l.left <= part.left + 0.5 && l.right >= part.right - 0.5,
    orElse: () => part);

/// A match in [arena], set up through [MatchController.setArena] like the game does.
MatchController matchIn(Arena arena, {int seed = 1}) {
  final m = MatchController(make(Arena.desk, 0), make(Arena.desk, 0, facingRight: false),
      random: Random(seed),
      cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 1)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 2)));
  expect(m.setArena(arena), isTrue);
  return m;
}

void main() {
  test('there is at least one arena, each with its own id, and The Desk is first', () {
    expect(Arenas.all.first, Arena.desk);
    expect(Arenas.all.map((a) => a.id).toSet().length, Arenas.all.length);
    expect(Arenas.byId('desk'), Arena.desk);
  });

  for (final arena in Arenas.checked) {
    final world = arena.layout;
    final graph = LedgeGraph.of(world);

    group('${arena.name} (${arena.id})', () {
      test('the recipe is consistent: the layout is as wide as the world, the floor 120 from the bottom, the ceiling at the top', () {
        expect(world.width, arena.width);
        expect(arena.floorY, arena.height - Arena.floorFromBottom);
        expect(world.ceiling, arena.floorY);
        for (final kind in ItemKind.values) {
          expect(arena.itemWeight(kind), greaterThanOrEqualTo(0));
        }
      });

      test('every ledge can be reached from the floor and left again (with sea: from an island, and back to one)', () {
        final floors = graph.islands.isEmpty ? const <Ledge?>[null] : graph.islands;
        for (final l in world.ledges) {
          expect(floors.any((f) => graph.route(f, l) != null), isTrue, reason: 'no way up to the ledge at x ${l.centreX}, ${l.height} high');
          expect(floors.any((f) => graph.route(l, f) != null), isTrue, reason: 'no way down from the ledge at x ${l.centreX}');
        }
      });

      test('every jump the graph allows works for a real fighter (the CPU makes it)', () {
        // (The graph's ledges: one with a raised wall on it is split into the stretches either side; Task 11.0.)
        for (final from in <Ledge?>[null, ...graph.arena.ledges]) {
          for (final to in graph.arena.ledges) {
            if (!graph.canJump(from, to)) continue;
            final x = from == null ? (to.centreX + 300).clamp(world.minX, world.maxX) : from.centreX;
            final me = make(arena, x, on: from);
            expect(travelTo(arena, CpuBrain(keen, random: Random(1)), me, to.centreX, whole(world, to), seconds: 4), isTrue,
                reason: 'from ${from == null ? 'the floor' : 'x ${from.centreX} h ${from.height}'} to x ${to.centreX} h ${to.height}');
          }
        }
      });

      test('every spring move the graph allows works for a real fighter', () {
        for (final s in world.springs) {
          for (final to in world.ledges) {
            if (!graph.canSpring(s, to)) continue;
            final h = only(arena, springs: true);
            final me = make(arena, s.centreX + (s.centreX < arena.width / 2 ? 100 : -100), hazards: h);
            final brain = CpuBrain(CpuLevel.easy, random: Random(1));
            var there = false;
            final other = make(arena, farFrom(arena, me.position.x));
            for (var t = 0.0; t < 5 && !there; t += dt) {
              brain.travel(me, to.centreX, to);
              h.update(dt);
              me.step(dt, other);
              there = !me.isAirborne && me.standingLedge == to;
            }
            expect(there, isTrue, reason: 'spring at ${s.centreX} to the ledge at x ${to.centreX}, ${to.height} high');
          }
        }
      });

      test('walking off any ledge end lands where the graph says, and never on a pit', () {
        for (final l in graph.arena.ledges) { // (split at raised walls, as above)
          for (final left in [true, false]) {
            if (!graph.canWalkOff(l, left: left)) continue;
            final me = make(arena, l.centreX, on: l, hazards: only(arena, pits: true));
            final other = make(arena, farFrom(arena, l.centreX));
            me.input
              ..left = left
              ..right = !left;
            var wasAirborne = false;
            for (var t = 0.0; t < 3; t += dt) {
              me.step(dt, other);
              if (me.isAirborne || me.inCoyoteTime) {
                wasAirborne = true;
                me.input.left = me.input.right = false; // off the edge: let go and drop straight down
              } else if (wasAirborne) {
                break;
              }
            }
            final expected = graph.landingAfterWalkOff(l, left: left);
            if (!(me.standingLedge is PlatformLedge && graph.isFloor(expected))) { // (a lift or ferry passing below may catch you: it moves on)
              expect(graph.levelAt(me.standingLedge, me.position.x), expected);
            }
            expect(me.fellInPit, isFalse, reason: 'walking off the ${left ? 'left' : 'right'} end of x ${l.centreX} lands in a pit');
          }
        }
      });

      test('items never appear inside a wall, a spring, a fan base or a pit', () {
        final p1 = make(arena, arena.p1StartX), p2 = make(arena, arena.p2StartX, facingRight: false);
        final item = StickPickup(random: Random(5));
        var seen = 0;
        for (var t = 0.0; seen < 300 && t < 3000; t += dt) {
          item.update(dt, [p1, p2], arena: world);
          if (!item.onFloor) continue;
          seen++;
          final x = item.x!, half = item.width / 2;
          if (item.ledge == null) {
            for (final w in [...world.walls, ...world.barriers]) {
              expect(x < w.left - half || x > w.right + half, isTrue, reason: 'in a wall or barrier at $x');
            }
            for (final s in world.springs) {
              expect(x < s.left - half || x > s.right + half, isTrue, reason: 'on a spring at $x');
            }
            for (final f in world.fans) {
              expect((x - f.x).abs(), greaterThan(FloorPickup.fanClearance), reason: 'on a fan base at $x');
            }
            for (final p in world.pits) {
              expect(x < p.left - half || x > p.right + half, isTrue, reason: 'over a pit at $x');
            }
          } else {
            expect(item.ledge!.isOver(x), isTrue);
          }
          item.x = item.ledge = null; // gone: wait for the next one
        }
        expect(seen, 300);
      });

      test('the fighters start on the floor, inside the world, at least 200 px from every pit and spring', () {
        for (final x in [arena.p1StartX, arena.p2StartX]) {
          expect(x, inInclusiveRange(world.minX, world.maxX));
          for (final p in world.pits) {
            expect((p.centreX - x).abs(), greaterThanOrEqualTo(200), reason: 'start $x is near the pit at ${p.centreX}');
          }
          for (final s in world.springs) {
            expect((s.centreX - x).abs(), greaterThanOrEqualTo(200), reason: 'start $x is near the spring at ${s.centreX}');
          }
          for (final b in [...world.barriers, ...world.walls]) {
            expect(x < b.left - Fighter.bodyWidth / 2 || x > b.right + Fighter.bodyWidth / 2, isTrue, reason: 'start $x is in a wall');
          }
        }
        expect(arena.p1StartX, lessThan(arena.p2StartX));
      });

      test('zoomed right out, the whole world fits on screen', () {
        final cam = FollowCamera(worldWidth: arena.width, worldHeight: arena.height);
        final a = make(arena, world.minX).body, b = make(arena, world.maxX).body.shift(Offset(0, -arena.floorY + 120));
        cam.snap(a, b); // as far apart as can be: one at each wall, one at the top
        expect(cam.zoom, closeTo(cam.lowestZoom, 1e-9));
        expect(cam.visible.width, greaterThanOrEqualTo(arena.width - 1e-6));
        expect(cam.visible.height, greaterThanOrEqualTo(arena.height - 1e-6));
      });

      test('walking back and forth across the world 50 times (fans off), the CPU never falls in a pit or the sea', () {
        final h = only(arena, springs: true, pits: true);
        // (With sea, the ends are the solid floor nearest each wall, and a trip may need a ferry: more time.)
        final solid = world.solidFloor;
        final limit = world.sea.isEmpty && world.platforms.isEmpty ? 15.0 : 30.0;
        final me = make(arena, arena.p1StartX, hazards: h);
        final brain = CpuBrain(CpuLevel.easy, random: Random(2));
        final r = Random(3);
        // The two ends: the floor beyond the outermost pit on each side (or near the walls if there are
        // no pits), clear of the springs and the pits, so every trip crosses every pit.
        final pits = world.pits;
        (double, double) end(bool right) {
          final middle = (arena.p1StartX + arena.p2StartX) / 2;
          if (world.sea.any((w) => right ? w.left > middle : w.right < middle)) {
            // Sea on that side: the outermost solid floor there (an island past the water is reached by a ferry),
            // kept clear of its edges and of any pit on it.
            final (lo, hi) = right ? solid.last : solid.first;
            final keep = LedgeGraph.islandEdgeKeep + 20;
            var (a, b) = right ? (max(lo + keep, hi - 200), min(hi, world.maxX) - keep) : (max(lo, world.minX) + keep, min(hi - keep, lo + 200));
            for (final p in pits) {
              if (p.right > a - 40 && p.left < b + 40) {
                if (right) {
                  a = max(a, p.right + 40);
                } else {
                  b = min(b, p.left - 40);
                }
              }
            }
            expect(a, lessThan(b), reason: 'no room for the ${right ? 'right' : 'left'} end');
            return (a, b);
          }
          if (pits.isEmpty) return right ? (world.maxX - 200, world.maxX - 100) : (world.minX + 100, world.minX + 200);
          final edge = right ? pits.map((p) => p.right).reduce(max) + 40 : pits.map((p) => p.left).reduce(min) - 40;
          var outer = right ? world.maxX - 20 : world.minX + 20;
          for (final s in world.springs) {
            if (right && s.left > edge) outer = min(outer, s.left - 40);
            if (!right && s.right < edge) outer = max(outer, s.right + 40);
          }
          for (final t in world.trees) {
            final trunk = t.trunk; // (solid: nobody stands inside it)
            if (right && trunk.left > edge) outer = min(outer, trunk.left - 40);
            if (!right && trunk.right < edge) outer = max(outer, trunk.right + 40);
          }
          return right ? (edge, max(edge, outer)) : (min(edge, outer), edge);
        }

        for (var trip = 0; trip < 50; trip++) {
          final goRight = trip.isEven;
          final (lo, hi) = end(goRight);
          final tx = lo + r.nextDouble() * (hi - lo);
          var t = 0.0;
          while (t < limit && !(me.standingLedge == null && !me.isAirborne && (me.position.x - tx).abs() < 20)) {
            brain.travel(me, tx, null);
            brain.guardPits(me);
            h.update(dt);
            me.step(dt, make(arena, goRight ? world.minX : world.maxX));
            t += dt;
            expect(me.state, isNot(FighterState.defeated), reason: 'fell in at x ${me.position.x} on trip $trip');
          }
          expect(t, lessThan(limit), reason: 'trip $trip to x ${tx.round()} did not get there (at x ${me.position.x.round()}, height ${me.heightAboveFloor.round()})');
        }
      });

      test('20 demo matches: every one ends, and no fighter ever moves more than 40 px in one frame', () {
        const limit = 40.0;
        final m = matchIn(arena, seed: 21);
        m.startDemo();
        var frames = 0;
        while (m.demoMatchesPlayed < 20) {
          final before = [m.p1.position.clone(), m.p2.position.clone()];
          final rounds = m.roundsStarted;
          m.update(dt);
          frames++;
          expect(frames, lessThan(20 * 3 * 75 * 60), reason: 'a demo match never ended'); // (3 rounds of 60 s at most, plus pauses)
          if (m.roundsStarted != rounds) continue; // a new round puts both back at the start: not a move
          for (var i = 0; i < 2; i++) {
            final d = (i == 0 ? m.p1 : m.p2).position - before[i];
            expect(max(d.x.abs(), d.y.abs()), lessThanOrEqualTo(limit), reason: 'P${i + 1} jumped at x ${before[i].x}');
          }
        }
      });
    });
  }

  group('switching arena', () {
    test('setArena moves everything there: the fighters to its starts and floor, the hazards, the item weights', () {
      final m = MatchController(make(Arena.desk, 300), make(Arena.desk, 900, facingRight: false), random: Random(1));
      m.p1.position.x = 123;
      m.p1.pickUpStick();
      m.stick.place(500);
      m.hazards.hitWall(Arena.desk.layout.walls.first);
      expect(m.setArena(Arena.desk), isTrue);
      expect(m.arena, Arena.desk);
      expect((m.p1.position.x, m.p1.floorY, m.p2.position.x), (Arena.desk.p1StartX, Arena.desk.floorY, Arena.desk.p2StartX));
      expect((m.p1.arena, m.p2.arena, m.hazards.arena), (Arena.desk.layout, Arena.desk.layout, Arena.desk.layout));
      expect((m.p1.holdsItem, m.stick.onFloor), (false, false));
      expect(m.hazards.hitsOf(Arena.desk.layout.walls.first), 0);
      for (final item in m.items) {
        expect(item.dropWeight, Arena.desk.itemWeight(item.kind));
      }
    });

    test('never in the middle of a round, nor while the demo runs', () {
      final m = matchIn(Arena.desk);
      m.start(GameMode.twoPlayer);
      expect(m.canChangeArena, isFalse);
      expect(m.setArena(Arena.desk), isFalse);
      m.labGoToTitle();
      m.startDemo();
      expect(m.setArena(Arena.desk), isFalse);
      m.stopDemo();
      expect(m.setArena(Arena.desk), isTrue);
    });

    test('an item with weight 0 never drops; weight 2 comes twice as soon', () {
      final a = make(Arena.desk, 100), b = make(Arena.desk, 1200);
      final never = StickPickup(random: Random(1))
        ..dropWeight = 0
        ..reset();
      for (var t = 0.0; t < 60; t += dt) {
        never.update(dt, [a, b]);
        expect(never.onFloor, isFalse);
      }
      final normal = StickPickup(random: Random(1))..reset(); // (the same dice rolls as below)
      final often = StickPickup(random: Random(1))
        ..dropWeight = 2
        ..reset();
      expect(often.waitLeft, closeTo(normal.waitLeft! / 2, 1e-9));
    });

    test('Test Lab: the Arena line lists every arena (the retired ones marked) and switches to it from anywhere, back on the title', () {
      final m = matchIn(Arena.desk);
      final lab = TestLab(m, enabled: true);
      final line = lab.lines.firstWhere((l) => l.title == 'Arena');
      expect(line.values, ['Normal (rotating)', for (final a in Arenas.all) Arenas.retired.contains(a.id) ? '${a.name} (retired)' : a.name]);
      expect(line.values.where((v) => v.endsWith('(retired)')), hasLength(12));
      m.start(GameMode.survival); // even mid-match
      lab.pickArena(Arenas.all.last);
      expect((m.arena, m.pinnedArena, m.phase), (Arenas.all.last, Arenas.all.last, MatchPhase.title));
      lab.pickArena(null); // Normal: rotating again from the next round
      expect(m.pinnedArena, isNull);
    });
  });
}
