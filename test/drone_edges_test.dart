import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/follow_camera.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/stations.dart';

import 'stations_test.dart' show dt, fight, floor, getIn, layoutOf, make, run, station, width;

// The quadcopter flies right up to the world's edges: its body touching the side walls and the top (its middle half
// its width from a wall). The camera just stops at the world's edge, as for the fighters, and still shows it whole.

void main() {
  const reachLo = Drone.width / 2 + Drone.edgeGap, reachHi = width - Drone.width / 2 - Drone.edgeGap;

  /// P1 in the quadcopter station at 600 (P2 far off), flying it with [each] held for [seconds].
  void fly(MatchController m, double seconds, {bool up = false, bool down = false, bool left = false, bool right = false}) {
    m.p1.input.down = false;
    run(m, dt);
    run(m, seconds, each: () {
      m.p1.input
        ..up = up
        ..down = down
        ..left = left
        ..right = right;
    });
    m.p1.input
      ..up = false
      ..down = false
      ..left = false
      ..right = false;
  }

  test('it reaches half its width from both walls and touches the top, and never leaves the world (pushing on)', () {
    final m = fight(layoutOf([station(Pieces.quadcopter, 600)]), 600, 2300);
    final r = getIn(m).drone!;
    fly(m, 5.5, up: true);
    expect(r.body.top, closeTo(floor - m.p1.arena.ceiling + Drone.edgeGap, 0.01)); // (the world's top is y 0 here)
    expect(r.body.top, closeTo(Drone.edgeGap, 0.01));
    fly(m, 3, left: true);
    expect(r.x, closeTo(reachLo, 0.01));
    expect(r.body.left, closeTo(Drone.edgeGap, 0.01));
    fly(m, 7.5, right: true);
    expect(r.x, closeTo(reachHi, 0.01));
    expect(r.body.right, closeTo(width - Drone.edgeGap, 0.01));
    for (final dir in ['left', 'right', 'up']) {
      fly(m, 0.8, left: dir == 'left', right: dir == 'right', up: dir == 'up');
      expect(m.stations.drones, contains(r)); // (bumping the edges never crashes it)
      expect(r.body.left, greaterThanOrEqualTo(Drone.edgeGap - 1e-9));
      expect(r.body.right, lessThanOrEqualTo(width - Drone.edgeGap + 1e-9));
      expect(r.body.top, greaterThanOrEqualTo(Drone.edgeGap - 1e-9));
    }
  });

  test('fully zoomed out, at the left, right and top edges of every quadcopter arena, it is whole on screen and the view stops at the world', () {
    final arenas = [for (final a in Arenas.all) if (a.layout.stations.any((s) => s.kind == StationKind.quadcopter)) a];
    expect(arenas, isNotEmpty);
    for (final a in arenas) {
      final cam = FollowCamera(worldWidth: a.width, worldHeight: a.height);
      final z = cam.lowestZoom;
      final top = a.floorY - a.layout.ceiling + Drone.edgeGap; // (its body's top at the highest)
      final spots = {
        'left': Offset(Drone.width / 2 + Drone.edgeGap, a.height / 2),
        'right': Offset(a.width - Drone.width / 2 - Drone.edgeGap, a.height / 2),
        'top left': Offset(Drone.width / 2 + Drone.edgeGap, top + Drone.height),
        'top right': Offset(a.width - Drone.width / 2 - Drone.edgeGap, top + Drone.height),
        'top': Offset(a.width / 2, top + Drone.height),
      };
      for (final MapEntry(key: where, value: p) in spots.entries) {
        final body = Rect.fromLTWH(p.dx - Drone.width / 2, p.dy - Drone.height, Drone.width, Drone.height);
        // The camera wants the drone well inside; it can't go past the world, so it stops at the edge.
        final want = body.center + Offset(where.contains('left') ? -500 : (where.contains('right') ? 500 : 0), where.contains('top') ? -500 : 0);
        cam
          ..zoom = z
          ..centre = cam.clampedFor(want, z);
        final v = cam.visible;
        // (Where the world is wider or taller than the view, the view stops at its edge; a narrower or shorter world is
        // shown whole, centred, with space beside it, as before.)
        if (v.width <= a.width + 0.01) expect(v.left >= -0.01 && v.right <= a.width + 0.01, isTrue, reason: '${a.id} $where: the view went past the world');
        if (v.height <= a.height + 0.01) expect(v.top >= -0.01 && v.bottom <= a.height + 0.01, isTrue, reason: '${a.id} $where: the view went past the world');
        final seen = v.inflate(0.5); // (touching the world's edge, where the view stops: a Rect's own edge doesn't count as inside it)
        expect(seen.contains(body.topLeft) && seen.contains(body.bottomRight), isTrue, reason: '${a.id} $where: the drone is cut off');
      }
    }
  });

  test('a fighter standing against the side wall can be hit by the drone\'s darts', () {
    for (final left in [true, false]) {
      final wallX = left ? Arena.edgeMargin : width - Arena.edgeMargin;
      final m = fight(layoutOf([station(Pieces.quadcopter, 1200)]), 1200, wallX);
      final r = getIn(m).drone!;
      m.p1.input.down = false;
      run(m, dt);
      expect(m.p2.position.x, closeTo(wallX, 1)); // (right up against the wall)
      r
        ..x = left ? 160 : width - 160
        ..y = floor - Drone.hoverAbove
        ..vx = 0
        ..vy = 0
        ..facingRight = !left;
      m.p1.input.attackPressed = true;
      run(m, dt);
      run(m, 1);
      expect(m.p2.state, FighterState.defeated, reason: 'against the ${left ? 'left' : 'right'} wall');
      expect(m.p2.koCause, KoCause.drone);
    }
  });

  test('the CPU\'s drone chases a player into a corner and gets them there, never stuck against the wall', () {
    for (final left in [true, false]) {
      var hits = 0;
      for (var seed = 1; seed <= 6; seed++) {
        final l = layoutOf([station(Pieces.quadcopter, 1200)]);
        final humanX = left ? Arena.edgeMargin : width - Arena.edgeMargin;
        final m = MatchController(make(l, humanX), make(l, 1200, facingRight: false),
            cpu: CpuBrain(CpuLevel.hardest, random: Random(seed)), levelFor: (_) => CpuLevel.hardest, random: Random(1))
          ..start(GameMode.survival);
        run(m, MatchController.countdownTime + dt);
        for (final item in m.items) {
          item
            ..dropWeight = 0
            ..reset();
        }
        expect(m.stations.labEnter(m.p2, StationKind.quadcopter), isTrue);
        var againstWall = 0.0, worstAgainst = 0.0;
        for (var t = 0.0; t < 15 && m.p1.state != FighterState.defeated; t += dt) {
          m.update(dt);
          final r = m.stations.drones.firstOrNull;
          if (r == null) continue; // (between flights: it goes back in)
          final atWall = r.x <= reachLo + 0.5 || r.x >= reachHi - 0.5;
          againstWall = atWall ? againstWall + dt : 0;
          worstAgainst = max(worstAgainst, againstWall);
        }
        expect(worstAgainst, lessThan(1), reason: 'seed $seed: its drone sat against the ${left ? 'left' : 'right'} wall');
        if (m.p1.koCause == KoCause.drone) hits++;
      }
      expect(hits, greaterThanOrEqualTo(4), reason: 'the player in the ${left ? 'left' : 'right'} corner, 6 tries');
    }
  });
}
