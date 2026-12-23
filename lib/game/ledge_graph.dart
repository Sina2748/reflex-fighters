import 'dart:collection';
import 'dart:math';

import 'arena.dart';
import 'fighter.dart';

/// One move on the way from one level to another (a level is a ledge, or
/// null for the floor): a jump up onto [to], walking off one end of the
/// ledge you stand on (then [to] is where you land), stepping on a
/// [spring] on the floor and steering onto [to] on the way down, riding
/// an updraft ([fan]) up and landing on [to], or riding a lift or ferry
/// ([platform]): jump on at one end ([boardAtEnd]: its far end), ride, and
/// jump or step off onto [to] at the other.
class LevelMove {
  const LevelMove.jump(this.to)
      : walkOffLeft = null,
        spring = null,
        fan = null,
        platform = null,
        boardAtEnd = false;
  const LevelMove.walkOff({required bool left, required this.to})
      : walkOffLeft = left,
        spring = null,
        fan = null,
        platform = null,
        boardAtEnd = false;
  const LevelMove.spring(Spring this.spring, Ledge this.to)
      : walkOffLeft = null,
        fan = null,
        platform = null,
        boardAtEnd = false;
  const LevelMove.updraft(Fan this.fan, Ledge this.to)
      : walkOffLeft = null,
        spring = null,
        platform = null,
        boardAtEnd = false;
  const LevelMove.ride(MovingPlatform this.platform, {required this.boardAtEnd, required this.to})
      : walkOffLeft = null,
        spring = null,
        fan = null;

  /// For a ride: the lift or ferry. Null otherwise.
  final MovingPlatform? platform;

  /// For a ride: get on where it waits at its far end (true) or its start (false); get off at the other.
  final bool boardAtEnd;

  /// Where the move ends up (null: the floor).
  final Ledge? to;

  /// For a walk-off: off the left end (true) or the right end (false). Null otherwise.
  final bool? walkOffLeft;

  /// For a spring move: the spring to step on. Null otherwise.
  final Spring? spring;

  /// For an updraft move: the up fan to ride. Null otherwise.
  final Fan? fan;

