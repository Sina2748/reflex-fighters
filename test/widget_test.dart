import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

void main() {
  testWithGame<FighterGame>('arena loads with two fighters', FighterGame.new, (game) async {
    await game.ready();
    expect(game.world.children.whereType<RectangleComponent>().length, 2); // the floor, and the arena's background above it
    expect(game.p1.position.x < game.p2.position.x, isTrue);
  });

  final played = <String>[];
  testWithGame<FighterGame>(
    'the run-over screen plays the win sound only for a new best',
    () => FighterGame(sounds: Sounds(player: (file, volume) async => played.add(file), loader: (_) async {})..unlock()),
    (game) async {
      await game.ready();
      game.flow.handleKey(FlowKey.choose); // leave the title's silent demo
      game.update(0);
      final m = game.match..mode = GameMode.survival;
      m.run.isNewBest = false;
      m.onMatchWon!();
      expect(played, isEmpty);
      m.run.isNewBest = true;
      m.onMatchWon!();
      expect(played, [Sounds.win]);
    },
  );
}
