import 'dart:collection';
import 'dart:math';

import 'arena.dart';
import 'fighter.dart';

/// One move on the way from one level to another (a level is a ledge, or
/// null for the floor): a jump up onto [to], walking off one end of the
/// ledge you stand on (then [to] is where you land), stepping on a
/// [spring] on the floor and steering onto [to] on the way down, or riding
/// an updraft ([fan]) up and landing on [to].
class LevelMove {
  const LevelMove.jump(this.to)
      : walkOffLeft = null,
        spring = null,
        fan = null;
  const LevelMove.walkOff({required bool left, required this.to})
      : walkOffLeft = left,
        spring = null,
        fan = null;
  const LevelMove.spring(Spring this.spring, Ledge this.to)
      : walkOffLeft = null,
        fan = null;
  const LevelMove.updraft(Fan this.fan, Ledge this.to)
      : walkOffLeft = null,
        spring = null;

  /// Where the move ends up (null: the floor).
  final Ledge? to;

  /// For a walk-off: off the left end (true) or the right end (false). Null otherwise.
  final bool? walkOffLeft;

  /// For a spring move: the spring to step on. Null otherwise.
  final Spring? spring;

  /// For an updraft move: the up fan to ride. Null otherwise.
  final Fan? fan;

  bool get isJump => walkOffLeft == null && spring == null && fan == null;
  bool get isWalkOff => walkOffLeft != null;
  bool get isSpring => spring != null;
  bool get isUpdraft => fan != null;
}

/// Which ledge can be reached from which, using the real jump numbers
/// (see fighter.dart): straight up from the floor onto anything low enough,
/// from ledge to a higher ledge when it is close enough sideways, and down by
/// walking off an end. Used by the CPU to find its way around, and by the
/// tests to check that every ledge of a layout can be reached. Only rules here.
///
/// With sea on the floor, the floor isn't one level any more: each solid
/// stretch (an island, or a shore by a wall) is a level of its own, an
/// [islands] entry (a "ledge" at height 0), and null isn't used. Crossing
/// the water means going over ledges, springs or updrafts.
class LedgeGraph {
  LedgeGraph(this.arena);

  /// The graph for [arena], worked out once.
  factory LedgeGraph.of(ArenaLayout arena) => _graphs[arena] ??= LedgeGraph(arena);
  static final _graphs = HashMap<ArenaLayout, LedgeGraph>.identity();

  // --- Tuning numbers ---
  static const double headroom = 25; // a jump onto a ledge has to clear its top by this much...
  static const double reachMargin = 40; // ...and land this far short of the furthest it could carry sideways
  static const double islandEdgeKeep = 70; // on an island, jumps from at least this far from the water (the CPU stops short of it)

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

  /// The solid stretches of floor, as levels at height 0, when the floor has sea (empty without: then null is the floor).
  late final List<Ledge> islands = arena.sea.isEmpty
      ? const []
      : [for (final (l, r) in arena.solidFloor) Ledge(centreX: (l + r) / 2, width: r - l, height: 0)];

  /// Is [level] the floor (null, or an island)?
  bool isFloor(Ledge? level) => level == null || (level.height == 0 && islands.contains(level));

  /// The island at [x] (null with no sea, or over the water).
  Ledge? islandAt(double x) {
    for (final i in islands) {
      if (x >= i.left && x <= i.right) return i;
    }
    return null;
  }

  /// The level of something on [ledge] (null: the floor) at [x]: the ledge, or with sea the island there.
  Ledge? levelAt(Ledge? ledge, double x) => ledge ?? islandAt(x);

  static double _height(Ledge? level) => level?.height ?? 0;

  /// Can a jump from [from] (null: the floor) land on [to]? It has to be
  /// higher, but by no more than [climbHeight], and close enough sideways.
  /// (From the floor, or from under it, you can always jump straight up
  /// through it: ledges are one-way.)
  bool canJump(Ledge? from, Ledge to) {
    final rise = to.height - _height(from);
    if (rise <= 0 || rise > climbHeight) return false;
    if (from == null) return true;
    final keep = isFloor(from) ? islandEdgeKeep : 0.0; // (from an island: not from right at the water's edge)
    final gap = max(0.0, max(to.left - (from.right - keep), (from.left + keep) - to.right)); // 0 if one is over the other
    return gap <= jumpReach(rise) - reachMargin;
  }

  /// The top of a spring's throw: about 720 px above the floor.
  static double get springPeak => Spring.launchSpeed * Spring.launchSpeed / (2 * Fighter.gravity);

  /// How far sideways a spring's throw carries (steering all the way) before
  /// it comes back down through [rise] above the floor.
  static double springReach(double rise) {
    const v = Spring.launchSpeed, g = Fighter.gravity;
    final d = v * v - 2 * g * rise;
    if (d < 0) return 0;
    return Fighter.airSpeed * (v + sqrt(d)) / g;
  }

  /// Can stepping on [spring] (on the floor) land you on [to]? Like a jump
  /// from the floor, with a much higher throw: it must clear the top by
  /// [headroom] and be close enough sideways.
  bool canSpring(Spring spring, Ledge to) {
    if (to.height > springPeak - headroom) return false;
    final gap = max(0.0, max(to.left - spring.centreX, spring.centreX - to.right));
    return gap <= springReach(to.height) - reachMargin;
  }

  /// How far above an updraft's top a fighter carries on rising (its speed runs out under gravity): about 127 px.
  static double get updraftCarry => Fan.upSpeed * Fan.upSpeed / (2 * Fighter.gravity);

