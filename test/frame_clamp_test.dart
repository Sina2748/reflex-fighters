import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/frame_time.dart' as frame;
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/screens.dart';

import 'gamepad_test.dart' show newGame;
import 'winner_screen_test.dart' show dt, run, startTwoPlayers;

// The frame time is clamped (FighterGame.maxFrameTime, 0.05 s): when the browser pauses the page (a hidden tab, a
// sleeping laptop, a slow frame) the next frame can be seconds long; the game counts it as a short one, so it just
// runs slower for that frame instead of jumping ahead: the round timer, a flying dart, the CPU.

void main() {
  test('the longest frame counted is 0.05 s (1/20 s), the game\'s and the second-screen board\'s', () {
    expect(FighterGame.maxFrameTime, 0.05);
    expect(frame.maxFrameTime, 0.05);
  });

  testWithGame<FighterGame>('a 5 s frame in a match advances it by only 0.05 s: the round timer, a flying dart, nobody jumps across', newGame, (g) async {
    await g.ready();
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.5);
    expect(g.match.phase, MatchPhase.fighting);
    // Player 1 throws a dart.
    g.p1.dartsLeft = 3;
    g.p1Input.attackPressed = true;
    g.update(dt);
    expect(g.match.darts, isNotEmpty);
    final dart = g.match.darts.first, dartX = dart.x;
    final timer = g.match.roundTimeLeft;
    final before = [for (final f in g.fighters) f.position.clone()];
    g.update(5);
    expect(g.match.phase, MatchPhase.fighting);
    expect(timer - g.match.roundTimeLeft, closeTo(FighterGame.maxFrameTime, 1e-9));
    if (g.match.darts.contains(dart)) expect((dart.x - dartX).abs(), lessThanOrEqualTo(900 * FighterGame.maxFrameTime + 1e-6)); // (Dart.speed: 45 px, not 4500)
    for (var i = 0; i < before.length; i++) {
      expect(g.fighters[i].position.distanceTo(before[i]), lessThan(60), reason: 'fighter ${i + 1}');
    }
    // A normal frame is untouched.
    final t = g.match.roundTimeLeft;
    g.update(dt);
    expect(t - g.match.roundTimeLeft, closeTo(dt, 1e-9));
  });

  testWithGame<FighterGame>('the CPU too: against the CPU, a 5 s frame moves its fighter only as far as 0.05 s allows', newGame, (g) async {
    await g.ready();
    startTwoPlayers(g);
    g.match.cpuPlaysP2 = true;
    run(g, MatchController.countdownTime + 1);
    final cpu = g.p2, at = cpu.position.clone(), timer = g.match.roundTimeLeft;
    g.update(5);
    expect(timer - g.match.roundTimeLeft, closeTo(FighterGame.maxFrameTime, 1e-9));
    expect(cpu.position.distanceTo(at), lessThan(100)); // (even a dash covers well under 100 px in 0.05 s)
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
