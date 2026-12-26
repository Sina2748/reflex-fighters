import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/menu_art.dart';
import 'package:reflex_fighters/game/menu_pointer.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/settings.dart';
import 'package:reflex_fighters/game/sounds.dart';

// Two small texts: SETTINGS on a phone never mentions the M key (a phone has none), and Survival's GAME OVER says
// "You beat 3 fighters" (not "Beaten 3").

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void draw(FighterGame g) {
  final recorder = PictureRecorder();
  g.render(Canvas(recorder));
  recorder.endRecording().dispose();
}

void main() {
  test('SOUND EFFECTS\' help line: the M key tip with keys or a controller, none on a phone; the other lines the same either way', () {
    expect(ScreenFlow.settingsHelp(SettingsLine.sound), 'Punches, blasts and menu clicks. M turns all sound on or off.');
    expect(ScreenFlow.settingsHelp(SettingsLine.sound, touch: true), 'Punches, blasts and menu clicks.');
    for (final line in SettingsLine.values.where((l) => l != SettingsLine.sound)) {
      expect(ScreenFlow.settingsHelp(line, touch: true), ScreenFlow.settingsHelp(line), reason: line.name);
      expect(ScreenFlow.settingsHelp(line, touch: true), isNot(contains('M turns')), reason: line.name);
    }
  });

  testWithGame<FighterGame>('the SETTINGS screen on a phone draws the short line (and never the M tip); then with keys, the long one', newGame, (g) async {
    await g.ready();
    for (final (kind, line) in [
      (InputKind.touch, 'Punches, blasts and menu clicks.'),
      (InputKind.keys, 'Punches, blasts and menu clicks. ${SettingItem.muteKeyTip}'),
    ]) {
      g.lastInput = kind;
      g.flow.openSettings();
      g.flow.settingsChoice = SettingsLine.sound;
      for (var i = 0; i < 5; i++) {
        g.update(dt);
        draw(g);
      }
      final drawn = MenuText.laidOut.map((t) => t.$1).toSet();
      expect(drawn, contains(line), reason: kind.name);
      if (kind == InputKind.touch) expect(drawn.where((t) => t.contains('M turns')), isEmpty);
    }
  });

  testWithGame<FighterGame>('GAME OVER in 1 PLAYER: "You beat 0 fighters", "You beat 1 fighter", "You beat 5 fighters"; the best run line stays', newGame, (g) async {
    await g.ready();
    for (final (beaten, text) in const [(0, 'You beat 0 fighters'), (1, 'You beat 1 fighter'), (5, 'You beat 5 fighters')]) {
      g.match.labRunOver(beaten, newBest: false);
      g.flow.labFollowMatch();
      for (var i = 0; i < 3; i++) {
        g.update(dt);
      }
      expect(g.match.runOverText, text);
      expect(g.match.runOverText, isNot(contains('Beaten')));
      g.match.labGoToTitle();
    }
    g.match.labRunOver(6, newBest: true);
    expect(g.match.run.bestLine, 'NEW BEST!');
    expect(g.match.runOverText, 'You beat 6 fighters');
  });
}