  /// The level an up fan stands on (null or an island: the floor), or [_none] if it stands on nothing the graph knows.
  Object? _base(Fan fan) {
    if (fan.height == 0) return islands.isEmpty ? null : (islandAt(fan.x) ?? _none);
    for (final l in arena.ledges) {
      if ((l.height - fan.height).abs() < 0.5 && l.isOver(fan.x)) return l;
    }
    return _none;
  }

  static const _none = Object();

  /// Can riding [fan] (an updraft that blows all the time) from [from] land
  /// you on [to]? It has to stand on [from]; the wind lifts you to its top,
  /// you rise [updraftCarry] more, and come down onto [to]: so [to]'s top must
  /// be at or above the wind's top (you leave the wind before passing it),
  /// low enough to clear by [headroom], and right over the fan.
  bool canUpdraft(Fan fan, Ledge? from, Ledge to) {
    if (!fan.isUp || !fan.alwaysOn || _base(fan) != from) return false;
    final top = fan.height + fan.length;
    return to.height >= top && to.height <= top + updraftCarry - headroom && to.isOver(fan.x);
  }

  /// Can you walk off [ledge]'s left (or right) end, or is the wall in the way
  /// (or the sea below, with nothing to land on)?
  bool canWalkOff(Ledge ledge, {required bool left}) =>
      (left ? ledge.left > arena.minX : ledge.right < arena.maxX) && !walkOffIntoSea(ledge, left: left);

  /// Does walking off [ledge]'s left (or right) end drop you straight into the sea (no ledge or island below)?
  bool walkOffIntoSea(Ledge ledge, {required bool left}) {
    if (islands.isEmpty) return false;
    final x = left ? ledge.left - 1 : ledge.right + 1;
    return arena.seaUnder(x) != null && !arena.ledges.any((l) => l.height < ledge.height && l.isOver(x));
  }

  /// Where you land after walking off [ledge]'s left (or right) end and
  /// dropping straight down: the highest ledge below that spot, or the floor
  /// (null, or with sea the island there; null over the water).
  Ledge? landingAfterWalkOff(Ledge ledge, {required bool left}) {
    final x = left ? ledge.left - 1 : ledge.right + 1;
    Ledge? best;
    for (final l in arena.ledges) {
      if (l.height < ledge.height && l.isOver(x) && (best == null || l.height > best.height)) best = l;
    }
    return best ?? islandAt(x);
  }

  /// Every move from [from], the ones heading towards [towardsX] first.
  /// Springs in [skipSprings] are left out (switched off, or a wall in the
  /// way), and updrafts unless [updrafts] (fans switched off).
  List<LevelMove> movesFrom(Ledge? from, {double? towardsX, Set<Spring> skipSprings = const {}, bool updrafts = true}) {
    final moves = <LevelMove>[
      for (final l in arena.ledges)
        if (l != from && canJump(from, l)) LevelMove.jump(l),
      if (isFloor(from))
        for (final s in arena.springs)
          if (!skipSprings.contains(s) && (from == null || (s.centreX >= from.left && s.centreX <= from.right)))
            for (final l in arena.ledges)
              if (canSpring(s, l)) LevelMove.spring(s, l),
      if (updrafts)
        for (final f in arena.fans)
          for (final l in arena.ledges)
            if (canUpdraft(f, from, l)) LevelMove.updraft(f, l),
      if (from != null && !isFloor(from))
        for (final left in [true, false])
          if (canWalkOff(from, left: left)) LevelMove.walkOff(left: left, to: landingAfterWalkOff(from, left: left)),
    ];
    if (towardsX != null) {
      double where(LevelMove m) => m.isSpring
          ? m.spring!.centreX
          : m.isUpdraft
              ? m.fan!.x
              : m.isJump
              ? m.to!.centreX
              : (m.walkOffLeft! ? from!.left : from!.right); // the spring, a jump's ledge, or the end walked off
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
  LevelMove? nextMove(Ledge? from, Ledge? to,
      {required double towardsX, Set<Spring> skipSprings = const {}, bool updrafts = true}) {
    if (from == to) return null;
    if (islands.isEmpty && from != null && _height(to) < from.height) { // (with sea, the route: the end you'd walk off may be over the wrong island)
      var left = from.isOver(towardsX) ? towardsX - from.left < from.right - towardsX : towardsX < from.left;
      if (!canWalkOff(from, left: left)) left = !left;
      if (canWalkOff(from, left: left)) return LevelMove.walkOff(left: left, to: landingAfterWalkOff(from, left: left));
    }
    return route(from, to, towardsX: towardsX, skipSprings: skipSprings, updrafts: updrafts)?.firstOrNull;
  }

  /// The shortest chain of moves from [from] to [to] (each null for the
  /// floor), found breadth-first: [] if already there, null if there is no
  /// way. On a tie, moves heading towards [towardsX] win.
  List<LevelMove>? route(Ledge? from, Ledge? to,
      {double? towardsX, Set<Spring> skipSprings = const {}, bool updrafts = true}) {
    if (from == to) return const [];
    final cameBy = HashMap<Ledge?, (Ledge?, LevelMove)>(); // how each level was first reached
    final seen = <Ledge?>{from};
    final queue = Queue<Ledge?>()..add(from);
    while (queue.isNotEmpty) {
      final level = queue.removeFirst();
      for (final move in movesFrom(level, towardsX: towardsX, skipSprings: skipSprings, updrafts: updrafts)) {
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
