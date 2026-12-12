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

// Task 6.5 (2): at most 9 mines in the whole arena; no limit per fighter.

const dt = 1 / 60;
const floor = 1230.0;

Fighter make(double x, {bool right = true}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: right,
    startPosition: Vector2(x, floor),
    arena: const ArenaLayout(width: 2400, edgeMargin: 60));

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    m.update(dt);
  }
}

MatchController fight() {
  final m = MatchController(make(200), make(2300, right: false), random: Random(1))..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

/// p1 sets a mine down at [x] (picking up a new pack when its hands are empty).
void placeAt(MatchController m, double x) {
  if (!m.p1.holdsMine) m.p1.pickUpMine();
  m.p1.position.x = x;
  m.p1.input.attackPressed = true;
  run(m, 0.4);
}

void main() {
  test('a fighter can pick up pack after pack and set all of them down (no limit of their own)', () {
    final m = fight();
    for (var i = 0; i < 6; i++) {
      placeAt(m, 200 + i * 200.0);
    }
    expect(m.mines.length, 6); // two packs' worth
    expect(m.mines.every((mine) => mine.owner == m.p1), isTrue);
  });

  test('at most 9 in the arena: a 10th makes the oldest fizzle out (no blast), and the total never goes over 9', () {
    expect(MatchController.maxMinesInArena, 9);
    final m = fight();
    final fizzled = <Mine>[];
    var bursts = 0;
    m.onMineFizzle = fizzled.add;
    m.onMineBurst = (_, _) => bursts++;
    var most = 0;
    for (var i = 0; i < 9; i++) {
      placeAt(m, 150 + i * 180.0);
      most = max(most, m.mines.length);
    }
    expect(m.mines.length, 9);
    expect(fizzled, isEmpty);
    final oldest = m.mines.first;
    placeAt(m, 150 + 9 * 180.0); // the 10th
    expect(m.mines.length, 9);
    expect(fizzled, [oldest]);
    expect(m.mines.contains(oldest), isFalse);
    expect(bursts, 0); // a fizzle, not a blast
    expect([m.p1.state, m.p2.state], isNot(contains(FighterState.defeated)));
    for (final x in [1950.0, 2130.0, 2310.0]) {
      placeAt(m, x);
      most = max(most, m.mines.length);
    }
    expect(most, lessThanOrEqualTo(9));
    expect(m.mines.length, 9);
    expect(fizzled.length, 4); // the oldest each time
  });
}
