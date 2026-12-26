import 'dart:io';
import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/how_to_play.dart';
import 'package:reflex_fighters/game/key_chips.dart';
import 'package:reflex_fighters/game/menu_pointer.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/ui_text.dart';

// How to Play on a phone (touch only): two bigger cards a page, side by side, their text about twice as big; the page
// number and the dots follow. Keyboard and controller pages are unchanged.

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void run(FighterGame g, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    g.update(dt);
  }
}

void main() {
  // The real font: the text must fit as it is drawn.
  setUpAll(() async {
    final font = FontLoader(UiText.fontFamily)..addFont(File('assets/fonts/Fredoka-Variable.ttf').readAsBytes().then(ByteData.sublistView));
    await font.load();
  });

  test('the phone\'s pages: the same cards in the same order, at most two a page, each page named after the one it comes from', () {
    final phone = HowToPlay.phonePages;
    expect(phone, hasLength(14));
    expect(HowToPlay.pageCount(touch: true), 14);
    expect(HowToPlay.pageCount(touch: false), 8);
    expect(phone.every((p) => p.cards.isNotEmpty && p.cards.length <= 2), isTrue);
    expect([for (final p in phone) ...p.cards], [for (final p in HowToPlay.pages) ...p]);
    expect([for (final p in phone) p.page], ScreenFlow.howToPhoneFrom);
    // The last part of each page carries its own line (pause, the rules, PARTY).
    expect([for (final (i, p) in phone.indexed) if (p.last) i], [1, 2, 4, 6, 8, 9, 11, 13]);
    expect(HowToPlay.pageTitle(0, touch: true), 'MOVES  1/14');
    expect(HowToPlay.pageTitle(13, touch: true), 'STATIONS  14/14');
    expect(HowToPlay.pageTitle(0, touch: false), 'MOVES  1/8'); // (unchanged)
  });

  test('the text about twice as big; the cards bigger; everything fits in its card and on the screen', () {
    const p = HowToPlay.phoneText, k = HowToPlay.cardText;
    for (final (big, small) in [(p.name, k.name), (p.line, k.line), (p.button, k.button)]) {
      expect(big / small, inInclusiveRange(1.7, 2.2));
    }
    final normal = HowToPlay.cardRects(4).first;
    for (final count in [1, 2]) {
      final rects = HowToPlay.phoneCardRects(count);
      expect(rects.first.width * rects.first.height, greaterThan(1.8 * normal.width * normal.height));
      for (final r in rects) {
        expect(r.left, greaterThan(HowToPlay.arrowInset + 20));
        expect(r.right, lessThan(FighterGame.arenaWidth - HowToPlay.arrowInset - 20));
        expect(r.top, greaterThan(HowToPlay.pageTitleY + 16));
        expect(r.bottom, lessThan(HowToPlay.bottomLineY - 12));
      }
      if (count == 2) expect((rects[0].top, rects[0].overlaps(rects[1])), (rects[1].top, false)); // side by side
    }
    for (final page in HowToPlay.phonePages) {
      final rects = HowToPlay.phoneCardRects(page.cards.length);
      for (final (i, card) in page.cards.indexed) {
        final r = rects[i];
        final lines = HowToPlay.linesOf(card, r, text: p);
        expect(lines.length, greaterThanOrEqualTo(card.lines.length));
        expect(lines.join(' '), card.lines.join(' '), reason: card.name); // (only broken between words)
        final paint = UiText.paint(p.line, FighterGame.grey);
        for (final line in lines) {
          expect(paint.getLineMetrics(line).width, lessThanOrEqualTo(r.width - 2 * HowToPlay.phoneTextInset), reason: '${card.name}: "$line"');
        }
        final demo = HowToPlay.demoRect(r, withButtons: card.buttons.isNotEmpty, lines: lines.length, buttonsBeside: card.buttonsBeside, text: p);
        expect(demo.height, greaterThan(170), reason: card.name);
        if (card.buttons.isNotEmpty) {
          final w = card.buttonsBeside
              ? HowToPlay.nameRowWidth(card, pad: false, touch: true, text: p)
              : KeyChips.width(HowToPlay.buttonLabels(card.buttons, pad: false, touch: true), p.button);
          expect(w, lessThan(r.width - 24), reason: '${card.name} buttons');
        }
        expect(UiText.paint(p.name, FighterGame.white, title: true).getLineMetrics(card.name).width, lessThan(r.width - 24), reason: card.name);
      }
    }
    // The 14 dots fit between the page arrows.
    expect(HowToPlay.dotAt(0, 14).dx, greaterThan(HowToPlay.arrowInset + 40));
    expect(HowToPlay.dotAt(13, 14).dx, lessThan(FighterGame.arenaWidth - HowToPlay.arrowInset - 40));
  });

  testWithGame<FighterGame>('with touch: 14 pages of two cards, round and round; with keys: the 8 pages as before; a switch keeps the same cards in view',
      newGame, (g) async {
    await g.ready();
    g.lastInput = InputKind.touch;
    g.flow.labShow(Screen.howToPlay);
    run(g, 0.6);
    expect((g.flow.howToTouch, g.flow.howToPageCount, g.flow.howToPage), (true, 14, 0));
    expect(g.howTo.demos, hasLength(2));
    for (var i = 1; i < 14; i++) {
      g.flow.handleKey(FlowKey.right);
      run(g, dt);
      expect(g.flow.howToPage, i);
      expect(g.howTo.demos, hasLength(HowToPlay.phonePages[i].cards.length));
      final recorder = PictureRecorder();
      g.render(Canvas(recorder)); // (draws without an error)
      recorder.endRecording().dispose();
    }
    g.flow.handleKey(FlowKey.right);
    run(g, dt);
    expect(g.flow.howToPage, 0); // round again
    // Phone page 6 of 14 (ITEMS: Mines, Gas can) -> with keys, page 4 of 8 (the same cards, and the Chainsaw).
    g.flow.howToPage = 5;
    run(g, dt);
    g.lastInput = InputKind.keys;
    run(g, dt);
    expect((g.flow.howToTouch, g.flow.howToPageCount, g.flow.howToPage), (false, 8, 3));
    expect(g.howTo.demos, hasLength(3));
    // ...and back: the first phone page of it.
    g.lastInput = InputKind.touch;
    run(g, dt);
    expect(g.flow.howToPage, 5);
    // Keys: Enter on the last page leaves, as before (8 pages).
    g.lastInput = InputKind.keys;
    run(g, dt);
    g.flow.howToPage = 7;
    g.flow.handleKey(FlowKey.choose);
    expect(g.flow.screen, Screen.mainMenu);
  });
}
