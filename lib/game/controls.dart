import 'package:flutter/services.dart';

import 'menu.dart';

/// What one player is pressing right now.
///
/// [left], [right], [block] and [attack] are "held" buttons. [attackPressed],
/// [dashPressed], [jumpPressed] and [throwAwayPressed] are "just pressed" signals: the game sets them when the key
/// goes down and the fighter clears them once it has used them.
class PlayerInput {
  bool left = false;
  bool right = false;
  bool block = false;

  /// The attack key is held down (the jetpack flies while it is).
  bool attack = false;
  bool attackPressed = false;
  bool dashPressed = false;
  bool jumpPressed = false;

  /// Throw away the held item (S for player 1, Down for player 2).
  bool throwAwayPressed = false;

  /// S / Down is held (held 0.2 s in front of a station, it gets you in; inside the missile or launcher station it steers; see stations.dart).
  bool down = false;

  /// W / Up (the jump key) is held (inside the missile or launcher station it steers).
  bool up = false;

  void clear() {
    left = right = block = attack = attackPressed = dashPressed = jumpPressed = throwAwayPressed = down = up = false;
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
    required this.jump,
    required this.throwAway,
    required this.label,
  });

  final Set<LogicalKeyboardKey> left;
  final Set<LogicalKeyboardKey> right;
  final Set<LogicalKeyboardKey> attack;
  final Set<LogicalKeyboardKey> block;
  final Set<LogicalKeyboardKey> dash;
  final Set<LogicalKeyboardKey> jump;
  final Set<LogicalKeyboardKey> throwAway;

  /// Short on-screen hint, e.g. "A D move · F attack · G block · H dash".
  final String label;

  /// One map with the keys of both: holding a key from either one works.
  KeyMap merge(KeyMap other, {required String label}) => KeyMap(
        left: {...left, ...other.left},
        right: {...right, ...other.right},
        attack: {...attack, ...other.attack},
        block: {...block, ...other.block},
        dash: {...dash, ...other.dash},
        jump: {...jump, ...other.jump},
        throwAway: {...throwAway, ...other.throwAway},
        label: label,
      );

  void apply(KeyEvent event, Set<LogicalKeyboardKey> held, PlayerInput input) {
    bool any(Set<LogicalKeyboardKey> keys) => keys.any(held.contains);
    input.left = any(left);
    input.right = any(right);
    input.block = any(block);
    input.attack = any(attack);
    input.down = any(throwAway);
    input.up = any(jump);
    if (event is KeyDownEvent) {
      if (attack.contains(event.logicalKey)) input.attackPressed = true;
      if (dash.contains(event.logicalKey)) input.dashPressed = true;
      if (jump.contains(event.logicalKey)) input.jumpPressed = true;
      if (throwAway.contains(event.logicalKey)) input.throwAwayPressed = true;
    }
  }
}

final player1Keys = KeyMap(
  left: {LogicalKeyboardKey.keyA},
  right: {LogicalKeyboardKey.keyD},
  attack: {LogicalKeyboardKey.keyF},
  block: {LogicalKeyboardKey.keyG},
  dash: {LogicalKeyboardKey.keyH},
  jump: {LogicalKeyboardKey.keyW},
  throwAway: {LogicalKeyboardKey.keyS},
  label: 'A D move  W jump  F attack  G block  H dash: shove!  S throw item away',
);

final player2Keys = KeyMap(
  left: {LogicalKeyboardKey.arrowLeft},
  right: {LogicalKeyboardKey.arrowRight},
  attack: {LogicalKeyboardKey.numpad1, LogicalKeyboardKey.comma},
  block: {LogicalKeyboardKey.numpad2, LogicalKeyboardKey.period},
  dash: {LogicalKeyboardKey.numpad3, LogicalKeyboardKey.slash},
  jump: {LogicalKeyboardKey.arrowUp},
  throwAway: {LogicalKeyboardKey.arrowDown},
  label: 'Arrows move   Up jump   1 or , attack   2 or . block   3 or / dash: shove!   Down throw item away',
);

/// Survival: one player can use either key set.
final soloKeys = player1Keys.merge(player2Keys, label: 'A D or Arrows move   W or Up jump   F or , attack   G or . block   H or / dash: shove!   S or Down throw item away');

/// Send a key press to the right player's input for this mode.
/// In Survival both key sets drive player 1, and player 2 is left to the CPU.
void applyKeys(GameMode mode, KeyEvent event, Set<LogicalKeyboardKey> held, PlayerInput p1, PlayerInput p2) {
  switch (mode) {
    case GameMode.twoPlayer:
      player1Keys.apply(event, held, p1);
      player2Keys.apply(event, held, p2);
    case GameMode.survival:
      soloKeys.apply(event, held, p1);
  }
}
