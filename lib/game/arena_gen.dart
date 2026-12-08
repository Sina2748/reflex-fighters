import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'arena_checks.dart';
import 'arenas.dart';
import 'fighter.dart';
import 'ledge_graph.dart';
import 'pickup.dart';

/// A kind of place an arena can be (all folded from paper in the art later):
/// the rules a layout is made from, the mix of hazards, and placeholder
/// colours. The generator turns a theme and a seed into an [Arena] recipe.
/// (The Desk is hand-made, see [Arena.desk]; it has no theme here.)
class ArenaTheme {
  const ArenaTheme({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.firstRow,
    required this.rowGap,
    required this.topRow,
    required this.minRows,
    required this.ledgesPerRow,
    required this.ledgeWidth,
    this.ledgeCount = (0, 999),
    this.walls = (0, 0),
    this.pits = (0, 0),
    this.pitWidth = 150,
    this.cornerSprings = 0,
    this.springBridges = false,
    this.sideFans = false,
    this.windScale = 1,
    this.updrafts = (0, 0),
    this.updraftsOverPits = false,
    this.downFansOverPits = (0, 0),
    this.bigBreakChance = 0,
    this.bigBreakInMiddle = false,
    this.centreScreen = true,
    this.itemWeights = const {},
    required this.backgroundColour,
    required this.floorColour,
  });

  final String id;
  final String name;

  /// The world's size.
  final double width;
  final double height;

  /// The lowest row of ledges is this high above the floor (min, max)...
  final (double, double) firstRow;

  /// ...each next row this much higher (min, max; a jump lands on ledges up to ~170 above)...
  final (double, double) rowGap;

  /// ...and no row higher than this.
  final double topRow;

  /// A layout with fewer rows than this (nothing fitted higher up) is thrown away.
  final int minRows;

  /// Ledges in each row, across the whole world (min, max; touching ones join into one).
  final (int, int) ledgesPerRow;

  /// How wide each ledge is (min, max; at least [ArenaChecks.minLedgeWidth]).
  final (double, double) ledgeWidth;

  /// How many ledges the whole layout has (min, max; after joining, the paper screen's step included).
  /// The rows stop growing at the max; a layout outside the range is thrown away.
  final (int, int) ledgeCount;

  /// Tall breakable paper walls (min, max), each outside one of the starts (never between the fighters).
  final (int, int) walls;

  /// Spike pits (or lava, or holes in a deck) on the floor (min, max), and how wide.
  final (int, int) pits;
  final double pitWidth;

  /// The chance of a spring in each corner (each corner on its own).
  final double cornerSprings;

  /// A spring on the floor under each big break, to cross it by.
  final bool springBridges;

  /// A pair of sideways desk fans at the outer walls, taking turns, blowing [windScale] times as hard.
  final bool sideFans;
  final double windScale;

  /// Updrafts (min, max): up fans that blow all the time, lifting fighters up a
  /// shaft to a ledge too high to jump to. [updraftsOverPits]: rising out of a
  /// pit (hot air over lava).
  final (int, int) updrafts;
  final bool updraftsOverPits;

  /// Down fans (min, max) hanging over pits, taking turns: jumping a pit while one blows sends you into it.
  final (int, int) downFansOverPits;

  /// The chance a row has a big break (a gap no jump can cross; you go round
  /// by the floor, a spring or higher ledges). [bigBreakInMiddle]: one big break, in the middle of the top row.
  final double bigBreakChance;
  final bool bigBreakInMiddle;

  /// A short paper screen between the starts (with a small step ledge over it).
  final bool centreScreen;

  /// Items that drop more (or less) here (see [Arena.itemWeights]).
  final Map<ItemKind, double> itemWeights;

  /// Placeholder colours until the art.
  final Color backgroundColour;
  final Color floorColour;

  /// How many rows of ledges [arena] has (the paper screen's small step doesn't count).
  int rowsIn(Arena arena) => arena.layout.ledges.where((l) => l.height >= firstRow.$1).map((l) => l.height).toSet().length;

