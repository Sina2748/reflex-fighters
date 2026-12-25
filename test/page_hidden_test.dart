import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/party.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'package:reflex_fighters/game/gamepad.dart';

import 'support/menu_pick.dart';

import 'gamepad_test.dart' show newGame;
import 'winner_screen_test.dart' show dt, endParty, run, startParty, startTwoPlayers;

// The page hidden and shown again (a hidden tab, a sleeping laptop; the browser's visibilitychange): the game didn't run
// meanwhile. A real match comes back paused; the demo just goes on; the idle timers count the hidden time, so a long
// absence goes straight back to the title; the looping sounds stop while hidden and nothing comes back in a burst.

final t0 = DateTime(2026, 12, 24, 12);

/// Every sound played (by file), for the burst test.
final played = <String>[];

/// A game whose sound files are all there, recording what plays.
FighterGame soundGame() {
  played.clear();
  final all = {for (final s in Sfx.values) for (final f in s.files) '$f.mp3'};
  return FighterGame(
    sounds: Sounds(player: (file, volume) async => played.add(file), loader: (_) async {}, exists: (f) async => all.contains(f)),
    gamepads: Gamepads(reader: () => const []),
  );
}

/// Hides the page and shows it again [seconds] later (the game doesn't run in between, as in a browser).
void hideFor(FighterGame g, double seconds) {
  g.pageVisibilityChanged(false, now: t0);
  g.pageVisibilityChanged(true, now: t0.add(Duration(milliseconds: (seconds * 1000).round())));
}

void main() {
  testWithGame<FighterGame>('2 PLAYERS: hidden and shown again, the match comes back on the pause screen (the round not decided meanwhile)', newGame, (g) async {
    await g.ready();
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.5);
    final timer = g.match.roundTimeLeft;
    hideFor(g, 20);
    expect(g.flow.screen, Screen.paused);
    expect(g.flow.pauseChoice, PauseItem.resume);
    run(g, 1);
    expect(g.match.roundTimeLeft, timer); // (frozen under the pause box)
    g.flow.handleKey(FlowKey.back); // Esc: resume
    expect(g.flow.screen, Screen.playing);
  });

  testWithGame<FighterGame>('4 PLAYERS too comes back paused', newGame, (g) async {
    await g.ready();
    startParty(g, const [InputSource.keysA(), InputSource.keysB(), InputSource.pad(0)]);
    run(g, MatchController.countdownTime + 0.5);
    hideFor(g, 5);
    expect(g.flow.screen, Screen.paused);
  });

  testWithGame<FighterGame>('the title demo just goes on (not paused, not stopped)', newGame, (g) async {
    await g.ready();
    run(g, MatchController.countdownTime + 0.5);
    expect(g.flow.demoRunning, isTrue);
    hideFor(g, 120);
    expect((g.flow.screen, g.flow.demoRunning), (Screen.title, true));
    run(g, 1);
    expect(g.flow.demoRunning, isTrue);
  });

  testWithGame<FighterGame>('the idle timeouts count the hidden time: a long absence goes straight back to the title, a short one doesn\'t', newGame, (g) async {
    await g.ready();
    // A match, hidden longer than "Still there?" and its countdown: the title.
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.5);
    hideFor(g, ScreenFlow.idlePauseTime + ScreenFlow.idleQuitTime + 1);
    expect(g.flow.screen, Screen.title);
    expect(g.match.demo || g.match.phase == MatchPhase.title, isTrue); // (the players' match is over: the demo plays)
    // The main menu: hidden less than its idle time, still there; longer, the title.
    run(g, 0.5); // (the title's short key guard)
    g.flow.handleKey(FlowKey.choose);
    run(g, 0.5);
    expect(g.flow.screen, Screen.mainMenu);
    hideFor(g, ScreenFlow.menuIdleTime / 2);
    expect(g.flow.screen, Screen.mainMenu);
    hideFor(g, ScreenFlow.menuIdleTime / 2 + 1); // (together over the idle time)
    expect(g.flow.screen, Screen.title);
    // The pause box: hidden past its idle time, the title.
    run(g, 0.5);
    g.flow.handleKey(FlowKey.choose);
    run(g, 0.5);
    pickMenu(g.flow, MenuItem.twoPlayer);
    run(g, MatchController.countdownTime + 0.5);
    g.flow.handleKey(FlowKey.back);
    expect(g.flow.screen, Screen.paused);
    hideFor(g, ScreenFlow.menuIdleTime + 1);
    expect(g.flow.screen, Screen.title);
  });

  testWithGame<FighterGame>('"Still there?" and the winner screens: hidden past their time, they go on as they would have', newGame, (g) async {
    await g.ready();
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.5);
    g.flow.labPause(stillThere: true);
    hideFor(g, ScreenFlow.idleQuitTime + 1);
    expect(g.flow.screen, Screen.title);
    // 2 PLAYERS winner screen: its 8 s.
    run(g, 0.5);
    g.flow.handleKey(FlowKey.choose);
    run(g, 0.5);
    g.match.labWinnerScreen(1);
    run(g, dt);
    expect(g.flow.screen, Screen.results);
    hideFor(g, MatchController.idleReturnTime + 1);
    expect(g.flow.screen, Screen.title);
    // 4 PLAYERS winner: its 5 s, then JOIN with the same players.
    run(g, 0.5);
    startParty(g, const [InputSource.keysA(), InputSource.keysB()]);
    endParty(g, 1, {2: 1});
    hideFor(g, ScreenFlow.partyResultsTime + 1);
    expect(g.flow.screen, Screen.join);
    expect(g.flow.party.joinedCount, 2);
  });

  testWithGame<FighterGame>('hidden, the looping sounds stop; shown again, no burst of sounds', soundGame, (g) async {
    await g.ready();
    await g.sounds.preload();
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.5);
    g.sounds.setLoops({Sfx.saw});
    expect(g.sounds.isLooping(Sfx.saw), isTrue);
    played.clear();
    g.pageVisibilityChanged(false, now: t0);
    expect(g.sounds.isLooping(Sfx.saw), isFalse);
    g.pageVisibilityChanged(true, now: t0.add(const Duration(seconds: 30)));
    g.update(5); // (the first frame back, however long)
    run(g, 0.2);
    expect(played.length, lessThanOrEqualTo(2)); // (at most the pause sound: nothing queued up while hidden)
    expect(g.sounds.isLooping(Sfx.saw), isFalse);
  });
}
