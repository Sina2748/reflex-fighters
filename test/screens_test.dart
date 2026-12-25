import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/test_lab.dart';

import 'support/menu_pick.dart';

const dt = 1 / 60;

Fighter make(double x, {bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, 600),
    arena: ArenaLayout.standard);

/// The screens over a match whose CPU never attacks and with no fans or pits (so nothing ends by itself),
/// with a pretend sound switch.
ScreenFlow setup() {
  const passive = CpuLevel(reactionTime: 1, blockChance: 0, attackRange: 100, aggression: 0);
  final m = MatchController(make(300), make(980, facingRight: false),
      random: Random(1),
      cpu: CpuBrain(passive, random: Random(2)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(3)),
      levelFor: (_) => passive);
  m.hazards
    ..fansOn = false // (hazards are tested in hazards_test.dart; here an idle fighter must stay put)
    ..pitsOn = false;
  return ScreenFlow(m); // (its settings in memory: SOUND HIGH, MUSIC LOW, SCREEN SHAKE FULL, RUMBLE ON)
}

void run(ScreenFlow flow, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    flow.update(dt);
  }
}

/// Press keys, one after another, like a person would: waiting out the
/// short guard after a menu or results screen appears.
void press(ScreenFlow flow, List<FlowKey> keys) {
  for (final key in keys) {
    while (key == FlowKey.back ? flow.ignoringBack : flow.ignoringKeys) {
      run(flow, dt); // (the short guard after a screen appears: a second on a 2 PLAYERS or 4 PLAYERS winner)
    }
    flow.handleKey(key);
  }
}

/// From the title, through the menu, into a match of [mode] that is past its countdown.
ScreenFlow fighting(GameMode mode) {
  final flow = setup();
  press(flow, [FlowKey.choose, if (mode == GameMode.twoPlayer) FlowKey.down, FlowKey.choose]); // (1 PLAYER is first, then 2 PLAYERS)
  run(flow, MatchController.countdownTime + dt);
  expect(flow.match.phase, MatchPhase.fighting);
  return flow;
}