  /// Small rooms close up: low rows, stone-block walls, spike traps with
  /// down fans over some of them, and big breaks bridged by springs. Darts and mines drop more.
  static const dungeon = ArenaTheme(
    id: 'dungeon',
    name: 'Paper Dungeon',
    width: 2000,
    height: 1350,
    firstRow: (115, 140),
    rowGap: (125, 150),
    topRow: 450,
    minRows: 3,
    ledgesPerRow: (2, 4),
    ledgeWidth: (180, 260),
    walls: (1, 2),
    pits: (2, 3),
    springBridges: true,
    downFansOverPits: (1, 2),
    bigBreakChance: 0.5,
    itemWeights: {ItemKind.darts: 2, ItemKind.mine: 2},
    backgroundColour: Color(0xFF211B2D), // grey-purple stone
    floorColour: Color(0xFF4A405C),
  );

  /// A tall climbing tower: many rows, updrafts in tall shafts, springs, few pits. The jetpack drops more.
  static const temple = ArenaTheme(
    id: 'temple',
    name: 'Paper Temple',
    width: 1800,
    height: 1800,
    firstRow: (120, 150),
    rowGap: (135, 160),
    topRow: 620, // (was 1150: fewer, lower ledges keep the fighters close, so rounds end sooner)
    minRows: 4,
    ledgesPerRow: (2, 3),
    ledgeWidth: (180, 250),
    ledgeCount: (8, 11),
    pits: (0, 2),
    cornerSprings: 0.6,
    updrafts: (1, 2),
    // (More to fight with: stick, bomb and darts drop more, so rounds don't drag.)
    itemWeights: {ItemKind.jetpack: 2.5, ItemKind.stick: 1.3, ItemKind.bomb: 1.3, ItemKind.darts: 1.3},
    backgroundColour: Color(0xFF0E2C28), // jade
    floorColour: Color(0xFF2F6B5D),
  );

  /// A wide deck: masts and crates, holes in the deck, a strong sideways sea
  /// wind, and one big break in the middle up top. Bombs drop more.
  static const ship = ArenaTheme(
    id: 'ship',
    name: 'Paper Ship',
    width: 2800,
    height: 1100,
    firstRow: (130, 150),
    rowGap: (140, 160),
    topRow: 460,
    minRows: 3,
    ledgesPerRow: (2, 4),
    ledgeWidth: (180, 260),
    pits: (2, 3),
    sideFans: true,
    windScale: 1.4,
    bigBreakInMiddle: true,
    itemWeights: {ItemKind.bomb: 2},
    backgroundColour: Color(0xFF0A2540), // sea blue
    floorColour: Color(0xFF2B5B79),
  );

  /// Dangerous and hot: lava pits with hot air rising out of some (updrafts),
  /// walls and big breaks. The gas can drops more.
  static const volcano = ArenaTheme(
    id: 'volcano',
    name: 'Paper Volcano',
    width: 2400,
    height: 1350,
    firstRow: (130, 150),
    rowGap: (140, 160),
    topRow: 620,
    minRows: 4,
    ledgesPerRow: (1, 3),
    ledgeWidth: (180, 260),
    walls: (1, 2),
    pits: (3, 4),
    pitWidth: 130,
    updrafts: (1, 2),
    updraftsOverPits: true,
    bigBreakChance: 0.4,
    itemWeights: {ItemKind.gasCan: 2},
    backgroundColour: Color(0xFF2A0E0E), // dark red
    floorColour: Color(0xFF6B2415),
  );
}

/// The themes the generator makes arenas from (the arena browser goes through these).
class ArenaThemes {
  static const generated = [ArenaTheme.dungeon, ArenaTheme.temple, ArenaTheme.ship, ArenaTheme.volcano];
}

