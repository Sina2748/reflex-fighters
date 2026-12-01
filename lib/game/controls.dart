import 'package:flutter/services.dart';

/// What one player is pressing right now.
///
/// [left], [right] and [block] are "held" buttons. [attackPressed] and
/// [dashPressed] are "just pressed" signals: the game sets them when the key
/// goes down and the fighter clears them once it has used them.
class PlayerInput {
  bool left = false;
  bool right = false;
  bool block = false;
  bool attackPressed = false;
  bool dashPressed = false;

  void clear() {
    left = right = block = attackPressed = dashPressed = false;
  }
}

/// Which keys a player uses. Each action can have more than one key, so
/// player 2 works on laptops without a number pad.
class KeyMap {
  const KeyMap({
    required this.left,
    required this.right,
    required this.attack,
    required this.block,
    required this.dash,
    required this.label,
  });

  final Set<LogicalKeyboardKey> left;
  final Set<LogicalKeyboardKey> right;
  final Set<LogicalKeyboardKey> attack;
  final Set<LogicalKeyboardKey> block;
  final Set<LogicalKeyboardKey> dash;

  /// Short on-screen hint, e.g. "A D move · F attack · G block · H dash".
  final String label;

  void apply(KeyEvent event, Set<LogicalKeyboardKey> held, PlayerInput input) {
    bool any(Set<LogicalKeyboardKey> keys) => keys.any(held.contains);
    input.left = any(left);
    input.right = any(right);
    input.block = any(block);
    if (event is KeyDownEvent) {
      if (attack.contains(event.logicalKey)) input.attackPressed = true;
      if (dash.contains(event.logicalKey)) input.dashPressed = true;
    }
  }
}

final player1Keys = KeyMap(
  left: {LogicalKeyboardKey.keyA},
  right: {LogicalKeyboardKey.keyD},
  attack: {LogicalKeyboardKey.keyF},
  block: {LogicalKeyboardKey.keyG},
  dash: {LogicalKeyboardKey.keyH},
  label: 'A D move   F attack   G block   H dash',
);

final player2Keys = KeyMap(
  left: {LogicalKeyboardKey.arrowLeft},
  right: {LogicalKeyboardKey.arrowRight},
  attack: {LogicalKeyboardKey.numpad1, LogicalKeyboardKey.comma},
  block: {LogicalKeyboardKey.numpad2, LogicalKeyboardKey.period},
  dash: {LogicalKeyboardKey.numpad3, LogicalKeyboardKey.slash},
  label: 'Arrows move   1 or , attack   2 or . block   3 or / dash',
);
