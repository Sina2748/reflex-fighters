import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import 'arena.dart';
import 'arena_playtest.dart';
import 'arenas.dart';
import 'controls.dart';
import 'cpu.dart';
import 'fighter.dart';
import 'follow_camera.dart';
import 'hazards.dart';
import 'ledge_graph.dart';

/// The safety checks every arena must pass (the arena builder shows them as
/// warnings while you build, and the tests run them on every arena in [Arenas.all]).
/// [problems] says what is wrong, in words; an empty list means it's fine.
/// The slower checks with whole matches (the CPU crossing the world, demo
/// matches) live in the tests.
class ArenaChecks {
  // --- Tuning numbers ---
  static const double startClearance = 200; // the starts are at least this far from every pit and spring
  static const double walkOffClearance = 30; // walking off a ledge end lands at least this far from where you'd fall in a pit
  // (the pit's or the water's edge plus Fighter.edgeGrip: the feet hold that far past it, Task 8.2)
  static const double _deadly = walkOffClearance - Fighter.edgeGrip;
  // (Task 10.11: a pit is a KO with a foot on its tacks, Fighter.footReach from the middle and no grip: the same slack
  // past that.)
  static const double _pitDeadly = Fighter.footReach + _deadly;

  /// Arenas whose walk-off landings may come closer to a pit than the usual slack, as long as both feet stay off its
  /// tacks (agreed, Task 10.11): Paper Temple's two right-hand ledge ends land with the front foot 6-9 px short of the
  /// pit at x 2060.
  static const tightPitLandings = {'temple'};
  static const double jumpTime = 4; // a real fighter (the CPU) must make each jump in this long...
  static const double springTime = 5; // ...and each spring or updraft move in this long

  // --- Layout rules (the arena builder warns about these; The Desk was made before them) ---
  static const double ledgeDrawnThickness = 19; // a ledge is drawn this thick under its top (5 cream top + 14 face)
  static const double minLedgeWidth = 180; // every ledge at least this wide
  static const double minGap = 140; // a gap in a row (or next to a wall or the world's edge) is 0 or at least this
  static const double sameRow = 60; // ledges this close in height count as one row
  static const double bigBreak = 500; // a gap this wide in a row is a big break (no jump crosses it)

  // --- Fairness checks (an arena needn't be mirrored, but both sides should play alike) ---
  static const double minStartGap = 600; // the fighters start at least this far apart
  static const int routeSlack = 1; // from each start, the moves to reach the other fighter differ by at most this...
  static const double dangerSlack = 0.25; // ...and the distance to the nearest pit by at most this share
  static const int winMatches = 40; // the win check plays this many demo matches...
  static const double winLow = 0.35; // ...and each side must win between this share of rounds...
  static const double winHigh = 0.65; // ...and this
  static const double shortestRound = 5; // rounds should last this long on average (seconds)...
  static const double longestRound = 12; // ...up to this

  /// A gap between [aLeft]-[aRight] and [bLeft]-[bRight] that is too small:
  /// they overlap, or are between 0 and [minGap] apart. (Touching is fine.)
  static bool badGap(double aLeft, double aRight, double bLeft, double bRight) {
    final gap = max(aLeft - bRight, bLeft - aRight);
    return gap < 0 || (gap > 0 && gap < minGap);
  }

  /// The layout rules an arena should keep (see the numbers above):
  /// ledges wide enough, gaps in a row (and to walls and the world's edges)
  /// either none or wide, and every big break crossable another way.
  /// No ledge, wall, screen or spring may cut through a fan's drawing
  /// ([Fan.body]; not its wind). The ledge a fan stands on or hangs from is
  /// fine: its base touches it.
  /// Does ledge [l] cut through [f]'s drawing? (Not the ledge it stands on or hangs from.)
  /// Everything standing up from the floor: screens, walls (any material), spike walls and tree trunks.
  static List<Barrier> upright(ArenaLayout world) =>
      [...world.walls, ...world.barriers, ...world.spikeWalls, for (final t in world.trees) t.trunk];

