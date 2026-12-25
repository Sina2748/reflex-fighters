import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

// Task 6.1: wall and floor materials, floor blocks, the tree and the spike wall.

const dt = 1 / 60;
const floor = 1230.0; // an arena 1350 high: its floor
const width = 2400.0;

ArenaLayout layoutOf(List<Piece> pieces) => Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
      ...pieces,
      if (!pieces.any((p) => p.kind == Pieces.p1)) Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
      if (!pieces.any((p) => p.kind == Pieces.p2)) Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
    ]).layout;

Piece wall(double x, String material) => Piece(Pieces.wall, {'x': x, 'material': material});
Piece block(double x, double height, String material) => Piece(Pieces.floor, {'x': x, 'height': height, 'material': material});
Piece tree(double x, {bool flip = false}) => Piece(Pieces.tree, {'x': x, 'flip': flip});
Piece spikes(double x) => Piece(Pieces.spikes, {'x': x});

/// A fighter at [x], [height] above the floor (on a ledge there, or in the air).
Fighter make(ArenaLayout layout, double x, {double height = 0, Hazards? hazards, bool facingRight = true}) {
  final f = Fighter(
      color: const Color(0xFF000000),
      input: PlayerInput(),
      facingRight: facingRight,
      startPosition: Vector2(x, floor),
      arena: layout)
    ..hazards = hazards;
  f.position.setValues(x, floor - height);
  return f;
}

/// A 2 PLAYERS match in [layout], fighters at [x1] and [x2], skipped to "FIGHT!", nothing dropping.
MatchController fight(ArenaLayout layout, double x1, double x2) {
  final m = MatchController(make(layout, x1), make(layout, x2, facingRight: false), random: Random(1))..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    m.update(dt);
  }
}

/// Step [f] alone (the other fighter far away) for [seconds].
void step(Fighter f, double seconds, {Hazards? hazards, void Function()? each, Fighter? other}) {
  final o = other ?? make(f.arena, f.position.x < width / 2 ? f.arena.maxX : f.arena.minX);
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    hazards?.update(dt);
    f.step(dt, o);
  }
}

/// Punch [times] times, waiting for each punch to finish.
void punch(MatchController m, int times) {
  for (var i = 0; i < times; i++) {
    m.p1.input.attackPressed = true;
    run(m, 0.6);
  }
}

