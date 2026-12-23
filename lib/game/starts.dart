import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'arenas.dart';
import 'fighter.dart' show Fighter;

// Task 10.0: where each fighter starts a round, for any number of fighters. Two: the arena's own P1 and P2 starts,
// exactly as always. Three or four: those two, then P3 and P4 where the arena has them placed by hand, and otherwise
// spots the game picks itself: spread out (each as far as it can be from the starts already chosen, at least
// [minStartGap]), on the floor or a ledge a fighter can stand on, never over the sea, lava, a pit or spikes, nor inside
// a wall, barrier, tree, spring, fan or station. Always the same spots for the same arena (no dice).

/// Automatic starts keep at least this far from every other start.
const double minStartGap = 400;

/// The spots tried along each surface are this far apart.
const double _step = 20;

/// [count] start spots for [a], player 1's first.
List<StartSpot> startsFor(Arena a, int count) {
  final out = <StartSpot>[StartSpot(a.p1StartX, a.p1StartHeight), StartSpot(a.p2StartX, a.p2StartHeight)];
  if (count <= 2) return out.sublist(0, max(0, count));
  final byHand = [a.p3Start, a.p4Start];
  final candidates = startCandidates(a);
  for (var i = 2; i < count; i++) {
    final placed = i < 4 ? byHand[i - 2] : null;
    if (placed != null) {
      out.add(placed);
      continue;
    }
    StartSpot? best;
    var bestGap = -1.0;
    for (final c in candidates) {
      final gap = out.map((s) => _distance(s, c)).reduce(min);
      if (gap > bestGap + 1e-9) {
        best = c;
        bestGap = gap;
      }
    }
    out.add(best ?? StartSpot(a.layout.minX + (a.layout.maxX - a.layout.minX) * i / count, 0)); // (no room at all: spread along the floor)
  }
  return out;
}

double _distance(StartSpot s, StartSpot t) => Offset(s.x - t.x, s.height - t.height).distance;

/// Every spot a fighter could start on in [a] (see the top of this file), left to right, the floor first.
List<StartSpot> startCandidates(Arena a) {
  final l = a.layout;
  const half = Fighter.bodyWidth / 2;
  final floorY = a.floorY;
  final solids = <Rect>[
    for (final s in l.fixedSolids) s.rect(floorY),
    for (final w in l.walls) w.rect(floorY),
    for (final b in l.blocks) b.rect(floorY),
    for (final t in l.trees) t.trunk.rect(floorY),
    for (final st in l.stations) st.rect(floorY),
    for (final s in l.springs) Rect.fromLTRB(s.centreX - s.width / 2, floorY - s.baseHeight - 40, s.centreX + s.width / 2, floorY - s.baseHeight),
    for (final f in l.fans) Rect.fromCenter(center: Offset(f.x, floorY - f.height - 20), width: 80, height: 60),
  ];
  bool clear(double x, double height) {
    final feet = floorY - height;
    final body = Rect.fromLTRB(x - half, feet - Fighter.bodyHeight, x + half, feet - 1);
    if (solids.any((r) => r.overlaps(body))) return false;
    // Never over the sea or lava, a pit or spikes (on the floor or above them), with room for the whole body.
    for (final dx in [-half, 0.0, half]) {
      if (l.seaUnder(x + dx) != null) return false;
      if (l.pits.any((p) => p.isOver(x + dx))) return false;
    }
    return true;
  }

  final out = <StartSpot>[];
  for (var x = l.minX; x <= l.maxX + 1e-9; x += _step) {
    if (clear(x, 0)) out.add(StartSpot(x, 0));
  }
  final trees = l.treeLedges;
  for (final ledge in l.ledges) {
    if (ledge is SolidLedge || trees.contains(ledge)) continue; // (not a floor block: it can break; not a branch)
    for (var x = ledge.left + half; x <= ledge.right - half + 1e-9; x += _step) {
      if (x < l.minX || x > l.maxX) continue;
      if (clear(x, ledge.height)) out.add(StartSpot(x, ledge.height));
    }
  }
  return out;
}