  bool get isJump => walkOffLeft == null && spring == null && fan == null && platform == null;
  bool get isRide => platform != null;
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
  /// The route map of [layout]. A ledge, floor block or branch with a cement
  /// wall or spike wall standing on it (nobody walks through those) is split
  /// at the wall into two parts, each a level of its own: to get to the other
  /// side you go over (by other ledges) or round (down and back up). Paper and
  /// brick walls don't split anything: the CPU breaks them on the way.
  factory LedgeGraph(ArenaLayout layout) {
    final parts = <Ledge, List<Ledge>>{}, wallEnds = <Ledge, (bool, bool)>{};
    final ledges = <Ledge>[];
    for (final l in layout.ledges) {
      final cuts = [
        for (final w in [...layout.walls.where((w) => w.material.hitsToBreak == null), ...layout.spikeWalls])
          if (w.raised && (w.baseHeight - l.height).abs() < 0.5 && w.right > l.left && w.left < l.right) (w.left, w.right),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      if (cuts.isEmpty) {
        ledges.add(l);
        continue;
      }
      // The stretches between the walls; each end is the ledge's own end or a wall.
      final mine = <Ledge>[];
      var from = l.left, fromWall = false;
      for (final (wl, wr) in [...cuts, (l.right, l.right)]) {
        final isWall = wl < l.right;
        if (wl - from > 1) {
          final w = wl - from, c = (from + wl) / 2;
          final part = l is SolidLedge ? SolidLedge(centreX: c, height: l.height, material: l.material, width: w) : Ledge(centreX: c, width: w, height: l.height);
          mine.add(part);
          wallEnds[part] = (fromWall, isWall);
        }
        from = max(from, wr);
        fromWall = true;
      }
      parts[l] = mine;
      ledges.addAll(mine);
    }
    return LedgeGraph._(parts.isEmpty ? layout : layout.withLedges(ledges), parts, wallEnds);
  }

  LedgeGraph._(this.arena, this._parts, this._wallEnds);

  /// The parts each split ledge became (see [LedgeGraph.new]).
  final Map<Ledge, List<Ledge>> _parts;

  /// Which ends of each part are a wall (left, right): no walking off there.
  final Map<Ledge, (bool, bool)> _wallEnds;

  /// The graph for [arena], worked out once; with [gone] (broken floor blocks), for the arena without them.
  factory LedgeGraph.of(ArenaLayout arena, {Set<Ledge> gone = const {}}) {
    if (gone.isEmpty) return _graphs[arena] ??= LedgeGraph(arena);
    final key = [for (var i = 0; i < arena.ledges.length; i++) if (gone.contains(arena.ledges[i])) i].join(',');
    final byGone = _without[arena] ??= {};
    return byGone[key] ??= LedgeGraph(arena.withoutLedges(gone));
  }
  static final _graphs = HashMap<ArenaLayout, LedgeGraph>.identity();
  static final _without = HashMap<ArenaLayout, Map<String, LedgeGraph>>.identity();

  // --- Tuning numbers ---
  static const double headroom = 25; // a jump onto a ledge has to clear its top by this much...
  static const double reachMargin = 40; // ...and land this far short of the furthest it could carry sideways
  static const double islandEdgeKeep = 70; // on an island, jumps from at least this far from the water (the CPU stops short of it)
  static const double blockTakeOff = 48; // onto a floor block: takes off this far outside its end (clear of it: see Cpu.blockJumpGap)...
  static const double blockSideways = 70; // ...so the jump must carry this far sideways once above its top
  static const double takeOffColumn = 60; // a jump onto a ledge takes off from within this far outside its end (Cpu.ledgeJumpGap and a body)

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

  /// The solid stretches of floor, as levels at height 0, when the floor has
  /// sea or is split by walls nothing gets past (cement or spikes, see
  /// [ArenaLayout.floorDividers]). Empty without: then null is the floor.
  late final List<Ledge> islands = arena.sea.isEmpty && arena.floorDividers.isEmpty
      ? const []
      : [for (final (l, r) in _stretches()) Ledge(centreX: (l + r) / 2, width: r - l, height: 0)];

  /// [ArenaLayout.solidFloor] with the dividers cut out.
  List<(double, double)> _stretches() {
    var out = arena.solidFloor;
    for (final w in arena.floorDividers) {
      out = [
        for (final (l, r) in out)
          if (w.right <= l || w.left >= r) (l, r) else ...[if (w.left > l) (l, w.left), if (w.right < r) (w.right, r)],
      ];
    }
    return [for (final (l, r) in out) if (r - l > 1) (l, r)];
  }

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
  /// (An island from another graph of the same arena counts as this graph's island in the same place.)
  /// (A ledge split by a wall, see [LedgeGraph.new]: its part at [x], or the nearest one.)
  Ledge? levelAt(Ledge? ledge, double x) {
    if (ledge == null) return islandAt(x) ?? _islandWithin(x, Fighter.edgeGrip); // (standing just past the water's edge: still on it)
    final parts = _parts[ledge];
    if (parts != null) {
      double off(Ledge p) => x < p.left ? p.left - x : (x > p.right ? x - p.right : 0);
      return parts.reduce((a, b) => off(b) < off(a) ? b : a);
    }
    if (ledge.height == 0 && ledge is! PlatformLedge && !islands.contains(ledge)) return islandAt(ledge.centreX) ?? ledge;
    return ledge;
  }

  static double _height(Ledge? level) => level?.height ?? 0;

  /// Can a jump from [from] (null: the floor) land on [to]? It has to be
  /// higher, but by no more than [climbHeight], and close enough sideways.
  /// (From the floor, or from under it, you can always jump straight up
  /// through it: ledges are one-way.)
  bool canJump(Ledge? from, Ledge to) {
    final rise = to.height - _height(from);
    if (rise <= 0 || rise > climbHeight) return false;
    if (!_blockRulesAllow(from, to, rise)) return false;
    if (from == null) return true;
    final keep = isFloor(from) ? islandEdgeKeep : 0.0; // (from an island: not from right at the water's edge)
    final gap = max(0.0, max(to.left - (from.right - keep), (from.left + keep) - to.right)); // 0 if one is over the other
    return gap <= jumpReach(rise) - reachMargin + Fighter.landingGrip; // (landing [Fighter.landingGrip] past its end still lands)
  }

  /// The floor blocks' part of [canJump]: you can't jump up through a floor
  /// block. A jump takes off from just outside one end of [to] (within
  /// [takeOffColumn]; for a floor block, [blockTakeOff] outside, and it must
  /// still carry [blockSideways] once above its top), and there has to be such
  /// a spot on [from] with no floor block over it that the head would hit on the way up.
  bool _blockRulesAllow(Ledge? from, Ledge to, double rise) => takeOffSides(from, to, rise: rise).isNotEmpty;

  /// From which ends of [to] a jump from [from] can be made (true: from its
  /// left end, false: its right end): see [_blockRulesAllow]. Also not from a
  /// spot taken by a tree's trunk, a spike wall or a cement wall. Both ends in
  /// an arena with none of those (all the old arenas).
  List<bool> takeOffSides(Ledge? from, Ledge to, {double? rise}) {
    final blocks = arena.blocks;
    final solid = [for (final t in arena.trees) t.base, ...arena.floorDividers];
    final raised = arena.raisedWalls; // (their undersides stop a head like a floor block's)
    if (blocks.isEmpty && solid.isEmpty && raised.isEmpty) return const [true, false];
    rise ??= to.height - _height(from);
    final fromH = _height(from);
    if (to is SolidLedge) {
      final window = 2 * sqrt(max(0.0, Fighter.jumpSpeed * Fighter.jumpSpeed - 2 * Fighter.gravity * (rise + 5))) / Fighter.gravity;
      if (Fighter.airSpeed * window < blockSideways) return const []; // too high to get up beside it and then over it
    }
    final out = to is SolidLedge ? blockTakeOff + Fighter.bodyWidth / 2 : takeOffColumn;
    final inner = to is SolidLedge ? blockTakeOff - Fighter.bodyWidth / 2 : 0.0;
    final keep = from != null && isFloor(from) ? islandEdgeKeep : 0.0;
    final fromL = from == null ? arena.minX : max(arena.minX, from.left + keep), fromR = from == null ? arena.maxX : min(arena.maxX, from.right - keep);
    bool clear(double lo, double hi) {
      if (hi <= fromL - Fighter.bodyWidth / 2 || lo >= fromR + Fighter.bodyWidth / 2) return false; // (not on [from])
      final top = fromH + jumpPeak + Fighter.bodyHeight;
      if (blocks.any((b) => b != to && b != from && b.height - SolidLedge.thickness > fromH && b.height - SolidLedge.thickness < top && b.right > lo && b.left < hi)) {
        return false;
      }
      if (raised.any((w) => w.baseHeight > fromH && w.baseHeight < top && w.right > lo && w.left < hi)) return false;
      // Standing room: the spot must not be inside a trunk or wall (on the floor) — the CPU couldn't stand there.
      if (isFloor(from)) {
        final spot = (lo + hi) / 2;
        if (solid.any((w) => spot + Fighter.bodyWidth / 2 > w.left && spot - Fighter.bodyWidth / 2 < w.right)) return false;
      }
      return true;
    }
    return [
      if (clear(to.left - out, to.left - inner)) true,
      if (clear(to.right + inner, to.right + out)) false,
    ];
  }

  /// How long a jump is in the air before it comes down through [rise] above where it took off.
  static double jumpTime(double rise) {
    const v = Fighter.jumpSpeed, g = Fighter.gravity;
    return (v + sqrt(max(0.0, v * v - 2 * g * rise))) / g;
  }

  /// How far sideways stepping off an edge carries (steering all the way) before it has dropped [drop].
  static double stepOffReach(double drop) => Fighter.airSpeed * sqrt(2 * max(0.0, drop) / Fighter.gravity);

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

  /// Can stepping on [spring] land you on [to]? Like a jump from what the
  /// spring stands on, with a much higher throw: [to] must be above it, its
  /// top cleared by [headroom], and close enough sideways.
  bool canSpring(Spring spring, Ledge to) {
    final rise = to.height - spring.baseHeight;
    if (rise <= 0 || rise > springPeak - headroom) return false;
    final gap = max(0.0, max(to.left - spring.centreX, spring.centreX - to.right));
    return gap <= springReach(rise) - reachMargin;
  }

  /// Does [spring] stand on [level] (null: the floor; an island: the floor there)?
  bool springOn(Spring spring, Ledge? level) {
    if (isFloor(level)) {
      return !spring.raised && (level == null || (spring.centreX >= level.left && spring.centreX <= level.right));
    }
    return spring.raised && (spring.baseHeight - level!.height).abs() < 0.5 && level.isOver(spring.centreX);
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

  /// How far past a ledge's end a fighter walking off it (and letting go, as the route map's "drop straight
  /// down" means) is when it starts to drop: the feet hold [Fighter.edgeGrip] past the end, plus the frame
  /// it steps off in (Task 8.2). (Keep walking through the coyote time and you carry on further, as in a jump.)
  static const double walkOffDrift = Fighter.edgeGrip + Fighter.walkSpeed / 60 + 1;

  /// Where a fighter walking off [ledge]'s left (or right) end starts to drop.
  static double walkOffX(Ledge ledge, {required bool left}) => left ? ledge.left - walkOffDrift : ledge.right + walkOffDrift;

  /// Can you walk off [ledge]'s left (or right) end, or is the wall in the way
  /// (or the sea below, with nothing to land on)?
  bool canWalkOff(Ledge ledge, {required bool left}) =>
      (left ? ledge.left - Fighter.edgeGrip > arena.minX : ledge.right + Fighter.edgeGrip < arena.maxX) && // (the feet hold past the end)
      !(left ? _wallEnds[ledge]?.$1 ?? false : _wallEnds[ledge]?.$2 ?? false) && // (a wall at that end: you can't walk off there)
      !walkOffIntoSea(ledge, left: left);

  /// Does walking off [ledge]'s left (or right) end drop you straight into the sea (no ledge or island below)?
  bool walkOffIntoSea(Ledge ledge, {required bool left}) {
    if (islands.isEmpty) return false;
    final x = walkOffX(ledge, left: left);
    return arena.seaUnder(x, grip: Fighter.edgeGrip) != null && !arena.ledges.any((l) => l.height < ledge.height && l.isOver(x));
  }

  /// Where you land after walking off [ledge]'s left (or right) end and
  /// dropping straight down: the highest ledge below that spot, or the floor
  /// (null, or with sea the island there; null over the water).
  Ledge? landingAfterWalkOff(Ledge ledge, {required bool left}) {
    final x = walkOffX(ledge, left: left);
    Ledge? best;
    for (final l in arena.ledges) {
      if (l.height < ledge.height && l.isOver(x, grip: Fighter.landingGrip) && (best == null || l.height > best.height)) best = l;
    }
    return best ?? islandAt(x) ?? _islandWithin(x, Fighter.edgeGrip);
  }

  /// The island whose dry ground is within [grip] of [x] (the feet hold on just past the water's edge).
  Ledge? _islandWithin(double x, double grip) {
    for (final i in islands) {
      if (x >= i.left - grip && x <= i.right + grip) return i;
    }
    return null;
  }

  // --- Riding a lift or ferry ---
  static const double landingKeep = 20; // jumping onto something, aims this far inside its ends...
  static const double islandLandingKeep = 40; // ...and this far from the water onto an island
  static const double clearOfBody = 35; // jumping down off something, lands at least this far past its end (half a body and a bit)

  /// Where to aim a jump from [from] (null: the floor) to land on [to] (null:
  /// the floor), or null if no jump does it: [to] no more than [climbHeight]
  /// higher and close enough sideways; landing on something level or lower
  /// means landing past [from]'s ends (not back on it). For a ride, [from] or
  /// [to] is where the platform waits ([MovingPlatform.ledgeAt]). [towardsX] picks between two sides.
  double? aimOnto(Ledge? from, Ledge? to, {double? towardsX}) {
    final rise = _height(to) - _height(from);
    if (rise > climbHeight) return null;
    final keep = isFloor(from) ? islandEdgeKeep : 0.0;
    final fromL = from == null ? -double.infinity : from.left + keep, fromR = from == null ? double.infinity : from.right - keep;
    final toKeep = isFloor(to) ? islandLandingKeep : landingKeep;
    var toL = to == null ? arena.minX : to.left + toKeep, toR = to == null ? arena.maxX : to.right - toKeep;
    if (toL > toR) return null;
    final reach = jumpReach(max(0.0, rise)) - reachMargin;
    final spots = <(double, double)>[];
    if (rise > 0) {
      spots.add((toL, toR));
    } else {
      // Past [from]'s ends only.
      final cutL = (from?.left ?? double.infinity) - clearOfBody, cutR = (from?.right ?? -double.infinity) + clearOfBody;
      if (toL < cutL) spots.add((toL, min(toR, cutL)));
      if (toR > cutR) spots.add((max(toL, cutR), toR));
    }
    double? best;
    for (final (lo, hi) in spots) {
      if (lo > hi) continue;
      // The point of [lo, hi] nearest to the take-off stretch, or nearest [towardsX] if it is right over it.
      var x = towardsX == null ? (lo + hi) / 2 : towardsX.clamp(lo, hi).toDouble();
      final gapNow = max(0.0, max(x - fromR, fromL - x));
      if (gapNow > reach) x = x > fromR ? lo : hi;
      final gap = max(0.0, max(x - fromR, fromL - x));
      if (gap > reach) continue;
      if (best == null || (towardsX != null && (x - towardsX).abs() < (best - towardsX).abs())) best = x;
    }
    return best;
  }

  /// Every ride on [platform] from [from]: get on at one end (a jump onto
  /// where it waits), and off at the other onto any level a jump reaches.
  /// Can a jump from [from] at [fromX] come down on [to] at [aim] without
  /// landing on some other ledge first? (Anything above [to] and below the
  /// jump's top, across the stretch it flies over, would catch it.)
  bool flightClear(Ledge? from, Ledge? to, double fromX, double aim) {
    final lo = min(fromX, aim) - clearOfBody, hi = max(fromX, aim) + clearOfBody;
    final low = _height(to), high = _height(from) + jumpPeak;
    return !arena.ledges.any((l) => l != from && l != to && l.height > low + 1 && l.height < high && l.right > lo && l.left < hi);
  }

  /// Only from next to where it waits: at most [climbHeight] above or below it (a longer drop takes longer than it waits).
  /// A ferry is got on from beyond the end it waits at, and off beyond its other end (it carries you across).
  List<LevelMove> ridesFrom(Ledge? from, MovingPlatform platform) {
    final out = <LevelMove>[];
    for (final atEnd in [false, true]) {
      final on = platform.ledgeAt(atEnd), off = platform.ledgeAt(!atEnd);
      if ((on.height - _height(from)).abs() > climbHeight) continue;
      final across = (off.centreX - on.centreX).sign; // (0 for a lift)
      final onAim = aimOnto(from, on, towardsX: on.centreX - across * on.width / 2);
      if (onAim == null) continue;
      final takeOff = from == null ? onAim : onAim.clamp(from.left, from.right).toDouble();
      if (!flightClear(from, on, takeOff, onAim)) continue;
      if (across != 0 && from != null && (across > 0 ? from.left >= on.left : from.right <= on.right)) continue; // (from the far side)
      for (final to in <Ledge?>[...(islands.isEmpty ? const <Ledge?>[null] : islands), ...arena.ledges]) {
        if (to == from) continue;
        final offAim = aimOnto(off, to, towardsX: off.centreX + across * off.width / 2);
        if (offAim == null || (across != 0 && (offAim - off.centreX) * across <= 0)) continue;
        if (!flightClear(off, to, offAim.clamp(off.left, off.right).toDouble(), offAim)) continue;
        out.add(LevelMove.ride(platform, boardAtEnd: atEnd, to: to));
      }
    }
    return out;
  }

  /// Every move from [from], the ones heading towards [towardsX] first.
  /// Springs in [skipSprings] are left out (switched off, or a wall in the
  /// way), and updrafts unless [updrafts] (fans switched off).
  List<LevelMove> movesFrom(Ledge? from,
      {double? towardsX, Set<Spring> skipSprings = const {}, bool updrafts = true, bool rides = true}) {
    final moves = <LevelMove>[
      if (rides)
        for (final p in arena.platforms) ...ridesFrom(from, p),
      for (final l in arena.ledges)
        if (l != from && canJump(from, l)) LevelMove.jump(l),
      for (final s in arena.springs)
        if (!skipSprings.contains(s) && springOn(s, from))
          for (final l in arena.ledges)
            if (l != from && canSpring(s, l)) LevelMove.spring(s, l),
      if (updrafts)
        for (final f in arena.fans)
          for (final l in arena.ledges)
            if (canUpdraft(f, from, l)) LevelMove.updraft(f, l),
      if (from != null && !isFloor(from))
        for (final left in [true, false])
          if (canWalkOff(from, left: left)) LevelMove.walkOff(left: left, to: landingAfterWalkOff(from, left: left)),
    ];
    if (towardsX != null) {
      double where(LevelMove m) => m.isRide
          ? m.platform!.ledgeAt(m.boardAtEnd).centreX
          : m.isSpring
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
      {required double towardsX, Set<Spring> skipSprings = const {}, bool updrafts = true, bool rides = true}) {
    if (from == to) return null;
    if (islands.isEmpty && from != null && _height(to) < from.height) { // (with sea, the route: the end you'd walk off may be over the wrong island)
      var left = from.isOver(towardsX) ? towardsX - from.left < from.right - towardsX : towardsX < from.left;
      if (!canWalkOff(from, left: left)) left = !left;
      if (canWalkOff(from, left: left)) return LevelMove.walkOff(left: left, to: landingAfterWalkOff(from, left: left));
    }
    final best = route(from, to, towardsX: towardsX, skipSprings: skipSprings, updrafts: updrafts, rides: rides);
    if (best != null && best.any((m) => m.isRide)) {
      // A ride is slow (walk to where it stops, wait for it, ride it): a way without one that is at most
      // [rideExtraMoves] moves longer is quicker (Task 8.8: the CPU walked across Paper Volcano to its lift instead of
      // jumping up the ledges right there).
      final noRide = route(from, to, towardsX: towardsX, skipSprings: skipSprings, updrafts: updrafts, rides: false);
      if (noRide != null && noRide.length <= best.length + rideExtraMoves) return noRide.firstOrNull;
    }
    return best?.firstOrNull;
  }

  /// A route with a lift or ferry ride counts as this many moves longer when choosing the next move (see [nextMove]).
  static const int rideExtraMoves = 2;

  /// The shortest chain of moves from [from] to [to] (each null for the
  /// floor), found breadth-first: [] if already there, null if there is no
  /// way. On a tie, moves heading towards [towardsX] win.
  List<LevelMove>? route(Ledge? from, Ledge? to,
      {double? towardsX, Set<Spring> skipSprings = const {}, bool updrafts = true, bool rides = true}) {
    if (from == to) return const [];
    // A ledge split by a wall (asked about as a whole, as the arena checks do): from any part, to any part, the shortest.
    final split = _parts[from] ?? _parts[to];
    if (split != null) {
      List<LevelMove>? best;
      for (final p in split) {
        final r = _parts.containsKey(from)
            ? route(p, to, towardsX: towardsX, skipSprings: skipSprings, updrafts: updrafts, rides: rides)
            : route(from, p, towardsX: towardsX, skipSprings: skipSprings, updrafts: updrafts, rides: rides);
        if (r != null && (best == null || r.length < best.length)) best = r;
      }
      return best;
    }
    final cameBy = HashMap<Ledge?, (Ledge?, LevelMove)>(); // how each level was first reached
    final seen = <Ledge?>{from};
    final queue = Queue<Ledge?>()..add(from);
    while (queue.isNotEmpty) {
      final level = queue.removeFirst();
      for (final move in movesFrom(level, towardsX: towardsX, skipSprings: skipSprings, updrafts: updrafts, rides: rides)) {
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
