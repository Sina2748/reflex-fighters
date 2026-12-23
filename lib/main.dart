import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';

import 'game/arena_builder_ui.dart';
import 'game/board_game.dart';
import 'game/env.dart';
import 'game/fighter_game.dart';

void main() {
  // The page's address ending in ?board (e.g. .../qa/?board) shows the
  // second-screen leaderboard instead of the game.
  final boardOnly = Uri.base.queryParameters.containsKey('board');
  if (boardOnly) return runApp(GameWidget(game: BoardGame()));
  final game = FighterGame();
  final keys = FocusNode(debugLabel: 'game');
  game.refocus = keys.requestFocus; // (the arena builder gives the keyboard back when it closes)
  runApp(Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => game.pointerDown(), // (a click lets the browser play sound too: the title's demo music starts)
    child: GameWidget<FighterGame>(
      game: game,
      focusNode: keys,
      // The arena builder's screen (Test Lab, QA and dev only: prod never opens it).
      overlayBuilderMap: {if (!isProd) FighterGame.builderOverlay: (context, game) => ArenaBuilderScreen(game: game)},
    ),
  ));
}
