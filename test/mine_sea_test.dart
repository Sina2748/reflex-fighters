import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

// A mine is refused over the sea (or lava) only down on the floor, where it would sink. On a ledge, a wall top or a
// lift or ferry above the water it goes down as anywhere else, goes off as anywhere else, and rides what it lies on.

const dt = 1 / 60;
const floor = 1230.0;
const overSea = Ledge(centreX: 900, width: 400, height: 150); // 700-1100, over the sea at 600-1200
const overLava = Ledge(centreX: 1700, width: 300, height: 150); // 1550-1850, over the lava at 1500-1900
const raised = Barrier(centreX: 1000, width: 60, height: 80, baseHeight: 150); // a wall on the ledge over the sea
const ferry = MovingPlatform(fromX: 2100, fromHeight: 120, toX: 2300, toHeight: 120, width: 200, speed: 160); // over the sea at 2000-2400
const layout = ArenaLayout(
  width: 2600,
  edgeMargin: 60,
  ledges: [overSea, overLava],
  walls: [raised],
  platforms: [ferry],
  sea: [Sea(fromX: 600, toX: 1200), Sea(fromX: 1500, toX: 1900, lava: true), Sea(fromX: 2000, toX: 2400)],
);

Fighter make(double x, {bool right = true}) =>
    Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: layout);

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    m.update(dt);
  }
}

/// A 2 PLAYERS match past its countdown, nothing dropping, P2 far away on the left; P1 put at [x], [height] up.
MatchController fightWithP1At(double x, {double height = 0}) {
  final m = MatchController(make(200), make(2540, right: false), random: Random(1))..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  m.p2.moveToArena(layout, Vector2(200, floor));
  m.p1.moveToArena(layout, Vector2(x, floor), startHeight: height);
  run(m, 0.2); // (settled: standing)
  return m;
}

/// P1 presses attack with a pack of mines: the mine it set down (null: refused).
Mine? setMine(MatchController m) {
  if (!m.p1.holdsMine) m.p1.pickUpMine();
  final before = m.mines.length;
  m.p1.input.attackPressed = true;
  run(m, dt);
  return m.mines.length > before ? m.mines.last : null;
}

void main() {
  for (final (what, l) in [('the sea', overSea), ('lava', overLava)]) {
    test('on a ledge above $what: the mine goes down on the ledge', () {
      final m = fightWithP1At(l.centreX - 60, height: l.height);
      expect(m.p1.standingLedge, l);
      expect(m.hazards.seaUnder(m.p1.mineSpotX), isNotNull); // (the water is right under it)
      expect(m.p1.canSetMineHere, isTrue);
      final mine = setMine(m)!;
      expect(mine.ledge, l);
      expect(mine.surfaceY, floor - l.height);
      run(m, 2);
      expect(m.mines, contains(mine)); // (it lies there: nothing sinks)
    });
  }

  test('on a wall top above the sea: the mine goes down on the wall', () {
    final m = fightWithP1At(raised.centreX, height: raised.baseHeight + raised.height);
    expect(m.p1.standingLedge, isA<WallTop>());
    expect(m.p1.canSetMineHere, isTrue);
    expect(setMine(m)!.ledge, isA<WallTop>());
  });

  test('down on the floor over the sea it is still refused (it would only sink)', () {
    final m = fightWithP1At(300);
    m.p1.pickUpMine();
    m.p1.moveToArena(layout, Vector2(900, floor)); // (on the floor, in the middle of the water: the moment before falling in)
    expect(m.p1.standingLedge, isNull);
    expect(m.p1.canSetMineHere, isFalse);
    m.p1.position.x = 1650; // (and over the lava)
    expect(m.p1.canSetMineHere, isFalse);
  });

  test('a mine on a ledge over the sea goes off when the other player steps up to it', () {
    final m = fightWithP1At(overSea.left + 40, height: overSea.height);
    final mine = setMine(m)!;
    m.p1.moveToArena(layout, Vector2(300, floor)); // (the owner well away)
    run(m, Mine.armTime + 0.1);
    m.p2.moveToArena(layout, Vector2(raised.centreX - 60, floor), startHeight: overSea.height); // (this side of the wall on it)
    m.p2.input.left = true; // walks along the ledge into it
    run(m, 1.5);
    expect(m.mines, isNot(contains(mine)));
    expect(m.lastRoundWinner, 1);
    expect(m.p2.fellInSea, isFalse); // (the blast, not the water)
  });

  test('a mine on a ferry over the sea rides along with it and stays on it', () {
    final m = fightWithP1At(ferry.fromX, height: ferry.fromHeight);
    final on = m.p1.standingLedge;
    expect(on, isA<PlatformLedge>());
    expect(m.p1.canSetMineHere, isTrue);
    final mine = setMine(m)!;
    expect(mine.ledge, on);
    m.p1.moveToArena(layout, Vector2(300, floor)); // (off the ferry: it goes on without its owner)
    final offset = mine.x - on!.centreX;
    final startX = mine.x;
    var moved = 0.0;
    for (var i = 0; i < 6 * 60; i++) {
      run(m, dt);
      moved = max(moved, (mine.x - startX).abs());
      expect(mine.x - on.centreX, closeTo(offset, 1e-6)); // (it rides: the same spot on the ferry all the way)
      expect(mine.surfaceY, closeTo(on.top(floor), 1e-6));
    }
    expect(moved, greaterThan(150)); // (the ferry really went somewhere)
    expect(m.mines, contains(mine));
  });
}
