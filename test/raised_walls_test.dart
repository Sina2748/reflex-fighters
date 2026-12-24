import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_builder.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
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

// Task 6.3: walls and spike walls can stand on floor blocks, ledges and branches (their base height).

const dt = 1 / 60;
const floor = 1230.0; // an arena 1350 high: its floor
const width = 2400.0;

ArenaLayout layoutOf(List<Piece> pieces) => Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
      ...pieces,
      Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
      Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
    ]).layout;

Piece wall(double x, String material, {double base = 0}) => Piece(Pieces.wall, {'x': x, 'base': base, 'material': material});
Piece spikes(double x, {double base = 0}) => Piece(Pieces.spikes, {'x': x, 'base': base});
Piece block(double x, double height, String material) => Piece(Pieces.floor, {'x': x, 'height': height, 'material': material});
Piece ledge(double x, double height, {double w = 400}) => Piece(Pieces.ledge, {'x': x, 'height': height, 'width': w});

Fighter make(ArenaLayout layout, double x, {double height = 0, Hazards? hazards, bool facingRight = true}) {
  final f = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor), arena: layout)
    ..hazards = hazards;
  f.position.setValues(x, floor - height);
  return f;
}

void step(Fighter f, double seconds, {Hazards? hazards, void Function()? each}) {
  final o = make(f.arena, f.position.x < width / 2 ? f.arena.maxX : f.arena.minX);
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    hazards?.update(dt);
    f.step(dt, o);
  }
}

