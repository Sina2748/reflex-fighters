import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/gas.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

// Task 8.3: fire burns only feet on its own level: never someone standing on a ledge (or a block, a wall top, a
// branch, a lift) above floor fire, nor someone on the floor under fire on a ledge.

const dt = 1 / 60;
const floor = 600.0;

Fighter make(double x, {bool facingRight = true, required ArenaLayout layout}) =>
    Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor), arena: layout);

/// A 2 PLAYERS match in [layout], skipped to "FIGHT!", P1 far left and P2 far right.
MatchController fight(ArenaLayout layout) {
  final m = MatchController(make(150, layout: layout), make(layout.width - 150, facingRight: false, layout: layout), random: Random(1));
  m.start(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  m.items.clear(); // (no items wandering in)
  return m;
}

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9 && m.phase == MatchPhase.fighting; t += dt) {
    each?.call();
    m.update(dt);
  }
}

/// Put [f] standing at [x], [height] up (on whatever is there), and let it settle.
void standAt(MatchController m, Fighter f, double x, double height) {
  f.position.setValues(x, floor - height);
  m.update(dt);
}

/// Burning gasoline from [from] to [to] on whatever [owner] stands on at [height] (owner put back afterwards).
GasTrail fireAt(MatchController m, Fighter owner, double from, double to, {double height = 0}) {
  final home = owner.position.clone();
  owner.position.setValues(from, floor - height);
  final t = GasTrail.pouredBy(owner);
  for (var x = from; (to - x).abs() > 0.01;) {
    x += (to - x).clamp(-5.0, 5.0);
    owner.position.x = x;
    t.pourAt(owner);
  }
  owner.position.setFrom(home);
  t
    ..endPour()
    ..light()
    ..age += GasTrail.fuseTime + dt; // burning end to end
  m.trails.add(t);
  return t;
}

/// [f] stands still for 3 s over fire: it must survive (and the fire must really be burning under it).
void survives(MatchController m, Fighter f, GasTrail fire, String what) {
  run(m, 3);
  expect(fire.isBurningAnywhere, isTrue, reason: what);
  expect(f.state, isNot(FighterState.defeated), reason: '$what: burned by fire on another level');
  expect(f.fellInFire, isFalse, reason: what);
}

