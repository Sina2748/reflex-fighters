import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'arenas.dart';
import 'fighter.dart' show Fighter;
import 'levels.dart';

// Task 10.0: where each fighter starts a round, for any number of fighters. Two: the arena's own P1 and P2 starts,
// exactly as always. Three or four: those two, then P3 and P4 where the arena has them placed by hand, and otherwise
// spots the game picks itself: spread out (each as far as it can be from the starts already chosen, at least
// [minStartGap]), on the floor or a ledge a fighter can stand on, never over the sea, lava, a pit or spikes, nor inside
// a wall, barrier, tree, spring, fan or station. Always the same spots for the same arena (no dice).
// Every P3 / P4 spot (by hand or picked) must also be safe ([safeStart]): reachable from P1's start and back, walking and
// jumping as the CPU's route finder does, and not boxed in behind a wall (any material) away from both 2-player starts;
// one that isn't gives way to the next safe spot. Every P3 / P4 spot also has room to walk: at least [minStartRoom] on one
// side or the other before a wall, the world's edge, the end of what it stands on, or the water or a pit ([startRoom]).

/// Automatic starts keep at least this far from every other start.
const double minStartGap = 400;

/// A P3 / P4 start has at least this much room to walk on one side ([startRoom]).
const double minStartRoom = 60;

/// The spots tried along each surface are this far apart.
const double _step = 20;

/// [count] start spots for [a], player 1's first.
List<StartSpot> startsFor(Arena a, int count) {
  final out = <StartSpot>[StartSpot(a.p1StartX, a.p1StartHeight), StartSpot(a.p2StartX, a.p2StartHeight)];
  if (count <= 2) return out.sublist(0, max(0, count));
  final byHand = [a.p3Start, a.p4Start];
  final safe = _SafeStarts(a);
  final all = startCandidates(a);
  bool roomy(StartSpot c) => max(startRoom(a, c, right: false), startRoom(a, c, right: true)) >= minStartRoom;
  final safeOnes = [for (final c in all) if (safe.ok(c) && roomy(c)) c];
  final candidates = safeOnes.isEmpty ? all : safeOnes; // (none safe at all: as before)
  for (var i = 2; i < count; i++) {
    final placed = i < 4 ? byHand[i - 2] : null;
    if (placed != null && safe.ok(placed) && roomy(placed)) {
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
  final clear = _clearOf(a);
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

/// How far a fighter starting at [s] in [a] can walk to the right ([right]) or the left before its body meets a wall
/// (or barrier, block, tree, station, spring or fan), the world's edge, the end of the ledge it stands on, or (on the
/// floor) the sea, lava or a pit. Counted up to 200 px, in 5 px steps.
double startRoom(Arena a, StartSpot s, {required bool right}) {
  const most = 200.0, step = 5.0;
  final l = a.layout;
  final clear = _clearOf(a);
  final on = s.height == 0 ? null : l.ledges.where((e) => (e.height - s.height).abs() < 1e-6 && e.isOver(s.x)).firstOrNull;
  final dir = right ? 1 : -1;
  var room = 0.0;
  while (room < most) {
    final x = s.x + dir * (room + step);
    if (x < l.minX || x > l.maxX) break;
    if (on != null && !on.isOver(x)) break;
    if (!clear(x, s.height)) break;
    room += step;
  }
  return room;
}

/// Is there room for a fighter's body standing at x, [height] up, in [a]: nothing solid in it, and nothing below its
/// feet that is the sea, lava, a pit or spikes (on the floor or above them)?
bool Function(double x, double height) _clearOf(Arena a) {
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

  return clear;
}

/// Can a fighter starting at [s] in [a] (in 4 PLAYERS) get to P1's start and back, and is it out of every wall's
/// corner? See [_SafeStarts].
bool safeStart(Arena a, StartSpot s) => _SafeStarts(a).ok(s);

/// The P3 / P4 safety rule (see the top of this file), with the route search done once per arena.
class _SafeStarts {
  _SafeStarts(this.a) : _levels = Levels(a);

  final Arena a;
  final Levels _levels;
  late final Object? _p1 = _levels.of(StartSpot(a.p1StartX, a.p1StartHeight));
  late final Map<Object, int> _fromP1 = _p1 == null ? const {} : _levels.distances(_p1);

  bool ok(StartSpot s) => !_boxedIn(s) && _reachable(s);

  bool _reachable(StartSpot s) {
    final level = _levels.of(s), p1 = _p1;
    if (level == null || p1 == null) return false;
    return _fromP1.containsKey(level) && _levels.distances(level).containsKey(p1);
  }

  /// A wall (cement, brick, paper or spikes) beside [s], at its height, with both 2-player starts on its other side:
  /// [s] is in the corner between that wall and the world's edge.
  bool _boxedIn(StartSpot s) {
    final l = a.layout;
    final top = s.height + Barrier.fighterHeight;
    for (final w in [...l.walls, ...l.spikeWalls]) {
      if (w.baseHeight >= top || w.topHeight <= s.height) continue; // (above or below the body)
      final left = w.centreX - w.width / 2, right = w.centreX + w.width / 2;
      if (s.x < left && a.p1StartX > right && a.p2StartX > right) return true;
      if (s.x > right && a.p1StartX < left && a.p2StartX < left) return true;
    }
    return false;
  }
}