  static bool cutsFan(Fan f, Ledge l, double floorY) {
    if (f.height > 0 && (l.height - f.height).abs() < 1 && l.isOver(f.x)) return false;
    return f.drawnOver(Rect.fromLTRB(l.left, floorY - l.height, l.right, floorY - l.height + ledgeDrawnThickness), floorY);
  }

  static List<String> fanOverlaps(Arena arena) {
    final world = arena.layout, floorY = arena.floorY, out = <String>[];
    for (final f in world.fans) {
      for (final l in world.ledges) {
        if (cutsFan(f, l, floorY)) out.add('the ledge at x ${l.centreX} h ${l.height} cuts through the fan at x ${f.x}');
      }
      for (final b in upright(world)) {
        if (f.drawnOver(Rect.fromLTRB(b.left, floorY - b.height, b.right, floorY), floorY)) {
          out.add('the wall at ${b.centreX} cuts through the fan at x ${f.x}');
        }
      }
      for (final s in world.springs) {
        if (f.drawnOver(Rect.fromLTRB(s.left, floorY - Spring.height - 5, s.right, floorY), floorY)) {
          out.add('the spring at ${s.centreX} is drawn inside the fan at x ${f.x}');
        }
      }
    }
    return out;
  }

  static List<String> layoutRules(Arena arena) {
    final world = arena.layout, ledges = world.ledges;
    final graph = LedgeGraph(world);
    final out = <String>[];
    final treeLedges = world.treeLedges;
    for (final l in ledges) {
      if (treeLedges.contains(l)) continue; // (a tree's branches and top are fixed, and touch its trunk)
      if (l.width < minLedgeWidth - 1e-6) out.add('the ledge at x ${l.centreX} h ${l.height} is only ${l.width} wide');
      if (l.left > 0 && l.left < minGap) out.add('a ${l.left} px gap between the left wall and the ledge at x ${l.centreX}');
      if (l.right < arena.width && arena.width - l.right < minGap) {
        out.add('a ${arena.width - l.right} px gap between the ledge at x ${l.centreX} and the right wall');
      }
      for (final b in upright(world)) {
        // (Only a wall standing up beside the ledge: a short screen under a step ledge is fine; a wall standing on it is fine too.)
        if ((b.baseHeight - l.height).abs() < 0.5 && l.isOver(b.centreX)) continue;
        if (b.topHeight >= l.height && badGap(l.left, l.right, b.left, b.right)) {
          out.add('the ledge at x ${l.centreX} h ${l.height} is too close to the wall at ${b.centreX}');
        }
      }
    }
    out.addAll(fanOverlaps(arena));
    for (final p in world.platforms) {
      if (p.width < MovingPlatform.minWidth - 1e-6 || p.width > MovingPlatform.maxWidth + 1e-6) out.add('a platform is ${p.width} wide');
      if (p.speed < MovingPlatform.minSpeed - 1e-6 || p.speed > MovingPlatform.maxSpeed + 1e-6) out.add('a platform moves at ${p.speed} px/s');
      for (final f in world.fans) {
        final path = Rect.fromLTRB(p.leftmost, arena.floorY - p.highest, p.rightmost, arena.floorY - p.lowest + ledgeDrawnThickness);
        if (f.drawnOver(path, arena.floorY)) out.add('a platform passes through the fan at x ${f.x}');
      }
    }
    for (var i = 0; i < ledges.length; i++) {
      for (var j = i + 1; j < ledges.length; j++) {
        final a = ledges[i], b = ledges[j];
        if ((a.height - b.height).abs() >= sameRow) continue;
        final gap = max(a.left - b.right, b.left - a.right);
        if (gap < 0) out.add('the ledges at x ${a.centreX} and ${b.centreX} overlap on one row');
        if (gap > 0 && gap < minGap) out.add('a ${gap.round()} px gap between the ledges at x ${a.centreX} and ${b.centreX}');
        if (gap >= bigBreak && (graph.route(a, b) == null || graph.route(b, a) == null)) {
          out.add('the big break between the ledges at x ${a.centreX} and ${b.centreX} has no way round');
        }
      }
    }
    return out;
  }