void main() {
  const ledge = Ledge(centreX: 700, width: 300, height: 120); // 550-850

  test('on a ledge above floor fire (the middle right over it) for 3 s: survives', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final m = fight(layout);
    final fire = fireAt(m, m.p1, 600, 800);
    standAt(m, m.p2, 700, ledge.height);
    expect(m.p2.standingLedge, ledge);
    survives(m, m.p2, fire, 'ledge');
  });

  test('on a floor block, a wall top, a tree branch and a lift above floor fire: survives', () {
    const block = SolidLedge(centreX: 700, height: 120, width: 200); // 600-800
    const wall = Barrier(centreX: 700, width: 30, height: 140);
    const tree = Tree(x: 700);
    const lift = MovingPlatform(fromX: 700, fromHeight: 140, toX: 700, toHeight: 300, width: 200);
    final cases = <(String, ArenaLayout, double, double)>[
      ('floor block', const ArenaLayout(ledges: [block]), 700, block.height),
      ('wall top', const ArenaLayout(walls: [wall]), 700, wall.height),
      ('tree branch', ArenaLayout(trees: const [tree], ledges: [...tree.branches, tree.top]), tree.branches.first.centreX, tree.branches.first.height),
      ('lift', const ArenaLayout(platforms: [lift]), 700, lift.fromHeight),
    ];
    for (final (what, layout, x, h) in cases) {
      final m = fight(layout);
      final fire = fireAt(m, m.p1, x - 100, x + 100);
      standAt(m, m.p2, x, h);
      expect(m.p2.heightAboveFloor, closeTo(h, 0.01), reason: '$what: standing up there');
      survives(m, m.p2, fire, what);
    }
  });

  test('in the edge-grip zone (15 px past the ledge end) above floor fire: survives', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final m = fight(layout);
    final fire = fireAt(m, m.p1, ledge.right - 100, ledge.right + 100);
    standAt(m, m.p2, ledge.right + 15, ledge.height);
    expect(m.p2.standingLedge, ledge);
    survives(m, m.p2, fire, 'edge grip');
  });

  test('walking off the ledge over floor fire: not burned while still up there in coyote time (only once down in it)', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final m = fight(layout);
    fireAt(m, m.p1, ledge.right, ledge.right + 300);
    standAt(m, m.p2, ledge.right - 30, ledge.height);
    m.p2.input.left = true; // (P2 faces left; walk right off the end)
    m.p2.input
      ..left = false
      ..right = true;
    var sawCoyote = false;
    run(m, 1.5, each: () {
      if (m.p2.inCoyoteTime) {
        sawCoyote = true;
        expect(m.p2.state, isNot(FighterState.defeated), reason: 'burned at ledge height, in coyote time');
      }
      if (m.p2.heightAboveFloor > 1) expect(m.p2.state, isNot(FighterState.defeated), reason: 'burned while still up high');
    });
    expect(sawCoyote, isTrue);
    expect(m.p2.state, FighterState.defeated); // (down in the floor fire: that one is real)
  });

  test('the reverse: fire on a ledge, a fighter walking on the floor under it: survives', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final m = fight(layout);
    final fire = fireAt(m, m.p1, 600, 800, height: ledge.height);
    expect(fire.segments.every((s) => s.ledge == ledge), isTrue);
    standAt(m, m.p2, 500, 0);
    m.p2.input.right = true;
    var t = 0.0;
    run(m, 3, each: () {
      t += dt;
      m.p2.input
        ..right = t % 1.2 < 0.6
        ..left = t % 1.2 >= 0.6; // back and forth under it
    });
    expect(fire.isBurningAnywhere, isTrue);
    expect(m.p2.state, isNot(FighterState.defeated));
  });

  test('fire on a ledge, a fighter standing in it on that ledge: still burned', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final m = fight(layout);
    fireAt(m, m.p1, 650, 750, height: ledge.height);
    standAt(m, m.p2, 700, ledge.height);
    run(m, 0.5);
    expect(m.p2.state, FighterState.defeated);
    expect(m.p2.fellInFire, isTrue);
  });

  test('floor fire still burns a fighter standing in it on the floor', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final m = fight(layout);
    fireAt(m, m.p1, 300, 400);
    standAt(m, m.p2, 350, 0);
    run(m, 0.5);
    expect(m.p2.fellInFire, isTrue);
  });

  test('an armed mine on a ledge above floor fire does not go off; one in fire on its own ledge does', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final m = fight(layout);
    standAt(m, m.p2, 700, ledge.height);
    final mine = Mine.placedBy(m.p2)..age = Mine.armTime + 1;
    expect(mine.ledge, ledge);
    m.mines.add(mine);
    standAt(m, m.p2, 1100, 0); // (off out of the way)
    fireAt(m, m.p1, 600, 800);
    run(m, 2);
    expect(m.mines, contains(mine), reason: 'set off by fire on the floor below');

    fireAt(m, m.p1, 650, 750, height: ledge.height);
    run(m, 0.5);
    expect(m.mines, isNot(contains(mine)));
  });

  test('gasoline poured on a lift rides with it and burns only someone standing on that lift', () {
    const lift = MovingPlatform(fromX: 700, fromHeight: 100, toX: 700, toHeight: 300, width: 200, speed: 120);
    const layout = ArenaLayout(platforms: [lift]);
    final m = fight(layout);
    final fire = fireAt(m, m.p1, 650, 750, height: lift.fromHeight);
    expect(fire.segments.every((s) => s.ledge is PlatformLedge), isTrue);
    standAt(m, m.p2, 700, 0); // on the floor under the lift
    run(m, 2.5); // (the lift sets off upwards after its 1 s wait, the fire on it)
    expect(m.p2.state, isNot(FighterState.defeated), reason: 'burned on the floor by fire up on the lift');
    final s = fire.segments.first;
    expect(fire.surfaceY(s), lessThan(floor - lift.fromHeight - 10)); // it went up with the lift
  });

  test('in demo play on arenas with lifts, walls, blocks and trees, standingLedge is never null while standing up high', () {
    for (final id in ['temple', 'volcano2', 'test001', 'treehouse', 'mall']) {
      final arena = Arenas.all.firstWhere((a) => a.id == id);
      Fighter mk(bool right) => Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(0, arena.floorY), arena: arena.layout);
      final m = MatchController(mk(true), mk(false), random: Random(3), cpu: CpuBrain(CpuLevel.demo, random: Random(4)), p1Cpu: CpuBrain(CpuLevel.demo, random: Random(5)));
      m.setArena(arena);
      m.startDemo();
      for (var i = 0; i < 60 * 60; i++) {
        m.update(dt);
        for (final f in [m.p1, m.p2]) {
          if (f.isAirborne || f.inStation != null || f.state == FighterState.defeated || f.heightAboveFloor < 0.5) continue;
          expect(f.standingLedge, isNotNull, reason: '$id frame $i: on the ground ${f.heightAboveFloor} up, at x ${f.position.x}, but no surface');
        }
      }
    }
  });
}
