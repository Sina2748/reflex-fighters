import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/screens.dart';

import 'gamepad_test.dart' show newGame;
import 'winner_screen_test.dart' show dt, run, startTwoPlayers;

// The frame time is clamped (FighterGame.maxFrameTime): when the browser pauses the page (a hidden tab, a sleeping
// laptop) the next frame can be many seconds long; the game counts it as a short one, so the match never takes one big
// step.

void main() {
  test('the longest frame counted is 1/15 s', () {
    expect(FighterGame.maxFrameTime, closeTo(1 / 15, 1e-12));
  });

  testWithGame<FighterGame>('a 10 s frame in a match counts as 1/15 s: the round timer barely moves, nobody jumps across the arena', newGame, (g) async {
    await g.ready();
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.5);
    expect(g.match.phase, MatchPhase.fighting);
    final timer = g.match.roundTimeLeft;
    final before = [for (final f in g.fighters) f.position.clone()];
    g.update(10);
    expect(g.match.phase, MatchPhase.fighting);
    expect(timer - g.match.roundTimeLeft, lessThanOrEqualTo(FighterGame.maxFrameTime + 1e-9));
    for (var i = 0; i < before.length; i++) {
      expect(g.fighters[i].position.distanceTo(before[i]), lessThan(60), reason: 'fighter ${i + 1}');
    }
    // A normal frame is untouched.
    final t = g.match.roundTimeLeft;
    g.update(dt);
    expect(t - g.match.roundTimeLeft, closeTo(dt, 1e-9));
  });

  testWithGame<FighterGame>('a 30 s frame during the title demo doesn\'t end its round or skip ahead', newGame, (g) async {
    await g.ready();
    run(g, MatchController.countdownTime + 0.5);
    expect((g.flow.screen, g.flow.demoRunning, g.match.phase), (Screen.title, true, MatchPhase.fighting));
    final timer = g.match.roundTimeLeft, round = g.match.roundsStarted;
    g.update(30);
    expect(g.match.phase, MatchPhase.fighting);
    expect(g.match.roundsStarted, round);
    expect(timer - g.match.roundTimeLeft, lessThanOrEqualTo(FighterGame.maxFrameTime + 1e-9));
  });
}
