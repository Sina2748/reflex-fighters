import 'dart:io';
import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/board_art.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/how_to_play.dart';
import 'package:reflex_fighters/game/menu_art.dart';
import 'package:reflex_fighters/game/roster.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/ui_text.dart';

// The big words (the logo, the page titles, the fight's banners, the winner and the words that pop up in a fight) in
// the graffiti font, Sedgwick Ave Display; everything else in Fredoka.

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void draw(FighterGame g) {
  final recorder = PictureRecorder();
  g.render(Canvas(recorder));
  recorder.endRecording().dispose();
}

Future<void> loadFont(String family, String file) async {
  final font = FontLoader(family)..addFont(File(file).readAsBytes().then(ByteData.sublistView));
  await font.load();
}

void main() {
  // The real fonts (the test font draws every letter as a full square): widths as they are drawn.
  setUpAll(() async {
    await loadFont(UiText.fontFamily, 'assets/fonts/Fredoka-Variable.ttf');
    await loadFont(UiText.displayFamily, 'assets/fonts/SedgwickAveDisplay-Regular.ttf');
  });

  test('the font file is bundled (in pubspec.yaml, its licence beside it)', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('family: ${UiText.displayFamily}'));
    expect(pubspec, contains('asset: assets/fonts/SedgwickAveDisplay-Regular.ttf'));
    expect(File('assets/fonts/SedgwickAveDisplay-Regular.ttf').existsSync(), isTrue);
    expect(File('assets/fonts/SedgwickAve-OFL.txt').readAsStringSync(), contains('SIL Open Font License'));
  });

  test('display: the graffiti font, 1.2 times bigger, with no weight settings; without it, Fredoka as before', () {
    expect((UiText.displayFamily, UiText.displayScale), ('SedgwickAveDisplay', 1.2));
    final big = UiText.style(56, FighterGame.white, title: true, fullSize: true, display: true);
    expect((big.fontFamily, big.fontWeight, big.fontVariations), (UiText.displayFamily, null, null));
    expect(big.fontSize, closeTo(56 * 1.2, 1e-9));
    final small = UiText.style(56, FighterGame.white, display: true);
    expect(small.fontSize, closeTo(56 * UiText.scale * 1.2, 1e-9));
    final plain = UiText.style(56, FighterGame.white, title: true);
    expect((plain.fontFamily, plain.fontWeight), (UiText.fontFamily, FontWeight.w700));
    expect(plain.fontSize, closeTo(56 * UiText.scale, 1e-9));
    // The menu text keeps the two apart (the flag is part of its cache key).
    final a = MenuText.layout('WORD', 40, MenuColours.white, bold: true), b = MenuText.layout('WORD', 40, MenuColours.white, bold: true, display: true);
    expect(identical(a, b), isFalse);
    expect(MenuText.width('WORD', 40, bold: true, display: true), b.width);
  });

  testWithGame<FighterGame>('in a fight: the banners, the winner and the pop-up words in the graffiti font; the timer, names, arena name and scores in Fredoka', newGame,
      (g) async {
    await g.ready();
    final fonts = g.fontsUsed;
    for (final big in ['banner', 'winner', 'spotlight winner', 'pop', 'whoosh', 'splash', 'sizzle']) {
      expect(fonts[big], UiText.displayFamily, reason: big);
    }
    for (final small in ['timer', 'corner name', 'arena name', 'final score', 'streak line', 'spotlight label']) {
      expect(fonts[small], UiText.fontFamily, reason: small);
    }
    // The winner's colour changes its renderer: still the graffiti font.
    g.match.labRunOver(0, newBest: false);
    g.flow.labFollowMatch();
    for (var i = 0; i < 5; i++) {
      g.update(dt);
    }
    expect(g.fontsUsed['winner'], UiText.displayFamily);
  });

  testWithGame<FighterGame>('the menus: the logo and the page titles in the graffiti font; the strips, help lines and the rest in Fredoka', newGame, (g) async {
    await g.ready();
    void visit(void Function() go) {
      go();
      for (var i = 0; i < 40; i++) {
        g.update(dt);
        draw(g);
      }
    }

    visit(() {}); // the title (the logo)
    visit(() => g.flow.labShow(Screen.mainMenu));
    visit(() => g.flow.openSettings());
    visit(() => g.flow.labShow(Screen.leaderboard));
    visit(() => g.flow.labShow(Screen.join));
    visit(g.flow.labPause);
    visit(() => g.flow.screen = Screen.stillThere);
    visit(() {
      g.match.labRunOver(6, newBest: true); // (a new best: the initials)
      g.flow.labFollowMatch();
    });
    final laid = MenuText.laidOut.toSet();
    for (final letter in ['O', 'D', 'G']) {
      expect(laid, contains((letter, true)), reason: 'the logo\'s $letter'); // (a key chip's F is Fredoka: single letters can be both)
    }
    for (final title in ['SETTINGS', 'HIGH SCORES', 'PARTY 2-4', 'PAUSED', 'STILL THERE?', 'NEW HIGH SCORE!']) {
      expect(laid, contains((title, true)), reason: title); // (SETTINGS, HIGH SCORES, PARTY 2-4 are strips too: those in Fredoka)
    }
    for (final strip in ['1 PLAYER', '2 PLAYERS', 'HOW TO PLAY', 'RESUME', 'START AGAIN']) {
      expect(laid, contains((strip, false)), reason: strip);
      expect(laid, isNot(contains((strip, true))), reason: '$strip: a strip, in Fredoka');
    }
    expect(laid.where((t) => t.$2).map((t) => t.$1).toSet().difference({'FOLDED FIGHTERS', ...'FOLDED FIGHTERS'.split(''), 'WORD', 'SETTINGS', 'HIGH SCORES', 'PARTY 2-4', 'PAUSED', 'STILL THERE?', 'NEW HIGH SCORE!'}),
        isEmpty); // (nothing else in it)
    // How to Play's title, the board's title.
    expect(HowToPlay.textPaint(HowToPlay.titleSize, FighterGame.white).style.fontFamily, UiText.displayFamily);
    expect(HowToPlay.textPaint(HowToPlay.nameSize, FighterGame.white, bold: true).style.fontFamily, UiText.fontFamily);
    expect(HowToPlay.textPaint(HowToPlay.lineSize, FighterGame.grey).style.fontFamily, UiText.fontFamily);
    expect(boardTitlePaint.style.fontFamily, UiText.displayFamily);
  });

  test('every banner fits on the screen with room at the sides: the longest, with all four fighters, narrower than 1200', () {
    final banner = UiText.paint(56, FighterGame.white, title: true, fullSize: true, display: true);
    final winner = UiText.paint(88, FighterGame.white, title: true, display: true);
    final spotlight = UiText.paint(84, FighterGame.white, title: true, display: true);
    final names = [for (final r in roster) r.name];
    expect(names, containsAll(['PRISM', 'EMBER', 'MOSS', 'VIOLET']));
    final banners = [
      'ROUND 1', 'ROUND 3', 'OPPONENT 3', 'OPPONENT 100', 'FIGHT!', 'KO! NEXT OPPONENT', 'DOUBLE KO! DRAW', 'TIME! DRAW', 'TIME! NO WINNER', 'NO WINNER', //
      for (final n in names) '$n WINS THE ROUND',
    ];
    var widest = 0.0;
    for (final b in banners) {
      final w = banner.getLineMetrics(b).width;
      expect(w, lessThan(1200), reason: b);
      widest = w > widest ? w : widest;
    }
    expect(banner.getLineMetrics('VIOLET WINS THE ROUND').width, lessThan(1200));
    for (final w in ['GAME OVER', for (final n in names) '$n WINS!']) {
      expect(winner.getLineMetrics(w).width, lessThan(1200), reason: w);
      expect(spotlight.getLineMetrics(w).width, lessThan(1200), reason: w);
    }
    expect(widest, greaterThan(300)); // (measured in the real font, not nothing)
  });
}
