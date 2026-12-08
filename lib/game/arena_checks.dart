import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import 'arena.dart';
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
  static const double springTime = 5; // ...and each spring move in this long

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
      if (l.left < world.minX - 1 || l.right > world.maxX + 1) out.add('ledge at x ${l.centreX} pokes through a wall');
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
    return out;
  }

  /// Where a fighter lands after walking off [ledge]'s left (or right) end and dropping straight down (null: the floor).
  static Ledge? _walkOff(Arena arena, Ledge ledge, {required bool left}) {
    const dt = 1 / 60;
    final world = arena.layout;
    Fighter make(double at) =>
        Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(at, arena.floorY), arena: world);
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
      ..fansOn = false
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