void main() {
  test('S / Down: moving down on the menus, but during a match the key is left to the fighters (throw item away)', () {
    expect(ScreenFlow.keyFor(LogicalKeyboardKey.keyS), FlowKey.down);
    final flow = setup();
    press(flow, [FlowKey.choose]); // the main menu
    expect(flow.menuChoice, MenuItem.survival);
    press(flow, [FlowKey.down]);
    expect(flow.menuChoice, MenuItem.values[1]);
    final playing = fighting(GameMode.twoPlayer);
    expect(playing.handleKey(FlowKey.down), isFalse); // not a screen key here: it goes to the fighters
    expect(playing.screen, Screen.playing);
  });

  test('keys: Up/Down are W/S or the arrows; Enter, Space or an attack key chooses; Esc goes back', () {
    expect(ScreenFlow.keyFor(LogicalKeyboardKey.keyW), FlowKey.up);
    expect(ScreenFlow.keyFor(LogicalKeyboardKey.arrowDown), FlowKey.down);
    for (final k in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.keyF,
      LogicalKeyboardKey.comma,
      LogicalKeyboardKey.numpad1,
    ]) {
      expect(ScreenFlow.keyFor(k), FlowKey.choose, reason: '$k');
    }
    expect(ScreenFlow.keyFor(LogicalKeyboardKey.escape), FlowKey.back);
    expect(ScreenFlow.keyFor(LogicalKeyboardKey.keyA), FlowKey.left);
    expect(ScreenFlow.keyFor(LogicalKeyboardKey.arrowRight), FlowKey.right);
    expect(ScreenFlow.keyFor(LogicalKeyboardKey.keyQ), FlowKey.other);
  });

  group('key guard', () {
    test('a menu screen ignores keys for its first 0.4 s', () {
      final flow = setup();
      press(flow, [FlowKey.choose]);
      expect(flow.screen, Screen.mainMenu);
      flow.handleKey(FlowKey.choose); // straight away: ignored (it would start a 1 PLAYER match)
      flow.handleKey(FlowKey.down);
      run(flow, ScreenFlow.keyGuardTime - 0.05);
      flow.handleKey(FlowKey.choose); // still too soon
      expect((flow.screen, flow.menuChoice), (Screen.mainMenu, MenuItem.survival));
      run(flow, 0.05 + dt);
      flow.handleKey(FlowKey.down);
      expect(flow.menuChoice, MenuItem.twoPlayer); // now keys work

      flow.handleKey(FlowKey.back); // back on the title...
      flow.handleKey(FlowKey.choose); // ...mashing doesn't reopen the menu at once
      expect(flow.screen, Screen.title);
    });

    test('the 2 PLAYERS winner screen ignores a mashed attack key (and Esc) for its first second', () {
      final flow = fighting(GameMode.twoPlayer);
      flow.match.labWinnerScreen(1);
      flow.update(dt);
      expect(flow.screen, Screen.results);
      for (var t = 0.0; t < ScreenFlow.winnerGuardTime - 0.05; t += dt) {
        flow.handleKey(FlowKey.back);
        flow.handleKey(FlowKey.choose); // still mashing attack
        flow.update(dt);
      }
      expect((flow.screen, flow.match.phase), (Screen.results, MatchPhase.matchOver));
      run(flow, 0.05 + dt);
      flow.handleKey(FlowKey.choose);
      expect(flow.screen, Screen.playing); // PLAY AGAIN, on purpose this time
    });

    test('the match itself is not guarded: Esc pauses at once, and the pause box answers at once', () {
      final flow = fighting(GameMode.twoPlayer);
      flow.handleKey(FlowKey.back);
      expect(flow.screen, Screen.paused);
      flow.handleKey(FlowKey.back);
      expect(flow.screen, Screen.playing);
    });
  });

  group('title and menus', () {
    test('on the title any key opens the main menu (but Tab, and the keys the game leaves out); 1 PLAYER is highlighted first', () {
      final flow = setup();
      press(flow, [FlowKey.controls, FlowKey.other]); // (Tab; and M or a modifier key alone: the game sends those as other)
      expect(flow.screen, Screen.title);
      for (final key in [FlowKey.up, FlowKey.back, FlowKey.choose]) {
        final f = setup();
        press(f, [key]);
        expect((f.screen, f.menuChoice), (Screen.mainMenu, MenuItem.survival), reason: '$key');
      }
    });

    test('the main menu: 1 PLAYER, 2 PLAYERS, PARTY 2-4, HOW TO PLAY, HIGH SCORES, SETTINGS, each with its help line; it wraps round', () {
      final flow = setup()..handleKey(FlowKey.choose);
      expect([for (final i in MenuItem.values) flow.menuLabel(i)], ['1 PLAYER', '2 PLAYERS', 'PARTY 2-4', 'HOW TO PLAY', 'HIGH SCORES', 'SETTINGS']);
      expect([for (final i in MenuItem.values) i.help], [
        'Survival: beat as many fighters as you can.',
        'One against one. First to win 2 rounds.',
        'Everyone against everyone, last one standing.',
        'Moves, items and arenas.',
        'The best Survival runs on this computer.',
        'Sound, music, screen shake and rumble.',
      ]);
      press(flow, [FlowKey.up]);
      expect(flow.menuChoice, MenuItem.settings);
      press(flow, [FlowKey.down, FlowKey.down]);
      expect(flow.menuChoice, MenuItem.twoPlayer);
    });

    test('each item opens the right thing: the two modes start their match, PARTY 2-4 its JOIN screen, the others their screen and back', () {
      for (final (item, mode) in [(MenuItem.survival, GameMode.survival), (MenuItem.twoPlayer, GameMode.twoPlayer)]) {
        final flow = setup()..handleKey(FlowKey.choose);
        run(flow, ScreenFlow.keyGuardTime + dt);
        pickMenu(flow, item);
        expect(flow.screen, Screen.playing);
        expect((flow.match.mode, flow.match.phase), (mode, MatchPhase.countdown));
      }
      final party = setup()..handleKey(FlowKey.choose);
      run(party, ScreenFlow.keyGuardTime + dt);
      pickMenu(party, MenuItem.party);
      expect(party.screen, Screen.join);
      for (final (item, screen) in [(MenuItem.howToPlay, Screen.howToPlay), (MenuItem.leaderboard, Screen.leaderboard), (MenuItem.settings, Screen.settings)]) {
        for (final backKey in [FlowKey.back, FlowKey.choose]) {
          final flow = setup()..handleKey(FlowKey.choose);
          run(flow, ScreenFlow.keyGuardTime + dt);
          pickMenu(flow, item);
          expect(flow.screen, screen);
          expect(flow.onMenus, isTrue); // no fighters or arena behind it
          if (screen == Screen.howToPlay && backKey == FlowKey.choose) flow.howToPage = ScreenFlow.howToPages - 1; // (Enter leaves from the last page)
          if (screen == Screen.settings && backKey == FlowKey.choose) flow.settingsChoice = SettingsLine.back; // (Enter on BACK)
          press(flow, [backKey]);
          expect((flow.screen, flow.menuChoice), (Screen.mainMenu, item), reason: '$item $backKey');
        }
      }
    });

    test('Esc on the main menu goes back to the title', () {
      final flow = setup()..handleKey(FlowKey.choose);
      press(flow, [FlowKey.back]);
      expect(flow.screen, Screen.title);
    });

    test('60 s with no key on a menu screen goes back to the title with 1 PLAYER highlighted', () {
      expect(ScreenFlow.menuIdleTime, 60);
      for (final into in [<FlowKey>[], [FlowKey.down, FlowKey.down, FlowKey.choose]]) {
        final flow = setup()..handleKey(FlowKey.choose);
        press(flow, [FlowKey.down, ...into]); // on the menu with 2 PLAYERS highlighted, or in How to Play
        run(flow, ScreenFlow.menuIdleTime - 1);
        press(flow, [FlowKey.other]); // a key at 59 s starts the 60 s again
        run(flow, ScreenFlow.menuIdleTime - 1);
        expect(flow.screen, isNot(Screen.title));
        run(flow, 1 + dt);
        expect(flow.screen, Screen.title);
        expect(flow.menuChoice, MenuItem.survival);
      }
    });

    test('the title waits as long as it likes', () {
      final flow = setup();
      run(flow, 60);
      expect(flow.screen, Screen.title);
    });
  });

  group('pause', () {
    test('Esc freezes everything (timer, fighters, a burning fuse); Esc again resumes exactly where it was', () {
      final flow = fighting(GameMode.twoPlayer);
      final m = flow.match;
      m.p1.input.right = true;
      run(flow, 0.2);
      m.bomb = Bomb.thrownBy(m.p2);
      run(flow, 0.1);
      final before = (m.roundTimeLeft, m.p1.position.x, m.p2.position.x, m.bomb!.age, m.bomb!.x);

      press(flow, [FlowKey.back]);
      expect(flow.screen, Screen.paused);
      expect(flow.frozen, isTrue);
      expect(flow.fightersListen, isFalse);
      run(flow, 15); // ("Still there?" never comes while paused; after 60 s the pause times out, see below)
      expect(flow.screen, Screen.paused);
      expect((m.roundTimeLeft, m.p1.position.x, m.p2.position.x, m.bomb!.age, m.bomb!.x), before);

      press(flow, [FlowKey.back]);
      expect(flow.screen, Screen.playing);
      run(flow, dt);
      expect(m.roundTimeLeft, lessThan(before.$1));
      expect(m.bomb!.age, greaterThan(before.$4));
    });

    test('RESUME continues; the pause box wraps round', () {
      final flow = fighting(GameMode.twoPlayer);
      press(flow, [FlowKey.back]);
      expect(flow.pauseChoice, PauseItem.resume);
      press(flow, [FlowKey.up]);
      expect(flow.pauseChoice, PauseItem.mainMenu);
      press(flow, [FlowKey.down, FlowKey.choose]);
      expect(flow.screen, Screen.playing);
    });

    test('Esc pauses during the countdown and the round-over pause too', () {
      final flow = setup();
      press(flow, [FlowKey.choose, FlowKey.choose, FlowKey.back]);
      expect((flow.screen, flow.match.phase), (Screen.paused, MatchPhase.countdown));

      final over = fighting(GameMode.twoPlayer);
      over.match.labEndRound(1);
      press(over, [FlowKey.back]);
      expect((over.screen, over.match.phase), (Screen.paused, MatchPhase.roundOver));
    });

    test('RESTART starts the same mode from the beginning: Survival at opponent 1 again', () {
      final flow = fighting(GameMode.survival);
      final m = flow.match;
      m.labEndRound(1);
      run(flow, MatchController.roundOverTime + dt);
      expect(m.run.opponent, 2);
      press(flow, [FlowKey.back, FlowKey.down, FlowKey.choose]);
      expect(flow.screen, Screen.playing);
      expect((m.mode, m.phase, m.run.opponent), (GameMode.survival, MatchPhase.countdown, 1));
    });

    test('MAIN MENU ends the match like the idle return: the streak ends, a run ends without saving a best', () {
      final flow = fighting(GameMode.twoPlayer);
      final m = flow.match;
      m.streak.recordWin(1);
      press(flow, [FlowKey.back, FlowKey.up, FlowKey.choose]);
      expect(flow.screen, Screen.mainMenu);
      expect(m.phase, MatchPhase.title);
      expect(m.streak.count, 0);

      final solo = fighting(GameMode.survival);
      solo.match.labEndRound(1);
      run(solo, MatchController.roundOverTime + dt); // beat opponent 1
      press(solo, [FlowKey.back, FlowKey.up, FlowKey.choose]);
      expect(solo.screen, Screen.mainMenu);
      expect(solo.match.run.best, 0);
    });
  });

  group('still there?', () {
    test('appears after 60 s without a key in a fight, and any key but Esc resumes', () {
      expect((ScreenFlow.idlePauseTime, ScreenFlow.idleQuitTime), (60, 10));
      final flow = fighting(GameMode.twoPlayer);
      run(flow, ScreenFlow.idlePauseTime - MatchController.countdownTime - 0.2); // the countdown counted too
      expect(flow.screen, Screen.playing);
      run(flow, 0.3);
      expect(flow.screen, Screen.stillThere);
      expect(flow.frozen, isTrue);
      expect(flow.stillThereLeft, closeTo(ScreenFlow.idleQuitTime, 0.15));

      final timeLeft = flow.match.roundTimeLeft;
      run(flow, 3);
      expect(flow.match.roundTimeLeft, timeLeft); // frozen
      press(flow, [FlowKey.other]);
      expect(flow.screen, Screen.playing);
    });

    test('a key at 59 s starts the 60 s again', () {
      final flow = fighting(GameMode.twoPlayer);
      run(flow, ScreenFlow.idlePauseTime - MatchController.countdownTime - 1); // (the countdown counted too)
      expect(flow.handleKey(FlowKey.other), isFalse); // a fighter's key: still goes to the fighters
      run(flow, ScreenFlow.idlePauseTime - 1);
      expect(flow.screen, Screen.playing);
    });

    test('Esc goes back to playing, like any key; 10 more seconds without a key goes to the title', () {
      final flow = fighting(GameMode.twoPlayer);
      run(flow, ScreenFlow.idlePauseTime);
      expect(flow.screen, Screen.stillThere);
      press(flow, [FlowKey.back]);
      expect((flow.screen, flow.match.phase), (Screen.playing, MatchPhase.fighting));

      final idle = fighting(GameMode.survival);
      while (idle.screen != Screen.stillThere) {
        idle.update(dt);
      }
      run(idle, ScreenFlow.idleQuitTime - 0.5);
      expect(idle.screen, Screen.stillThere);
      run(idle, 0.5 + dt);
      expect((idle.screen, idle.match.demo, idle.match.mode), (Screen.title, true, GameMode.twoPlayer)); // the demo plays again
    });

    test('never while the CPU plays both sides', () {
      final flow = fighting(GameMode.twoPlayer);
      flow.match.labSetCpuVsCpu(true);
      for (var t = 0.0; t < 45; t += dt) {
        flow.update(dt);
        expect(flow.screen, isNot(Screen.stillThere));
      }
    });
  });

  group('results', () {
    ScreenFlow onResults() {
      final flow = fighting(GameMode.twoPlayer);
      flow.match.labWinnerScreen(1);
      flow.update(dt);
      expect(flow.screen, Screen.results);
      expect(flow.resultsChoice, ResultsItem.playAgain);
      return flow;
    }

    test('a match that ends by itself shows the results', () {
      final flow = fighting(GameMode.twoPlayer);
      for (var i = 0; i < 2; i++) {
        flow.match.labEndRound(1);
        run(flow, MatchController.roundOverTime + dt);
        if (i == 0) run(flow, MatchController.countdownTime + dt);
      }
      expect(flow.screen, Screen.results);
    });

    test('PLAY AGAIN starts a new match', () {
      final flow = onResults();
      press(flow, [FlowKey.choose]);
      expect((flow.screen, flow.match.phase, flow.match.p1Wins), (Screen.playing, MatchPhase.countdown, 0));
    });

    test('MAIN MENU goes to the main menu', () {
      final flow = onResults();
      press(flow, [FlowKey.down, FlowKey.choose]);
      expect((flow.screen, flow.match.phase), (Screen.mainMenu, MatchPhase.title));
    });

    test('with no key, it still goes back to the title after 8 s', () {
      final flow = onResults();
      run(flow, MatchController.idleReturnTime - 0.5);
      expect(flow.screen, Screen.results);
      run(flow, 0.5 + dt);
      expect(flow.screen, Screen.title);
      expect(flow.menuChoice, MenuItem.survival);
    });
  });

  group('Test Lab', () {
    (ScreenFlow, TestLab) withLab() {
      final flow = setup();
      return (flow, TestLab(flow.match, flow: flow, enabled: true));
    }

    void runLine(TestLab lab, String title, {int steps = 0}) {
      lab.open = true;
      lab.selected = lab.lines.indexWhere((l) => l.title == title);
      expect(lab.selected, isNot(-1), reason: title);
      while (lab.lines[lab.selected].choice != steps) {
        lab.handleKey(LogicalKeyboardKey.arrowRight); // to the value [steps] places from the first
      }
      lab.handleKey(LogicalKeyboardKey.enter);
    }

    test('go to: main menu, How to Play, leaderboard, paused, still there', () {
      final (flow, lab) = withLab();
      expect(lab.lines.firstWhere((l) => l.title == 'Go to screen').values,
          ['Main menu', 'How to Play', 'Leaderboard', 'Initials entry (pretend 5 beaten)', 'Paused', 'Still there?']);
      for (final (steps, screen) in [(0, Screen.mainMenu), (1, Screen.howToPlay), (2, Screen.leaderboard)]) {
        runLine(lab, 'Go to screen', steps: steps);
        expect(flow.screen, screen);
        expect(flow.match.phase, MatchPhase.title);
      }
      runLine(lab, 'Go to screen', steps: 4);
      expect((flow.screen, flow.match.phase), (Screen.paused, MatchPhase.countdown));
      press(flow, [FlowKey.back]);
      expect(flow.screen, Screen.playing);

      runLine(lab, 'Go to screen', steps: 5);
      expect(flow.screen, Screen.stillThere);
      expect(flow.stillThereLeft, ScreenFlow.idleQuitTime);
    });

    test('the old jumps show the matching screen (a fight, the results, the title)', () {
      final (flow, lab) = withLab();
      runLine(lab, 'Go to 2 Players fight');
      expect(flow.screen, Screen.playing);
      runLine(lab, 'Go to winner screen');
      expect(flow.screen, Screen.results);
      runLine(lab, 'Go to title');
      expect(flow.screen, Screen.title);
    });

    test('CPU vs CPU loop starts the next match by itself after the results; switching it off stops that', () {
      final (flow, lab) = withLab();
      runLine(lab, 'CPU vs CPU loop');
      expect((flow.match.cpuLoop, flow.match.cpuVsCpu), (true, true));
      runLine(lab, 'Go to winner screen');
      expect(flow.screen, Screen.results);
      run(flow, MatchController.loopRestartTime + dt);
      expect((flow.screen, flow.match.phase, flow.match.cpuVsCpu), (Screen.playing, MatchPhase.countdown, true));

      runLine(lab, 'CPU vs CPU'); // CPU vs CPU off turns the loop off too
      expect(flow.match.cpuLoop, isFalse);
      flow.match.labWinnerScreen(2);
      run(flow, MatchController.loopRestartTime + dt);
      expect(flow.screen, Screen.results);
    });

    test('a new match from the menu turns the loop off', () {
      final (flow, _) = withLab();
      flow.match.labSetCpuLoop(true);
      press(flow, [FlowKey.choose, FlowKey.choose]);
      expect((flow.match.cpuLoop, flow.match.cpuVsCpu), (false, false));
    });
  });

  group('Esc always goes back one step', () {
    test('title: Esc is a key like any other there, so it opens the menu (nothing to go back to)', () {
      final flow = setup();
      run(flow, 1);
      press(flow, [FlowKey.back]);
      run(flow, dt);
      expect((flow.screen, flow.match.demo), (Screen.mainMenu, false));
    });

    test('main menu: back to the title', () {
      final flow = setup();
      press(flow, [FlowKey.choose, FlowKey.back]);
      expect(flow.screen, Screen.title);
    });

    test('How to Play and Leaderboard: back to the main menu, the cursor on the item you came from', () {
      for (final (downs, screen, item) in [(3, Screen.howToPlay, MenuItem.howToPlay), (4, Screen.leaderboard, MenuItem.leaderboard)]) {
        final flow = setup();
        press(flow, [FlowKey.choose, for (var i = 0; i < downs; i++) FlowKey.down, FlowKey.choose]);
        expect(flow.screen, screen);
        press(flow, [FlowKey.back]);
        expect((flow.screen, flow.menuChoice), (Screen.mainMenu, item));
      }
    });

    test('playing: opens pause; pause: closes it (resume)', () {
      final flow = fighting(GameMode.twoPlayer);
      press(flow, [FlowKey.back]);
      expect(flow.screen, Screen.paused);
      press(flow, [FlowKey.back]);
      expect((flow.screen, flow.match.phase), (Screen.playing, MatchPhase.fighting));
    });

    test('Still there?: back to playing', () {
      final flow = fighting(GameMode.survival);
      run(flow, ScreenFlow.idlePauseTime);
      expect(flow.screen, Screen.stillThere);
      press(flow, [FlowKey.back]);
      expect(flow.screen, Screen.playing);
    });

    test('results: back to the main menu', () {
      final flow = setup();
      flow.match.labWinnerScreen(1);
      flow.syncToMatch();
      expect(flow.screen, Screen.results);
      press(flow, [FlowKey.back]);
      expect((flow.screen, flow.match.phase), (Screen.mainMenu, MatchPhase.title));
    });

    test('a quick second Esc is not swallowed: How to Play -> main menu -> title, 0.25 s apart', () {
      final flow = setup();
      press(flow, [FlowKey.choose, FlowKey.down, FlowKey.down, FlowKey.down, FlowKey.choose]);
      run(flow, 1); // reading How to Play
      flow.handleKey(FlowKey.back);
      expect(flow.screen, Screen.mainMenu);
      run(flow, ScreenFlow.backGuardTime + dt); // well inside the 0.4 s guard for other keys
      expect(flow.ignoringKeys, isTrue);
      flow.handleKey(FlowKey.back);
      expect(flow.screen, Screen.title);
    });

    test('...but Esc right as a screen appears is still ignored (no skipping two screens at once)', () {
      final flow = setup();
      press(flow, [FlowKey.choose, FlowKey.down, FlowKey.down, FlowKey.down, FlowKey.choose]);
      run(flow, 1);
      flow.handleKey(FlowKey.back);
      flow.handleKey(FlowKey.back); // the same moment
      expect(flow.screen, Screen.mainMenu);
    });
  });

  group('Tab: the controls', () {
    test('Tab is the controls key', () {
      expect(ScreenFlow.keyFor(LogicalKeyboardKey.tab), FlowKey.controls);
    });

    test('in a match, Tab shows the controls over the frozen fight; Tab, Esc or Enter go back to it', () {
      for (final close in [FlowKey.controls, FlowKey.back, FlowKey.choose]) {
        final flow = fighting(GameMode.twoPlayer);
        final timeLeft = flow.match.roundTimeLeft;
        expect(flow.handleKey(FlowKey.controls), isTrue); // (never reaches the fighters)
        expect((flow.screen, flow.frozen), (Screen.controls, true));
        run(flow, 2);
        expect(flow.match.roundTimeLeft, timeLeft); // nothing moves
        expect(flow.fightersListen, isFalse);
        press(flow, [close]);
        expect((flow.screen, flow.match.phase), (Screen.playing, MatchPhase.fighting));
      }
    });

    test('other keys do nothing while the controls show; Tab does nothing on the menus', () {
      final flow = fighting(GameMode.survival);
      press(flow, [FlowKey.controls, FlowKey.up, FlowKey.other]);
      expect(flow.screen, Screen.controls);
      final menu = setup();
      press(menu, [FlowKey.choose, FlowKey.controls]);
      expect((menu.screen, menu.menuChoice), (Screen.mainMenu, MenuItem.survival));
    });
  });

  group('the pause and controls boxes time out (booth)', () {
    test('pause or the Tab box left alone for 60 s: back to the title, the demo playing, the arena clean', () {
      for (final open in [FlowKey.back, FlowKey.controls]) {
        final flow = fighting(GameMode.twoPlayer);
        press(flow, [open]);
        expect(flow.screen, open == FlowKey.back ? Screen.paused : Screen.controls);
        run(flow, ScreenFlow.menuIdleTime - 0.5);
        expect(flow.screen, isNot(Screen.title));
        run(flow, 0.5 + dt);
        expect(flow.screen, Screen.title, reason: '$open');
        run(flow, dt);
        expect((flow.match.demo, flow.match.p1Wins, flow.match.p2Wins), (true, 0, 0));
      }
    });

    test('a key at 59 s starts the 60 s again', () {
      for (final open in [FlowKey.back, FlowKey.controls]) {
        final flow = fighting(GameMode.twoPlayer);
        press(flow, [open]);
        run(flow, ScreenFlow.menuIdleTime - 1);
        press(flow, [open == FlowKey.back ? FlowKey.down : FlowKey.up]); // a key that keeps the box open
        expect(flow.screen, open == FlowKey.back ? Screen.paused : Screen.controls);
        run(flow, ScreenFlow.menuIdleTime - 1);
        expect(flow.screen, isNot(Screen.title));
        run(flow, 1 + dt);
        expect(flow.screen, Screen.title);
      }
    });

    test('nothing is recorded: no streak, no best run, no leaderboard entry', () {
      for (final open in [FlowKey.back, FlowKey.controls]) {
        final flow = setup();
        flow.match.labStartMatch(GameMode.survival, opponent: 4); // 3 beaten so far
        flow.syncToMatch();
        run(flow, MatchController.countdownTime + dt);
        expect((flow.screen, flow.match.run.beaten), (Screen.playing, 3));
        press(flow, [open]);
        run(flow, ScreenFlow.menuIdleTime + dt);
        expect(flow.screen, Screen.title);
        expect((flow.match.run.best, flow.match.streak.bestCount), (0, 0));
        expect(flow.leaderboard.entries, isEmpty);
        expect(flow.entry, isNull); // no initials asked for
      }
    });
  });
}
