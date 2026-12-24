import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/camera_fx.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/party.dart';
import 'package:reflex_fighters/game/screens.dart';

import 'gamepad_test.dart' show FakePad, keyDown, newGame, plugged;

// The winner spotlight at the end of a 2 PLAYERS or 4 PLAYERS match: the camera in on the winner, the rest dimmed, the
// winner big in guard with a glow and confetti in their colour, the others slumped; "PRISM WINS!", who that is (player,
// controller or keys, or CPU), the final score (4 PLAYERS: every fighter's round wins, winner first, with each slot).
// Never in Survival or the demo.

const dt = 1 / 60;

void run(FighterGame g, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    g.update(dt);
  }
}

/// Draws a frame (so the spotlight's drawing runs).
void draw(FighterGame g) {
  final recorder = PictureRecorder();
  g.render(Canvas(recorder));
  recorder.endRecording().dispose();
}

/// From the title into a 2 PLAYERS match (Enter, Enter).
void startTwoPlayers(FighterGame g) {
  g.sounds.unlock();
  g.flow.handleKey(FlowKey.choose);
  run(g, 0.5);
  expect(g.flow.menuChoice, MenuItem.twoPlayer);
  g.flow.handleKey(FlowKey.choose);
  run(g, 0.1);
  expect((g.flow.screen, g.match.mode), (Screen.playing, GameMode.twoPlayer));
}

/// 4 PLAYERS with these [sources] joined in order, the match started (past the JOIN countdown).
void startParty(FighterGame g, List<InputSource> sources) {
  g.sounds.unlock();
  g.flow.handleKey(FlowKey.choose);
  run(g, 0.5);
  g.flow.handleKey(FlowKey.down);
  g.flow.handleKey(FlowKey.choose);
  run(g, 0.5);
  expect(g.flow.screen, Screen.join);
  for (final s in sources) {
    g.flow.joinPress(s);
  }
  expect(g.flow.joinStart(sources.first), isTrue);
  run(g, PartyJoin.countdownTime + 0.2);
  expect((g.flow.screen, g.match.mode, g.fighters.length), (Screen.playing, GameMode.party, sources.length));
}

/// Ends the 4 PLAYERS match with [winner] taking it; the others with these [wins] (by player number).
void endParty(FighterGame g, int winner, Map<int, int> wins) {
  run(g, MatchController.countdownTime + dt);
  for (final e in wins.entries) {
    g.match.wins[e.key - 1] = e.value;
  }
  g.match.wins[winner - 1] = MatchController.partyRoundsToWin - 1;
  g.match.labEndRound(winner);
  for (var t = 0.0; t < 5 && g.flow.screen != Screen.results; t += dt) {
    g.update(dt); // (until the winner shows: its key guard counts from here)
  }
  expect(g.flow.screen, Screen.results);
}

