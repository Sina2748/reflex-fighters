import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'arena_checks.dart';
import 'arenas.dart';
import 'fighter.dart';
import 'pickup.dart';

/// A kind of place an arena can be (all folded from paper in the art later):
/// the rules a layout is made from, and placeholder colours. The generator
/// turns a theme and a seed into an [Arena] recipe. (The Desk is hand-made,
/// see [Arena.desk]; it has no theme here.)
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
    this.wallsPerHalf = 0,
    this.pitsPerHalf = (0, 0),
    this.pitWidth = 150,
    this.springs = false,
    this.fans = false,
    this.windScale = 1,
    this.centreScreen = true,
    required this.startGap,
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

  /// How many rows of ledges [arena] has (the paper screen's small step doesn't count).
  int rowsIn(Arena arena) => arena.layout.ledges.where((l) => l.height >= firstRow.$1).map((l) => l.height).toSet().length;

  /// Ledges in each row on one half (min, max; mirrored to the other half).
  final (int, int) ledgesPerRow;

  /// How wide each ledge is (min, max).
  final (double, double) ledgeWidth;

  /// Tall breakable paper walls on each half, between the start and the outer wall.
  final int wallsPerHalf;

  /// Spike pits on each half (min, max), and how wide.
  final (int, int) pitsPerHalf;
  final double pitWidth;

  /// A spring in each corner; a desk fan at each outer wall (blowing [windScale] times as hard).
  final bool springs;
  final bool fans;
  final double windScale;

  /// A short paper screen in the middle (with a small step ledge over it).
  final bool centreScreen;

  /// How far apart the fighters start, around the middle.
  final double startGap;

  /// Items that drop more (or less) here (see [Arena.itemWeights]).
  final Map<ItemKind, double> itemWeights;

  /// Placeholder colours until the art.
  final Color backgroundColour;
  final Color floorColour;

  /// Tight, dark, close-up fights: low rows of many short ledges, stone-block
  /// walls and spike traps, no fans. Darts and mines drop more.
  static const dungeon = ArenaTheme(
    id: 'dungeon',
    name: 'Paper Dungeon',
    width: 2000,
    height: 1350,
    firstRow: (110, 135),
    rowGap: (120, 145),
    topRow: 450,
    minRows: 3,
    ledgesPerRow: (2, 3),
    ledgeWidth: (110, 170),
    wallsPerHalf: 1,
    pitsPerHalf: (1, 2),
    startGap: 600,
    itemWeights: {ItemKind.darts: 2, ItemKind.mine: 2},
    backgroundColour: Color(0xFF211B2D), // grey-purple stone
    floorColour: Color(0xFF4A405C),
  );

  /// A tall climbing tower: many rows of ledges going far up, springs in the
  /// corners, few pits. The jetpack drops more.
  static const temple = ArenaTheme(
    id: 'temple',
    name: 'Paper Temple',
    width: 1800,
    height: 1800,
    firstRow: (120, 150),
    rowGap: (135, 160),
    topRow: 1150,
    minRows: 6,
    ledgesPerRow: (1, 2),
    ledgeWidth: (170, 240),
    pitsPerHalf: (0, 1),
    springs: true,
    startGap: 600,
    itemWeights: {ItemKind.jetpack: 2.5},
    backgroundColour: Color(0xFF0E2C28), // jade
    floorColour: Color(0xFF2F6B5D),
  );

  /// A wide, windy deck: few ledges (masts and crates), holes in the deck,
  /// a strong sea wind from the fans. Bombs drop more.
  static const ship = ArenaTheme(
    id: 'ship',
    name: 'Paper Ship',
    width: 2800,
    height: 1100,
    firstRow: (130, 150),
    rowGap: (140, 160),
    topRow: 460,
    minRows: 3,
    ledgesPerRow: (1, 2),
    ledgeWidth: (140, 220),
    pitsPerHalf: (1, 2),
    fans: true,
    windScale: 1.4,
    startGap: 800,
    itemWeights: {ItemKind.bomb: 2},
    backgroundColour: Color(0xFF0A2540), // sea blue
    floorColour: Color(0xFF2B5B79),
  );

  /// Dangerous and hot: the most lava pits (one or two on each side, no springs
  /// taking up the corners), and walls. The gas can drops more.
  static const volcano = ArenaTheme(
    id: 'volcano',
    name: 'Paper Volcano',
    width: 2400,
    height: 1350,
    firstRow: (130, 150),
    rowGap: (140, 160),
    topRow: 620,
    minRows: 4,
    ledgesPerRow: (1, 2),
    ledgeWidth: (180, 240),
    wallsPerHalf: 1,
    pitsPerHalf: (1, 2),
    pitWidth: 130,
    startGap: 600,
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
/// the same arena. Every layout is mirrored left to right (neither side has
/// an advantage); rows of ledges go up one jump at a time, each ledge near
/// one below it so it can be reached; then the hazards, kept clear of the
/// starts, the springs and where you land walking off a ledge. Each layout
/// must pass [ArenaChecks]; if one doesn't, the next seed is tried.
class ArenaGenerator {
  // --- Tuning numbers ---
  static const int maxTries = 200; // seeds tried before giving up
  static const double edgeMargin = 30; // as The Desk: half a body, so a body touches the wall
  static const double ledgeGap = 70; // ledges in one row keep at least this far apart
  static const double rowReach = 170; // a ledge stays within this (sideways, edge to edge) of one in the row below
  static const double wallClear = 140; // a low ledge stays this far (sideways) from a paper wall
  static const double cornerSpring = 120; // springs sit this far from the outer walls...
  static const double cornerFan = 40; // ...fans this far
  static const double middleClear = 150; // a pit keeps this far from the middle (so its mirror image doesn't touch it)

  /// The first seed from [seed] up whose layout passes [ArenaChecks] (the
  /// arena records which seed that was). Throws if none of [maxTries] do.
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

  /// Does [a] (built from [theme]) have enough rows and pass every [ArenaChecks] check?
  static bool passes(ArenaTheme theme, Arena a, {bool simulate = true}) =>
      theme.rowsIn(a) >= theme.minRows && ArenaChecks.problems(a, simulate: simulate).isEmpty;

  /// The layout for [seed], whether or not it passes the checks.
  static Arena build(ArenaTheme theme, int seed) {
    final r = Random(seed);
    final w = theme.width, half = w / 2;
    final floorY = theme.height - Arena.floorFromBottom;
    // (Everything is whole pixels, so a kept arena pasted as code is exactly the one generated.)
    double between((double, double) range) => (range.$1 + r.nextDouble() * (range.$2 - range.$1)).roundToDouble();
    int count((int, int) range) => range.$1 + r.nextInt(range.$2 - range.$1 + 1);
    double mirror(double x) => w - x;

    // Starts, springs, fans and the paper screen in the middle.
    final p1 = half - theme.startGap / 2, p2 = half + theme.startGap / 2;
    final springs = theme.springs ? [Spring(centreX: cornerSpring), Spring(centreX: mirror(cornerSpring))] : <Spring>[];
    final fans = theme.fans ? [Fan(x: cornerFan, blowsRight: true), Fan(x: mirror(cornerFan), blowsRight: false)] : <Fan>[];
    final barriers = theme.centreScreen ? [Barrier(centreX: half, width: 24, height: 80)] : <Barrier>[];
    final ledges = <Ledge>[if (theme.centreScreen) Ledge(centreX: half, width: 120, height: 120)];

    // Paper walls between each start and its outer wall (never between the fighters).
    final walls = <Barrier>[];
    final wallLo = (theme.springs ? cornerSpring + 130 : 200).toDouble(), wallHi = p1 - 250;
    for (var i = 0; i < theme.wallsPerHalf && wallHi > wallLo; i++) {
      final x = (wallLo + r.nextDouble() * (wallHi - wallLo)).roundToDouble();
      if (walls.any((o) => (o.centreX - x).abs() < 200)) continue;
      walls.add(Barrier(centreX: x, width: ArenaLayout.wallWidth, height: ArenaLayout.wallHeight));
    }

    final pw = theme.pitWidth;
    final pits = <Pit>[];
    final minX = edgeMargin;
    // Pits on the floor of the left half, in what is left after keeping clear of the starts, springs and walls.
    final wanted = count(theme.pitsPerHalf);
    for (var i = 0; i < wanted; i++) {
      var free = [(minX + pw / 2 + 20, half - middleClear - pw / 2)];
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
      for (final wl in walls) {
        cut(wl.centreX, wl.width / 2 + pw / 2 + 50);
      }
      for (final b in barriers) {
        cut(b.centreX, b.width / 2 + pw / 2 + 50);
      }
      for (final p in pits) {
        cut(p.centreX, pw + 160);
      }
      final total = free.fold(0.0, (sum, s) => sum + s.$2 - s.$1);
      if (total <= 0) break;
      var pick = r.nextDouble() * total;
      for (final (lo, hi) in free) {
        if (pick <= hi - lo) {
          pits.add(Pit(centreX: (lo + pick).roundToDouble().clamp(lo, hi), width: pw));
          break;
        }
        pick -= hi - lo;
      }
    }

    // Then rows of ledges on the left half, each ledge near one in the row below (or anywhere, for the first row).
    var rowHeight = between(theme.firstRow);
    var below = <Ledge>[];
    while (rowHeight <= min(theme.topRow, floorY - 300)) {
      final row = <Ledge>[];
      final n = count(theme.ledgesPerRow);
      for (var tries = 0; row.length < n && tries < 40; tries++) {
        final lw = between(theme.ledgeWidth);
        double x;
        if (below.isEmpty) {
          x = minX + lw / 2 + 10 + r.nextDouble() * (half - minX - lw - 30);
        } else {
          final from = below[r.nextInt(below.length)];
          final side = r.nextBool() ? 1 : -1;
          x = from.centreX + side * (from.width / 2 + lw / 2 + r.nextDouble() * rowReach - 60); // overlapping it, or beside it within reach
        }
        x = x.clamp(minX + lw / 2 + 10, half - lw / 2 - 10).roundToDouble();
        final l = Ledge(centreX: x, width: lw, height: rowHeight);
        final clash = [...row, ...ledges.where((o) => (o.height - rowHeight).abs() < 1)]
            .any((o) => l.left < o.right + ledgeGap && l.right > o.left - ledgeGap);
        final overWall = rowHeight < ArenaLayout.wallHeight + Fighter.bodyHeight &&
            walls.any((wl) => l.left < wl.right + wallClear && l.right > wl.left - wallClear);
        // (Walking off an end onto the floor must not land on a pit: keep both ends clear of them.)
        final endOnPit = pits.any((p) => [l.left - 1, l.right + 1]
            .any((x) => x > p.left - ArenaChecks.walkOffClearance - 10 && x < p.right + ArenaChecks.walkOffClearance + 10));
        if (!clash && !overWall && !endOnPit) row.add(l);
      }
      if (row.isEmpty) break; // nothing fits any more: the rows end here
      ledges.addAll(row);
      below = row;
      rowHeight += between(theme.rowGap);
    }

    // Mirror everything on the left half to the right (things in the middle stay single).
    List<T> both<T>(List<T> left, T Function(T) flip, double Function(T) centre) =>
        [...left, for (final o in left) if ((centre(o) - half).abs() > 1) flip(o)];
    final allLedges = both<Ledge>(
        ledges, (l) => Ledge(centreX: mirror(l.centreX), width: l.width, height: l.height), (l) => l.centreX);
    final allWalls = both<Barrier>(
        walls, (b) => Barrier(centreX: mirror(b.centreX), width: b.width, height: b.height), (b) => b.centreX);
    final allPits = both<Pit>(pits, (p) => Pit(centreX: mirror(p.centreX), width: p.width), (p) => p.centreX);
    allLedges.sort((a, b) => a.height != b.height ? a.height.compareTo(b.height) : a.centreX.compareTo(b.centreX));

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
        walls: allWalls,
        springs: springs,
        fans: fans,
        pits: allPits..sort((a, b) => a.centreX.compareTo(b.centreX)),
        ledges: allLedges,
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
      ..writeln('    fans: [${[for (final x in l.fans) 'Fan(x: ${_n(x.x)}, blowsRight: ${x.blowsRight})'].join(', ')}],')
      ..writeln('    pits: [${[for (final x in l.pits) 'Pit(centreX: ${_n(x.centreX)}, width: ${_n(x.width)})'].join(', ')}],')
      ..writeln('    ledges: [')
      ..writeAll([for (final x in l.ledges) '      Ledge(centreX: ${_n(x.centreX)}, width: ${_n(x.width)}, height: ${_n(x.height)}),\n'])
      ..writeln('    ],')
      ..writeln('  ),')
      ..write(')');
    return b.toString();
  }
}