MatchController fight(ArenaLayout layout, double x1, double x2) {
  final m = MatchController(make(layout, x1), make(layout, x2, facingRight: false), random: Random(1))..start(GameMode.twoPlayer);
  void run(double s) {
    for (var t = 0.0; t < s - 1e-9; t += dt) {
      m.update(dt);
    }
  }

  run(MatchController.countdownTime + dt);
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

void main() {
  group('walls on the floor', () {
    test('a wall or spike wall without a base stands on the floor; the six hand-made game arenas have none raised', () {
      final l = layoutOf([Piece(Pieces.wall, {'x': 600.0, 'material': 'brick'}), Piece(Pieces.spikes, {'x': 900.0})]);
      expect((l.walls.single.baseHeight, l.spikeWalls.single.baseHeight), (0, 0));
      expect(l.walls.single.rect(floor), Rect.fromLTWH(585, floor - 220, 30, 220));
      expect(l.floorDividers, [l.spikeWalls.single]); // (brick breaks; spikes divide, as before)
      for (final a in Arenas.checked) { // (the hand-made ones; builder-made arenas may have raised walls)
        // (Dracula's Doorstep, Task 11.0: its one spike wall stands on the high ledge in the middle; Colossus Court, Task
        // 12.0: its brick wall stands on the broken king's lap; Twin Spires, Task 12.2: its paper wall in the middle of the bridge.)
        final raised = {'dracula': [(1320.0, 440.0)], 'colossuscourt': [(960.0, 150.0)], 'twinspires': [(1100.0, 870.0)], 'doublewalls': [(800.0, 300.0), (1720.0, 300.0)], 'labyrinth': [(960.0, 150.0), (1600.0, 150.0), (520.0, 300.0), (2040.0, 300.0)], 'lostlibrary': [(400.0, 150.0), (1450.0, 150.0)], 'crookedwharf': [(525.0, 150.0), (1785.0, 150.0)], 'moonlitrampart': [(560.0, 300.0), (1980.0, 300.0)], 'forbiddencourt': [(640.0, 150.0), (1760.0, 150.0)], 'underthevolcano': [(90.0, 150.0), (2510.0, 150.0)]};
        expect([for (final w in a.layout.raisedWalls) (w.centreX, w.baseHeight)], raised[a.id] ?? isEmpty, reason: a.id);
      }
    });

    test('every wall\'s top can be stood on (a spike wall has none); it isn\'t a ledge for the route map or the checks', () {
      final l = layoutOf([wall(600, 'cement'), spikes(900)]);
      expect([for (final t in l.wallTops) (t.wall, t.height, t.width)], [(l.walls.single, 220, 60)]);
      expect(l.ledges, isEmpty);
      final h = Hazards(l);
      final f = make(l, 600, height: 500, hazards: h);
      step(f, 1.5, hazards: h);
      expect((f.isAirborne, f.standingLedge, f.position.y), (false, l.wallTops.single, floor - 220));
    });

    test('standing on a paper wall on the floor: it breaks, you fall, and its top is gone', () {
      final l = layoutOf([wall(600, 'paper')]);
      final h = Hazards(l);
      final f = make(l, 600, height: 220, hazards: h);
      step(f, 0.1, hazards: h);
      expect(f.standingLedge, l.wallTops.single);
      h.hitWall(l.walls.single);
      expect(h.goneLedges, contains(l.wallTops.single));
      step(f, 1, hazards: h);
      expect((f.isAirborne, f.position.y), (false, floor));
    });
  });

  group('a cement wall on a cement floor block', () {
    // A block at 150 (its slab 120-150 above the floor) at x 800, a cement wall on it at x 860: 150-370 above the floor.
    final l = layoutOf([block(800, 150, 'cement'), wall(860, 'cement', base: 150)]);
    final w = l.walls.single;

    test('its rectangle sits on the block, and its top is a ledge', () {
      expect(w.rect(floor), Rect.fromLTWH(845, floor - 370, 30, 220));
      final top = l.wallTops.single;
      expect((top.wall, top.height, top.width), (w, 370, 60));
      expect(l.blockUnder(w), l.blocks.single);
    });

    test('it blocks walking on the block', () {
      final h = Hazards(l);
      final f = make(l, 720, height: 150, hazards: h);
      step(f, 0.1, hazards: h);
      expect(f.standingLedge, l.blocks.single);
      f.input.right = true;
      step(f, 1, hazards: h);
      expect(f.body.right, closeTo(w.left, 0.5));
      expect(f.standingLedge, l.blocks.single);
    });

    test('it can be stood on (dropping onto it from above)', () {
      final h = Hazards(l);
      final f = make(l, 860, height: 600, hazards: h);
      step(f, 1.5, hazards: h);
      expect((f.isAirborne, f.standingLedge is WallTop), (false, true));
      expect(f.position.y, closeTo(floor - 370, 0.01));
    });

    test('darts thrown on the block stop at it; darts thrown on the floor fly under it', () {
      final h = Hazards(l);
      final high = Dart.thrownBy(make(l, 720, height: 150, hazards: h));
      final low = Dart.thrownBy(make(l, 500, hazards: h));
      var lowX = low.x;
      for (var t = 0.0; t < 1; t += dt) {
        if (!high.landed) high.update(dt);
        if (!low.landed) low.update(dt);
        lowX = max(lowX, low.x);
      }
      expect(high.x, lessThanOrEqualTo(w.left));
      expect(lowX, greaterThan(w.right)); // (under the block and the wall)
    });

    test('grenades bounce off it: one never passes through it', () {
      final m = fight(l, 800, 2100); // right by it, on the block: a long throw hits its side low down
      m.p1.position.setValues(800, floor - 150);
      run(m, 0.1);
      expect(m.p1.standingLedge, l.blocks.single);
      final r = w.rect(floor);
      m.bomb = Bomb.thrownBy(m.p1, hold: Bomb.holdFor(800));
      var inside = false, maxX = m.bomb!.x;
      run(m, 1.5, each: () {
        final b = m.bomb;
        if (b == null) return;
        maxX = max(maxX, b.x);
        if (r.deflate(1).contains(Offset(b.x, b.y))) inside = true;
      });
      expect(inside, isFalse);
      expect(maxX, lessThanOrEqualTo(w.left)); // bounced back
    });

    test('a fighter jumping up under it bumps its head', () {
      final lone = layoutOf([ledge(800, 150), wall(800, 'cement', base: 150)]); // (on a ledge: you could jump up through the ledge)
      final h = Hazards(lone);
      final f = make(lone, 800, height: 0, hazards: h);
      // The ledge is one-way, so jumping from the floor goes up through it, but the wall above stops the head.
      f.input.jumpPressed = true;
      var highestHead = f.body.top;
      step(f, 1, hazards: h, each: () => highestHead = min(highestHead, f.body.top));
      expect(highestHead, greaterThanOrEqualTo(lone.walls.single.rect(floor).bottom - 0.01));
    });
  });

  group('walking under a raised wall', () {
    test('a fighter on the floor walks under a wall on a ledge at 150 (more than a body\'s height up)', () {
      final l = layoutOf([ledge(800, 150), wall(800, 'cement', base: 150)]);
      final h = Hazards(l);
      final f = make(l, 500, hazards: h);
      f.input.right = true;
      step(f, 2, hazards: h);
      expect(f.position.x, greaterThan(1000));
      expect(l.floorDividers, isEmpty); // (the route map: it doesn't split the floor)
      expect(h.wallBetween(500, 1100), isNull);
      expect(h.wallBetween(700, 900, feetHeight: 150), l.walls.single);
    });

    test('a wall on something lower than a body (base 90) still blocks the floor', () {
      final l = layoutOf([block(800, 90, 'cement'), wall(800, 'cement', base: 90)]);
      final h = Hazards(l);
      final f = make(l, 500, hazards: h);
      f.input.right = true;
      step(f, 2, hazards: h);
      expect(f.position.x, lessThan(700));
      expect(l.floorDividers, [l.walls.single]);
    });
  });

  group('a spike wall on a ledge', () {
    final l = layoutOf([ledge(800, 150), spikes(900, base: 150)]);

    test('walking into it on the ledge is a KO by spikes', () {
      final h = Hazards(l);
      final f = make(l, 700, height: 150, hazards: h);
      f.input.right = true;
      step(f, 1, hazards: h);
      expect((f.state, f.koCause), (FighterState.defeated, KoCause.spikes));
    });

    test('walking under it on the floor is fine', () {
      final h = Hazards(l);
      final f = make(l, 600, hazards: h);
      f.input.right = true;
      step(f, 1.5, hazards: h);
      expect(f.state, isNot(FighterState.defeated));
      expect(f.position.x, greaterThan(1000));
    });
  });

  group('on a breakable floor block', () {
    test('a wall on a paper block breaks (crumbles) when the block breaks, whatever it is made of; both come back next round', () {
      for (final material in ['paper', 'brick', 'cement']) {
        final l = layoutOf([block(800, 150, 'paper'), wall(800, material, base: 150)]);
        final m = fight(l, 300, 2100);
        final w = l.walls.single, b = l.blocks.single;
        expect(m.hazards.isStanding(w), isTrue);
        m.hazards.hit(b);
        expect((m.hazards.isStanding(w), m.hazards.crumbleAge(w)), (false, 0), reason: material);
        expect(m.hazards.goneLedges, containsAll([b, l.wallTops.single]));
        m.labEndRound(1);
        run(m, MatchController.roundOverTime + dt);
        expect(m.hazards.isStanding(w), isTrue, reason: material);
        expect(m.hazards.brokenBlocks, isEmpty, reason: material);
      }
    });

    test('a spike wall on a brick block crumbles with it (a blast), and comes back with it', () {
      final l = layoutOf([block(800, 150, 'brick'), spikes(800, base: 150)]);
      final m = fight(l, 300, 2100);
      final s = l.spikeWalls.single;
      m.hazards.hit(l.blocks.single, blast: true);
      expect(m.hazards.isSpikeWallStanding(s), isFalse);
      expect(m.hazards.standingSpikeWalls, isEmpty);
      m.labEndRound(1);
      run(m, MatchController.roundOverTime + dt);
      expect(m.hazards.isSpikeWallStanding(s), isTrue);
    });

    test('on a cement block the wall stays (a paper wall still breaks when hit)', () {
      final l = layoutOf([block(800, 150, 'cement'), wall(800, 'paper', base: 150)]);
      final h = Hazards(l);
      h.hit(l.blocks.single);
      expect(h.isStanding(l.walls.single), isTrue);
      h.hit(l.walls.single);
      expect(h.isStanding(l.walls.single), isFalse);
    });

    test('whoever stands on the wall falls when the block under it breaks', () {
      final l = layoutOf([block(800, 150, 'paper'), wall(800, 'brick', base: 150)]);
      final h = Hazards(l);
      final f = make(l, 800, height: 370, hazards: h);
      step(f, 0.1, hazards: h);
      expect(f.standingLedge is WallTop, isTrue);
      h.hit(l.blocks.single);
      step(f, 1.5, hazards: h);
      expect((f.isAirborne, f.position.y), (false, floor));
    });

    test('a broken block (with its wall) waits to come back while someone stands in the wall\'s space', () {
      final l = layoutOf([block(800, 150, 'paper'), wall(800, 'paper', base: 150)]);
      final h = Hazards(l);
      h.hit(l.blocks.single);
      h.startRound();
      h.comeBack([Rect.fromLTWH(770, floor - 300, 60, 120)], floor); // in the wall's space, above the block's
      expect(h.isStanding(l.walls.single), isFalse);
      h.comeBack([Rect.fromLTWH(300, floor - 120, 60, 120)], floor);
      expect(h.isStanding(l.walls.single), isTrue);
    });
  });

  group('the CPU\'s route map', () {
    // A long ledge 800-1600 at 150 with a cement wall on it at 1200 (1185-1215).
    ArenaLayout split(String material, {bool spikes = false}) => layoutOf([
          ledge(1200, 150, w: 800),
          spikes ? Piece(Pieces.spikes, {'x': 1200.0, 'base': 150.0}) : wall(1200, material, base: 150),
        ]);

    test('a cement wall or spike wall splits the surface it stands on into two parts; you can\'t walk off at the wall', () {
      for (final l in [split('cement'), split('', spikes: true)]) {
        final g = LedgeGraph(l), whole = l.ledges.single;
        final left = g.levelAt(whole, 900)!, right = g.levelAt(whole, 1500)!;
        expect([(left.left, left.right), (right.left, right.right)], [(800, 1185), (1215, 1600)]);
        expect((g.canWalkOff(left, left: true), g.canWalkOff(left, left: false)), (true, false));
        expect((g.canWalkOff(right, left: true), g.canWalkOff(right, left: false)), (false, true));
        final r = g.route(left, right)!;
        expect(r.first.isWalkOff && r.first.walkOffLeft!, isTrue); // down off the far end, round and back up
        expect(g.route(null, whole), isNotNull); // (asked about as a whole: any part counts)
      }
    });

    test('paper and brick walls don\'t split anything (the CPU breaks them)', () {
      for (final m in ['paper', 'brick']) {
        final l = split(m);
        expect(LedgeGraph(l).levelAt(l.ledges.single, 900), l.ledges.single, reason: m);
      }
    });

    test('the CPU on one side of a cement wall on a long ledge reaches the opponent on the other side within 10 s', () {
      final a = Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
        ledge(1200, 150, w: 800),
        wall(1200, 'cement', base: 150),
        Piece(Pieces.p1, {'x': 1450.0, 'height': 150.0}), // the opponent (does nothing)
        Piece(Pieces.p2, {'x': 950.0, 'height': 150.0}), // the CPU
      ]);
      final l = a.layout, w = l.walls.single;
      const level = CpuLevel(reactionTime: 0.2, blockChance: 0, attackRange: 100, aggression: 1);
      final m = MatchController(make(l, 1450), make(l, 950, facingRight: false), cpu: CpuBrain(level, random: Random(3)), levelFor: (_) => level, random: Random(1))
        ..setArena(a)
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      expect((m.p2.standingLedge, m.p2.position.x < w.left), (l.ledges.single, true));
      double? reached;
      var t = 0.0;
      run(m, 10, each: () {
        t += dt;
        if (reached == null && m.p2.standingLedge == l.ledges.single && m.p2.position.x > w.right) reached = t;
      });
      // ignore: avoid_print
      print('the CPU got round the cement wall in ${reached?.toStringAsFixed(1)} s');
      expect(reached, isNotNull);
    });
  });

  group('JSON', () {
    test('round trip with a base height; an old wall or spike wall without one loads as 0', () {
      final a = Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
        block(800, 150, 'cement'),
        wall(800, 'brick', base: 150),
        ledge(1400, 300),
        spikes(1400, base: 300),
        Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
        Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
      ]);
      final back = Arena.parse(a.toJsonText());
      expect(back.toJsonText(), a.toJsonText());
      expect((back.layout.walls.single.baseHeight, back.layout.spikeWalls.single.baseHeight), (150, 300));
      final old = Arena.parse(
          '{"id": "o", "name": "O", "width": 2400, "height": 1350, "p1": {"x": 300}, "p2": {"x": 2100}, "pieces": [{"kind": "wall", "x": 800, "material": "cement"}, {"kind": "spikes", "x": 1200}]}');
      expect((old.layout.walls.single.baseHeight, old.layout.spikeWalls.single.baseHeight), (0, 0));
    });
  });

  group('builder', () {
    test('a wall or spike wall dropped on a floor block, a ledge or a branch snaps onto its top; on a lift it doesn\'t', () {
      final b = ArenaBuilder();
      b.add(Pieces.floor, 1600, 200);
      b.add(Pieces.ledge, 1000, 300);
      b.add(Pieces.tree, 400, 0);
      b.add(Pieces.liftH, 2000, 400);
      final onBlock = b.add(Pieces.wall, 1600, 185, values: {'material': 'cement'}); // a little below its top: still on it
      final onLedge = b.add(Pieces.spikes, 1000, 340);
      final branch = Arena.fromPieces(id: 'x', name: 'x', width: 2400, height: 1350, pieces: b.pieces).layout.trees.single.branches.first;
      final onBranch = b.add(Pieces.wall, branch.centreX, branch.height + 60);
      final onFloor = b.add(Pieces.wall, 1300, 120);
      final lift = b.pieces.firstWhere((p) => p.kind == Pieces.liftH);
      final nearLift = b.add(Pieces.wall, (lift.num_('from') + lift.num_('to')) / 2, 420);
      expect([for (final i in [onBlock, onLedge, onBranch, onFloor, nearLift]) b.pieces[i].num_('base')], [200, 300, branch.height, 0, 0]);
      expect(b.warnings().where((w) => w.text.contains('floating')), isEmpty);
      // A wall's top isn't checked like a ledge, and a wall standing on a ledge isn't "too close" to it.
      expect([for (final w in b.warnings()) if (w.text.contains('60 wide') || w.text.contains('420') || w.text.contains('520') || w.text.contains('too close to the wall')) w.text], isEmpty);
      // Moving it keeps it on what's under it.
      b.moveBy(onBlock, 0, 400);
      expect(b.pieces[onBlock].num_('base'), 200);
    });

    test('a wall whose bottom rests on nothing is "floating"; the panel lists its base height', () {
      final b = ArenaBuilder();
      b.pieces.add(Piece(Pieces.wall, {'x': 1000.0, 'base': 250.0, 'material': 'brick'}));
      b.pieces.add(Piece(Pieces.spikes, {'x': 1400.0, 'base': 100.0}));
      final texts = [for (final w in b.warnings()) w.text];
      expect(texts, contains('wall floating: Wall at x 1000'));
      expect(texts, contains('wall floating: Spike wall at x 1400'));
      expect([for (final f in Pieces.wall.fields) f.key], ['x', 'base', 'material']);
      expect([for (final f in Pieces.spikes.fields) f.key], ['x', 'base']);
    });
  });
}