/// Builds arena recipes from a theme and a seed: the same seed always gives
/// the same arena. Layouts are not mirrored: each side has its own ledges
/// and hazards, and fairness comes from the checks instead (see
/// [ArenaChecks.fairness]: the way between the starts, the danger near each).
/// Rows of ledges go up one jump at a time, each ledge near one below it; a
/// gap in a row is either none (they join) or at least
/// [ArenaChecks.minGap]. Each layout must pass every check; if one doesn't,
/// the next seed is tried.
class ArenaGenerator {
  // --- Tuning numbers ---
  static const int maxTries = 200; // seeds tried before giving up
  static const double edgeMargin = 30; // as The Desk: half a body, so a body touches the wall
  static const double minStartGap = 600; // the fighters start at least this far apart
  static const double cornerSpring = 120; // a corner spring sits this far from the outer wall...
  static const double cornerFan = 40; // ...a side fan this far
  static const double bigBreakMin = 500; // a big break is this wide...
  static const double bigBreakMax = 900; // ...up to this (a jump carries ~280 px)
  static const double shaftClear = 30; // nothing below an updraft's target stands this close to its wind
  static const double updraftTopBelowLedge = 60; // an updraft's wind stops this far below its target ledge's top
  static const double hangingHeight = 600; // a down fan with no ledge above it hangs this high (on a cord)

  /// The first seed from [seed] up whose layout passes (the arena records which seed that was). Throws if none of [maxTries] do.
  static Arena make(ArenaTheme theme, int seed, {bool simulate = true}) {
    for (var s = seed; s < seed + maxTries; s++) {
      final a = build(theme, s);
      if (passes(theme, a, simulate: simulate)) return a;
    }
    throw StateError('no ${theme.name} from seed $seed passed the checks in $maxTries tries');
  }

  /// The last seed below [seed] whose layout passes (for stepping back in the arena browser), or null.
  static Arena? makeBefore(ArenaTheme theme, int seed) {
    for (var s = seed - 1; s >= max(0, seed - maxTries); s--) {
      final a = build(theme, s);
      if (passes(theme, a)) return a;
    }
    return null;
  }

  /// Does [a] (built from [theme]) have enough rows and pass the safety
  /// checks, the layout rules and the quick fairness checks? (The slow win
  /// check, [ArenaChecks.winProblems], is for kept arenas only.)
  static bool passes(ArenaTheme theme, Arena a, {bool simulate = true}) =>
      theme.rowsIn(a) >= theme.minRows &&
      a.layout.ledges.length >= theme.ledgeCount.$1 &&
      a.layout.ledges.length <= theme.ledgeCount.$2 &&
      ArenaChecks.layoutRules(a).isEmpty &&
      ArenaChecks.fairness(a).isEmpty &&
      ArenaChecks.problems(a, simulate: simulate).isEmpty;

