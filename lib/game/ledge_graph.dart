import 'dart:collection';
import 'dart:math';

import 'arena.dart';
import 'fighter.dart';

/// One move on the way from one level to another (a level is a ledge, or
/// null for the floor): a jump up onto [to], or walking off one end of the
/// ledge you stand on (then [to] is where you land).
class LevelMove {
  const LevelMove.jump(this.to) : walkOffLeft = null;
  const LevelMove.walkOff({required bool left, required this.to}) : walkOffLeft = left;

  /// Where the move ends up (null: the floor).
  final Ledge? to;

  /// For a walk-off: off the left end (true) or the right end (false). Null for a jump.
  final bool? walkOffLeft;

  bool get isJump => walkOffLeft == null;
}

/// Which ledge can be reached from which, using the real jump numbers
/// (see fighter.dart): straight up from the floor onto anything low enough,
/// from ledge to a higher ledge when it is close enough sideways, and down by
/// walking off an end. Used by the CPU to find its way around, and by the
/// tests to check that every ledge of a layout can be reached. Only rules here.
class LedgeGraph {
  LedgeGraph(this.arena);

  /// The graph for [arena], worked out once.
  factory LedgeGraph.of(ArenaLayout arena) => _graphs[arena] ??= LedgeGraph(arena);
  static final _graphs = HashMap<ArenaLayout, LedgeGraph>.identity();

  // --- Tuning numbers ---
  static const double headroom = 25; // a jump onto a ledge has to clear its top by this much...
  static const double reachMargin = 40; // ...and land this far short of the furthest it could carry sideways

  /// The top of a jump: about 195 px above take-off.
  static double get jumpPeak => Fighter.jumpSpeed * Fighter.jumpSpeed / (2 * Fighter.gravity);

  /// The highest ledge a jump can land on (above where it starts): about 170 px.
  static double get climbHeight => jumpPeak - headroom;

  /// How far sideways a jump carries (steering all the way) before it comes
  /// back down through [rise] above where it took off (0 if it never gets that high).
  static double jumpReach(double rise) {
    const v = Fighter.jumpSpeed, g = Fighter.gravity;
    final d = v * v - 2 * g * rise;
    if (d < 0) return 0;
    return Fighter.airSpeed * (v + sqrt(d)) / g;
  }

  final ArenaLayout arena;

  static double _height(Ledge? level) => level?.height ?? 0;

  /// Can a jump from [from] (null: the floor) land on [to]? It has to be
  /// higher, but by no more than [climbHeight], and close enough sideways.
  /// (From the floor, or from under it, you can always jump straight up
  /// through it: ledges are one-way.)
  bool canJump(Ledge? from, Ledge to) {
    final rise = to.height - _height(from);
    if (rise <= 0 || rise > climbHeight) return false;
    if (from == null) return true;
    final gap = max(0.0, max(to.left - from.right, from.left - to.right)); // 0 if one is over the other
    return gap <= jumpReach(rise) - reachMargin;
  }

  /// Can you walk off [ledge]'s left (or right) end, or is the wall in the way?
  bool canWalkOff(Ledge ledge, {required bool left}) => left ? ledge.left > arena.minX : ledge.right < arena.maxX;

  /// Where you land after walking off [ledge]'s left (or right) end and
  /// dropping straight down: the highest ledge below that spot, or null for the floor.
  Ledge? landingAfterWalkOff(Ledge ledge, {required bool left}) {
    final x = left ? ledge.left - 1 : ledge.right + 1;
    Ledge? best;
    for (final l in arena.ledges) {
      if (l.height < ledge.height && l.isOver(x) && (best == null || l.height > best.height)) best = l;
    }
    return best;
  }

  /// Every move from [from], the ones heading towards [towardsX] first.
  List<LevelMove> movesFrom(Ledge? from, {double? towardsX}) {
    final moves = <LevelMove>[
      for (final l in arena.ledges)
        if (l != from && canJump(from, l)) LevelMove.jump(l),
      if (from != null)
        for (final left in [true, false])
          if (canWalkOff(from, left: left)) LevelMove.walkOff(left: left, to: landingAfterWalkOff(from, left: left)),
    ];
    if (towardsX != null) {
      double where(LevelMove m) =>
          m.isJump ? m.to!.centreX : (m.walkOffLeft! ? from!.left : from!.right); // a jump's ledge, or the end walked off
      moves.sort((a, b) => (where(a) - towardsX).abs().compareTo((where(b) - towardsX).abs()));
    }
    return moves;
  }

  /// The next move on the way from [from] to [to] (null if already there or
  /// there's no way). Going down is simple: walk off the end of [from]
  /// towards [towardsX] (the nearer end if that spot is right under it; the
  /// other end if a wall is in the way), then think again from wherever it
  /// lands. Anything else (up, or across to another ledge) follows the
  /// shortest [route].
  LevelMove? nextMove(Ledge? from, Ledge? to, {required double towardsX}) {
    if (from == to) return null;
    if (from != null && _height(to) < from.height) {
      var left = from.isOver(towardsX) ? towardsX - from.left < from.right - towardsX : towardsX < from.left;
      if (!canWalkOff(from, left: left)) left = !left;
      if (canWalkOff(from, left: left)) return LevelMove.walkOff(left: left, to: landingAfterWalkOff(from, left: left));
    }
    return route(from, to, towardsX: towardsX)?.firstOrNull;
  }

  /// The shortest chain of moves from [from] to [to] (each null for the
  /// floor), found breadth-first: [] if already there, null if there is no
  /// way. On a tie, moves heading towards [towardsX] win.
  List<LevelMove>? route(Ledge? from, Ledge? to, {double? towardsX}) {
    if (from == to) return const [];
    final cameBy = HashMap<Ledge?, (Ledge?, LevelMove)>(); // how each level was first reached
    final seen = <Ledge?>{from};
    final queue = Queue<Ledge?>()..add(from);
    while (queue.isNotEmpty) {
      final level = queue.removeFirst();
      for (final move in movesFrom(level, towardsX: towardsX)) {
        if (!seen.add(move.to)) continue;
        cameBy[move.to] = (level, move);
        if (move.to == to) {
          final path = <LevelMove>[];
          for (Ledge? at = to; at != from; at = cameBy[at]!.$1) {
            path.insert(0, cameBy[at]!.$2);
          }
          return path;
        }
        queue.add(move.to);
      }
    }
    return null;
  }
}
