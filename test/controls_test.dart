import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/menu.dart';

KeyDownEvent down(LogicalKeyboardKey key) =>
    KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero);

void main() {
  test('in 2 PLAYERS mode each key set drives its own player', () {
    final p1 = PlayerInput(), p2 = PlayerInput();
    applyKeys(GameMode.twoPlayer, down(LogicalKeyboardKey.arrowLeft), {LogicalKeyboardKey.arrowLeft}, p1, p2);
    expect(p2.left, isTrue);
    expect(p1.left, isFalse);
  });

  test('in Survival, player 2 keys do not change player 2', () {
    final p1 = PlayerInput(), p2 = PlayerInput();
    for (final key in [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.comma, LogicalKeyboardKey.period, LogicalKeyboardKey.slash]) {
      applyKeys(GameMode.survival, down(key), {key}, p1, p2);
    }
    expect([p2.left, p2.right, p2.block, p2.attackPressed, p2.dashPressed], everyElement(isFalse));
  });

  test('in Survival, either key set drives player 1, and one set does not cancel the other', () {
    final p1 = PlayerInput(), p2 = PlayerInput();
    applyKeys(GameMode.survival, down(LogicalKeyboardKey.comma), {LogicalKeyboardKey.comma}, p1, p2);
    expect(p1.attackPressed, isTrue);

    // Holding A (set 1) while pressing the period key (set 2): both count.
    final held = {LogicalKeyboardKey.keyA, LogicalKeyboardKey.period};
    applyKeys(GameMode.survival, down(LogicalKeyboardKey.period), held, p1, p2);
    expect(p1.left, isTrue);
    expect(p1.block, isTrue);
  });

  test('W jumps for P1, Up for P2, and either one in Survival', () {
    final p1 = PlayerInput(), p2 = PlayerInput();
    applyKeys(GameMode.twoPlayer, down(LogicalKeyboardKey.keyW), {LogicalKeyboardKey.keyW}, p1, p2);
    expect(p1.jumpPressed, isTrue);
    expect(p2.jumpPressed, isFalse);
    applyKeys(GameMode.twoPlayer, down(LogicalKeyboardKey.arrowUp), {LogicalKeyboardKey.arrowUp}, p1, p2);
    expect(p2.jumpPressed, isTrue);

    final solo = PlayerInput(), cpu = PlayerInput();
    applyKeys(GameMode.survival, down(LogicalKeyboardKey.arrowUp), {LogicalKeyboardKey.arrowUp}, solo, cpu);
    expect(solo.jumpPressed, isTrue);
    expect(cpu.jumpPressed, isFalse);
    solo.clear();
    expect(solo.jumpPressed, isFalse);
  });

  test('S throws the item away for P1, Down for P2, and either one in Survival', () {
    final p1 = PlayerInput(), p2 = PlayerInput();
    applyKeys(GameMode.twoPlayer, down(LogicalKeyboardKey.keyS), {LogicalKeyboardKey.keyS}, p1, p2);
    expect((p1.throwAwayPressed, p2.throwAwayPressed), (true, false));
    p1.clear();
    applyKeys(GameMode.twoPlayer, down(LogicalKeyboardKey.arrowDown), {LogicalKeyboardKey.arrowDown}, p1, p2);
    expect((p1.throwAwayPressed, p2.throwAwayPressed), (false, true));

    for (final key in [LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown]) {
      final solo = PlayerInput(), cpu = PlayerInput();
      applyKeys(GameMode.survival, down(key), {key}, solo, cpu);
      expect((solo.throwAwayPressed, cpu.throwAwayPressed), (true, false), reason: '$key');
      solo.clear();
      expect(solo.throwAwayPressed, isFalse);
    }
  });
}
