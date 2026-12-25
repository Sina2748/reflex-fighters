import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/screens.dart';

import 'gamepad_test.dart' show newGame;

// The title's blinking "Press SPACE or ENTER to play": its fade uses paints made once (FighterGame.promptPaints), never
// a new one each frame (the title runs for hours at the booth), and the text is set up again only when the step changes.

const dt = 1 / 60;

void main() {
  test('16 fade steps from 25% to 100%, faintest first', () {
    final p = FighterGame.promptPaints;
    expect(p, hasLength(FighterGame.promptFadeSteps));
    expect(p.first.style.color!.a, closeTo(0.25, 0.01));
    expect(p.last.style.color!.a, closeTo(1, 0.01));
    for (var i = 1; i < p.length; i++) {
      expect(p[i].style.color!.a, greaterThan(p[i - 1].style.color!.a));
    }
  });

  testWithGame<FighterGame>('over 3 s on the title the prompt only ever uses the made-once paints, set again only when its step changes, and fades fully', newGame, (g) async {
    await g.ready();
    expect(g.flow.screen, Screen.title);
    final seen = <TextPaint>{};
    var changes = 0;
    Object? last;
    for (var t = 0.0; t < 3; t += dt) {
      g.update(dt);
      final r = g.promptRenderer;
      expect(FighterGame.promptPaints.any((p) => identical(p, r)), isTrue, reason: 'a new paint at ${t.toStringAsFixed(2)} s');
      seen.add(r as TextPaint);
      if (!identical(r, last)) changes++;
      last = r;
    }
    expect(seen, contains(FighterGame.promptPaints.first)); // (down to 25%...)
    expect(seen, contains(FighterGame.promptPaints.last)); // (...and up to 100%)
    // (A blink a second goes down and up through the steps: 2 x 15 changes a second, about half the frames.)
    expect(changes, lessThanOrEqualTo(2 * (FighterGame.promptFadeSteps - 1) * 3 + 2), reason: 'set again only when the step changes, not every frame');
  });
}
