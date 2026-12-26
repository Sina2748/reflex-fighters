import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// A calmer title page: the demo shows no banner ("ROUND 1", "FIGHT!", "EMBER WINS THE ROUND") and no arena name in the
// middle; DEMO and the flag with the arena's name stay in the top right corner. Real fights are unchanged.

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void main() {
  testWithGame<FighterGame>('the title demo: through countdowns, fights and round ends, no banner and no middle arena name; the corner line stays', newGame,
      (game) async {
    await game.ready();
    game.flow.labShow(Screen.title);
    for (var t = 0.0; t < 120 && !game.flow.demoRunning; t += dt) {
      game.update(dt);
    }
    expect(game.flow.demoRunning, isTrue);
    final phases = <MatchPhase>{}, banners = <String>{};
    for (var t = 0.0; t < 60 && game.flow.demoRunning; t += dt) {
      game.update(dt);
      phases.add(game.match.phase);
      if (game.match.banner.isNotEmpty) banners.add(game.match.banner);
      expect(game.bannerShown, '', reason: '${game.match.phase.name}: "${game.match.banner}"');
      expect(game.arenaNameShown.$1, '', reason: game.match.phase.name);
      expect(game.demoArenaLine, game.match.arena?.name ?? '');
    }
    expect(phases, containsAll([MatchPhase.countdown, MatchPhase.fighting])); // (it really went through rounds)
    expect(banners, contains('FIGHT!')); // (the match had a banner: the title just didn't show it)
    expect(game.demoArenaShown.$1, isNotEmpty);
  });

  testWithGame<FighterGame>('a real fight still shows "ROUND 1", "FIGHT!" and the arena name in the middle', newGame, (game) async {
    await game.ready();
    game.match.labStartMatch(GameMode.twoPlayer);
    game.flow.labFollowMatch();
    game.update(dt);
    expect(game.match.phase, MatchPhase.countdown);
    expect(game.bannerShown, isNotEmpty);
    expect(game.arenaNameShown.$1, game.match.arena!.name);
    final seen = <String>{};
    for (var t = 0.0; t < 6; t += dt) {
      game.update(dt);
      seen.add(game.bannerShown);
    }
    expect(seen, containsAll(['ROUND 1', 'FIGHT!']));
  });
}
