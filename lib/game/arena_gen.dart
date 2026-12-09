import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'arena_checks.dart';
import 'arenas.dart';
import 'fighter.dart';
import 'ledge_graph.dart';
import 'pickup.dart';

/// Where a theme puts sea (or lava) on the floor.
enum SeaPlan {
  none,

  /// The whole floor is sea except a wide deck in the middle (both starts on
  /// it) and a crate island at each wall, with a low bridge ledge over each stretch of water.
  ship,

  /// One stretch from one wall (a random side), so the layout isn't mirrored.
  oneSide,

  /// One stretch from each wall, of different widths, about as far from each start.
  bothSides,
}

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
    this.sea = SeaPlan.none,
    this.seaWidth = (400, 600),
    this.lava = false,
    this.ferries = false,
    this.rockIsland = false,
    this.lifts = (0, 0),
    this.liftsBesideUpdrafts = false,
    this.ferrySpeed = (MovingPlatform.minSpeed, MovingPlatform.maxSpeed),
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

  /// Sea on the floor (see [SeaPlan]), how wide each stretch from a wall is (min, max), and whether it is lava.
  final SeaPlan sea;
  final (double, double) seaWidth;
  final bool lava;

  /// A ferry (instead of a bridge ledge) over each stretch of water between two islands, moving at [ferrySpeed] (min, max).
  final bool ferries;
  final (double, double) ferrySpeed;

  /// With [SeaPlan.bothSides]: a rock island at one wall (a random side), out past its lake.
  final bool rockIsland;

  /// Lifts (min, max), each beside a ledge it rises to from near the floor; [liftsBesideUpdrafts]: beside the updrafts' ledges.
  final (int, int) lifts;
  final bool liftsBesideUpdrafts;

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
    lifts: (1, 1),
    itemWeights: {ItemKind.darts: 2, ItemKind.mine: 2},
    backgroundColour: Color(0xFF211B2D), // grey-purple stone
    floorColour: Color(0xFF4A405C),
  );

  /// A tall climbing tower: many rows, updrafts in tall shafts, springs, few pits. The jetpack drops more.
  static const temple = ArenaTheme(
    id: 'temple',
    name: 'Paper Temple',
    width: 2200, // (was 1800: the sea on one side takes 400-600 of it, so the solid floor stays about as wide)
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
    sea: SeaPlan.oneSide,
    seaWidth: (400, 600),
    lifts: (1, 2),
    liftsBesideUpdrafts: true,
    // (More to fight with: stick, bomb and darts drop more, so rounds don't drag.)
    itemWeights: {ItemKind.jetpack: 2.5, ItemKind.stick: 1.3, ItemKind.bomb: 1.3, ItemKind.darts: 1.3},
    backgroundColour: Color(0xFF0E2C28), // jade
    floorColour: Color(0xFF2F6B5D),
  );

  /// A wide deck at sea: the floor is water except the deck (both starts on
  /// it) and a crate island at each wall, with a low gangplank over each
  /// stretch of water; a strong sea wind blows from the crates towards the
  /// deck, and one big break in the middle up top. Bombs drop more.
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
    sideFans: true,
    windScale: 1.4,
    bigBreakInMiddle: true,
    sea: SeaPlan.ship,
    ferries: true,
    itemWeights: {ItemKind.bomb: 2},
    backgroundColour: Color(0xFF0A2540), // sea blue
    floorColour: Color(0xFF2B5B79),
  );

  /// Dangerous and hot: a lava lake by each wall (the sea's rules, drawn as
  /// lava), lava pits with hot air rising out of some (updrafts), walls and big
  /// breaks. The gas can drops more.
  static const volcano = ArenaTheme(
    id: 'volcano',
    name: 'Paper Volcano',
    width: 2800, // (was 2400: the rock island and its lake take 650-860, and the lava pits still need room)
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
    sea: SeaPlan.bothSides,
    seaWidth: (350, 520),
    lava: true,
    rockIsland: true,
    ferries: true,
    ferrySpeed: (MovingPlatform.minSpeed, MovingPlatform.minSpeed), // (a slow one)
    lifts: (1, 1),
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
  static const double shipStartOffset = 300; // on the Ship, each start is 300-420 px from the middle...
  static const double shipStartSpread = 120;
  static const (double, double) deckBeyondStart = (230, 330); // ...the deck reaches this far past each start...
  static const (double, double) shipSea = (350, 520); // ...then this much water (no jump crosses it)...
  static const (double, double) crateIsland = (Sea.minIsland, 600); // ...and the rest, to the wall, is a crate island
  static const (double, double) bridgeOverlap = (60, 120); // a bridge ledge reaches this far over the land each side
  static const double oneSideExtra = 300; // with the sea on one side, the start there is 210-510 px from the water
  static const double bothSidesExtra = 400; // with a lake by each wall, each start is 210-610 px from its own (room for a lava pit between)
  static const double seaKeepOut = 120;
  static const (double, double) rockIsland = (Sea.minIsland, 340); // the Volcano's rock island at the wall
  static const (double, double) ferryHeight = (45, 70); // a ferry over the water this high above the floor
  static const (double, double) liftBottom = (70, 110); // a lift comes down to this high (a jump from the floor gets on)...
  static const (double, double) liftGap = (25, 60);
  static const double liftStopClear = 70;
  static const double liftFloorClear = 40; // a lift stays this far (sideways) from pits and the water // no other ledge over or under a lift's stops closer than this (in height) // ...beside the ledge it rises to, this far from its end
  static const double updraftFromStart = Fan.verticalWidth / 2 + Fighter.bodyWidth + 20; // an updraft's middle at least this far from each start (180)
  static const double updraftSpotHalf = 60; // an updraft on the floor needs this much room each side (plus the gaps freeSpot keeps) // springs, walls and fans on the floor stay this far from the water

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

    // The sea (or lava): it may move the starts, to keep them [Sea.startClearance] from the water.
    final sea = <Sea>[];
    final startKeep = Sea.startClearance + 10;
    switch (theme.sea) {
      case SeaPlan.none:
        break;
      case SeaPlan.ship:
        p1 = (w / 2 - shipStartOffset - r.nextDouble() * shipStartSpread).roundToDouble();
        p2 = (w / 2 + shipStartOffset + r.nextDouble() * shipStartSpread).roundToDouble();
        // (About as far past each start: the danger check.)
        final beyond = between(deckBeyondStart);
        final deckLeft = p1 - beyond, deckRight = (p2 + beyond * (0.92 + r.nextDouble() * 0.16)).roundToDouble();
        // The water between: [shipSea] wide, narrower only if the crate island would be under [Sea.minIsland].
        final leftSea = min(between(shipSea), deckLeft - crateIsland.$1), rightSea = min(between(shipSea), w - deckRight - crateIsland.$1);
        sea.add(Sea(fromX: deckLeft - leftSea, toX: deckLeft));
        sea.add(Sea(fromX: deckRight, toX: deckRight + rightSea));
      case SeaPlan.oneSide:
        final reach = between(theme.seaWidth);
        final shore = (startKeep + r.nextDouble() * oneSideExtra).roundToDouble(); // (sometimes room for an updraft on the shore)
        if (r.nextBool()) {
          sea.add(Sea(fromX: 0, toX: reach));
          p1 = max(p1, reach + shore);
          p2 = max(p2, p1 + minStartGap);
        } else {
          sea.add(Sea(fromX: w - reach, toX: w));
          p2 = min(p2, w - reach - shore);
          p1 = min(p1, p2 - minStartGap);
        }
      case SeaPlan.bothSides:
        // Each start about as far from its own lake (the danger check), and the starts far enough apart.
        // With a rock island, it stands at one wall (a random side) and that lake starts past it.
        final rock = theme.rockIsland ? between(rockIsland) : 0.0, rockLeft = r.nextBool();
        var (left, right) = (theme.seaWidth.$1, theme.seaWidth.$1); // where each lake ends, from its wall
        for (var i = 0; i < 20; i++) {
          left = between(theme.seaWidth) + (rockLeft ? rock : 0);
          right = between(theme.seaWidth) + (rockLeft ? 0 : rock);
          final d = startKeep + r.nextDouble() * bothSidesExtra;
          p1 = (left + d).roundToDouble();
          p2 = (w - right - d * (0.92 + r.nextDouble() * 0.16)).roundToDouble();
          if (p2 - p1 >= minStartGap) break;
        }
        sea.add(Sea(fromX: rockLeft ? rock : 0, toX: left));
        sea.add(Sea(fromX: w - right, toX: rockLeft ? w : w - rock));
    }
    // How far [x] is from the nearest water (negative: in it; infinity with no sea).
    double toWater(double x) => sea.isEmpty
        ? double.infinity
        : sea.map((s) => s.isOver(x) ? -1.0 : (x <= s.left ? s.left - x : x - s.right)).reduce(min);

    // One-sided sea: a pit just outside the other start, about as far from it as the water is from the near
    // start (the danger check). The far start moves in to make room if it has to.
    final pw = theme.pitWidth;
    final seaPits = <Pit>[];
    if (theme.sea == SeaPlan.oneSide && sea.isNotEmpty) {
      final water = sea.first, leftSea = water.left <= 0;
      final d = ((leftSea ? p1 - water.right : water.left - p2) * (0.92 + r.nextDouble() * 0.16)).roundToDouble();
      if (leftSea) {
        p2 = min(p2, maxX - 20 - pw - d);
        seaPits.add(Pit(centreX: p2 + d + pw / 2, width: pw));
      } else {
        p1 = max(p1, minX + 20 + pw + d);
        seaPits.add(Pit(centreX: p1 - d - pw / 2, width: pw));
      }
    }
    bool clearOfSeaPits(double x) => seaPits.every((p) => (p.centreX - x).abs() >= ArenaChecks.startClearance + 10);

    // Corner springs (each corner on its own; not by the water), side fans, the paper screen between the starts.
    final springs = <Spring>[
      if (chance(theme.cornerSprings) && toWater(cornerSpring) > seaKeepOut && clearOfSeaPits(cornerSpring)) const Spring(centreX: cornerSpring),
      if (chance(theme.cornerSprings) && toWater(w - cornerSpring) > seaKeepOut && clearOfSeaPits(w - cornerSpring)) Spring(centreX: w - cornerSpring),
    ];
    final fans = <Fan>[
      if (theme.sideFans) const Fan(x: cornerFan, blowsRight: true),
      if (theme.sideFans) Fan(x: w - cornerFan, blowsRight: false),
    ];
    final mid = ((p1 + p2) / 2).roundToDouble();
    final barriers = theme.centreScreen ? [Barrier(centreX: mid, width: 24, height: 80)] : <Barrier>[];
    final ledges = <Ledge>[if (theme.centreScreen) Ledge(centreX: mid, width: ArenaChecks.minLedgeWidth, height: 120)];

    // Would walking off an end of [l] (one not against a wall) drop into the water, or land right at its edge, with no ledge below?
    bool endsInSea(Ledge l) => [if (l.left > minX) l.left - 1, if (l.right < maxX) l.right + 1].any((x) =>
        toWater(x) < ArenaChecks.walkOffClearance + 10 && !ledges.any((o) => o != l && o.height < l.height && o.isOver(x)));

    // Paper walls, each outside one of the starts (never between the fighters).
    final walls = <Barrier>[];
    for (var i = count(theme.walls); i > 0; i--) {
      final left = r.nextBool();
      final springThere = springs.any((s) => left ? s.centreX < w / 2 : s.centreX > w / 2);
      final lo = left ? (springThere ? cornerSpring + 130 : 180.0) : p2 + 250;
      final hi = left ? p1 - 250 : w - (springThere ? cornerSpring + 130 : 180.0);
      if (hi <= lo) continue;
      final x = (lo + r.nextDouble() * (hi - lo)).roundToDouble();
      if (walls.any((o) => (o.centreX - x).abs() < 200) || toWater(x) < seaKeepOut) continue;
      if (seaPits.any((p) => (p.centreX - x).abs() < p.width / 2 + 100)) continue;
      walls.add(Barrier(centreX: x, width: ArenaLayout.wallWidth, height: ArenaLayout.wallHeight));
    }

    // Pits in the floor left over (clear of the starts, springs, walls, the screen and each other).
    final pits = <Pit>[...seaPits];
    double? freeSpot(double halfWidth, {double clearOfPits = 0, double startGap = ArenaChecks.startClearance + 10}) {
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
        cut(x, startGap);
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
      for (final s in sea) {
        cut((s.left + s.right) / 2, s.width / 2 + halfWidth + max(clearOfPits, seaKeepOut));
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
        pits.every((p) => (p.centreX - x).abs() >= p.width / 2 + pw / 2 + 160) &&
        toWater(x) >= pw / 2 + 160; // (room to land between it and the water)
    final wantedPits = count(theme.pits);
    for (var tries = 0; pits.length + 1 < wantedPits && tries < 80; tries++) {
      // From each start to the near edge of its pit, about the same for both; each pit outside its start
      // if there is room, otherwise between the starts (less than a third of the way, so it stays nearest to its own).
      // (The solid floor outside each start ends at the wall, or short of the water.)
      final solidLeft = sea.where((x) => x.right <= p1).fold(minX, (m, x) => max(m, x.right + 160));
      final solidRight = sea.where((x) => x.left >= p2).fold(maxX, (m, x) => min(m, x.left - 160));
      final leftRoom = p1 - solidLeft - pw - 40, rightRoom = solidRight - p2 - pw - 40, innerRoom = (p2 - p1) / 3 - pw / 2;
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

    // Over each stretch of water between two islands: a ferry (from the shore nearer the middle across to the
    // other side, just over the water), or a bridge ledge on the first row (the old gangplanks).
    final platforms = <MovingPlatform>[];
    for (final s in sea) {
      if (s.left <= 0 || s.right >= w || !theme.ferries) continue;
      final pw = between((MovingPlatform.minWidth, MovingPlatform.maxWidth));
      if (s.width < pw + 20) continue;
      final nearSide = (s.left + s.right) / 2 > w / 2 ? s.left + pw / 2 : s.right - pw / 2; // (starts by the middle)
      final farSide = (s.left + s.right) / 2 > w / 2 ? s.right - pw / 2 : s.left + pw / 2;
      final fh = between(ferryHeight);
      platforms.add(MovingPlatform(
          fromX: nearSide.roundToDouble(), fromHeight: fh, toX: farSide.roundToDouble(), toHeight: fh, width: pw, speed: between(theme.ferrySpeed)));
    }
    for (final s in sea) {
      if (heights.isEmpty || s.left <= 0 || s.right >= w || theme.ferries) continue;
      for (final overlap in [between(bridgeOverlap), bridgeOverlap.$1]) {
        final b = Ledge(centreX: ((s.left + s.right) / 2).roundToDouble(), width: (s.width + 2 * overlap).roundToDouble(), height: heights.first);
        if (fans.any((f) => ArenaChecks.cutsFan(f, b, floorY))) continue; // (the side fans' drawings) try a shorter one
        ledges.add(b);
        break;
      }
    }

    // Would walking off an end of [l] onto the floor land on a pit (or right by one)?
    bool endsOnPit(Ledge l) => pits.any((p) => [l.left - 1, l.right + 1]
        .any((x) => x > p.left - ArenaChecks.walkOffClearance - 10 && x < p.right + ArenaChecks.walkOffClearance + 10));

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
        final spot = freeSpot(updraftSpotHalf, clearOfPits: 60, startGap: updraftFromStart); // (the wind stays out of the starts)
        if (spot != null && !shafts.any((s) => (s.$1 - spot).abs() < 300)) {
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
      if (endsInSea(target) || endsOnPit(target)) continue;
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
      for (var tries = 0; row.length < wanted && tries < (sea.isEmpty ? 90 : 160); tries++) { // (more tries by the water: more are refused)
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
        // (Walking off an end onto the floor must not land on a pit, nor in the sea or right at its edge: keep both ends clear.)
        final endOnPit = endsOnPit(l) || endsInSea(l);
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

    // Lifts: each beside the end of a ledge (an updraft's, for the Temple), rising to it from near the floor.
    // Its whole path clear of other ledges, the starts, walls, winds, fans, pits and the water.
    bool liftFits(MovingPlatform p, Ledge target) {
      final lo = p.leftmost, hi = p.rightmost;
      if (lo < 0 || hi > w) return false;
      // (It passes through ledges on the way; only where it stops must be clear, so getting on and off is plain.)
      if (ledges.any((l) =>
          l != target && l.right > lo - 20 && l.left < hi + 20 && [p.lowest, p.highest].any((h) => (l.height - h).abs() < liftStopClear))) {
        return false;
      }
      if ([p1, p2].any((x) => x > lo - ArenaChecks.platformFromStart - 20 && x < hi + ArenaChecks.platformFromStart + 20)) return false;
      if ([...walls, ...barriers].any((b) => b.right > lo - Fighter.bodyWidth - 20 && b.left < hi + Fighter.bodyWidth + 20)) return false;
      if (fans.any((f) => f.isUp && (f.x - (lo + hi) / 2).abs() < Fan.verticalWidth / 2 + p.width / 2 + Fighter.bodyWidth + 20)) return false;
      final path = Rect.fromLTRB(lo, floorY - p.highest, hi, floorY - p.lowest + ArenaChecks.ledgeDrawnThickness);
      if (fans.any((f) => f.drawnOver(path, floorY))) return false;
      // (Off either side of its bottom stop, and from the floor under it, never by a pit or the water.)
      if (pits.any((q) => q.right > lo - liftFloorClear && q.left < hi + liftFloorClear)) return false;
      if (springs.any((q) => q.centreX > lo - 60 && q.centreX < hi + 60)) return false;
      return platforms.every((o) => o.rightmost < lo - 60 || o.leftmost > hi + 60);
    }
    // (The Temple: beside its updrafts' ledges first; then, like the others, beside any ledge above the first row.)
    final targets = [
      if (theme.liftsBesideUpdrafts)
        for (final s in shafts) ...ledges.where((l) => l.height == s.$2 && l.isOver(s.$1)),
      ...([...ledges.where((l) => l.height >= heights.first + 100)]..shuffle(r)),
    ];
    for (var i = count(theme.lifts), k = 0; i > 0 && k < targets.length; k++) {
      final target = targets[k];
      final pw = between((MovingPlatform.minWidth, MovingPlatform.maxWidth));
      final tries = [for (final g in [between(liftGap), liftGap.$2 + 60]) for (final left in r.nextBool() ? [true, false] : [false, true]) (g, left)];
      for (final (gap, leftSide) in tries) {
        final x = (leftSide ? target.left - gap - pw / 2 : target.right + gap + pw / 2).roundToDouble();
        final lift = MovingPlatform(
            fromX: x, fromHeight: between(liftBottom), toX: x, toHeight: target.height, width: pw, speed: between((MovingPlatform.minSpeed, MovingPlatform.maxSpeed)));
        if (!liftFits(lift, target)) continue;
        platforms.add(lift);
        i--;
        break;
      }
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
        sea: sea,
        lava: theme.lava,
        platforms: platforms,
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
      ..writeln('    sea: [${[for (final x in l.sea) 'Sea(fromX: ${_n(x.fromX)}, toX: ${_n(x.toX)})'].join(', ')}],')
      ..writeln('    lava: ${l.lava},')
      ..writeln('    platforms: [${[
        for (final x in l.platforms)
          'MovingPlatform(fromX: ${_n(x.fromX)}, fromHeight: ${_n(x.fromHeight)}, toX: ${_n(x.toX)}, toHeight: ${_n(x.toHeight)}, width: ${_n(x.width)}, speed: ${_n(x.speed)})'
      ].join(', ')}],')
      ..writeln('    ledges: [')
      ..writeAll([for (final x in l.ledges) '      Ledge(centreX: ${_n(x.centreX)}, width: ${_n(x.width)}, height: ${_n(x.height)}),\n'])
      ..writeln('    ],')
      ..writeln('  ),')
      ..write(')');
    return b.toString();
  }
}
