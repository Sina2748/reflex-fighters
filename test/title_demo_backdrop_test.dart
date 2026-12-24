import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_themes.dart';
import 'package:reflex_fighters/game/art_style.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// The title's demo shows its arena's own look (its backdrop, live effect, colours and weather) under a soft dark veil,
// with the arena's name small under DEMO; moving to the next arena, the backdrop crossfades. The menus, and the title
// with no demo running, keep the fixed menu look (The Desk's sky, darker).

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

/// Draws a frame (so the backdrop's drawing runs too).
void draw(FighterGame game) {
  final recorder = PictureRecorder();
  game.render(Canvas(recorder));
  recorder.endRecording().dispose();
}

/// Runs until [done] (at most [limit] seconds); false if it never was.
bool runUntil(FighterGame game, bool Function() done, {double limit = 120}) {
  for (var t = 0.0; t < limit; t += dt) {
    game.update(dt);
    if (done()) return true;
  }
  return false;
}

void main() {
  setUp(() => ArtStyle.folded = true);

  testWithGame<FighterGame>('on the title with the demo running, the backdrop is the arena\'s own (not the desk\'s) and it changes, with a crossfade, every round', newGame, (game) async {
    await game.ready();
    expect(game.flow.screen, Screen.title);
    expect(runUntil(game, () => game.flow.demoRunning), isTrue);
    game.update(dt);
    game.update(dt);
    final seen = <String>[];
    for (var round = 0; round < 3; round++) {
      final a = game.match.arena!;
      expect(game.showsMenuLook, isFalse);
      expect(game.backdropShown, a.backdropId);
      expect(game.backdropShown, isNot('desk'));
      expect(game.demoArenaLine, '${a.name} · ${ArenaThemes.byId(a.themeId).name}');
      draw(game);
      seen.add(a.backdropId);
      if (round == 2) break;
      // The next round: another arena, and its backdrop fades in over the old one's.
      expect(runUntil(game, () => game.match.arena != a), isTrue, reason: 'round ${round + 1}: the demo stayed in ${a.id}');
      game.update(dt);
      game.update(dt);
      final (from, done) = game.backdropFade;
      expect(from, a.backdropId);
      expect(done, inExclusiveRange(0, 1));
      draw(game);
      for (var t = 0.0; t < FighterGame.demoBackdropFade + 0.05; t += dt) {
        game.update(dt);
      }
      expect(game.backdropFade, ('', 1.0));
      expect(game.flow.demoRunning, isTrue);
    }
    expect(seen.toSet(), hasLength(3), reason: '$seen');
  });

  testWithGame<FighterGame>('with no demo running, and on every other menu screen, it is the menu look', newGame, (game) async {
    await game.ready();
    expect(runUntil(game, () => game.flow.demoRunning), isTrue);
    game.update(dt);
    expect(game.backdropShown, isNot('desk'));
    for (final screen in [Screen.mainMenu, Screen.howToPlay, Screen.leaderboard, Screen.join, Screen.initials]) {
      game.flow.screen = screen;
      if (screen != Screen.initials) game.update(dt); // (the initials with no score to enter go back to the title)
      expect(game.flow.demoRunning, isFalse, reason: '$screen');
      expect(game.showsMenuLook, isTrue, reason: '$screen');
      expect(game.backdropShown, 'desk', reason: '$screen');
      expect(game.demoArenaLine, '', reason: '$screen');
      if (screen == Screen.initials) continue; // (needs a score to enter to be drawn)
      expect(game.backdropFade, ('', 1.0), reason: '$screen: no crossfade on the menus');
      draw(game);
    }
    // Back on the title before its demo starts: the menu look again.
    game.match.labGoToTitle();
    game.flow.screen = Screen.title;
    expect(game.flow.demoRunning, isFalse);
    expect(game.backdropShown, 'desk');
    expect(game.demoArenaLine, '');
  });

  test('the veil is soft (25 to 35%) and the crossfade about 0.4 s', () {
    expect(FighterGame.demoVeil, inInclusiveRange(0.25, 0.35));
    expect(FighterGame.demoBackdropFade, closeTo(0.4, 1e-9));
  });
}
