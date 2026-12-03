/// The ways to play, chosen on the title screen.
enum GameMode { twoPlayer, survival }

/// The mode menu on the title screen: which choice is highlighted.
/// No drawing code, so it is easy to test.
class ModeMenu {
  /// What each choice says on screen, top to bottom.
  static const Map<GameMode, String> labels = {
    GameMode.twoPlayer: '2 PLAYERS',
    GameMode.survival: 'SURVIVAL',
  };

  GameMode selected = GameMode.twoPlayer;

  /// Move the highlight down (+1) or up (-1), wrapping around at the ends.
  void move(int step) {
    final count = GameMode.values.length;
    selected = GameMode.values[(selected.index + step) % count]; // % never goes negative in Dart
  }

  /// Back to the first choice (used when the game returns to the title by itself).
  void reset() => selected = GameMode.twoPlayer;
}