  /// The quick fairness checks for a layout that isn't mirrored: the starts
  /// far enough apart, about as many moves from each start to the other
  /// fighter, and about as far from each start to the nearest pit.
  static List<String> fairness(Arena arena) {
    final world = arena.layout;
    final out = <String>[];
    if (arena.p2StartX - arena.p1StartX < minStartGap) out.add('the starts are only ${arena.p2StartX - arena.p1StartX} px apart');
    final there = movesBetween(arena, arena.p1StartX, arena.p2StartX), back = movesBetween(arena, arena.p2StartX, arena.p1StartX);
    if (there == null || back == null) {
      out.add('one fighter cannot reach the other');
    } else if ((there - back).abs() > routeSlack) {
      out.add('reaching the other fighter takes $there moves from the left and $back from the right');
    }
    if (world.pits.isNotEmpty || world.sea.isNotEmpty || world.spikeWalls.isNotEmpty) {
      // (The sea counts like a pit: the nearest edge of either.)
      double nearest(double x) => [
            for (final p in world.pits) max(0.0, (p.centreX - x).abs() - p.width / 2),
            for (final w in world.sea) x < w.left ? w.left - x : (x > w.right ? x - w.right : 0.0),
            for (final w in world.spikeWalls) max(0.0, (w.centreX - x).abs() - w.width / 2),
          ].reduce(min);
      final l = nearest(arena.p1StartX), r = nearest(arena.p2StartX);
      if ((l - r).abs() > dangerSlack * max(l, r)) {
        out.add('the nearest pit, sea or spike wall is ${l.round()} px from the left start and ${r.round()} px from the right');
      }
    }
    return out;
  }

