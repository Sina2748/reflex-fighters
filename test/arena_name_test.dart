import 'dart:io';

import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/flags.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/menu_art.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/ui_text.dart';
import 'package:reflex_fighters/game/sounds.dart';

// The arena's name at the start of a round: all through the countdown (under "ROUND n" / "FIGHT!"), then smaller
// and higher for the first 2 s of the fight, fading out over 0.5 s. The countdown itself is unchanged. The title's
// demo shows its arena under DEMO in the same look as the fight's small one: the flag, then the name, nothing else.

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void main() {
  // The real fonts (the test font draws every letter as a full square): the title's line and the logo as they are drawn.
  setUpAll(() async {
    for (final (family, file) in [(UiText.fontFamily, 'assets/fonts/Fredoka-Variable.ttf'), (UiText.displayFamily, 'assets/fonts/SedgwickAveDisplay-Regular.ttf')]) {
      await (FontLoader(family)..addFont(File(file).readAsBytes().then(ByteData.sublistView))).load();
    }
  });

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

  testWithGame<FighterGame>('both lines are exactly the arena\'s name (no number, no country), and the title\'s looks like the fight\'s small one', newGame, (game) async {
    await game.ready();
    final ironLace = Arenas.byId('ironlace');
    // In a fight, every mode: just the name.
    for (final mode in [GameMode.twoPlayer, GameMode.survival, GameMode.party]) {
      game.match
        ..arenasRotate = true
        ..pinnedArena = null;
      if (mode == GameMode.party) {
        game.flow.labPartyTest();
      } else {
        game.match.labStartMatch(mode);
        game.flow.labFollowMatch();
      }
      game.update(dt);
      final a = game.match.arena!;
      expect(game.match.arenaLine, a.name, reason: mode.name);
      expect(game.arenaNameShown.$1, a.name, reason: mode.name);
      game.match.labGoToTitle();
    }
    // On the title: just the name too, its flag in front, in the fight's small look.
    game.match.pinnedArena = ironLace;
    game.flow.labShow(Screen.title);
    for (var t = 0.0; t < 120 && !game.flow.demoRunning; t += dt) {
      game.update(dt);
    }
    expect(game.flow.demoRunning, isTrue);
    game.update(dt);
    final (text, flag, opacity, size, box) = game.demoArenaShown;
    expect(text, 'Iron Lace');
    expect(game.demoArenaLine, 'Iron Lace');
    expect(flag, 'france');
    expect(opacity, FighterGame.arenaNameFightOpacity);
    expect(size, FighterGame.arenaNameFightScale);
    expect(box.right, closeTo(FighterGame.arenaWidth - 16, 0.01)); // (top right, under DEMO)
    // An arena with no flag: only its name.
    final noFlag = Arenas.all.firstWhere((a) => Flags.themeFor(a) == null);
    game.match.arena = noFlag;
    game.update(dt);
    expect(game.demoArenaShown.$1, noFlag.name);
    expect(game.demoArenaShown.$2, isNull);
  });

  testWithGame<FighterGame>('the longest arena name on the title stays on screen, clear of the logo, DEMO and the "Arena pinned" note', newGame, (game) async {
    await game.ready();
    game.match.pinnedArena = Arenas.byId('ironlace');
    game.flow.labShow(Screen.title);
    for (var t = 0.0; t < 120 && !game.flow.demoRunning; t += dt) {
      game.update(dt);
    }
    expect(game.flow.demoRunning, isTrue);
    // The logo as the title draws it: "FOLDED FIGHTERS" in the graffiti font, centred on MenuLayout.titleLogo.
    final logo = MenuText.layout('FOLDED FIGHTERS', MenuLayout.titleLogoSize, const Color(0xFFFFFFFF), bold: true, display: true);
    final logoBox = Rect.fromCenter(center: MenuLayout.titleLogo, width: logo.width, height: logo.height);
    var widest = Rect.zero;
    var widestName = '';
    for (final a in Arenas.all) {
      game.match.arena = a;
      game.update(dt);
      final box = game.demoArenaShown.$5;
      expect(box.left, greaterThanOrEqualTo(0), reason: a.name);
      expect(box.right, lessThanOrEqualTo(FighterGame.arenaWidth), reason: a.name);
      expect(box.top, greaterThan(16 + 18), reason: '${a.name}: under DEMO');
      expect(box.bottom, lessThan(FighterGame.demoPinnedNoteY), reason: '${a.name}: over the "Arena pinned" note');
      expect(box.overlaps(logoBox), isFalse, reason: a.name);
      if (box.width > widest.width) (widest, widestName) = (box, a.name);
    }
    expect(widestName, isNotEmpty);
    expect(widest.bottom, lessThan(logoBox.top), reason: widestName);
  });
}
