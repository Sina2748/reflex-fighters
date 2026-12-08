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

/// The safety checks every arena must pass (the generator runs them on each
/// layout it makes, and the tests run them on every arena in [Arenas.all]).
/// [problems] says what is wrong, in words; an empty list means it's fine.
/// The slower checks with whole matches (the CPU crossing the world, demo
/// matches) live in the tests.
class ArenaChecks {
  // --- Tuning numbers ---
  static const double startClearance = 200; // the starts are at least this far from every pit and spring
  static const double walkOffClearance = 30; // walking off a ledge end lands at least this far from a pit's edge
  static const double jumpTime = 4; // a real fighter (the CPU) must make each jump in this long...
  static const double springTime = 5; // ...and each spring or updraft move in this long

  // --- Layout rules for generated arenas (The Desk and the first kept arenas were made before them) ---
  static const double ledgeDrawnThickness = 19; // a ledge is drawn this thick under its top (5 cream top + 14 face)
  static const double minLedgeWidth = 180; // every ledge at least this wide
  static const double minGap = 140; // a gap in a row (or next to a wall or the world's edge) is 0 or at least this
  static const double sameRow = 60; // ledges this close in height count as one row
  static const double bigBreak = 500; // a gap this wide in a row is a big break (no jump crosses it)

  // --- Fairness checks for generated arenas (they aren't mirrored) ---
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

  /// The layout rules a generated arena must keep (see the numbers above):
  /// ledges wide enough, gaps in a row (and to walls and the world's edges)
  /// either none or wide, and every big break crossable another way.
  /// No ledge, wall, screen or spring may cut through a fan's drawing
  /// ([Fan.body]; not its wind). The ledge a fan stands on or hangs from is
  /// fine: its base touches it.
  /// Does ledge [l] cut through [f]'s drawing? (Not the ledge it stands on or hangs from.)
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
      for (final b in [...world.walls, ...world.barriers]) {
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
    for (final l in ledges) {
      if (l.width < minLedgeWidth - 1e-6) out.add('the ledge at x ${l.centreX} h ${l.height} is only ${l.width} wide');
      if (l.left > 0 && l.left < minGap) out.add('a ${l.left} px gap between the left wall and the ledge at x ${l.centreX}');
      if (l.right < arena.width && arena.width - l.right < minGap) {
        out.add('a ${arena.width - l.right} px gap between the ledge at x ${l.centreX} and the right wall');
      }
      for (final b in [...world.walls, ...world.barriers]) {
        // (Only a wall standing up beside the ledge: a short screen under a step ledge is fine.)
        if (b.height >= l.height && badGap(l.left, l.right, b.left, b.right)) {
          out.add('the ledge at x ${l.centreX} h ${l.height} is too close to the wall at ${b.centreX}');
        }
      }
    }
    out.addAll(fanOverlaps(arena));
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
    if (world.pits.isNotEmpty) {
      double nearest(double x) => world.pits.map((p) => max(0.0, (p.centreX - x).abs() - p.width / 2)).reduce(min);
      final l = nearest(arena.p1StartX), r = nearest(arena.p2StartX);
      if ((l - r).abs() > dangerSlack * max(l, r)) {
        out.add('the nearest pit is ${l.round()} px from the left start and ${r.round()} px from the right');
      }
    }
    return out;
  }