void main() {
  group('materials', () {
    test('paper breaks in 1 hit, brick in 3, cement never; a grenade blast breaks paper and brick at once', () {
      expect([for (final m in WallMaterial.values) m.hitsToBreak], [1, 3, null]);
      final l = layoutOf([wall(600, 'paper'), wall(900, 'brick'), wall(1200, 'cement')]);
      final h = Hazards(l);
      final [paper, brick, cement] = l.walls;
      expect(h.hitWall(paper), isTrue);
      expect([h.hitWall(brick), h.hitWall(brick), h.hitWall(brick)], [false, false, true]);
      for (var i = 0; i < 50; i++) {
        expect(h.hitWall(cement), isFalse);
      }
      expect((h.isStanding(cement), h.hitsOf(cement)), (true, 0));
      h.repairWalls();
      expect(h.hitWall(brick, blast: true), isTrue);
      expect(h.hitWall(cement, blast: true), isFalse);
      expect(h.isStanding(cement), isTrue);
    });

    test('every wall is the same size (30 x 220), whatever it is made of, and the old damage numbers are gone', () {
      final l = layoutOf([wall(600, 'paper'), wall(900, 'brick'), wall(1200, 'cement')]);
      for (final w in l.walls) {
        expect((w.width, w.height), (ArenaLayout.wallWidth, ArenaLayout.wallHeight));
      }
      expect((ArenaLayout.wallWidth, ArenaLayout.wallHeight), (30, 220));
    });

    for (final (material, punches) in [('paper', 1), ('brick', 3)]) {
      test('punches: a $material wall falls after $punches, and nobody is hit', () {
        final l = layoutOf([wall(600, material)]);
        final m = fight(l, 600 - 15 - 30 - 10, 2100);
        final w = l.walls.single;
        punch(m, punches - 1);
        expect(m.hazards.isStanding(w), isTrue);
        expect(m.hazards.hitsOf(w), punches - 1);
        punch(m, 1);
        expect(m.hazards.isStanding(w), isFalse);
        expect(m.p2.state, isNot(FighterState.defeated));
      });
    }

    test('punches, stick swings and darts do nothing to a cement wall', () {
      final l = layoutOf([wall(600, 'cement')]);
      final m = fight(l, 600 - 15 - 30 - 10, 2100);
      final w = l.walls.single;
      punch(m, 5);
      m.p1.pickUpStick();
      punch(m, 3);
      expect((m.hazards.isStanding(w), m.hazards.hitsOf(w)), (true, 0));
      final h = Hazards(l);
      final d = Dart.thrownBy(make(l, 400, hazards: h));
      for (var t = 0.0; t < 1 && !d.landed; t += dt) {
        d.update(dt);
      }
      expect(d.x, lessThanOrEqualTo(w.left)); // stopped at it
      expect((h.isStanding(w), h.hitsOf(w)), (true, 0));
    });

    for (final (material, swings) in [('paper', 1), ('brick', 3)]) {
      test('stick swings: one hit each, so a $material wall falls after $swings', () {
        final l = layoutOf([wall(600, material)]);
        final m = fight(l, 600 - 15 - 40, 2100);
        m.p1.pickUpStick();
        punch(m, swings);
        expect(m.hazards.isStanding(l.walls.single), isFalse);
      });
    }

    test('darts: one hit each (a paper wall falls to one, brick takes 3), and each dart stops at the wall', () {
      for (final (material, darts) in [('paper', 1), ('brick', 3)]) {
        final l = layoutOf([wall(600, material)]);
        final h = Hazards(l);
        final w = l.walls.single;
        for (var i = 0; i < darts; i++) {
          expect(h.isStanding(w), isTrue, reason: material);
          final d = Dart.thrownBy(make(l, 400, hazards: h));
          for (var t = 0.0; t < 1 && !d.landed; t += dt) {
            d.update(dt);
          }
          expect(d.x, lessThanOrEqualTo(w.left), reason: material);
        }
        expect(h.isStanding(w), isFalse, reason: material);
      }
    });

    test('a grenade: its blast breaks a paper or brick wall at once; it bounces off cement, which stands', () {
      for (final material in ['paper', 'brick', 'cement']) {
        final l = layoutOf([wall(600, material)]);
        final m = fight(l, 600 + 400, 2100);
        m.p1.facingRight = false;
        m.bomb = Bomb.thrownBy(m.p1, hold: Bomb.holdFor(384));
        var minX = m.bomb!.x;
        run(m, 1.5, each: () => minX = min(minX, m.bomb?.x ?? minX));
        expect(m.hazards.isStanding(l.walls.single), material == 'cement', reason: material);
        if (material == 'cement') expect(minX, greaterThanOrEqualTo(l.walls.single.right - 1)); // never got through
      }
    });

    test('broken walls crumble and are back, whole, next round', () {
      final l = layoutOf([wall(600, 'paper'), wall(900, 'brick')]);
      final m = fight(l, 300, 2100);
      m.hazards.hitWall(l.walls[0]);
      m.hazards.hitWall(l.walls[1]);
      expect((m.hazards.isStanding(l.walls[0]), m.hazards.hitsOf(l.walls[1])), (false, 1));
      expect(m.hazards.crumbleAge(l.walls[0]), 0);
      m.labEndRound(1);
      run(m, MatchController.roundOverTime + dt);
      expect(m.hazards.isStanding(l.walls[0]), isTrue);
      expect(m.hazards.hitsOf(l.walls[1]), 0);
    });

    test('the six arenas load, and their walls are brick (3 hits, as before)', () {
      final six = Arenas.checked.take(6).toList(); // (the six old ones; Task 8.7's arenas have every material)
      expect(six.length, 6);
      final walls = [for (final a in six) ...a.layout.walls];
      expect(walls.length, 4);
      expect(walls.every((w) => w.material == WallMaterial.brick), isTrue);
      expect(six.every((a) => a.layout.blocks.isEmpty && a.layout.trees.isEmpty && a.layout.spikeWalls.isEmpty), isTrue);
    });
  });

  group('floor blocks', () {
    test('240 wide and 30 thick; you land on it and stand on it', () {
      final l = layoutOf([block(800, 150, 'brick')]);
      final b = l.blocks.single;
      expect((b.width, SolidLedge.thickness), (240, 30));
      final f = make(l, 800, height: 300, hazards: Hazards(l));
      step(f, 1, hazards: f.hazards);
      expect((f.isAirborne, f.standingLedge), (false, b));
      expect(f.position.y, closeTo(floor - 150, 0.01));
    });

    test('jumping up from under it: the head bumps its underside and you come back down to the floor', () {
      final l = layoutOf([block(800, 200, 'brick')]);
      final h = Hazards(l);
      final f = make(l, 800, hazards: h);
      final b = l.blocks.single;
      f.input.jumpPressed = true;
      var highestHead = f.body.top;
      step(f, 1, hazards: h, each: () => highestHead = min(highestHead, f.body.top));
      expect(highestHead, greaterThanOrEqualTo(b.rect(floor).bottom - 0.01)); // never through it
      expect((f.isAirborne, f.standingLedge), (false, null));
      // A ledge in the same place: you jump straight through it and land on top.
      final ledge = layoutOf([Piece(Pieces.ledge, {'x': 800.0, 'height': 150.0, 'width': 240.0})]);
      final g = make(ledge, 800);
      g.input.jumpPressed = true;
      step(g, 1);
      expect(g.standingLedge, ledge.ledges.single);
    });

    test('you can\'t walk through its side (a low block stops you like a wall)', () {
      final l = layoutOf([block(800, 90, 'cement')]); // from 60 to 90 above the floor: in the way of a body 120 tall
      final b = l.blocks.single;
      final f = make(l, 800 - 120 - 60, hazards: Hazards(l));
      f.input.right = true;
      step(f, 1, hazards: f.hazards);
      expect(f.body.right, closeTo(b.left, 0.5));
    });

    test('hits count like a wall\'s: a punch on its side or from below, a dart, a stick, a grenade blast', () {
      // A punch on its side (a low block).
      var l = layoutOf([block(800, 90, 'brick')]);
      var m = fight(l, 800 - 120 - 30 - 5, 2100);
      punch(m, 1);
      expect(m.hazards.hitsOf(l.blocks.single), 1);
      // A punch from below: jump and punch under a paper block.
      l = layoutOf([block(800, 200, 'paper')]);
      m = fight(l, 800, 2100);
      m.p1.input.jumpPressed = true;
      run(m, 2 * dt); // up towards it...
      m.p1.input.attackPressed = true; // ...and punch (the head bumps it while the punch winds up)
      run(m, 0.8);
      expect(m.hazards.brokenBlocks, contains(l.blocks.single));
      // A dart into its side (it flies at chest height, 75 above the floor: the block from 70 to 100).
      l = layoutOf([block(800, 100, 'brick')]);
      final h = Hazards(l);
      final d = Dart.thrownBy(make(l, 500, hazards: h));
      for (var t = 0.0; t < 1 && !d.landed; t += dt) {
        d.update(dt);
      }
      expect(h.hitsOf(l.blocks.single), 1);
      expect(d.x, lessThanOrEqualTo(l.blocks.single.left));
      // A grenade blast breaks a brick one at once; cement never breaks.
      for (final material in ['brick', 'cement']) {
        final ll = layoutOf([block(800, 120, material)]);
        final hh = Hazards(ll);
        expect(hh.hit(ll.blocks.single, blast: true), material == 'brick');
        expect(hh.hit(ll.blocks.single), isFalse);
      }
    });

    test('a running chainsaw: one hit per 0.25 s on a block too', () {
      final l = layoutOf([block(800, 90, 'brick')]);
      final m = fight(l, 800 - 120 - 30 - 20, 2100);
      m.p1.pickUpSaw();
      m.p1.input.attack = true;
      var t = 0.0;
      while (m.hazards.hitsOf(l.blocks.single) == 0 && t < 1) {
        m.update(dt);
        t += dt;
      }
      final first = t;
      while (!m.hazards.brokenBlocks.contains(l.blocks.single) && t < 2) {
        m.update(dt);
        t += dt;
      }
      expect(t - first, closeTo(2 * Hazards.sawHitEvery, 0.03));
    });

    test('whoever stands on it falls when it breaks', () {
      final l = layoutOf([block(800, 150, 'paper')]);
      final h = Hazards(l);
      final f = make(l, 800, height: 150, hazards: h);
      step(f, 0.1, hazards: h);
      expect(f.standingLedge, l.blocks.single);
      h.hit(l.blocks.single);
      step(f, 1, hazards: h);
      expect((f.isAirborne, f.standingLedge, f.position.y), (false, null, floor));
    });

    test('it comes back next round, but only once nobody is in its space', () {
      final l = layoutOf([block(800, 90, 'paper')]);
      final h = Hazards(l);
      final b = l.blocks.single;
      h.hit(b);
      h.startRound(); // a new round...
      final inside = Rect.fromLTWH(780, floor - 120, 60, 120); // ...with a fighter standing where it was
      h.comeBack([inside], floor);
      expect(h.brokenBlocks, contains(b));
      h.comeBack([Rect.fromLTWH(300, floor - 120, 60, 120)], floor); // they walk away
      expect(h.brokenBlocks, isEmpty);
      expect(h.hitsOf(b), 0);
      // In a match: broken, and at the next round's start it's back (nobody starts there).
      final m = fight(l, 300, 2100);
      m.hazards.hit(b);
      m.labEndRound(1);
      run(m, MatchController.roundOverTime + dt);
      expect(m.hazards.brokenBlocks, isEmpty);
    });

    test('the route map: a block can\'t be jumped onto from right under it, and a ledge over a block can\'t be reached from below', () {
      final l = layoutOf([
        block(800, 150, 'cement'),
        Piece(Pieces.ledge, {'x': 800.0, 'height': 300.0, 'width': 180.0}), // right over the block
      ]);
      final g = LedgeGraph(l);
      final b = l.blocks.single, high = l.ledges.firstWhere((e) => e is! SolidLedge);
      expect(g.canJump(null, b), isTrue); // from the floor beside it
      expect(g.canJump(b, high), isTrue); // from the block's end up onto the ledge
      expect(g.canJump(null, high), isFalse); // (too high from the floor)
      expect(g.route(null, high), isNotNull);
      // A narrow ledge right under a wide block can't jump onto it.
      final under = layoutOf([block(800, 300, 'cement'), Piece(Pieces.ledge, {'x': 800.0, 'height': 150.0, 'width': 180.0})]);
      final gu = LedgeGraph(under);
      final low = under.ledges.firstWhere((e) => e is! SolidLedge);
      expect(gu.canJump(low, under.blocks.single), isFalse);
      expect(ArenaChecks.movesBetween(Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
            block(1200, 150, 'cement'),
            Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
            Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
          ]), 300, 2100), 0); // high enough to walk under
    });

    test('the CPU jumps onto a block from beside it (never into it from below) and stands on it', () {
      final l = layoutOf([block(800, 150, 'cement')]);
      final h = Hazards(l);
      final f = make(l, 1200, hazards: h);
      final brain = CpuBrain(CpuLevel.forOpponent(3), random: Random(1));
      var bumped = false;
      final b = l.blocks.single.rect(floor);
      var there = false;
      step(f, 4, hazards: h, each: () {
        if (!there) brain.travel(f, 800, l.blocks.single);
        there = there || (!f.isAirborne && f.standingLedge == l.blocks.single);
        if (f.body.top <= b.bottom + 0.5 && f.body.top >= b.bottom - 0.5 && f.verticalSpeed >= 0 && f.isAirborne) bumped = true;
      });
      expect(there, isTrue);
      expect(bumped, isFalse);
    });
  });

  group('the tree', () {
    test('a trunk 40 x 400 and three branches 180 wide at 130, 260 and 390: left, right, left (flip: right, left, right)', () {
      final l = layoutOf([tree(1200)]);
      final t = l.trees.single;
      expect((Tree.trunkWidth, Tree.trunkHeight, Tree.branchWidth), (40, 400, 180));
      expect([for (final b in t.branches) b.height], [130, 260, 390]);
      expect([for (final b in t.branches) b.centreX < 1200], [true, false, true]);
      expect([for (final b in layoutOf([tree(1200, flip: true)]).trees.single.branches) b.centreX < 1200], [false, true, false]);
      for (final b in t.branches) {
        expect(b.width, 180);
        expect(min((b.left - t.trunk.right).abs(), (b.right - t.trunk.left).abs()), lessThan(0.01)); // touching the trunk
      }
      expect(l.ledges.length, 4); // the branches and the top are ledges
      expect(l.ledges.where((e) => e.width == 40 && e.height == 400), hasLength(1));
    });

    test('a fighter walks through the trunk from both sides without stopping; its top is standable; a branch is a ledge you jump up through', () {
      final l = layoutOf([tree(1200)]);
      final h = Hazards(l);
      expect(h.solids, isEmpty); // (the trunk is background)
      for (final (from, left) in [(1400.0, true), (1000.0, false)]) {
        final f = make(l, from, hazards: h);
        var last = f.position.x, slowest = double.infinity;
        for (var t = 0.0; t < 1; t += dt) {
          f.input.left = left;
          f.input.right = !left;
          step(f, dt, hazards: h);
          if (t > 0.2) slowest = min(slowest, (f.position.x - last).abs() / dt); // (once up to speed)
          last = f.position.x;
        }
        expect(left ? f.body.right : f.body.left, left ? lessThan(1200 - 20) : greaterThan(1200 + 20), reason: 'from $from: right through it');
        expect(slowest, closeTo(Fighter.walkSpeed, 1), reason: 'from $from: never slowed down');
      }
      final g = make(l, 1200, height: 600, hazards: h);
      step(g, 1, hazards: h);
      expect(g.standingLedge?.height, 400); // on the top
      final low = l.ledges.firstWhere((e) => e.height == 130);
      final j = make(l, low.centreX, hazards: h);
      j.input.jumpPressed = true;
      step(j, 1, hazards: h);
      expect(j.standingLedge, low); // jumped up through it
    });

    test('a dart and a grenade pass through the trunk, and it never breaks', () {
      final l = layoutOf([tree(1200)]);
      final h = Hazards(l);
      final thrower = make(l, 1000, hazards: h); // on the floor, left of the trunk (under the first branch's height)
      final d = Dart.thrownBy(thrower);
      var dartX = d.x;
      for (var t = 0.0; t < 1 && !d.landed; t += dt) {
        d.update(dt);
        dartX = max(dartX, d.x);
      }
      expect(dartX, greaterThan(1200 + 20 + 50)); // well past the trunk
      final m = fight(l, 900, 2100);
      m.bomb = Bomb.thrownBy(m.p1, hold: Bomb.holdFor(384));
      var maxX = m.bomb!.x;
      run(m, 1.5, each: () => maxX = max(maxX, m.bomb?.x ?? maxX));
      expect(maxX, greaterThan(1200 + 20 + 30)); // through it, landing beyond
      expect(l.trees.single.trunk.material.hitsToBreak, isNull);
      expect(l.walls, isEmpty);
    });

    test('the CPU climbs to the top branch by the branches', () {
      final l = layoutOf([tree(1200)]);
      final top = l.ledges.firstWhere((e) => e.height == 390); // the top branch
      final g = LedgeGraph(l);
      expect(g.route(null, top), isNotNull);
      final h = Hazards(l);
      final f = make(l, 1600, hazards: h);
      final brain = CpuBrain(CpuLevel.forOpponent(3), random: Random(1));
      var there = false;
      step(f, 8, hazards: h, each: () {
        if (!there) brain.travel(f, top.centreX, top);
        there = there || (!f.isAirborne && f.standingLedge == top);
      });
      expect(there, isTrue);
    });
  });

  group('the spike wall', () {
    test('walking into it is a KO by "spikes"', () {
      final l = layoutOf([spikes(800)]);
      final h = Hazards(l);
      final f = make(l, 600, hazards: h);
      f.input.right = true;
      step(f, 1, hazards: h);
      expect((f.state, f.koCause), (FighterState.defeated, KoCause.spikes));
      expect(ArenaPlaytest.endingName(KoCause.spikes, l, 0), 'spikes');
    });

    test('being shoved into it is a KO by "spikes"', () {
      final l = layoutOf([spikes(800)]);
      final m = fight(l, 600, 800 - 15 - 30 - 20); // p2 just left of the wall, p1 dashes into them
      m.p1.input.dashPressed = true;
      run(m, 1);
      expect((m.p2.state, m.p2.koCause), (FighterState.defeated, KoCause.spikes));
    });

    test('flying into it with a jetpack is a KO by "spikes"; flying over it is fine', () {
      final l = layoutOf([spikes(800)]);
      final h = Hazards(l);
      final f = make(l, 650, height: 100, hazards: h)..pickUpJetpack(); // in the air, flying
      f.input
        ..attack = true
        ..right = true;
      var koHeight = 0.0;
      step(f, 1, hazards: h, each: () {
        if (f.state != FighterState.defeated) koHeight = f.heightAboveFloor;
      });
      expect((f.state, f.koCause), (FighterState.defeated, KoCause.spikes));
      expect(koHeight, greaterThan(50)); // in the air
      // Flying over it (the feet above its top): fine.
      final g = make(l, 650, height: 260, hazards: h)..pickUpJetpack();
      g.input
        ..attack = true
        ..right = true;
      step(g, 0.8, hazards: h);
      expect(g.state, isNot(FighterState.defeated));
      expect(g.position.x, greaterThan(800));
    });

    test('it never breaks: punches, darts, saws and blasts do nothing; darts stop, grenades bounce', () {
      final l = layoutOf([spikes(800)]);
      final m = fight(l, 300, 2100);
      m.bomb = Bomb.thrownBy(m.p1, hold: Bomb.holdFor(500));
      var maxX = m.bomb!.x;
      run(m, 1.5, each: () => maxX = max(maxX, m.bomb?.x ?? maxX));
      expect(maxX, lessThanOrEqualTo(800 - 15 + 1));
      expect(m.hazards.solids, contains(l.spikeWalls.single)); // still there
      final h = Hazards(l);
      final d = Dart.thrownBy(make(l, 500, hazards: h));
      for (var t = 0.0; t < 1 && !d.landed; t += dt) {
        d.update(dt);
      }
      expect(d.x, lessThanOrEqualTo(800 - 15));
      expect(l.walls, isEmpty); // (not a wall: nothing counts hits on it)
    });

    test('the CPU never walks, jumps or flies into it, even chasing someone on the other side', () {
      for (final jetpack in [false, true]) {
        final l = layoutOf([spikes(1200)]);
        final h = Hazards(l);
        final f = make(l, 900, hazards: h);
        if (jetpack) f.pickUpJetpack();
        final other = make(l, 1500, facingRight: false);
        final brain = CpuBrain(CpuLevel.forOpponent(3), random: Random(1));
        step(f, 6, hazards: h, other: other, each: () {
          brain.think(dt, f, other);
        });
        expect(f.state, isNot(FighterState.defeated), reason: 'jetpack $jetpack');
      }
    });

    test('the checks: a spike wall (or a cement wall) splits the floor; it counts as a danger like a pit', () {
      final a = Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
        spikes(1200),
        Piece(Pieces.p1, {'x': 400.0, 'height': 0.0}),
        Piece(Pieces.p2, {'x': 2000.0, 'height': 0.0}),
      ]);
      expect(ArenaChecks.movesBetween(a, 400, 2000), isNull);
      expect(LedgeGraph(a.layout).islands, hasLength(2));
      expect(ArenaChecks.problems(a, simulate: false), contains(contains('spike wall stands between the starts')));
      final c = Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
        wall(1200, 'cement'),
        Piece(Pieces.p1, {'x': 400.0, 'height': 0.0}),
        Piece(Pieces.p2, {'x': 2000.0, 'height': 0.0}),
      ]);
      expect(LedgeGraph(c.layout).islands, hasLength(2));
      expect(LedgeGraph(layoutOf([wall(1200, 'brick')])).islands, isEmpty); // a brick wall can be broken
    });
  });

  group('the builder\'s pieces', () {
    test('one entry each in the piece list, with the palette names and a material choice', () {
      final names = [for (final k in Pieces.all) ...(k.presets.isEmpty ? [k.label] : [for (final (n, _) in k.presets) n])];
      for (final n in ['Paper wall', 'Brick wall', 'Cement wall', 'Paper floor', 'Brick floor', 'Cement floor', 'Tree', 'Spike wall']) {
        expect(names, contains(n));
      }
      expect(Pieces.wall.field('material').choices, ['paper', 'brick', 'cement']);
      expect(Pieces.floor.field('material').choices, ['paper', 'brick', 'cement']);
      expect(Pieces.tree.field('flip').type, FieldType.toggle);
    });

    test('JSON round trip for every new piece and material', () {
      final a = Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
        wall(500, 'paper'),
        wall(700, 'brick'),
        wall(900, 'cement'),
        block(1100, 150, 'paper'),
        block(1400, 300, 'brick'),
        block(1700, 150, 'cement'),
        tree(2000),
        tree(250, flip: true),
        spikes(2300),
        Piece(Pieces.ledge, {'x': 1100.0, 'height': 450.0, 'width': 240.0}),
        Piece(Pieces.p1, {'x': 400.0, 'height': 0.0}),
        Piece(Pieces.p2, {'x': 1900.0, 'height': 0.0}),
      ]);
      final text = a.toJsonText();
      final back = Arena.parse(text);
      expect(back.toJsonText(), text);
      expect([for (final w in back.layout.walls) w.material.name], ['paper', 'brick', 'cement']);
      expect([for (final b in back.layout.blocks) (b.centreX, b.height, b.material.name)],
          [(1100, 150, 'paper'), (1400, 300, 'brick'), (1700, 150, 'cement')]);
      expect([for (final t in back.layout.trees) (t.x, t.flipped)], [(2000, false), (250, true)]);
      expect([for (final w in back.layout.spikeWalls) w.centreX], [2300]);
      expect(back.layout.ledges.length, a.layout.ledges.length); // 3 blocks, 8 tree ledges, 1 ledge
      expect(back.pieces.where((p) => p.kind == Pieces.ledge), hasLength(1)); // the tree's ledges aren't separate pieces
      expect(text, contains('"kind":"tree"'));
      expect(text, contains('"material":"cement"'));
    });

    test('an old saved arena with a wall written as "x, width, height" still loads (as brick)', () {
      final a = Arena.parse('{"id": "x", "name": "X", "width": 2400, "height": 1350, "p1": {"x": 800}, "p2": {"x": 1600}, '
          '"pieces": [{"kind": "wall", "x": 1200, "width": 30, "height": 220}]}');
      expect((a.layout.walls.single.material, a.layout.walls.single.height), (WallMaterial.brick, 220));
    });
  });
}

/// A test arena with one of each new piece (the one built in the builder for the Chrome check).
Arena everyPiece() => Arena.fromPieces(id: 'pieces61', name: 'Every piece', width: width, height: 1350, pieces: [
      wall(150, 'cement'), // behind P1: a cement wall to punch in vain
      wall(700, 'paper'),
      wall(1700, 'brick'),
      block(1000, 150, 'paper'),
      block(1450, 300, 'brick'),
      block(1950, 150, 'cement'),
      tree(1200),
      spikes(2250), // behind P2
      Piece(Pieces.p1, {'x': 400.0, 'height': 0.0}),
      Piece(Pieces.p2, {'x': 2000.0, 'height': 0.0}),
    ]);
