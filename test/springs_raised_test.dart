import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_builder.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

// Task 6.5 (1): springs on floor blocks, ledges, branches and wall tops.

const dt = 1 / 60;
const floor = 1230.0;

ArenaLayout layoutOf(List<Piece> pieces) => Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
      ...pieces,
      Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
      Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
    ]).layout;

Piece spring(double x, {double base = 0}) => Piece(Pieces.spring, {'x': x, 'width': 60.0, 'base': base});

Fighter make(ArenaLayout l, double x, {double height = 0, Hazards? hazards}) {
  final f = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(x, floor), arena: l)
    ..hazards = hazards;
  f.position.setValues(x, floor - height);
  return f;
}

/// How high above [base] a fighter standing on the spring at x 800 gets.
double rise(ArenaLayout l, double base) {
  final h = Hazards(l);
  final f = make(l, 800, height: base, hazards: h);
  final o = make(l, 2300);
  var top = f.position.y;
  for (var t = 0.0; t < 1.5; t += dt) {
    h.update(dt);
    f.step(dt, o);
    top = min(top, f.position.y);
  }
  return floor - base - top;
}

void main() {
  test('a spring on a cement block or a ledge throws you as high above it as a floor spring does', () {
    final onFloor = rise(layoutOf([spring(800)]), 0);
    final onBlock = rise(layoutOf([Piece(Pieces.floor, {'x': 800.0, 'height': 150.0, 'material': 'cement'}), spring(800, base: 150)]), 150);
    final onLedge = rise(layoutOf([Piece(Pieces.ledge, {'x': 800.0, 'height': 300.0, 'width': 320.0}), spring(800, base: 300)]), 300);
    expect(onFloor, greaterThan(600));
    expect(onBlock, closeTo(onFloor, 2));
    expect(onLedge, closeTo(onFloor, 2));
    // ...and a raised spring does nothing to someone on the floor under it.
    final l = layoutOf([Piece(Pieces.ledge, {'x': 800.0, 'height': 300.0, 'width': 320.0}), spring(800, base: 300)]);
    expect(rise(l, 0), lessThan(1));
  });

  test('a spring on a paper floor block breaks with it, and both come back next round', () {
    final l = layoutOf([Piece(Pieces.floor, {'x': 800.0, 'height': 150.0, 'material': 'paper'}), spring(800, base: 150)]);
    final a = Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: Pieces.fromLayout(l, p1x: 300, p2x: 2100));
    final m = MatchController(make(a.layout, 300), make(a.layout, 2100), random: Random(1))
      ..setArena(a)
      ..start(GameMode.twoPlayer);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    final s = a.layout.springs.single;
    expect(m.hazards.isSpringThere(s), isTrue);
    m.hazards.hit(a.layout.blocks.single);
    expect(m.hazards.isSpringThere(s), isFalse);
    expect(m.hazards.springUnder(800, feetHeight: 150), isNull);
    m.labEndRound(1);
    for (var t = 0.0; t < MatchController.roundOverTime + dt; t += dt) {
      m.update(dt);
    }
    expect(m.hazards.isSpringThere(s), isTrue);
  });

  test('JSON round trip with a base; an old spring without one loads on the floor', () {
    final a = Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
      Piece(Pieces.ledge, {'x': 800.0, 'height': 300.0, 'width': 320.0}),
      spring(800, base: 300),
      Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
      Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
    ]);
    final back = Arena.parse(a.toJsonText());
    expect(back.toJsonText(), a.toJsonText());
    expect(back.layout.springs.single.baseHeight, 300);
    final old = Arena.parse('{"id": "o", "name": "O", "width": 2400, "height": 1350, "p1": {"x": 300}, "p2": {"x": 2100}, "pieces": [{"kind": "spring", "x": 800, "width": 60}]}');
    expect(old.layout.springs.single.baseHeight, 0);
    for (final g in Arenas.all) {
      for (final s in g.layout.springs) {
        expect(s.baseHeight, 0, reason: g.id); // (the game's arenas: all on the floor, as before)
      }
    }
  });

  test('the builder snaps a spring onto what it is dropped on (block, ledge, wall top), never a lift; "spring floating"', () {
    final b = ArenaBuilder();
    b.add(Pieces.floor, 1600, 200, values: {'material': 'cement'});
    b.add(Pieces.ledge, 1000, 300);
    b.add(Pieces.wall, 400, 0, values: {'material': 'cement'});
    b.add(Pieces.liftH, 2000, 500);
    final onBlock = b.add(Pieces.spring, 1600, 190);
    final onLedge = b.add(Pieces.spring, 1000, 320);
    final onWall = b.add(Pieces.spring, 400, 240);
    final lift = b.pieces.firstWhere((p) => p.kind == Pieces.liftH);
    final nearLift = b.add(Pieces.spring, (lift.num_('from') + lift.num_('to')) / 2, 520);
    expect([for (final i in [onBlock, onLedge, onWall, nearLift]) b.pieces[i].num_('base')], [200, 300, ArenaLayout.wallHeight, 0]);
    expect(b.warnings().where((w) => w.text.contains('floating')), isEmpty);
    b.pieces.add(Piece(Pieces.spring, {'x': 1300.0, 'width': 60.0, 'base': 450.0}));
    expect([for (final w in b.warnings()) w.text], contains('spring floating: Spring at x 1300'));
  });

  test('the CPU route map: a spring on a ledge throws you from that ledge (not from the floor)', () {
    final l = layoutOf([
      Piece(Pieces.ledge, {'x': 800.0, 'height': 150.0, 'width': 320.0}),
      spring(800, base: 150),
      Piece(Pieces.ledge, {'x': 900.0, 'height': 750.0, 'width': 240.0}),
    ]);
    final g = LedgeGraph(l);
    final low = l.ledges.firstWhere((e) => e.height == 150), high = l.ledges.firstWhere((e) => e.height == 750);
    expect(g.movesFrom(low).any((m) => m.isSpring && m.to == high), isTrue);
    expect(g.movesFrom(null).any((m) => m.isSpring), isFalse);
    expect(g.route(null, high), isNotNull); // (jump onto the low ledge, then the spring)
  });
}
