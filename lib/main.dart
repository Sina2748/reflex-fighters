import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';

import 'game/board_game.dart';
import 'game/fighter_game.dart';

void main() {
  // The page's address ending in ?board (e.g. .../qa/?board) shows the
  // second-screen leaderboard instead of the game.
  final boardOnly = Uri.base.queryParameters.containsKey('board');
  runApp(GameWidget(game: boardOnly ? BoardGame() : FighterGame()));
}
