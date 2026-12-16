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
    'the match-over screen plays the win fanfare in 2 PLAYERS; a Survival run ends silently (run_over is off for now)',
    () => FighterGame(
        sounds: Sounds(player: (file, volume) async => played.add(file), loader: (_) async {}, exists: (f) async => f == 'run_over.mp3')
          ..unlock()),
    (game) async {
      await game.ready();
      await game.sounds.preload();
      game.flow.handleKey(FlowKey.choose); // leave the title's silent demo
      game.update(0);
      played.clear();
      final m = game.match..mode = GameMode.twoPlayer;
      m.onMatchWon!();
      expect(played, [ShippedSound.win]); // (no win.mp3 here: its stand-in)
      m.mode = GameMode.survival;
      m.onMatchWon!();
      expect(played, [ShippedSound.win]); // (run_over.mp3 is there, but not played)
    },
  );
}