void main() {
  testWithGame<FighterGame>('2 PLAYERS, two people: "EMBER WINS!", who is "Player 2 · Controller 2" (they pressed their controller last), "EMBER 2 - 1 PRISM"', newGame, (g) async {
    await g.ready();
    plugged.addAll([FakePad(0), FakePad(1)]);
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.2);
    plugged[1].press(PadButton.cross); // player 2 jumps with their controller
    run(g, 0.1);
    plugged[1].release(PadButton.cross);
    g.onKeyEvent(keyDown(LogicalKeyboardKey.keyD), {LogicalKeyboardKey.keyD}); // player 1 on the keys
    run(g, 0.1);
    g.match.labWinnerScreen(2);
    run(g, 0.1);
    expect(g.winnerSpotlight, isTrue);
    expect(g.match.banner, 'EMBER WINS!');
    expect(g.slotLabel(2), 'Player 2 · Controller 2');
    expect(g.slotLabel(1), 'Player 1 · Keyboard (WASD)');
    expect(g.scoreOrder, [2, 1]);
    expect(g.scoreLine, 'EMBER 2 - 1 PRISM');
    draw(g);
  });

  testWithGame<FighterGame>('2 PLAYERS, both on the keys: "Player 1 · Keyboard (WASD)" and "Player 2 · Keyboard (arrows)"', newGame, (g) async {
    await g.ready();
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.2);
    g.onKeyEvent(keyDown(LogicalKeyboardKey.arrowLeft), {LogicalKeyboardKey.arrowLeft});
    g.match.labWinnerScreen(1);
    run(g, 0.1);
    expect(g.match.banner, 'PRISM WINS!');
    expect(g.slotLabel(1), 'Player 1 · Keyboard (WASD)');
    expect(g.slotLabel(2), 'Player 2 · Keyboard (arrows)');
    expect(g.scoreLine, 'PRISM 2 - 1 EMBER');
  });

  testWithGame<FighterGame>('2 PLAYERS against the CPU: the computer is "CPU" (winning or losing)', newGame, (g) async {
    await g.ready();
    startTwoPlayers(g);
    g.match.cpuPlaysP2 = true;
    g.match.labWinnerScreen(2);
    run(g, 0.1);
    expect(g.winnerSpotlight, isTrue);
    expect((g.match.banner, g.slotLabel(2), g.slotLabel(1)), ('EMBER WINS!', 'CPU', 'Player 1 · Keyboard (WASD)'));
    expect(g.scoreLine, 'EMBER 2 - 1 PRISM');
  });

  testWithGame<FighterGame>('4 PLAYERS, 3 players: the winner and each slot named from its join; the table winner first, then by round wins', newGame, (g) async {
    await g.ready();
    startParty(g, const [InputSource.pad(0), InputSource.keysA(), InputSource.keysB()]);
    endParty(g, 3, {1: 2, 2: 0});
    expect(g.winnerSpotlight, isTrue);
    expect(g.match.banner, 'MOSS WINS!');
    expect(g.slotLabel(3), 'Player 3 · Keyboard (arrows)');
    expect(g.slotLabel(1), 'Player 1 · Controller 1');
    expect(g.slotLabel(2), 'Player 2 · Keyboard (WASD)');
    expect(g.scoreOrder, [3, 1, 2]);
    expect(g.scoreLine, 'MOSS 3 · PRISM 2 · EMBER 0');
    draw(g);
  });

  testWithGame<FighterGame>('4 PLAYERS, 4 players: "VIOLET WINS!" from Controller 2; ties in round wins go by player number', newGame, (g) async {
    await g.ready();
    startParty(g, const [InputSource.keysA(), InputSource.pad(0), InputSource.keysB(), InputSource.pad(1)]);
    endParty(g, 4, {1: 1, 2: 2, 3: 1});
    expect(g.match.banner, 'VIOLET WINS!');
    expect(g.slotLabel(4), 'Player 4 · Controller 2');
    expect(g.slotLabel(2), 'Player 2 · Controller 1');
    expect(g.scoreOrder, [4, 2, 1, 3]);
    expect(g.scoreLine, 'VIOLET 3 · EMBER 2 · PRISM 1 · MOSS 1');
    draw(g);
    // The same timing as before: any key waits a second, then Enter goes back to JOIN with the same players.
    run(g, 0.5);
    g.flow.handleKey(FlowKey.choose);
    expect(g.flow.screen, Screen.results);
    run(g, ScreenFlow.winnerGuardTime);
    g.flow.handleKey(FlowKey.choose);
    expect(g.flow.screen, Screen.join);
    expect(g.flow.party.joinedCount, 4);
    expect(g.winnerSpotlight, isFalse);
  });

  testWithGame<FighterGame>('the camera zooms in on the winner (not with SCREEN SHAKE OFF); the fighters in the world are hidden, the spotlight draws its own', newGame, (g) async {
    await g.ready();
    startTwoPlayers(g);
    run(g, MatchController.countdownTime + 0.2);
    g.match.labWinnerScreen(1);
    g.update(dt);
    final before = g.camera.viewfinder.zoom; // (the view of the two fighters as the winner appears)
    run(g, FighterGame.spotlightZoomTime + 0.2);
    expect(g.camera.viewfinder.zoom, closeTo(g.followCamera.zoom * (1 + FighterGame.spotlightZoom), 0.01));
    expect(g.camera.viewfinder.zoom, greaterThan(before * 1.4));
    expect(g.fighters.every((f) => !f.isVisible), isTrue);
    expect(g.confetti.bits, hasLength(WinnerConfetti.count));
    expect(g.confetti.colours.first, g.colourOf(g.p1)); // (Prism's colour: Prism won)
    // SCREEN SHAKE OFF: no zoom, just the dim and the text.
    g.flow.handleKey(FlowKey.choose); // PLAY AGAIN
    run(g, MatchController.countdownTime + 0.2);
    g.fx.level = ShakeLevel.off;
    run(g, 0.5);
    g.match.labWinnerScreen(2);
    run(g, FighterGame.spotlightZoomTime + 0.2);
    expect(g.winnerSpotlight, isTrue);
    expect(g.camera.viewfinder.zoom, closeTo(g.followCamera.zoom, 0.01)); // (just the usual view of the two)
  });

  testWithGame<FighterGame>('never in Survival (its run over screen as before) or in the demo', newGame, (g) async {
    await g.ready();
    // The demo: a whole demo match and more, on the title: never a results screen, never the spotlight.
    for (var t = 0.0; t < 120; t += dt) {
      g.update(dt);
      expect(g.winnerSpotlight, isFalse);
    }
    expect(g.match.demoMatchesPlayed, greaterThan(0));
    // Survival's run over.
    g.sounds.unlock();
    g.flow.handleKey(FlowKey.choose);
    run(g, 0.5);
    g.match.labStartMatch(GameMode.survival);
    run(g, 0.1);
    g.match.labRunOver(3, newBest: false);
    run(g, 0.2);
    expect(g.flow.screen, isIn([Screen.results, Screen.initials]));
    expect(g.winnerSpotlight, isFalse);
  });
}
