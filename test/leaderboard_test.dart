import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/board.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/leaderboard.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/test_lab.dart';

const dt = 1 / 60;
final t0 = DateTime(2026, 12, 7, 12);

LeaderboardEntry run(String initials, int beaten, int minute) =>
    LeaderboardEntry(initials: initials, beaten: beaten, when: t0.add(Duration(minutes: minute)));

/// A store that refuses everything, like a browser with storage blocked.
class _BlockedStore implements ScoreStore {
  @override
  String? read(String key) => throw StateError('blocked');
  @override
  void write(String key, String value) => throw StateError('blocked');
}

Fighter make(double x, {bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, 600),
    arena: ArenaLayout.standard);

/// The screens over a match whose CPU never attacks, with its own leaderboard.
ScreenFlow setup([Leaderboard? board]) {
  const passive = CpuLevel(reactionTime: 1, blockChance: 0, attackRange: 100, aggression: 0);
  final m = MatchController(make(300), make(980, facingRight: false),
      random: Random(1), cpu: CpuBrain(passive, random: Random(2)), levelFor: (_) => passive);
  return ScreenFlow(m,
      soundLabel: () => 'HIGH',
      changeSound: (_) {},
      leaderboard: board ?? Leaderboard(MemoryScoreStore()),
      clock: () => t0);
}

void step(ScreenFlow flow, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    flow.update(dt);
  }
}

/// A Survival run that ends (the player knocked out) after beating [beaten] opponents.
ScreenFlow runOver(int beaten, [Leaderboard? board]) {
  final flow = setup(board);
  flow.match.labStartMatch(GameMode.survival, opponent: beaten + 1);
  step(flow, MatchController.countdownTime + dt);
  flow.match.labEndRound(2);
  step(flow, MatchController.roundOverTime + dt);
  return flow;
}