  /// The layout for [seed], whether or not it passes the checks.
  static Arena build(ArenaTheme theme, int seed) {
    final r = Random(seed);
    final w = theme.width;
    final floorY = theme.height - Arena.floorFromBottom;
    const minX = edgeMargin;
    final maxX = w - edgeMargin;
    // (Everything is whole pixels, so a kept arena pasted as code is exactly the one generated.)
    double between((double, double) range) => (range.$1 + r.nextDouble() * (range.$2 - range.$1)).roundToDouble();
    int count((int, int) range) => range.$1 + r.nextInt(range.$2 - range.$1 + 1);
    bool chance(double p) => r.nextDouble() < p;

    // Starts: around the middle, not mirrored, at least [minStartGap] apart.
    var p1 = w / 2 - minStartGap / 2, p2 = w / 2 + minStartGap / 2;
    for (var i = 0; i < 20; i++) {
      final a = (w * 0.2 + r.nextDouble() * w * 0.25).roundToDouble(), b = (w * 0.55 + r.nextDouble() * w * 0.25).roundToDouble();
      if (b - a >= minStartGap) {
        (p1, p2) = (a, b);
        break;
      }
    }

    // Corner springs (each corner on its own), side fans, the paper screen between the starts.
    final springs = <Spring>[
      if (chance(theme.cornerSprings)) const Spring(centreX: cornerSpring),
      if (chance(theme.cornerSprings)) Spring(centreX: w - cornerSpring),
    ];
    final fans = <Fan>[
      if (theme.sideFans) const Fan(x: cornerFan, blowsRight: true),
      if (theme.sideFans) Fan(x: w - cornerFan, blowsRight: false),
    ];
    final mid = ((p1 + p2) / 2).roundToDouble();
    final barriers = theme.centreScreen ? [Barrier(centreX: mid, width: 24, height: 80)] : <Barrier>[];
    final ledges = <Ledge>[if (theme.centreScreen) Ledge(centreX: mid, width: ArenaChecks.minLedgeWidth, height: 120)];

    // Paper walls, each outside one of the starts (never between the fighters).
    final walls = <Barrier>[];
    for (var i = count(theme.walls); i > 0; i--) {
      final left = r.nextBool();
      final springThere = springs.any((s) => left ? s.centreX < w / 2 : s.centreX > w / 2);
      final lo = left ? (springThere ? cornerSpring + 130 : 180.0) : p2 + 250;
      final hi = left ? p1 - 250 : w - (springThere ? cornerSpring + 130 : 180.0);
      if (hi <= lo) continue;
      final x = (lo + r.nextDouble() * (hi - lo)).roundToDouble();
      if (walls.any((o) => (o.centreX - x).abs() < 200)) continue;
      walls.add(Barrier(centreX: x, width: ArenaLayout.wallWidth, height: ArenaLayout.wallHeight));
    }

    // Pits in the floor left over (clear of the starts, springs, walls, the screen and each other).
    final pw = theme.pitWidth;
    final pits = <Pit>[];
    double? freeSpot(double halfWidth, {double clearOfPits = 0}) {
      var free = [(minX + halfWidth + 20, maxX - halfWidth - 20)];
      void cut(double centre, double gap) {
        free = [
          for (final (lo, hi) in free) ...[
            if (min(hi, centre - gap) > lo) (lo, min(hi, centre - gap)),
            if (max(lo, centre + gap) < hi) (max(lo, centre + gap), hi),
          ],
        ];
      }

      for (final x in [p1, p2]) {
        cut(x, ArenaChecks.startClearance + 10);
      }
      for (final s in springs) {
        cut(s.centreX, ArenaChecks.startClearance + 10);
      }
      for (final b in [...walls, ...barriers]) {
        cut(b.centreX, b.width / 2 + halfWidth + 50);
      }
      if (theme.centreScreen) cut(mid, ArenaChecks.minLedgeWidth / 2 + halfWidth + ArenaChecks.walkOffClearance + 10); // (the step ledge's ends)
      for (final p in pits) {
        cut(p.centreX, p.width / 2 + halfWidth + clearOfPits);
      }
      final total = free.fold(0.0, (sum, s) => sum + s.$2 - s.$1);
      if (total <= 0) return null;
      var pick = r.nextDouble() * total;
      for (final (lo, hi) in free) {
        if (pick <= hi - lo) return (lo + pick).roundToDouble().clamp(lo, hi);
        pick -= hi - lo;
      }
      return null;
    }

    // In pairs, about as far from each start (the danger check), each outside its start; an odd one out further away than those.
    bool clearSpot(double x) =>
        x - pw / 2 > minX + 20 &&
        x + pw / 2 < maxX - 20 &&
        [p1, p2].every((s) => (s - x).abs() >= ArenaChecks.startClearance + 10) &&
        springs.every((s) => (s.centreX - x).abs() >= ArenaChecks.startClearance + 10) &&
        [...walls, ...barriers].every((b) => (b.centreX - x).abs() >= b.width / 2 + pw / 2 + 50) &&
        // (clear of where you land walking off the screen's step ledge)
        (!theme.centreScreen || (x - mid).abs() >= ArenaChecks.minLedgeWidth / 2 + pw / 2 + ArenaChecks.walkOffClearance + 10) &&
        pits.every((p) => (p.centreX - x).abs() >= p.width / 2 + pw / 2 + 160);
    final wantedPits = count(theme.pits);
    for (var tries = 0; pits.length + 1 < wantedPits && tries < 80; tries++) {
      // From each start to the near edge of its pit, about the same for both; each pit outside its start
      // if there is room, otherwise between the starts (less than a third of the way, so it stays nearest to its own).
      final leftRoom = p1 - minX - pw - 40, rightRoom = maxX - p2 - pw - 40, innerRoom = (p2 - p1) / 3 - pw / 2;
      // (The nearest a pit's edge may be: its middle [ArenaChecks.startClearance] from the start.)
      final nearest = ArenaChecks.startClearance + 10 - pw / 2;
      // (Outside whenever there is room: a pit between the fighters, where they fight, ends far too many rounds.)
      final leftOut = leftRoom > nearest + 10;
      final rightOut = rightRoom > nearest + 10;
      final most = min(leftOut ? leftRoom : innerRoom, rightOut ? rightRoom : innerRoom);
      if (most < nearest + 10) continue;
      final d = nearest + r.nextDouble() * (most - nearest);
      final d2 = d * (0.92 + r.nextDouble() * 0.16);
      final a = leftOut ? p1 - (d + pw / 2) : p1 + (d + pw / 2);
      final b = rightOut ? p2 + (d2 + pw / 2) : p2 - (d2 + pw / 2);
      final ax = a.roundToDouble(), bx = b.roundToDouble();
      if (!clearSpot(ax)) continue;
      pits.add(Pit(centreX: ax, width: pw));
      if (!clearSpot(bx) || (ax - bx).abs() < pw + 160) {
        pits.removeLast();
        continue;
      }
      pits.add(Pit(centreX: bx, width: pw));
    }
    if (pits.isNotEmpty && pits.length < wantedPits) {
      double nearest(double s) => pits.isEmpty ? 0 : pits.map((p) => (p.centreX - s).abs()).reduce(min);
      for (var tries = 0; tries < 20; tries++) {
        final x = freeSpot(pw / 2, clearOfPits: 160);
        if (x == null) break;
        // (Outside both starts, never between the fighters, and further from each than its nearest pit.)
        if ((x < p1 || x > p2) && (x - p1).abs() > nearest(p1) && (x - p2).abs() > nearest(p2)) {
          pits.add(Pit(centreX: x, width: pw));
          break;
        }
      }
    }

    // The heights of the rows.
    final heights = <double>[];
    for (var h = between(theme.firstRow); h <= min(theme.topRow, floorY - 300); h += between(theme.rowGap)) {
      heights.add(h);
    }

    // Updraft shafts: an up fan (blowing all the time) under a ledge too high to jump
    // to; nothing lower may stand in its wind. Over a pit when the theme says so.
    final shafts = <(double, double)>[]; // (x, height of its target ledge)
    final usable = [for (final h in heights.skip(1)) if (h - updraftTopBelowLedge <= Fan.verticalLength) h];
    for (var i = count(theme.updrafts); i > 0 && usable.isNotEmpty; i--) {
      final h = usable[r.nextInt(usable.length)];
      double? x;
      if (theme.updraftsOverPits) {
        final open = pits.where((p) => !shafts.any((s) => (s.$1 - p.centreX).abs() < 300)).toList();
        if (open.isNotEmpty) x = open[r.nextInt(open.length)].centreX;
      } else {
        final spot = freeSpot(Fan.verticalWidth / 2 + 40, clearOfPits: 60);
        if (spot != null && !shafts.any((s) => (s.$1 - spot).abs() < 300) && (spot - p1).abs() > 250 && (spot - p2).abs() > 250) {
          x = spot;
        }
      }
      if (x == null) continue;
      // Wide enough that walking off either end lands clear of the wind (and of a pit under it).
      final lw = max(between(theme.ledgeWidth), Fan.verticalWidth + 2 * (Fighter.bodyWidth + 20)).roundToDouble();
      var target = Ledge(centreX: x.clamp(lw / 2, w - lw / 2).roundToDouble(), width: lw, height: h);
      if (target.left > 0 && target.left < ArenaChecks.minGap) target = Ledge(centreX: lw / 2, width: lw, height: h);
      if (target.right < w && w - target.right < ArenaChecks.minGap) target = Ledge(centreX: w - lw / 2, width: lw, height: h);
      final windLeft = x - Fan.verticalWidth / 2 - shaftClear, windRight = x + Fan.verticalWidth / 2 + shaftClear;
      if (!target.isOver(x) || ledges.any((l) => l.height < h && l.right > windLeft && l.left < windRight)) continue;
      if (ledges.any((l) => (l.height - h).abs() < ArenaChecks.sameRow && ArenaChecks.badGap(target.left, target.right, l.left, l.right))) {
        continue;
      }
      ledges.add(target);
      fans.add(Fan(x: x, direction: FanDirection.up, alwaysOn: true, length: h - updraftTopBelowLedge));
      shafts.add((x, h));
    }

    // Rows of ledges, each ledge near one in the row below (or anywhere, for the first row).
    var below = <Ledge>[];
    for (var k = 0; k < heights.length; k++) {
      final h = heights[k];
      final row = [for (final l in ledges) if (l.height == h) l]; // (an updraft's target is already there)
      final others = ledges.where((l) => l.height != h).toList();
      (double, double)? band; // a big break: no ledge in it
      if ((theme.bigBreakInMiddle && k == heights.length - 1) || (!theme.bigBreakInMiddle && k > 0 && chance(theme.bigBreakChance))) {
        final bw = between((bigBreakMin, bigBreakMax));
        final c = theme.bigBreakInMiddle ? mid : (w * 0.3 + r.nextDouble() * w * 0.4).roundToDouble();
        band = (c - bw / 2, c + bw / 2);
      }
      // (Rows still to come each need one, so stop short of [ArenaTheme.ledgeCount]'s max.)
      final roomLeft = theme.ledgeCount.$2 - ledges.length - (heights.length - k - 1);
      final wanted = row.length + min(count(theme.ledgesPerRow), max(roomLeft, k < theme.minRows ? 1 : 0));
      final rise = k == 0 ? h : h - heights[k - 1];
      final reach = max(60.0, LedgeGraph.jumpReach(rise) - LedgeGraph.reachMargin - 10);
      final banks = <double>[if (band != null) band.$1, if (band != null) band.$2];
      for (var tries = 0; row.length < wanted && tries < 90; tries++) {
        final lw = between(theme.ledgeWidth);
        double x;
        if (banks.isNotEmpty && tries % 3 == 0) {
          final edge = banks.removeAt(0); // a ledge right at the edge of the big break, on each side...
          x = edge == band!.$1 ? edge - lw / 2 : edge + lw / 2;
          final bank = Ledge(centreX: x, width: lw, height: h);
          // ...if one in the row below is close enough to jump up to it from.
          if (!below.any((b) => max(0.0, max(bank.left - b.right, b.left - bank.right)) <= reach)) continue;
        } else if (below.isEmpty) {
          x = minX + lw / 2 + r.nextDouble() * (maxX - minX - lw);
        } else {
          final from = below[r.nextInt(below.length)];
          final side = r.nextBool() ? 1 : -1;
          x = from.centreX + side * (from.width / 2 + lw / 2 + r.nextDouble() * reach - lw * 0.6);
        }
        x = x.clamp(lw / 2, w - lw / 2).roundToDouble();
        var l = Ledge(centreX: x, width: lw, height: h);
        // Close to a world edge: right up against it instead (no gap you could fall down).
        if (l.left > 0 && l.left < ArenaChecks.minGap) l = Ledge(centreX: lw / 2, width: lw, height: h);
        if (l.right < w && w - l.right < ArenaChecks.minGap) l = Ledge(centreX: w - lw / 2, width: lw, height: h);
        if (band != null && l.right > band.$1 + 1 && l.left < band.$2 - 1) continue; // in the big break
        if (fans.any((f) => ArenaChecks.cutsFan(f, l, floorY))) continue; // through a fan's drawing
        if (shafts.any((s) => s.$2 > h && l.right > s.$1 - Fan.verticalWidth / 2 - shaftClear && l.left < s.$1 + Fan.verticalWidth / 2 + shaftClear)) {
          continue; // in an updraft's wind
        }
        // Walking off an end must not drop you into an updraft's wind (it would lift you back up).
        if (shafts.any((s) => [l.left - 1, l.right + 1].any((e) => (e - s.$1).abs() < Fan.verticalWidth / 2 + Fighter.bodyWidth))) continue;
        if (others.any((o) => (o.height - h).abs() < ArenaChecks.sameRow && l.right > o.left - ArenaChecks.minGap && l.left < o.right + ArenaChecks.minGap)) {
          continue; // too close to a ledge of another row at nearly the same height
        }
        if (walls.any((wl) => wl.height >= h && ArenaChecks.badGap(l.left, l.right, wl.left, wl.right))) continue;
        // Join any ledge it touches or overlaps; refuse a gap under [ArenaChecks.minGap].
        var ok = true;
        final merged = <Ledge>[];
        for (var changed = true; changed && ok;) {
          changed = false;
          for (final o in [...row]) {
            final gap = max(l.left - o.right, o.left - l.right);
            if (gap <= 0) {
              final left = min(l.left, o.left), right = max(l.right, o.right);
              l = Ledge(centreX: (left + right) / 2, width: right - left, height: h);
              row.remove(o);
              ledges.remove(o);
              merged.add(o);
              changed = true;
            } else if (gap < ArenaChecks.minGap) {
              ok = false;
            }
          }
        }
        if (!ok) {
          row.addAll(merged); // (put back what it would have joined)
          ledges.addAll(merged);
          continue;
        }
        // (Walking off an end onto the floor must not land on a pit: keep both ends clear of them.)
        final endOnPit = pits.any((p) => [l.left - 1, l.right + 1]
            .any((x) => x > p.left - ArenaChecks.walkOffClearance - 10 && x < p.right + ArenaChecks.walkOffClearance + 10));
        if (endOnPit) {
          row.addAll(merged); // (put back what it would have joined)
          ledges.addAll(merged);
          continue;
        }
        row.add(l);
        ledges.add(l);
      }
      if (row.isEmpty) break; // nothing fits any more: the rows end here
      below = row;

      // A spring on the floor under the big break, to cross it by.
      if (band != null && theme.springBridges) {
        final c = ((band.$1 + band.$2) / 2).roundToDouble();
        final clear = [p1, p2].every((x) => (x - c).abs() > ArenaChecks.startClearance + 10) &&
            pits.every((p) => (p.centreX - c).abs() > ArenaChecks.startClearance + 10) &&
            springs.every((s) => (s.centreX - c).abs() > 300) &&
            [...walls, ...barriers].every((b) => (b.centreX - c).abs() > 120);
        if (clear) springs.add(Spring(centreX: c));
      }
    }

    // Down fans over pits (not over an updraft), hanging under the lowest ledge above, or on a cord.
    final openPits = [for (final p in pits) if (!fans.any((f) => f.isUp && (f.x - p.centreX).abs() < 1)) p];
    for (var i = count(theme.downFansOverPits); i > 0 && openPits.isNotEmpty; i--) {
      final p = openPits.removeAt(r.nextInt(openPits.length));
      final above = ledges.where((l) => l.isOver(p.centreX)).fold<Ledge?>(null, (best, l) => best == null || l.height < best.height ? l : best);
      final hang = min(above?.height ?? hangingHeight, Fan.verticalLength);
      final fan = Fan(x: p.centreX, direction: FanDirection.down, height: hang, length: hang);
      if (ledges.any((l) => ArenaChecks.cutsFan(fan, l, floorY))) continue; // (a ledge would cut through it)
      fans.add(fan);
    }

    ledges.sort((a, b) => a.height != b.height ? a.height.compareTo(b.height) : a.centreX.compareTo(b.centreX));
    pits.sort((a, b) => a.centreX.compareTo(b.centreX));
    springs.sort((a, b) => a.centreX.compareTo(b.centreX));
    return Arena(
      id: theme.id,
      name: theme.name,
      width: w,
      height: theme.height,
      seed: seed,
      layout: ArenaLayout(
        width: w,
        edgeMargin: edgeMargin,
        ceiling: floorY,
        windScale: theme.windScale,
        barriers: barriers,
        walls: walls,
        springs: springs,
        fans: fans,
        pits: pits,
        ledges: ledges,
      ),
      p1StartX: p1,
      p2StartX: p2,
      itemWeights: theme.itemWeights,
      backgroundColour: theme.backgroundColour,
      floorColour: theme.floorColour,
    );
  }
}

