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

  /// S / Down is held (held 0.2 s in front of a station, it gets you in; inside the missile or air strike station it steers; see stations.dart).
  bool down = false;

  /// W / Up (the jump key) is held (inside the missile or air strike station it steers).
  bool up = false;

  /// A controller's stick pushed past its dead zone, as a direction (x right, y down; null: not pushed, or keys).
  /// Inside the missile station it points the missile anywhere, not just 8 ways (Task 8.5); the CPU sets it too.
  Offset? stick;

  void clear() {
    left = right = block = attack = attackPressed = dashPressed = jumpPressed = throwAwayPressed = down = up = false;
    stick = null;
  }
}

/// The "held" buttons of one player, from the keyboard or a controller (Task 8.0).
class HeldButtons {
  const HeldButtons({
    this.left = false,
    this.right = false,
    this.block = false,
    this.attack = false,
    this.down = false,
    this.up = false,
  });

  static const none = HeldButtons();

  final bool left;
  final bool right;
  final bool block;
  final bool attack;
  final bool down;
  final bool up;

  /// Held in either one.
  HeldButtons operator |(HeldButtons other) => HeldButtons(
        left: left || other.left,
        right: right || other.right,
        block: block || other.block,
        attack: attack || other.attack,
        down: down || other.down,
        up: up || other.up,
      );

  void writeTo(PlayerInput input) {
    input.left = left;
    input.right = right;
    input.block = block;
    input.attack = attack;
    input.down = down;
    input.up = up;
  }

  @override
  bool operator ==(Object other) =>
      other is HeldButtons &&
      other.left == left &&
      other.right == right &&
      other.block == block &&
      other.attack == attack &&
      other.down == down &&
      other.up == up;

  @override
  int get hashCode => Object.hash(left, right, block, attack, down, up);

  @override
  String toString() => 'HeldButtons(${[
        if (left) 'left',
        if (right) 'right',
        if (block) 'block',
        if (attack) 'attack',
        if (down) 'down',
        if (up) 'up'
      ].join(' ')})';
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

  /// Which of this player's buttons the [held] keys hold.
  HeldButtons heldFrom(Set<LogicalKeyboardKey> held) {
    bool any(Set<LogicalKeyboardKey> keys) => keys.any(held.contains);
    return HeldButtons(
        left: any(left), right: any(right), block: any(block), attack: any(attack), down: any(throwAway), up: any(jump));
  }

  /// A key went down or up: the held buttons are the keys held now, plus whatever the player's
  /// controller holds ([also], Task 8.0), so the keyboard and the controller don't cancel each other out.
  void apply(KeyEvent event, Set<LogicalKeyboardKey> held, PlayerInput input, {HeldButtons also = HeldButtons.none}) {
    (heldFrom(held) | also).writeTo(input);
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
/// [pad1] and [pad2]: what each player's controller holds now (Task 8.0).
void applyKeys(GameMode mode, KeyEvent event, Set<LogicalKeyboardKey> held, PlayerInput p1, PlayerInput p2,
    {HeldButtons pad1 = HeldButtons.none, HeldButtons pad2 = HeldButtons.none}) =>
    applyKeysTo(mode, event, held, [p1, p2], pads: [pad1, pad2]);

/// Task 10.0: the same for any number of fighters. Each one's input source is its key set ([keysFor]: key set A,
/// today's W A S D + F G H, for player 1; key set B, the arrows + , . /, for player 2; none for players 3 and 4) and
/// its controllers ([pads], one per input, in player order; see Gamepads.padsFor).
void applyKeysTo(GameMode mode, KeyEvent event, Set<LogicalKeyboardKey> held, List<PlayerInput> inputs, {List<HeldButtons> pads = const []}) {
  for (var i = 0; i < inputs.length; i++) {
    final keys = keysFor(mode, i + 1);
    final pad = i < pads.length ? pads[i] : HeldButtons.none;
    if (keys != null) {
      keys.apply(event, held, inputs[i], also: pad);
    } else if (i > 0 && mode != GameMode.survival) {
      pad.writeTo(inputs[i]); // (no keys of its own: just its controller)
    }
  }
}

/// The key set player [player] (1, 2...) uses in [mode]: key set A for player 1 and B for player 2 in 2 PLAYERS,
/// both for player 1 in Survival; none for the CPU's player 2 in Survival, nor for players 3 and 4 (controllers only).
KeyMap? keysFor(GameMode mode, int player) => switch (mode) {
      GameMode.twoPlayer => player == 1 ? player1Keys : (player == 2 ? player2Keys : null),
      GameMode.survival => player == 1 ? soloKeys : null,
      GameMode.party => null, // (4 PLAYERS: whichever key set joined a slot drives it, see party.dart)
    };

/// Every move with its keys for each player and its controller button: the one list the Tab / Share
/// controls box, How to Play's cards and the hints all read, so they can't drift apart.
enum Move {
  move('Move', ['A', 'D'], ['Arrows'], 'stick', 'move', touch: 'Stick'),
  jump('Jump', ['W'], ['Up'], 'Cross', 'jump', touch: 'Jump'),
  attack('Attack', ['F'], [',', '1'], 'Square', 'attack', touch: 'Attack'),
  block('Block', ['G'], ['.', '2'], 'R1', 'block', touch: 'Block'),
  dash('Dash: shove!', ['H'], ['/', '3'], 'Circle', 'dash', padAlso: 'L1', touch: 'Dash'),
  throwAway('Throw item away', ['S'], ['Down'], 'Down', 'throw away', touch: 'Drop'),
  pause('Pause', ['Esc'], ['Esc'], 'Options', 'pause', touch: 'Pause'),
  controls('Controls', ['Tab'], ['Tab'], 'Share', 'controls', touch: ''),
  getIn('Get in a station', ['S'], ['Down'], 'Down', 'get in', touch: 'Get in');

  const Move(this.label, this.p1, this.p2, this.pad, this.short, {this.padAlso, required this.touch});

  /// The phone's touch control that does it ("Stick", "Attack"...; '' for none), shown after a touch (Part C).
  final String touch;

  /// "Dash: shove!" (the moves table's first column).
  final String label;

  /// Player 1's and player 2's keys, one per chip (either key of a player works; in Survival one player uses both sets).
  final List<String> p1, p2;

  /// The controller button (PlayStation names, in words: the font has no button symbols).
  final String pad;

  /// A second button that does it too, listed only in the controls box ("Circle/L1").
  final String? padAlso;

  /// What it does in a word or two ("throw away"), for the controller lines.
  final String short;

  /// Every controller button that does it (the controls box's controller column: Circle and L1).
  List<String> get padButtons => [pad, ?padAlso];
}
