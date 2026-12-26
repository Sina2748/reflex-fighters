import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_themes.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/art_style.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/flags.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// The country flags: one per country theme, drawn once into a Picture, shown small next to the arena's name (the
// round's start, the title demo's corner, Survival's run-over line, the Test Lab's arena list), never for a retired
// arena or a theme with no country.

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void main() {
  setUp(() => ArtStyle.folded = true);

  test('every playable arena\'s theme has a flag (all of them but The Desk\'s and the paper ones), each a real country theme', () {
    for (final a in Arenas.playable) {
      final noCountry = const {'desk', 'dungeon', 'temple', 'ship'}.contains(a.themeId);
      expect(Flags.themeFor(a), noCountry ? isNull : a.themeId, reason: a.id);
    }
    expect(Flags.countries, hasLength(30));
    for (final id in Flags.countries) {
      expect(ArenaThemes.byId(id).id, id); // (a theme the game has)
    }
    for (final id in const ['desk', 'dungeon', 'temple', 'ship']) {
      expect(Flags.has(id), isFalse);
      expect(Flags.pictureFor(id), isNull);
    }
  });

  test('retired arenas show no flag, whatever their theme', () {
    expect(Arenas.retired, isNotEmpty);
    for (final id in Arenas.retired) {
      expect(Flags.themeFor(Arenas.all.firstWhere((a) => a.id == id)), isNull, reason: id);
    }
    expect(Flags.themeFor(null), isNull);
  });

  test('each flag is made once and cached (drawing it again makes nothing new)', () {
    final before = Flags.made;
    final first = {for (final id in Flags.countries) id: Flags.pictureFor(id)};
    final madeNow = Flags.made - before;
    expect(madeNow, lessThanOrEqualTo(Flags.countries.length)); // (some may have been made by an earlier test)
    final r = PictureRecorder();
    final c = Canvas(r);
    for (var i = 0; i < 5; i++) {
      for (final id in Flags.countries) {
        Flags.draw(c, id, Offset.zero, 24);
        expect(identical(Flags.pictureFor(id), first[id]), isTrue);
      }
    }
    r.endRecording().dispose();
    expect(Flags.made - before, madeNow); // nothing new made
  });

  testWithGame<FighterGame>('the round-start name shows its country\'s flag (none on The Desk), and the title demo\'s corner line has one', newGame, (game) async {
    await game.ready();
    for (final (id, flag) in const [('ironlace', 'france'), ('desk', null)]) {
      game.match.pinnedArena = Arenas.byId(id);
      game.match.labStartMatch(GameMode.twoPlayer);
      game.flow.labFollowMatch();
      game.update(dt);
      game.update(dt);
      expect(game.match.phase, MatchPhase.countdown);
      final (text, shown, _, _, _) = game.arenaNameShown;
      expect(text, Arenas.byId(id).name);
      expect(shown, flag, reason: id);
      game.match.labGoToTitle();
    }
    // The title demo: its corner line ("Iron Lace") has the flag in front.
    game.match.pinnedArena = null;
    game.flow.labShow(Screen.title);
    for (var t = 0.0; t < 120 && !game.flow.demoRunning; t += dt) {
      game.update(dt);
    }
    expect(game.flow.demoRunning, isTrue);
    game.update(dt);
    expect(game.demoArenaLine, isNotEmpty);
    expect(game.demoArenaFlag, Flags.themeFor(game.match.arena));
  });

  testWithGame<FighterGame>('Survival\'s GAME OVER screen and the initials screen: just "You beat n fighters", no arena name and no flag anywhere', newGame, (game) async {
    await game.ready();
    for (final (beaten, best, screen) in const [(0, false, Screen.results), (6, true, Screen.initials)]) {
      game.match.labRunOver(beaten, newBest: best); // (0 beaten: straight to GAME OVER; 6, a new best: the initials first)
      game.flow.labFollowMatch();
      for (var i = 0; i < 3; i++) {
        game.update(dt);
      }
      expect(game.flow.screen, screen);
      expect(game.match.runOverText, anyOf('You beat $beaten fighters', beaten == 1 ? 'YOU BEAT 1 OPPONENT' : 'YOU BEAT $beaten OPPONENTS'));
      expect(game.match.runOverText, isNot(contains('reached')));
      expect(game.arenaNameShown.$1, ''); // (no arena name on it)
      expect(game.demoArenaFlag, isNull); // (and the only other flag, the demo's, isn't there)
      game.match.labGoToTitle();
    }
  });
}