void main() {
  group('Leaderboard', () {
    test('highest first; on a tie the older run stays above; only the top 10 are kept', () {
      final b = Leaderboard(MemoryScoreStore());
      b.add(run('AAA', 3, 0));
      b.add(run('BBB', 7, 1));
      b.add(run('CCC', 3, 2)); // ties with AAA, but newer
      expect([for (final e in b.entries) e.initials], ['BBB', 'AAA', 'CCC']);
      for (var i = 0; i < 10; i++) {
        b.add(run('X${String.fromCharCode(65 + i)}X', 5, 10 + i));
      }
      expect(b.entries.length, Leaderboard.size);
      expect(b.entries.first.initials, 'BBB');
      expect(b.entries.where((e) => e.beaten == 3), isEmpty); // pushed off the bottom
    });

    test('add() gives the rank, or 0 when the run did not make it', () {
      final b = Leaderboard(MemoryScoreStore());
      expect(b.add(run('AAA', 4, 0)), 1);
      expect(b.add(run('BBB', 9, 1)), 1);
      expect(b.add(run('CCC', 4, 2)), 3); // below the older 4
    });

    test('qualifies: never with 0; any run on a board with room; on a full board only beating 10th place', () {
      final b = Leaderboard(MemoryScoreStore());
      expect(b.qualifies(0), isFalse);
      expect(b.qualifies(1), isTrue);
      for (var i = 0; i < 10; i++) {
        b.add(run('AAA', 5, i));
      }
      expect(b.qualifies(5), isFalse); // a tie with 10th place would land 11th
      expect(b.qualifies(6), isTrue);
      expect(b.qualifies(0), isFalse);
    });

    test('saves and loads again (round trip through the store)', () {
      final store = MemoryScoreStore();
      Leaderboard(store)
        ..add(run('ABC', 7, 0))
        ..add(run('XYZ', 2, 5));
      final again = Leaderboard(store);
      expect(again.entries, [run('ABC', 7, 0), run('XYZ', 2, 5)]);
      expect(store.read(Leaderboard.storageKey), contains('"initials":"ABC"'));
    });

    test('broken JSON, odd entries or blocked storage load an empty (or cleaned) board without crashing', () {
      for (final text in ['{not json', '"a string"', '{"initials": "ABC"}', '[1, 2, 3]']) {
        final store = MemoryScoreStore()..write(Leaderboard.storageKey, text);
        expect(Leaderboard(store).entries, isEmpty, reason: text);
      }
      final mixed = MemoryScoreStore()
        ..write(Leaderboard.storageKey,
            '[{"initials":"ab1","beaten":3,"when":"2026-01-01"},{"initials":"OKK","beaten":2,"when":"2026-01-01"}]');
      expect([for (final e in Leaderboard(mixed).entries) e.initials], ['OKK']);

      final blocked = Leaderboard(_BlockedStore());
      expect(blocked.entries, isEmpty);
      expect(blocked.add(run('AAA', 3, 0)), 1); // still works in memory
      expect(blocked.entries.length, 1);
    });
  });

  test('a staff reset on the board window sticks: the game re-reads the store before saving a run', () {
    final store = MemoryScoreStore();
    final gameBoard = Leaderboard(store)
      ..add(run('OLD', 9, 0))
      ..add(run('OLD', 8, 1));
    final view = BoardView(store);
    for (var i = 0; i < BoardView.resetPresses; i++) {
      view.staffResetKey(t0);
    }
    final flow = runOver(2, gameBoard); // the game window still had the old scores in memory
    expect(flow.screen, Screen.initials);
    step(flow, InitialsEntry.idleSaveTime + dt);
    expect(Leaderboard(store).entries, [run('AAA', 2, 0).copyWithWhen(t0)]); // the old ones didn't come back
    expect(flow.lastRank, 1);
  });

  group('InitialsEntry', () {
    InitialsEntry ready() => InitialsEntry()..update(InitialsEntry.keyGuardTime);

    test('starts at AAA; Up/Down change the letter and wrap A <-> Z', () {
      final e = ready();
      expect(e.initials, 'AAA');
      e.change(-1);
      expect(e.letter(0), 'Z');
      e.change(1);
      e.change(1);
      expect(e.letter(0), 'B');
    });

    test('Left/Right move between the three letters (no further than the ends)', () {
      final e = ready()
        ..move(-1)
        ..move(1)
        ..change(1)
        ..move(1)
        ..move(1)
        ..change(-1);
      expect(e.position, 2);
      expect(e.initials, 'ABZ');
    });

    test('three confirms give the initials and finish', () {
      final e = ready()
        ..change(2) // C
        ..confirm()
        ..change(-1) // Z
        ..confirm()
        ..confirm();
      expect(e.done, isTrue);
      expect(e.initials, 'CZA');
      e.change(1); // nothing changes once done
      expect(e.initials, 'CZA');
    });

    test('15 s with no key saves the letters as they are', () {
      final e = ready()..change(1);
      e.update(InitialsEntry.idleSaveTime - 1);
      e.change(1); // a key starts the 15 s again
      e.update(InitialsEntry.idleSaveTime - 0.1);
      expect(e.done, isFalse);
      e.update(0.2);
      expect(e.done, isTrue);
      expect(e.initials, 'CAA');
    });

    test('keys do nothing for the first 0.4 s', () {
      final e = InitialsEntry();
      e
        ..confirm()
        ..change(1);
      e.update(InitialsEntry.keyGuardTime - 0.05);
      e.confirm();
      expect((e.initials, e.position), ('AAA', 0));
      e.update(0.06);
      e.confirm();
      expect(e.position, 1);
    });
  });

  group('flow', () {
    test('a run that makes the board: initials, then run over with the rank, then the usual choices', () {
      final board = Leaderboard(MemoryScoreStore())
        ..add(run('TOP', 9, 0))
        ..add(run('TWO', 6, 1));
      final flow = runOver(4, board);
      expect(flow.screen, Screen.initials);
      expect(flow.match.phase, MatchPhase.matchOver);

      step(flow, InitialsEntry.keyGuardTime + dt);
      for (final key in [FlowKey.down, FlowKey.choose, FlowKey.choose, FlowKey.up, FlowKey.choose]) {
        flow.handleKey(key); // Z, then A, then B
      }
      expect(flow.screen, Screen.results);
      expect(flow.lastRank, 3);
      expect(board.entries[2], run('ZAB', 4, 0).copyWithWhen(t0));
      expect(flow.resultsChoice, ResultsItem.playAgain);
    });

    test('a run that does not make the board goes straight to the run-over screen', () {
      final none = runOver(0);
      expect((none.screen, none.lastRank), (Screen.results, null));

      final full = Leaderboard(MemoryScoreStore());
      for (var i = 0; i < 10; i++) {
        full.add(run('AAA', 8, i));
      }
      expect(runOver(3, full).screen, Screen.results);
    });

    test('Space or Enter during entry confirm a letter, nothing more; Esc steps back one letter', () {
      final flow = runOver(2);
      step(flow, InitialsEntry.keyGuardTime + dt);
      flow.handleKey(FlowKey.choose); // confirms a letter, nothing more
      flow.handleKey(FlowKey.choose);
      expect((flow.screen, flow.match.phase, flow.entry!.position), (Screen.initials, MatchPhase.matchOver, 2));
      flow.handleKey(FlowKey.back); // like Left
      expect((flow.screen, flow.entry!.position), (Screen.initials, 1));
    });

    test('Esc on the first letter skips saving and shows the results (the run is not added to the board)', () {
      final board = Leaderboard(MemoryScoreStore());
      final flow = runOver(2, board);
      step(flow, InitialsEntry.keyGuardTime + dt);
      flow.handleKey(FlowKey.up); // (a letter changed, but not saved)
      flow.handleKey(FlowKey.back);
      expect((flow.screen, flow.lastRank), (Screen.results, null));
      expect(board.entries, isEmpty);
    });

    test('Still there? never appears during entry; 15 s idle saves and moves on; then the 8 s results idle', () {
      final board = Leaderboard(MemoryScoreStore());
      final flow = runOver(2, board);
      for (var t = 0.0; t < InitialsEntry.idleSaveTime - 0.2; t += dt) {
        flow.update(dt);
        expect(flow.screen, Screen.initials);
      }
      step(flow, 0.3);
      expect(flow.screen, Screen.results);
      expect(board.entries.single.initials, 'AAA');
      step(flow, MatchController.idleReturnTime - 0.5); // the results' own idle only started now
      expect(flow.screen, Screen.results);
      step(flow, 0.5 + dt);
      expect(flow.screen, Screen.title);
    });

    test('2 PLAYERS matches never ask for initials', () {
      final flow = setup();
      flow.match.labWinnerScreen(1);
      flow.update(dt);
      expect(flow.screen, Screen.results);
    });
  });

  group('board', () {
    LiveState live(String screen, String mode, int beaten, {int secondsAgo = 0}) => LiveState(
        screen: screen, mode: mode, beaten: beaten, updated: t0.subtract(Duration(seconds: secondsAgo)));

    test('NOW PLAYING follows the live state: a run, a 2 player match, or nothing', () {
      expect(BoardView.nowPlaying(live('playing', 'survival', 3), t0), 'NOW PLAYING: SURVIVAL - BEATEN 3');
      expect(BoardView.nowPlaying(live('paused', 'twoPlayer', 0), t0), 'NOW PLAYING: 2 PLAYERS');
      expect(BoardView.nowPlaying(live('controls', 'twoPlayer', 0), t0), 'NOW PLAYING: 2 PLAYERS'); // (Tab: the controls box)
      expect(BoardView.nowPlaying(live('mainMenu', 'survival', 0), t0), '');
      expect(BoardView.nowPlaying(null, t0), '');
    });

    test('a live state older than 30 s shows nothing (the game window was closed)', () {
      expect(BoardView.nowPlaying(live('playing', 'survival', 3, secondsAgo: 29), t0), isNotEmpty);
      expect(BoardView.nowPlaying(live('playing', 'survival', 3, secondsAgo: 31), t0), '');
    });

    test('the game writes the live state when it changes, and every 10 s while it does not', () {
      final store = MemoryScoreStore();
      final reporter = LiveReporter(store);
      reporter.report(screen: 'playing', mode: 'survival', beaten: 1, now: t0);
      final first = LiveState.read(store)!;
      expect((first.screen, first.beaten, first.updated), ('playing', 1, t0));
      reporter.report(screen: 'playing', mode: 'survival', beaten: 1, now: t0.add(const Duration(seconds: 5)));
      expect(LiveState.read(store)!.updated, t0); // nothing new
      reporter.report(screen: 'playing', mode: 'survival', beaten: 2, now: t0.add(const Duration(seconds: 6)));
      expect(LiveState.read(store)!.beaten, 2);
      reporter.report(screen: 'playing', mode: 'survival', beaten: 2, now: t0.add(const Duration(seconds: 17)));
      expect(LiveState.read(store)!.updated, t0.add(const Duration(seconds: 17))); // the heartbeat
    });

    test('the board picks up a new score by itself, and the new entry flashes for a few seconds', () {
      final store = MemoryScoreStore();
      Leaderboard(store).add(run('OLD', 5, 0));
      final view = BoardView(store);
      expect(view.isFlashing(view.entries.single, t0), isFalse); // there before the board opened

      Leaderboard(store).add(run('NEW', 9, 1)); // the game window saves a run
      view.update(BoardView.refreshEvery, t0);
      expect([for (final e in view.entries) e.initials], ['NEW', 'OLD']);
      expect(view.isFlashing(view.entries.first, t0), isTrue);
      expect(view.isFlashing(view.entries.first, t0.add(BoardView.flashTime)), isFalse);
    });

    test('staff reset: Shift+R three times within 2 s clears the board; slower presses do not', () {
      final store = MemoryScoreStore();
      Leaderboard(store).add(run('ABC', 5, 0));
      final view = BoardView(store);
      expect(view.staffResetKey(t0), isFalse);
      expect(view.staffResetKey(t0.add(const Duration(milliseconds: 1500))), isFalse);
      expect(view.staffResetKey(t0.add(const Duration(milliseconds: 3600))), isFalse); // the first press is too old
      expect(view.staffResetKey(t0.add(const Duration(milliseconds: 4000))), isFalse); // only 2 within 2 s
      expect(view.entries, isNotEmpty);
      expect(view.staffResetKey(t0.add(const Duration(milliseconds: 4400))), isTrue); // 3 within 2 s
      expect(view.entries, isEmpty);
      expect(Leaderboard(store).entries, isEmpty); // cleared in the store too
    });
  });

  group('Test Lab', () {
    void runLine(TestLab lab, String title, {int steps = 0}) {
      lab.open = true;
      lab.selected = lab.lines.indexWhere((l) => l.title == title);
      expect(lab.selected, isNot(-1), reason: title);
      while (lab.lines[lab.selected].choice != steps) {
        lab.handleKey(LogicalKeyboardKey.arrowRight);
      }
      lab.handleKey(LogicalKeyboardKey.enter);
    }

    test('add fake scores fills the board; clear empties it; go to initials pretends 5 beaten', () {
      final flow = setup();
      final lab = TestLab(flow.match, flow: flow, enabled: true);
      runLine(lab, 'Add fake scores');
      expect(flow.leaderboard.entries.length, Leaderboard.size);
      runLine(lab, 'Clear leaderboard');
      expect(flow.leaderboard.entries, isEmpty);

      runLine(lab, 'Go to screen', steps: 3);
      expect(flow.screen, Screen.initials);
      expect(flow.match.run.beaten, 5);
    });
  });
}

extension on LeaderboardEntry {
  LeaderboardEntry copyWithWhen(DateTime when) => LeaderboardEntry(initials: initials, beaten: beaten, when: when);
}
