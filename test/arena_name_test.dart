import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/sounds.dart';

// The arena's name at the start of a round: all through the countdown (under "ROUND n" / "FIGHT!"), then smaller
// and higher for the first 2 s of the fight, fading out over 0.5 s. The countdown itself is unchanged.

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void main() {
  test('the timings: the countdown is still 2.0 s; the name stays 2 s into the fight and fades over 0.5 s', () {
    expect(MatchController.countdownTime, 2.0);
    expect(MatchController.arenaNameTime, 2.0);
    expect(MatchController.arenaNameFadeTime, 0.5);
  });

  for (final mode in [GameMode.twoPlayer, GameMode.survival, GameMode.party]) {
    testWithGame<FighterGame>('${mode.name}: the name shows through the countdown and 2 s of fighting, smaller and higher once the fight is on, and is gone by 2.5 s', newGame, (game) async {
      await game.ready();
      game.match.pinnedArena = Arenas.byId('ironlace');
      if (mode == GameMode.party) {
        game.flow.labPartyTest(); // (all four fighters, as the Test Lab's "4 PLAYERS test")
      } else {
        game.match.labStartMatch(mode);
        game.flow.labFollowMatch(); // (the screen follows the match, as the Test Lab's "Go to..." lines)
      }
      game.update(dt);
      expect(game.match.phase, MatchPhase.countdown);
      final (text, flag, opacity, size, at) = game.arenaNameShown;
      expect(text, contains('Iron Lace'));
      expect((flag, opacity, size), ('france', 1.0, 1.0));
      var countdown = dt;
      while (game.match.phase == MatchPhase.countdown) {
        game.update(dt);
        countdown += dt;
        expect(game.arenaNameShown.$1, isNotEmpty);
      }
      expect(countdown, closeTo(MatchController.countdownTime, 2 * dt)); // the fight starts on time
      for (var t = 0.0; t < MatchController.arenaNameTime - 0.05; t += dt) {
        game.update(dt);
        expect(game.arenaNameShown.$1, isNotEmpty, reason: '${t.toStringAsFixed(2)} s into the fight');
      }
      final (_, _, o2, s2, at2) = game.arenaNameShown;
      expect(o2, closeTo(FighterGame.arenaNameFightOpacity, 0.01)); // (a bit see-through)
      expect(s2, closeTo(FighterGame.arenaNameFightScale, 0.01)); // (smaller)
      expect(at2.dy, lessThan(at.dy)); // (higher: under the timer)
      expect(at2.dy, FighterGame.arenaNameFightY);
      for (var t = 0.0; t < 0.3; t += dt) {
        game.update(dt); // (frame by frame: one long update counts as one short frame, see maxFrameTime)
      }
      expect(game.arenaNameShown.$3, lessThan(o2)); // fading
      for (var t = 0.0; t < 0.3; t += dt) {
        game.update(dt);
      }
      expect(game.match.fightAge, greaterThan(MatchController.arenaNameTime + MatchController.arenaNameFadeTime));
      expect(game.arenaNameShown.$1, '');
    });
  }
}
