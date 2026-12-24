import 'dart:math';

import 'arena.dart';
import 'arenas.dart';
import 'ledge_graph.dart';

// The route search behind ArenaChecks.movesBetween / movesBetweenSpots and the 4 PLAYERS starts (see
// starts.dart), the same moves the CPU's route finder makes (ledge_graph.dart).

/// The places a fighter can be, for the route checks ([ArenaChecks.movesBetweenSpots]): a stretch of floor (an int:
/// between cement or spike walls, and with sea, on which island) or a ledge. Walking along a stretch or a ledge is free;
/// each jump, walk-off, spring, updraft or ride from one to another is a move.
class Levels {
  /// [everyWall]: brick and paper walls divide the floor too (they aren't counted on to be broken: the pocket check).
  Levels(this.arena, {bool everyWall = false})
      : world = arena.layout,
        graph = LedgeGraph(arena.layout),
        _wallXs = [
          for (final w in everyWall ? [...arena.layout.walls, ...arena.layout.spikeWalls].where((w) => w.reachesDownTo(0)) : arena.layout.floorDividers) w.centreX
        ]..sort(); // (by default paper and brick get broken on the way)

  final Arena arena;
  final ArenaLayout world;
  final LedgeGraph graph;
  final List<double> _wallXs;
  final Map<Object, Map<Object, int>> _done = {};

  int _island(double x) {
    final i = graph.islandAt(x);
    return i == null ? 0 : graph.islands.indexOf(i);
  }

  /// The stretch of floor x is on.
  int segment(double x) => _wallXs.where((w) => w < x).length + 1000 * _island(x);

  Ledge? _islandOf(int level) => graph.islands.isEmpty ? null : graph.islands[level ~/ 1000];

  /// The level [s] is on: its stretch of floor, or the ledge under its feet (null: none there).
  Object? of(StartSpot s) {
    if (s.height <= 1e-6) return segment(s.x);
    for (final l in world.ledges) {
      if ((l.height - s.height).abs() < 1 && s.x >= l.left - 1e-6 && s.x <= l.right + 1e-6) return l;
    }
    return null;
  }

  /// The fewest moves from [start] to every level it can reach (itself 0).
  Map<Object, int> distances(Object start) => _done[start] ??= _search(start);

  Map<Object, int> _search(Object start) {
    final out = <Object, int>{start: 0};
    var frontier = <Object>[start];
    for (var moves = 1; frontier.isNotEmpty; moves++) {
      final next = <Object>[];
      void reach(Object level) {
        if (!out.containsKey(level)) {
          out[level] = moves;
          next.add(level);
        }
      }

      for (final level in frontier) {
        if (level is int) {
          bool onStretch(double x) => segment(x) == level;
          for (final l in world.ledges) {
            final overStretch = onStretch(l.left) || onStretch(l.right) || onStretch(l.centreX);
            if (overStretch && graph.canJump(_islandOf(level), l)) reach(l);
          }
          for (final s in world.springs) {
            if (s.raised || !onStretch(s.centreX)) continue; // (a raised one: from its ledge, see below)
            for (final l in world.ledges) {
              if (graph.canSpring(s, l)) reach(l);
            }
          }
          for (final f in world.fans) {
            if (!onStretch(f.x)) continue;
            for (final l in world.ledges) {
              if (graph.canUpdraft(f, _islandOf(level), l)) reach(l);
            }
          }
          for (final p in world.platforms) {
            final island = _islandOf(level);
            for (final m in graph.ridesFrom(island, p)) {
              final stop = p.ledgeAt(m.boardAtEnd);
              // (Got on from this stretch: where it boards, the nearest point of the island to the stop. A stop over
              // the sea, next to its island, counts for that island.)
              final lo = max(world.minX, (island?.left ?? world.minX) + 1), hi = min(world.maxX, (island?.right ?? world.maxX) - 1);
              if (!onStretch(stop.centreX.clamp(lo, hi))) continue;
              final off = p.ledgeAt(!m.boardAtEnd);
              if (graph.isFloor(m.to)) {
                final aim = graph.aimOnto(off, m.to);
                if (aim != null) reach(segment(aim));
              } else {
                reach(m.to!);
              }
            }
          }
        } else if (level is Ledge) {
          for (final move in graph.movesFrom(level)) {
            if (move.isRide && graph.isFloor(move.to)) {
              final aim = graph.aimOnto(move.platform!.ledgeAt(!move.boardAtEnd), move.to);
              if (aim != null) reach(segment(aim));
            } else if (move.isWalkOff && graph.isFloor(move.to)) {
              reach(segment(LedgeGraph.walkOffX(level, left: move.walkOffLeft!)));
            } else if (move.to != null) {
              reach(move.to!);
            }
          }
        }
      }
      frontier = next;
    }
    return out;
  }
}
