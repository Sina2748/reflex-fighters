import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

// Task 8.8: the CPU (Survival opponent 3) stuck jumping straight up under a player standing still on Paper Volcano's
// high middle ledge. Cause: going round by the left to the lift, it jumped the low screen under the low middle ledge
// and steered back towards the player in the air, landing where it took off, again and again.

const dt = 1 / 60;
final level3 = CpuLevel.forOpponent(3);

/// A Survival match in [arena]: the player (p1) standing still at [px] on [on] (null: the floor), the CPU (p2) at
/// [cx], [cpuHeight] up; nothing drops.
(MatchController, CpuBrain) scene(Arena arena, {required double px, Ledge? on, required double cx, double cpuHeight = 0, bool stick = false}) {
  Fighter make(double x, bool right) =>
      Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, arena.floorY), arena: arena.layout);
  final brain = CpuBrain(level3, random: Random(3));
  final m = MatchController(make(arena.p1StartX, true), make(arena.p2StartX, false), cpu: brain, levelFor: (_) => level3, random: Random(1))
    ..setArena(arena)
    ..start(GameMode.survival);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  m.p1.position.setValues(px, arena.floorY - (on?.height ?? 0));
  m.p2.position.setValues(cx, arena.floorY - cpuHeight);
  if (stick) m.p2.pickUpStick();
  m.update(dt);
  return (m, brain);
}

/// Run until the CPU stands on [target]'s level (or [limit] s); returns the time, or null if it never got there.
double? climb(MatchController m, Ledge target, double limit) {
  final graph = LedgeGraph.of(m.p2.arena);
  final to = graph.levelAt(target, m.p1.position.x);
  for (var t = 0.0; t < limit && m.phase == MatchPhase.fighting; t += dt) {
    m.p1.input.clear(); // (the player stands still)
    m.update(dt);
    if (!m.p2.isAirborne && graph.levelAt(m.p2.standingLedge, m.p2.position.x) == to) return t;
  }
  return null;
}

void main() {
  final volcano = Arenas.byId('volcano');
  final top = volcano.layout.ledges.firstWhere((l) => l.height == 584); // the high middle ledge
  final low = volcano.layout.ledges.firstWhere((l) => l.height == 120); // the low ledge under it (over the low screen)

  for (final stick in [false, true]) {
    for (final fromLow in [false, true]) {
      test('Paper Volcano: the player still on the high middle ledge, the CPU ${fromLow ? 'on the low ledge' : 'on the floor'} under it${stick ? ' with a stick' : ''}: it gets up there within 6 s', () {
        final (m, _) = scene(volcano, px: top.centreX, on: top, cx: fromLow ? low.centreX : top.centreX, cpuHeight: fromLow ? low.height : 0, stick: stick);
        final t = climb(m, top, 6);
        expect(t, isNotNull, reason: 'not up there after 6 s (at x ${m.p2.position.x.round()}, ${m.p2.heightAboveFloor.round()} up)');
      });
    }
  }

  test('the highest ledge in every arena (the player still on it, the CPU on the floor under it): reached within 8 s, or the route map has no way up', () {
    final unreachable = <String>[];
    for (final arena in Arenas.all) {
      final world = arena.layout, graph = LedgeGraph.of(world);
      final high = world.ledges.reduce((a, b) => a.height >= b.height ? a : b);
      final px = high.centreX.clamp(high.left + 40, high.right - 40).toDouble();
      // The CPU on dry floor under it (or the nearest dry floor clear of walls, pits and the sea).
      var cx = px;
      for (var d = 0.0; d < arena.width; d += 10) {
        final ok = [px - d, px + d].where((x) =>
            x > world.minX &&
            x < world.maxX &&
            world.seaUnder(x) == null &&
            !world.pits.any((p) => p.isOver(x)) &&
            ![...world.walls, ...world.barriers, ...world.spikeWalls].any((w) => (w.centreX - x).abs() < w.width / 2 + 40));
        if (ok.isNotEmpty) {
          cx = ok.first;
          break;
        }
      }
      if (graph.route(graph.levelAt(null, cx), graph.levelAt(high, px)) == null) {
        unreachable.add(arena.id);
        continue;
      }
      final (m, _) = scene(arena, px: px, on: high, cx: cx);
      final t = climb(m, high, 8);
      // ignore: avoid_print
      print('highest ledge of ${arena.id} (x ${high.centreX}, ${high.height} up): ${t == null ? 'NOT reached' : 'reached in ${t.toStringAsFixed(1)} s'}');
      expect(t, isNotNull, reason: '${arena.id}: the CPU did not get up to the ledge at x ${high.centreX}, ${high.height} up');
    }
    // ignore: avoid_print
    print('no way up to the highest ledge (by the route map): $unreachable');
    // (The arenas added straight from the builder: their top floor blocks and ledges are for the quadcopter, the lifts' far ends or decoration.)
    expect(unreachable, ['test001', 'treehouse', 'mall']);
  });

  test('a target it cannot get to (behind a screen too tall to jump): never the same jump from the same spot more than 3 times in a row', () {
    final arena = Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
      Piece(Pieces.p1, {'x': 1500.0, 'height': 0.0}),
      Piece(Pieces.p2, {'x': 800.0, 'height': 0.0}),
      Piece(Pieces.barrier, {'x': 1150.0, 'width': 24.0, 'height': 300.0}),
    ]);
    final (m, brain) = scene(arena, px: 1500, cx: 800);
    var inARow = 0, most = 0, wasAir = false;
    double? lastSpot;
    final thoughts = <String>{};
    for (var t = 0.0; t < 15 && m.phase == MatchPhase.fighting; t += dt) {
      m.p1.input.clear();
      m.update(dt);
      final f = m.p2;
      thoughts.add(brain.thought);
      if (f.isAirborne && !wasAir) {
        final x = f.position.x;
        inARow = lastSpot != null && (x - lastSpot).abs() <= CpuBrain.stuckSpot ? inARow + 1 : 1;
        lastSpot = x;
        most = max(most, inARow);
      }
      wasAir = f.isAirborne;
    }
    expect(most, lessThanOrEqualTo(CpuBrain.stuckJumps));
    expect(thoughts.any((t) => t.startsWith('stuck')), isTrue); // (it noticed, and changed plan)
    expect((CpuBrain.stuckTime, CpuBrain.stuckJumps), (1.5, 3));
  });
}
