import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';

import 'game/arena_builder_ui.dart';
import 'game/board_game.dart';
import 'game/env.dart';
import 'game/fighter_game.dart';
import 'game/page_visibility.dart';
import 'game/touch_layer.dart';

void main() {
  // The page's address ending in ?board (e.g. .../qa/?board) shows the
  // second-screen leaderboard instead of the game.
  final boardOnly = Uri.base.queryParameters.containsKey('board');
  if (boardOnly) return runApp(GameWidget(game: BoardGame()));
  final game = FighterGame();
  final keys = FocusNode(debugLabel: 'game');
  game.refocus = keys.requestFocus; // (the arena builder gives the keyboard back when it closes)
  watchPageVisibility(game.pageVisibilityChanged); // (a hidden tab: back to a paused match, the idle timers caught up)
  runApp(Listener(
    behavior: HitTestBehavior.translucent,
    // Every pointer event goes to the game (the menus with the mouse or a finger; a press also lets the browser play
    // sound, like a key).
    onPointerDown: game.pointerEvent,
    onPointerMove: game.pointerEvent,
    onPointerHover: game.pointerEvent,
    onPointerUp: game.pointerEvent,
    onPointerCancel: game.pointerEvent,
    child: Builder(builder: (context) {
      game.reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false; // (the browser asks for less motion: the menus hold still)
      return Stack(textDirection: TextDirection.ltr, children: [
        Positioned.fill(
          child: GameWidget<FighterGame>(
            game: game,
            focusNode: keys,
            // The arena builder's screen (Test Lab, QA and dev only: prod never opens it).
            overlayBuilderMap: {if (!isProd) FighterGame.builderOverlay: (context, game) => ArenaBuilderScreen(game: game)},
          ),
        ),
        Positioned.fill(child: TouchLayer(game: game)), // the phone's touch buttons (1 PLAYER by touch), over the whole screen
      ]);
    }),
  ));
}