  /// The fewest moves (jumps, walk-offs, springs, updrafts) to get from the
  /// floor at [from] to the floor at [to]: walking along the floor is free,
  /// but a cement or spike wall splits it (paper and brick walls are broken
  /// on the way), so getting past one means going over it by the ledges or a
  /// spring. Null if there is no way.
  static int? movesBetween(Arena arena, double from, double to) {
    final world = arena.layout;
    final graph = LedgeGraph(world);
    final wallXs = [for (final w in world.floorDividers) w.centreX]..sort(); // (cement and spike walls: paper and brick get broken on the way)
    // Which stretch of floor x is on: between walls, and with sea, on which island.
    int island(double x) {
      final i = graph.islandAt(x);
      return i == null ? 0 : graph.islands.indexOf(i);
    }
    int segment(double x) => wallXs.where((w) => w < x).length + 1000 * island(x);
    Ledge? islandOf(int level) => graph.islands.isEmpty ? null : graph.islands[level ~/ 1000];
    final goal = segment(to);
    // Levels: a stretch of floor (an int) or a ledge.
    final seen = <Object>{segment(from)};
    var frontier = <Object>[segment(from)];
    for (var moves = 0; frontier.isNotEmpty; moves++) {
      if (frontier.contains(goal)) return moves;
      final next = <Object>[];
      void reach(Object level) {
        if (seen.add(level)) next.add(level);
      }

      for (final level in frontier) {
        if (level is int) {
          bool onStretch(double x) => segment(x) == level;
          for (final l in world.ledges) {
            final overStretch = onStretch(l.left) || onStretch(l.right) || onStretch(l.centreX);
            if (overStretch && graph.canJump(islandOf(level), l)) reach(l);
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
              if (graph.canUpdraft(f, islandOf(level), l)) reach(l);
            }
          }
          for (final p in world.platforms) {
            for (final m in graph.ridesFrom(islandOf(level), p)) {
              final stop = p.ledgeAt(m.boardAtEnd);
              if (!onStretch(stop.centreX.clamp(world.minX, world.maxX))) continue; // (got on from this stretch)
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
    return null;
  }

  /// The slow fairness check, for kept arenas: in [winMatches] demo matches
  /// (CPU vs CPU at the same level), each side must win between [winLow] and [winHigh] of the rounds.
  static List<String> winProblems(Arena arena, {int matches = winMatches}) {
    final stats = playtest(arena, matches: matches);
    final (left, right) = stats.winSplit;
    return left < winLow || left > winHigh
        ? ['the left side wins ${(100 * left).round()}% of rounds and the right ${(100 * right).round()}%']
        : [];
  }

  /// What's off about how [stats] went: a side winning outside [winLow]-[winHigh]
  /// of the rounds, or an average round outside [shortestRound]-[longestRound] s.
  static List<String> playProblems(ArenaPlaytest stats) {
    final (left, right) = stats.winSplit;
    final avg = stats.rounds == 0 ? 0.0 : stats.averageRound;
    return [
      if (left < winLow || left > winHigh) 'left/right wins ${(100 * left).round()}/${(100 * right).round()}% (want ${(100 * winLow).round()}-${(100 * winHigh).round()}%)',
      if (avg < shortestRound || avg > longestRound) 'average round ${avg.toStringAsFixed(1)} s (want ${shortestRound.round()}-${longestRound.round()} s)',
    ];
  }

  /// The sea's rules (nothing for an arena without sea): every solid stretch
  /// of floor at least [Sea.minIsland] wide; the starts on solid floor at
  /// least [Sea.startClearance] from the water; no ledge end you can walk off
  /// that drops straight into the sea (and none landing within
  /// [walkOffClearance] of the water's edge); and every island and ledge
  /// reachable from both starts without touching the water.
  static List<String> seaProblems(Arena arena, [LedgeGraph? g]) {
    final world = arena.layout;
    if (world.sea.isEmpty) return const [];
    final graph = g ?? LedgeGraph(world);
    final out = <String>[];
    for (final i in graph.islands) {
      if (i.width < Sea.minIsland - 1e-6) out.add('the solid floor from ${i.left} to ${i.right} is only ${i.width} wide');
    }
    for (final x in [arena.p1StartX, arena.p2StartX]) {
      for (final w in world.sea) {
        final d = x < w.left ? w.left - x : (x > w.right ? x - w.right : -1.0);
        if (d < Sea.startClearance) out.add('start $x is ${d < 0 ? 'in' : 'only ${d.round()} px from'} the sea at ${w.left}-${w.right}');
      }
    }
    for (final l in world.ledges) {
      for (final left in [true, false]) {
        final x = LedgeGraph.walkOffX(l, left: left); // (where the drop starts: past the grip and the coyote time)
        final wallInTheWay = left ? l.left <= world.minX : l.right >= world.maxX;
        if (wallInTheWay) continue;
        if (graph.walkOffIntoSea(l, left: left)) {
          out.add('walking off the ${left ? 'left' : 'right'} end of x ${l.centreX} h ${l.height} drops into the sea');
        } else if (graph.isFloor(graph.landingAfterWalkOff(l, left: left)) &&
            world.sea.any((w) => x > w.left - _deadly && x < w.right + _deadly)) {
          out.add('walking off the ${left ? 'left' : 'right'} end of x ${l.centreX} h ${l.height} lands right at the water');
        }
      }
    }
    // Everything solid, reached from each start's island by the moves the graph knows (they never touch the water).
    final everything = <Ledge>{...graph.islands, ...world.ledges};
    for (final x in [arena.p1StartX, arena.p2StartX]) {
      final start = graph.islandAt(x);
      if (start == null) continue; // (in the sea: said above)
      final seen = <Ledge?>{start};
      final queue = [start];
      while (queue.isNotEmpty) {
        final at = queue.removeLast();
        for (final m in graph.movesFrom(at)) {
          if (m.to != null && seen.add(m.to)) queue.add(m.to!);
        }
      }
      for (final l in everything.where((l) => !seen.contains(l))) {
        out.add('from start $x there is no way to ${l.height == 0 ? 'the island at ${l.left}-${l.right}' : 'the ledge at x ${l.centreX} h ${l.height}'}');
      }
    }
    return out;
  }

  // --- Moving platforms ---
  static const double platformLowest = 40; // a lift or ferry never comes lower than this (a rider never touches the floor, the sea or a pit)
  static const double platformFromStart = 100; // its whole path stays this far (sideways) from each start
  static const double rideTime = 8; // a ride must be done within one trip there and back plus this long

  /// The moving platforms' rules: low enough to board and high enough never
  /// to carry a rider into the floor's hazards ([platformLowest]); under the
  /// ceiling; its whole path clear of the starts; never pushing a rider into
  /// a wall or barrier (no squashing, no sliding off into trouble); clear of
  /// updrafts' wind; getting off at either end never lands right by a pit; and some ride on it goes somewhere.
  static List<String> platformProblems(Arena arena) {
    final world = arena.layout, out = <String>[];
    final graph = LedgeGraph(world);
    final levels = <Ledge?>[...(graph.islands.isEmpty ? const <Ledge?>[null] : graph.islands), ...world.ledges];
    for (final p in world.platforms) {
      final name = '${p.isLift ? 'lift' : 'ferry'} at x ${p.fromX} h ${p.fromHeight}';
      if (levels.every((l) => graph.ridesFrom(l, p).isEmpty)) out.add('nobody can ride the $name anywhere');
      if (p.lowest < platformLowest) out.add('the $name comes down to ${p.lowest} above the floor');
      if (p.highest + Fighter.bodyHeight > world.ceiling) out.add('the $name goes too close to the top');
      if (p.leftmost < -1 || p.rightmost > arena.width + 1) out.add('the $name goes through the side of the world');
      for (final x in [arena.p1StartX, arena.p2StartX]) {
        if (x > p.leftmost - platformFromStart && x < p.rightmost + platformFromStart) out.add('the $name passes over the start at $x');
      }
      for (final b in upright(world)) {
        if (b.height > p.lowest && b.right > p.leftmost - Fighter.bodyWidth && b.left < p.rightmost + Fighter.bodyWidth) {
          out.add('the $name runs into the wall at ${b.centreX}');
        }
      }
      for (final f in world.fans.where((f) => f.isUp)) {
        final zone = f.zone(arena.floorY).inflate(Fighter.bodyWidth / 2);
        final path = Rect.fromLTRB(p.leftmost, arena.floorY - p.highest - Fighter.bodyHeight, p.rightmost, arena.floorY - p.lowest);
        if (zone.overlaps(path)) out.add('the $name goes through the updraft at ${f.x}');
      }
      for (final atEnd in [false, true]) {
        final stop = p.ledgeAt(atEnd);
        for (final x in [LedgeGraph.walkOffX(stop, left: true), LedgeGraph.walkOffX(stop, left: false)]) {
          final below = world.ledges.any((l) => l.height < stop.height && l.isOver(x));
          if (below) continue;
          for (final pit in world.pits) {
            if (x > pit.left - _pitDeadly && x < pit.right + _pitDeadly) {
              out.add('getting off the $name at its ${atEnd ? 'far end' : 'start'} lands by the pit at ${pit.centreX}');
            }
          }
        }
      }
    }
    return out;
  }

  static const _cpu = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 1);

  /// Everything wrong with [arena] ([simulate]: also make every jump and
  /// spring move with a real fighter, the slow part).
  static List<String> problems(Arena arena, {bool simulate = true}) {
    final world = arena.layout;
    final graph = LedgeGraph(world); // (a fresh graph: not kept in LedgeGraph's cache)
    final out = <String>[];

    // The recipe itself.
    if (world.width != arena.width) out.add('the layout is ${world.width} wide, the world ${arena.width}');
    if (world.ceiling != arena.floorY) out.add('the ceiling is not the top of the world');
    final cam = FollowCamera(worldWidth: arena.width, worldHeight: arena.height);
    if (cam.lowestZoom * arena.width > FollowCamera.viewWidth + 1e-6 ||
        cam.lowestZoom * arena.height > FollowCamera.viewHeight + 1e-6) {
      out.add('the world does not fit on screen zoomed right out');
    }

    // Every ledge can be reached from the floor and left again (with sea: from an island, and back down to one).
    final floors = graph.islands.isEmpty ? const <Ledge?>[null] : graph.islands;
    for (final l in world.ledges) {
      if (l.left < -1 || l.right > arena.width + 1) out.add('ledge at x ${l.centreX} pokes through the side of the world');
      if (l.height + Fighter.bodyHeight > world.ceiling) out.add('ledge at x ${l.centreX} is too close to the top');
      if (floors.every((f) => graph.route(f, l) == null)) out.add('no way up to the ledge at x ${l.centreX}, ${l.height} high');
      if (floors.every((f) => graph.route(l, f) == null)) out.add('no way down from the ledge at x ${l.centreX}');
    }
    out.addAll(seaProblems(arena, graph));
    out.addAll(platformProblems(arena));

    // Walking off a ledge end never lands on a pit.
    for (final l in world.ledges) {
      for (final left in [true, false]) {
        if (!graph.canWalkOff(l, left: left) || !graph.isFloor(graph.landingAfterWalkOff(l, left: left))) continue;
        final x = LedgeGraph.walkOffX(l, left: left);
        final margin = tightPitLandings.contains(arena.id) ? Fighter.footReach : _pitDeadly; // (feet off it, no slack)
        for (final p in world.pits) {
          if (x > p.left - margin && x < p.right + margin) {
            out.add('walking off the ${left ? 'left' : 'right'} end of x ${l.centreX} lands on the pit at ${p.centreX}');
          }
        }
      }
    }

    // The starts.
    for (final x in [arena.p1StartX, arena.p2StartX]) {
      if (x < world.minX || x > world.maxX) out.add('start $x is outside the world');
      for (final p in world.pits) {
        if ((p.centreX - x).abs() < startClearance) out.add('start $x is near the pit at ${p.centreX}');
      }
      for (final s in world.springs) {
        if ((s.centreX - x).abs() < startClearance) out.add('start $x is near the spring at ${s.centreX}');
      }
      for (final b in upright(world)) {
        if (x > b.left - Fighter.bodyWidth / 2 && x < b.right + Fighter.bodyWidth / 2) out.add('start $x is in a wall');
      }
    }
    if (arena.p1StartX >= arena.p2StartX) out.add('player 1 does not start on the left');

    // The shortest way from one start to the other needs no spring or jetpack:
    // nothing between them too tall to jump, and no breakable wall.
    for (final b in world.barriers) {
      if (b.right > arena.p1StartX && b.left < arena.p2StartX && b.height >= LedgeGraph.climbHeight) {
        out.add('the barrier at ${b.centreX} between the starts is too tall to jump');
      }
    }
    for (final w in world.walls) {
      if (w.reachesDownTo(0) && w.right > arena.p1StartX && w.left < arena.p2StartX) out.add('a ${w.material.name} wall stands between the starts at ${w.centreX}');
    }
    for (final w in world.spikeWalls) {
      if (w.reachesDownTo(0) && w.right > arena.p1StartX && w.left < arena.p2StartX) out.add('a spike wall stands between the starts at ${w.centreX}');
    }

    // Hazards don't sit on each other.
    for (final p in world.pits) {
      for (final s in world.springs) {
        if ((p.centreX - s.centreX).abs() < startClearance) out.add('the pit at ${p.centreX} is near the spring at ${s.centreX}');
      }
      for (final w in world.walls) {
        if (w.right > p.left - 40 && w.left < p.right + 40) out.add('the pit at ${p.centreX} touches the wall at ${w.centreX}');
      }
      for (final q in world.pits) {
        if (q != p && (q.centreX - p.centreX).abs() < (p.width + q.width) / 2 + 150) {
          out.add('the pits at ${p.centreX} and ${q.centreX} are too close to land between');
        }
      }
    }

    // Updrafts: nothing to stand on inside one's wind (you'd be lifted off it), and none at a start.
    for (final f in world.fans.where((f) => f.isUp)) {
      final zone = f.zone(arena.floorY);
      for (final l in world.ledges) {
        final top = arena.floorY - l.height;
        if (l.right > zone.left - Fighter.bodyWidth / 2 && l.left < zone.right + Fighter.bodyWidth / 2 && top > zone.top && top < zone.bottom - 1) {
          out.add('the ledge at x ${l.centreX} h ${l.height} is inside the updraft at ${f.x}');
        }
      }
      for (final x in [arena.p1StartX, arena.p2StartX]) {
        if ((x - f.x).abs() < Fan.verticalWidth / 2 + Fighter.bodyWidth) out.add('start $x is in the updraft at ${f.x}');
      }
    }

    if (simulate && out.isEmpty) out.addAll(_movesThatFail(arena, graph));
    return out;
  }

  /// Every jump and spring move the graph allows, made by a real fighter (the
  /// CPU's route finding), and walking off every ledge end landing where the
  /// graph says (not a few pixels from the end of a ledge below, where it
  /// would depend on how you walked off).
  static List<String> _movesThatFail(Arena arena, LedgeGraph graph) {
    final world = arena.layout;
    // (The graph's own ledges: a ledge with a raised cement or spike wall on it is split into the stretches either side
    // (Task 11.0: playing the whole ledge started a fighter on the wall itself).)
    final ledges = graph.arena.ledges;
    final out = <String>[];
    for (final l in ledges) {
      for (final left in [true, false]) {
        if (!graph.canWalkOff(l, left: left)) continue;
        final on = _walkOff(arena, l, left: left);
        final landed = graph.levelAt(on, LedgeGraph.walkOffX(l, left: left));
        final expected = graph.landingAfterWalkOff(l, left: left);
        if (on is PlatformLedge && graph.isFloor(expected)) continue; // (caught by a lift or ferry passing below: it moves on)
        if (landed != expected) {
          out.add('walking off the ${left ? 'left' : 'right'} end of x ${l.centreX} h ${l.height} lands somewhere else than the graph says');
        }
      }
    }
    final floors = graph.islands.isEmpty ? const <Ledge?>[null] : graph.islands;
    for (final from in <Ledge?>[...floors, ...ledges]) {
      for (final to in ledges) {
        if (!graph.canJump(from, to)) continue;
        var x = graph.isFloor(from) ? (to.centreX + 300).clamp(world.minX, world.maxX) : from!.centreX;
        if (from != null && graph.isFloor(from)) {
          x = x.clamp(from.left + LedgeGraph.islandEdgeKeep, from.right - LedgeGraph.islandEdgeKeep); // (on its island)
        }
        if (!_travel(arena, graph, x, from, to, jumpTime)) {
          out.add('the jump from ${from == null ? 'the floor' : 'x ${from.centreX} h ${from.height}'} to x ${to.centreX} h ${to.height} fails');
        }
      }
    }
    for (final s in world.springs) {
      if (s.raised) continue; // (only floor springs are played through here)
      for (final to in ledges) {
        if (!graph.canSpring(s, to)) continue;
        var x = s.centreX + (s.centreX < arena.width / 2 ? 100 : -100);
        final island = graph.islandAt(s.centreX);
        if (island != null) x = x.clamp(island.left + LedgeGraph.islandEdgeKeep, island.right - LedgeGraph.islandEdgeKeep);
        if (!_travel(arena, graph, x, island, to, springTime, springs: true)) {
          out.add('the spring at ${s.centreX} to x ${to.centreX} h ${to.height} fails');
        }
      }
    }
    for (final f in world.fans) {
      for (final from in <Ledge?>[...floors, ...ledges]) {
        for (final to in ledges) {
          if (!graph.canUpdraft(f, from, to)) continue;
          // From a step or two beside the fan on what it stands on.
          var x = f.x + (f.x < arena.width / 2 ? 1 : -1) * (Fan.verticalWidth / 2 + 80);
          if (from != null) {
            final keep = graph.isFloor(from) ? LedgeGraph.islandEdgeKeep : 10.0;
            x = x.clamp(from.left + keep, from.right - keep);
          }
          if (!_travel(arena, graph, x, from, to, springTime)) out.add('riding the updraft at ${f.x} to x ${to.centreX} h ${to.height} fails');
        }
      }
    }
    out.addAll(_ridesThatFail(arena, graph));
    return out;
  }

  /// Every ride the graph allows, made by a real fighter (the CPU): from the
  /// level it gets on from, near where it boards, to where it gets off.
  static List<String> _ridesThatFail(Arena arena, LedgeGraph graph) {
    final world = arena.layout, out = <String>[];
    final floors = graph.islands.isEmpty ? const <Ledge?>[null] : graph.islands;
    for (final from in <Ledge?>[...floors, ...graph.arena.ledges]) { // (the graph's ledges: split at raised walls)
      for (final p in world.platforms) {
        for (final m in graph.ridesFrom(from, p)) {
          final stop = p.ledgeAt(m.boardAtEnd);
          var x = graph.aimOnto(from, stop) ?? stop.centreX;
          x = graph.isFloor(from) ? x + (x < arena.width / 2 ? 150 : -150) : from!.centreX; // (a few steps away)
          x = x.clamp(world.minX, world.maxX).toDouble();
          if (from != null) {
            final keep = graph.isFloor(from) ? LedgeGraph.islandEdgeKeep : 10.0;
            x = x.clamp(from.left + keep, from.right - keep).toDouble();
          }
          if (!_travel(arena, graph, x, from, m.to, p.cycleTime + rideTime, springs: true, ride: m)) {
            out.add('riding the ${p.isLift ? 'lift' : 'ferry'} at x ${p.fromX} from ${from == null ? 'the floor' : 'x ${from.centreX} h ${from.height}'} '
                'to ${m.to == null ? 'the floor' : 'x ${m.to!.centreX} h ${m.to!.height}'} fails');
          }
        }
      }
    }
    return out;
  }

  /// Where a fighter lands after walking off [ledge]'s left (or right) end and dropping straight down (null: the floor).
  static Ledge? _walkOff(Arena arena, Ledge ledge, {required bool left}) {
    const dt = 1 / 60;
    final world = arena.layout;
    final hazards = Hazards(world)
      ..wallsOn = false
      ..springsOn = false
      ..pitsOn = false
      ..onlySteadyFans = true; // (an updraft under a ledge end catches you: that would be wrong)
    Fighter make(double at) => Fighter(
        color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(at, arena.floorY), arena: world)
      ..hazards = hazards;
    final me = make(ledge.centreX)..position.y = arena.floorY - ledge.height;
    final other = make(ledge.centreX < arena.width / 2 ? world.maxX : world.minX);
    me.input
      ..left = left
      ..right = !left;
    var wasAirborne = false;
    for (var t = 0.0; t < 3; t += dt) {
      me.step(dt, other);
      if (me.isAirborne || me.inCoyoteTime) {
        wasAirborne = true;
        me.input.left = me.input.right = false; // off the edge: let go and drop straight down
      } else if (wasAirborne) {
        break;
      }
    }
    return me.standingLedge;
  }

  /// Can the CPU get from [x] on [from] to [to] in [seconds]?
  static bool _travel(Arena arena, LedgeGraph graph, double x, Ledge? from, Ledge? to, double seconds,
      {bool springs = false, LevelMove? ride}) {
    const dt = 1 / 60;
    final world = arena.layout;
    final hazards = Hazards(world)
      ..wallsOn = false
      ..fansOn = true
      ..onlySteadyFans = true // (updrafts that blow all the time are part of the layout; fans that take turns aren't)
      ..pitsOn = false
      ..springsOn = springs;
    Fighter make(double at) => Fighter(
        color: const Color(0xFF000000),
        input: PlayerInput(),
        facingRight: true,
        startPosition: Vector2(at, arena.floorY),
        arena: world)
      ..hazards = hazards;
    final me = make(x);
    if (from != null) me.position.setValues(x, arena.floorY - from.height);
    final other = make(x < arena.width / 2 ? world.maxX : world.minX);
    final brain = CpuBrain(_cpu, random: Random(1))..onlyMove = ride; // (a ride: that one, not some other way)
    final targetX = to?.centreX ?? (ride == null ? x : graph.aimOnto(ride.platform!.ledgeAt(!ride.boardAtEnd), null) ?? x);
    bool there() => !me.isAirborne && me.standingLedge is! PlatformLedge && graph.levelAt(me.standingLedge, me.position.x) == to;
    // (The CPU finds its way by the arena's own ledges: for a stretch of one split by a raised wall, that ledge, aiming at
    // the stretch's middle; it works out the stretch itself.)
    final target = to == null || world.ledges.contains(to)
        ? to
        : world.ledges.firstWhere((l) => (l.height - to.height).abs() < 0.5 && l.left <= to.left + 0.5 && l.right >= to.right - 0.5, orElse: () => to);
    for (var t = 0.0; t < seconds; t += dt) {
      if (there() && (ride == null || brain.rodeOnce)) return true;
      brain.travel(me, targetX, target);
      hazards.update(dt);
      me.step(dt, other);
      if (me.state == FighterState.defeated) return false;
    }
    return false;
  }
}
