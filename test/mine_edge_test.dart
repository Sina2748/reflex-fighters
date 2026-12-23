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

// A mine set down with the feet past a ledge's end (the edge grip, Task 8.2) lies wholly on the ledge, at its very
// end, never in the air beside it.

const dt = 1 / 60;
const floor = 1230.0;
const ledge = Ledge(centreX: 800, width: 300, height: 150); // 650-950
const lift = MovingPlatform(fromX: 1500, fromHeight: 100, toX: 1500, toHeight: 300, width: 200); // 1400-1600, up and down
const layout = ArenaLayout(width: 2400, edgeMargin: 60, ledges: [ledge], platforms: [lift], sea: [Sea(fromX: 2000, toX: 2200)]);
const half = Mine.width / 2;

Fighter make(double x, {bool right = true}) =>
    Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: layout);

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    m.update(dt);
  }
}

/// A 2 PLAYERS match past its countdown, nothing dropping, P2 far away on the right; P1 put at [x], [height] up.
MatchController fightWithP1At(double x, {double height = 0}) {
  final m = MatchController(make(200), make(2340, right: false), random: Random(1))..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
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
  for (final (end, x) in [('right', ledge.right + 17), ('left', ledge.left - 17)]) {
    test('standing 17 px past a ledge\'s $end end (inside the grip): the mine lies wholly on the ledge, at its very end, and stays there', () {
      final m = fightWithP1At(x, height: ledge.height);
      expect(m.p1.standingLedge, ledge);
      final mine = setMine(m)!;
      expect(mine.ledge, ledge);
      expect(mine.x, closeTo(end == 'right' ? ledge.right - half : ledge.left + half, 1e-9));
      expect(mine.rect.left, greaterThanOrEqualTo(ledge.left - 1e-9));
      expect(mine.rect.right, lessThanOrEqualTo(ledge.right + 1e-9));
      expect(mine.surfaceY, floor - ledge.height); // at the ledge's height...
      final y = mine.centre.dy;
      run(m, 2);
      expect((m.mines.contains(mine), mine.centre.dy), (true, y)); // ...and it doesn't fall
      expect(mine.x, closeTo(end == 'right' ? ledge.right - half : ledge.left + half, 1e-9));
    });
  }

  test('in the middle of a ledge it goes at the feet, as before', () {
    final m = fightWithP1At(ledge.centreX + 40, height: ledge.height);
    expect(setMine(m)!.x, closeTo(m.p1.position.x, 1e-9));
  });

  test('on a moving lift: kept on the lift\'s ends where it is then, and it rides the lift', () {
    final m = fightWithP1At(lift.fromX + lift.width / 2 + 17, height: lift.fromHeight);
    final on = m.p1.standingLedge;
    expect(on, isA<PlatformLedge>());
    final mine = setMine(m)!;
    expect(mine.ledge, on);
    expect(mine.rect.right, lessThanOrEqualTo(on!.right + 1e-9));
    expect(mine.x, closeTo(on.right - half, 1e-9));
    run(m, 1);
    expect(mine.surfaceY, closeTo(on.top(floor), 1e-6)); // (riding up or down with it)
    expect(mine.rect.right, lessThanOrEqualTo(on.right + 1e-9));
  });

  test('on the floor 17 px out over the sea (inside the grip): the mine lies wholly on the dry ground', () {
    final m = fightWithP1At(2000 + 17);
    expect(m.p1.fellInSea, isFalse);
    final mine = setMine(m)!;
    expect(mine.ledge, isNull);
    expect(mine.rect.right, lessThanOrEqualTo(2000 + 1e-9));
  });

  test('the spacing to its own mines is checked from where the mine would really go, not the feet', () {
    // A mine at the ledge's right end; then, standing 17 px past the end, the next would land on the same spot: refused.
    final m = fightWithP1At(ledge.right - half, height: ledge.height);
    final first = setMine(m)!;
    expect(first.x, closeTo(ledge.right - half, 1e-9));
    run(m, 0.3);
    m.p1.position.x = ledge.right + 17; // (the feet 32 px from the first mine; it would go right onto it)
    run(m, dt);
    expect(m.p1.standingLedge, ledge);
    expect(m.p1.mineSpotX, closeTo(ledge.right - half, 1e-9));
    expect(m.p1.canSetMineHere, isFalse);
    var refused = 0;
    m.p1.onMineRefused = () => refused++;
    expect(setMine(m), isNull);
    expect((refused, m.mines.length), (1, 1));
    // From the other side of the ledge it is fine.
    m.p1.position.x = ledge.left - 17;
    run(m, dt);
    expect(setMine(m)!.x, closeTo(ledge.left + half, 1e-9));
  });
}
