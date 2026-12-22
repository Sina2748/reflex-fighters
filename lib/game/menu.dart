/// The ways to play, chosen on the main menu. [party] is 4 PLAYERS (Task 10.1): 2 to 4 people, everyone against
/// everyone, no CPUs, nothing counted.
enum GameMode { twoPlayer, survival, party }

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
    const modes = [GameMode.twoPlayer, GameMode.survival]; // (the old title menu: 4 PLAYERS starts from its join screen)
    selected = modes[(modes.indexOf(selected) + step) % modes.length]; // % never goes negative in Dart
  }

  /// Back to the first choice (used when the game returns to the title by itself).
  void reset() => selected = GameMode.twoPlayer;
}