  /// The fewest moves (jumps, walk-offs, springs, updrafts) to get from the
  /// floor at [from] to the floor at [to]: walking along the floor is free,
  /// but a standing wall splits it, so getting past one means going over it
  /// by the ledges or a spring. Null if there is no way.
  static int? movesBetween(Arena arena, double from, double to) {
    final world = arena.layout;
    final graph = LedgeGraph(world);
    final wallXs = [for (final w in world.walls) w.centreX]..sort();
    int segment(double x) => wallXs.where((w) => w < x).length; // which stretch of floor (between walls) x is on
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
            if (overStretch && graph.canJump(null, l)) reach(l);
          }
          for (final s in world.springs) {
            if (!onStretch(s.centreX)) continue;
            for (final l in world.ledges) {
              if (graph.canSpring(s, l)) reach(l);
            }
          }
          for (final f in world.fans) {
            if (!onStretch(f.x)) continue;
            for (final l in world.ledges) {
              if (graph.canUpdraft(f, null, l)) reach(l);
            }
          }
        } else if (level is Ledge) {
          for (final move in graph.movesFrom(level)) {
            if (move.isWalkOff && move.to == null) {
              reach(segment(move.walkOffLeft! ? level.left - 1 : level.right + 1));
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

    // Every ledge can be reached from the floor and left again.
    for (final l in world.ledges) {
      if (l.left < -1 || l.right > arena.width + 1) out.add('ledge at x ${l.centreX} pokes through the side of the world');
      if (l.height + Fighter.bodyHeight > world.ceiling) out.add('ledge at x ${l.centreX} is too close to the top');
      if (graph.route(null, l) == null) out.add('no way up to the ledge at x ${l.centreX}, ${l.height} high');
      if (graph.route(l, null) == null) out.add('no way down from the ledge at x ${l.centreX}');
    }

    // Walking off a ledge end never lands on a pit.
    for (final l in world.ledges) {
      for (final left in [true, false]) {
        if (!graph.canWalkOff(l, left: left) || graph.landingAfterWalkOff(l, left: left) != null) continue;
        final x = left ? l.left - 1 : l.right + 1;
        for (final p in world.pits) {
          if (x > p.left - walkOffClearance && x < p.right + walkOffClearance) {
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
      for (final b in [...world.barriers, ...world.walls]) {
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
      if (w.right > arena.p1StartX && w.left < arena.p2StartX) out.add('a paper wall stands between the starts at ${w.centreX}');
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
    final out = <String>[];
    for (final l in world.ledges) {
      for (final left in [true, false]) {
        if (!graph.canWalkOff(l, left: left)) continue;
        final landed = _walkOff(arena, l, left: left);
        if (landed != graph.landingAfterWalkOff(l, left: left)) {
          out.add('walking off the ${left ? 'left' : 'right'} end of x ${l.centreX} h ${l.height} lands somewhere else than the graph says');
        }
      }
    }
    for (final from in <Ledge?>[null, ...world.ledges]) {
      for (final to in world.ledges) {
        if (!graph.canJump(from, to)) continue;
        final x = from == null ? (to.centreX + 300).clamp(world.minX, world.maxX) : from.centreX;
        if (!_travel(arena, x, from, to, jumpTime)) {
          out.add('the jump from ${from == null ? 'the floor' : 'x ${from.centreX} h ${from.height}'} to x ${to.centreX} h ${to.height} fails');
        }
      }
    }
    for (final s in world.springs) {
      for (final to in world.ledges) {
        if (!graph.canSpring(s, to)) continue;
        final x = s.centreX + (s.centreX < arena.width / 2 ? 100 : -100);
        if (!_travel(arena, x, null, to, springTime, springs: true)) {
          out.add('the spring at ${s.centreX} to x ${to.centreX} h ${to.height} fails');
        }
      }
    }
    for (final f in world.fans) {
      for (final from in <Ledge?>[null, ...world.ledges]) {
        for (final to in world.ledges) {
          if (!graph.canUpdraft(f, from, to)) continue;
          // From a step or two beside the fan on what it stands on.
          var x = f.x + (f.x < arena.width / 2 ? 1 : -1) * (Fan.verticalWidth / 2 + 80);
          if (from != null) x = x.clamp(from.left + 10, from.right - 10);
          if (!_travel(arena, x, from, to, springTime)) out.add('riding the updraft at ${f.x} to x ${to.centreX} h ${to.height} fails');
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
      if (me.isAirborne) {
        wasAirborne = true;
        me.input.left = me.input.right = false; // drop straight down
      } else if (wasAirborne) {
        break;
      }
    }
    return me.standingLedge;
  }

  /// Can the CPU get from [x] on [from] to [to] in [seconds]?
  static bool _travel(Arena arena, double x, Ledge? from, Ledge to, double seconds, {bool springs = false}) {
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
    final brain = CpuBrain(_cpu, random: Random(1));
    for (var t = 0.0; t < seconds; t += dt) {
      if (!me.isAirborne && me.standingLedge == to) return true;
      brain.travel(me, to.centreX, to);
      hazards.update(dt);
      me.step(dt, other);
    }
    return false;
  }
}