/// Writes an [Arena] as ready-to-paste Dart code (the arena browser's "keep").
class ArenaCode {
  static String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  static String _c(Color c) => 'Color(0x${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()})';

  static String _fan(Fan f) {
    final parts = [
      'x: ${_n(f.x)}',
      if (f.isVertical) 'direction: FanDirection.${f.blows.name}' else 'blowsRight: ${f.pushesRight}',
      if (f.height != 0) 'height: ${_n(f.height)}',
      if (f.alwaysOn) 'alwaysOn: true',
      if (f.isVertical) 'length: ${_n(f.length)}',
    ];
    return 'Fan(${parts.join(', ')})';
  }

  /// e.g. `Arena(id: 'dungeon', name: 'Paper Dungeon', ...)`.
  static String of(Arena a) {
    final l = a.layout;
    final b = StringBuffer()
      ..writeln('Arena(')
      ..writeln("  id: '${a.id}',")
      ..writeln("  name: '${a.name}',")
      ..writeln('  width: ${_n(a.width)},')
      ..writeln('  height: ${_n(a.height)},')
      ..writeln('  seed: ${a.seed},')
      ..writeln('  p1StartX: ${_n(a.p1StartX)},')
      ..writeln('  p2StartX: ${_n(a.p2StartX)},')
      ..writeln('  itemWeights: {${[for (final e in a.itemWeights.entries) 'ItemKind.${e.key.name}: ${_n(e.value)}'].join(', ')}},')
      ..writeln('  backgroundColour: ${_c(a.backgroundColour)},')
      ..writeln('  floorColour: ${_c(a.floorColour)},')
      ..writeln('  layout: ArenaLayout(')
      ..writeln('    width: ${_n(l.width)},')
      ..writeln('    edgeMargin: ${_n(l.edgeMargin)},')
      ..writeln('    ceiling: ${_n(l.ceiling)},')
      ..writeln('    windScale: ${_n(l.windScale)},')
      ..writeln('    barriers: [${[for (final x in l.barriers) 'Barrier(centreX: ${_n(x.centreX)}, width: ${_n(x.width)}, height: ${_n(x.height)})'].join(', ')}],')
      ..writeln('    walls: [${[for (final x in l.walls) 'Barrier(centreX: ${_n(x.centreX)}, width: ${_n(x.width)}, height: ${_n(x.height)})'].join(', ')}],')
      ..writeln('    springs: [${[for (final x in l.springs) 'Spring(centreX: ${_n(x.centreX)})'].join(', ')}],')
      ..writeln('    fans: [${[for (final x in l.fans) _fan(x)].join(', ')}],')
      ..writeln('    pits: [${[for (final x in l.pits) 'Pit(centreX: ${_n(x.centreX)}, width: ${_n(x.width)})'].join(', ')}],')
      ..writeln('    ledges: [')
      ..writeAll([for (final x in l.ledges) '      Ledge(centreX: ${_n(x.centreX)}, width: ${_n(x.width)}, height: ${_n(x.height)}),\n'])
      ..writeln('    ],')
      ..writeln('  ),')
      ..write(')');
    return b.toString();
  }
}
