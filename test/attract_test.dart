import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/attract.dart';
import 'package:reflex_fighters/game/board.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/leaderboard.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/streak.dart';
import 'package:reflex_fighters/game/test_lab.dart';

const dt = 1 / 60;

Fighter make(double x, {bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, worldFloorY), // the real world
    arena: ArenaLayout.standard);

/// The screens over a match with the real CPU brains (seeded, so every run is the same).
ScreenFlow setup({ScoreStore? store}) {
  final m = MatchController(make(Arena.desk.p1StartX), make(Arena.desk.p2StartX, facingRight: false),
      random: Random(1),
      cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(2)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(3)));
  return ScreenFlow(m,
      leaderboard: Leaderboard(store ?? MemoryScoreStore()));
}

void run(ScreenFlow flow, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    flow.update(dt);
  }
}

/// Press keys like a person would, waiting out the short guard after a screen appears.
void press(ScreenFlow flow, List<FlowKey> keys) {
  for (final key in keys) {
    if (flow.ignoringKeys) run(flow, ScreenFlow.keyGuardTime + dt);
    flow.handleKey(key);
  }
}

/// Let the demo play until [n] demo matches have finished, checking every
/// frame that it stays on the title screen (never results, initials...).
void playDemoMatches(ScreenFlow flow, int n) {
  var seconds = 0.0;
  while (flow.match.demoMatchesPlayed < n) {
    flow.update(dt);
    seconds += dt;
    expect(flow.screen, Screen.title);
    expect(seconds, lessThan(n * 300), reason: 'a demo match should end within a few minutes');
  }
}

/// One frame later, the title is showing and the demo is playing.
void expectDemo(ScreenFlow flow) {
  flow.update(dt);
  expect((flow.screen, flow.demoRunning, flow.match.mode), (Screen.title, true, GameMode.twoPlayer));
}

void main() {
  group('the title demo', () {
    test('the title starts it: both fighters played by the CPU at the demo level, 2 PLAYERS rules', () {
      final flow = setup();
      final m = flow.match;
      flow.update(dt);
      expect(flow.demoRunning, isTrue);
      expect((m.mode, m.p1IsCpu, m.p2IsCpu), (GameMode.twoPlayer, true, true));
      expect((identical(m.cpu.level, CpuLevel.demo), identical(m.p1Cpu.level, CpuLevel.demo)), (true, true));
      run(flow, MatchController.countdownTime + dt);
      expect((flow.screen, m.phase), (Screen.title, MatchPhase.fighting));
    });

    test('a finished demo match shows the winner for 2 s, then the next one starts', () {
      final flow = setup();
      final m = flow.match;
      playDemoMatches(flow, 1);
      expect(m.phase, MatchPhase.matchOver);
      expect(m.banner, endsWith('WINS!'));
      run(flow, MatchController.demoRestartTime - 0.1);
      expect((flow.screen, m.phase), (Screen.title, MatchPhase.matchOver)); // no results choices
      run(flow, 0.1 + dt);
      expect((flow.screen, m.phase, m.score, m.round), (Screen.title, MatchPhase.countdown, '0 - 0', 1));
      expect(m.demo, isTrue);
    });

    test('nothing in it counts: no streak, no best run, no leaderboard, nothing playing on the board', () {
      final store = MemoryScoreStore();
      final flow = setup(store: store);
      final m = flow.match;
      final live = LiveReporter(store);
      playDemoMatches(flow, 5);
      final now = DateTime.now();
      flow.reportLive(live, now);
      expect((m.streak.count, m.streak.bestCount, m.run.best, m.run.beaten), (0, 0, 0, 0));
      expect(flow.leaderboard.entries, isEmpty);
      expect(store.read(Leaderboard.storageKey), isNull);
      expect(BoardView.nowPlaying(LiveState.read(store), now), '');
    });

    test('the demo does not change the CPU level used afterwards', () {
      final flow = setup();
      final before = flow.match.cpu.level;
      run(flow, 3);
      press(flow, [FlowKey.choose]);
      expect(identical(flow.match.cpu.level, before), isTrue);
    });
  });

  test('100 demo matches: rounds last 6-10 s on average and items get used', () {
    final stats = simulateDemo(100, seed: 7);
    // ignore: avoid_print
    print('demo sim: $stats');
    expect(stats.averageRound, inInclusiveRange(6, 10));
    expect(stats.pickups, greaterThan(0));
  });

  test('no teleports: in 30 demo matches (all hazards on) no fighter ever moves more than 40 px sideways or up/down in one frame', () {
    // A walk is ~7 px a frame, a dash ~24, a spring launch or a long fall ~36, a fan push in the air ~23.
    // Sideways and up/down are checked on their own: a fall and a fan push at once can add up to ~41 px corner to corner.
    const limit = 40.0;
    final m = MatchController(make(Arena.desk.p1StartX), make(Arena.desk.p2StartX, facingRight: false),
        random: Random(11),
        cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(12)),
        p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(13)));
    expect((m.hazards.wallsOn, m.hazards.springsOn, m.hazards.fansOn, m.hazards.pitsOn), (true, true, true, true));
    m.startDemo();
    var biggest = 0.0;
    var where = '';
    while (m.demoMatchesPlayed < 30) {
      final before = [for (final f in [m.p1, m.p2]) f.position.clone()];
      final rounds = m.roundsStarted;
      m.update(dt);
      if (m.roundsStarted != rounds) continue; // a new round puts both back at the start: not a move
      for (var i = 0; i < 2; i++) {
        final f = i == 0 ? m.p1 : m.p2;
        final d = f.position - before[i];
        final moved = max(d.x.abs(), d.y.abs());
        if (moved > biggest) {
          biggest = moved;
          where = 'P${i + 1} at x ${before[i].x.toStringAsFixed(0)}, ${f.state.name}${f.isAirborne ? ' (in the air)' : ''}';
        }
        expect(moved, lessThanOrEqualTo(limit), reason: 'P${i + 1} jumped ${moved.toStringAsFixed(1)} px at x ${before[i].x}');
      }
    }
    // ignore: avoid_print
    print('no teleports: biggest one-frame move ${biggest.toStringAsFixed(1)} px ($where)');
  });

  group('leaving the demo', () {
    test('a choose key goes to the main menu at once, and the next match starts clean', () {
      final flow = setup();
      final m = flow.match;
      run(flow, MatchController.countdownTime + 1);
      // Make a mess: a score, an item on the floor, darts in hand, a fighter moved.
      m.p1Wins = 1;
      m.stick.place(500);
      m.p1.pickUpDarts();
      m.p2.position.x = 700;
      press(flow, [FlowKey.choose]);
      expect((flow.screen, m.demo, m.phase), (Screen.mainMenu, false, MatchPhase.title));
      expect([...m.itemsOnFloor, ...m.darts], isEmpty);
      expect((m.bomb, m.p1.holdsItem), (null, false));
      expect((m.p1.position.x, m.p2.position.x), (Arena.desk.p1StartX, Arena.desk.p2StartX));

      press(flow, [FlowKey.down, FlowKey.choose]); // 2 PLAYERS (1 PLAYER is first)
      expect((flow.screen, m.phase, m.mode, m.score), (Screen.playing, MatchPhase.countdown, GameMode.twoPlayer, '0 - 0'));
      expect((m.p1IsCpu, m.p2IsCpu), (false, false)); // people play now
      expect((m.p1.position.x, m.p2.position.x), (Arena.desk.p1StartX, Arena.desk.p2StartX));
      expect([...m.itemsOnFloor, ...m.darts], isEmpty);
      expect(m.bomb, isNull);
      expect((m.p1.input.left, m.p1.input.right, m.p2.input.left, m.p2.input.right), (false, false, false, false));
    });

    test('keys do nothing for the first 0.4 s after the title appears', () {
      final flow = setup();
      press(flow, [FlowKey.choose, FlowKey.back]); // to the menu and back to the title
      flow.handleKey(FlowKey.choose);
      expect(flow.demoRunning, isTrue); // swallowed
      run(flow, ScreenFlow.keyGuardTime + dt);
      flow.handleKey(FlowKey.choose);
      expect(flow.screen, Screen.mainMenu);
    });

    test('Tab, and the keys the game leaves out (M, modifier keys alone: sent as other), leave the demo playing; any other key opens the menu', () {
      final flow = setup();
      flow.update(dt);
      for (final key in [FlowKey.controls, FlowKey.other]) {
        flow.handleKey(key);
      }
      expect(flow.demoRunning, isTrue);
      for (final key in [FlowKey.up, FlowKey.down, FlowKey.left, FlowKey.right, FlowKey.back]) {
        final f = setup();
        f.update(dt);
        f.handleKey(key);
        expect(f.screen, Screen.mainMenu, reason: '$key');
      }
    });
  });

  group('every way back to the title starts the demo again', () {
    ScreenFlow onMenu() {
      final flow = setup();
      press(flow, [FlowKey.choose]);
      expect(flow.demoRunning, isFalse);
      return flow;
    }

    ScreenFlow playing() {
      final flow = onMenu();
      press(flow, [FlowKey.down, FlowKey.choose]); // 2 PLAYERS (1 PLAYER is first)
      run(flow, MatchController.countdownTime + dt);
      expect(flow.match.phase, MatchPhase.fighting);
      return flow;
    }

    test('Esc from the main menu', () {
      final flow = onMenu();
      press(flow, [FlowKey.back]);
      expectDemo(flow);
    });

    test('nobody at the main menu', () {
      final flow = onMenu();
      run(flow, ScreenFlow.menuIdleTime + dt);
      expectDemo(flow);
    });

    test('nobody at the results', () {
      final flow = playing();
      flow.match.labWinnerScreen(1);
      flow.labFollowMatch();
      expect(flow.screen, Screen.results);
      run(flow, MatchController.idleReturnTime + dt);
      expectDemo(flow);
    });

    test('"Still there?" running out', () {
      final flow = playing();
      run(flow, ScreenFlow.idlePauseTime + dt);
      expect(flow.screen, Screen.stillThere);
      run(flow, ScreenFlow.idleQuitTime + dt);
      expectDemo(flow);
    });

    test('MAIN MENU from pause goes to the menu, and from there back to the title', () {
      final flow = playing();
      press(flow, [FlowKey.back, FlowKey.up, FlowKey.choose]); // (QUIT TO MENU: the last in the pause box)
      expect((flow.screen, flow.match.demo), (Screen.mainMenu, false));
      press(flow, [FlowKey.back]);
      expectDemo(flow);
    });

    test('the Test Lab: "Go to title" restarts it, a jump into a fight stops it', () {
      final flow = playing();
      final lab = TestLab(flow.match, flow: flow, enabled: true);
      void runLine(String title) => lab.lines.firstWhere((l) => l.title == title).run(0);
      runLine('Go to title');
      expectDemo(flow);
      runLine('Go to 2 Players fight');
      flow.update(dt);
      expect((flow.screen, flow.match.demo, flow.match.p1IsCpu), (Screen.playing, false, false));
    });
  });

  group('the line under the logo', () {
    final entry = LeaderboardEntry(initials: 'WCW', beaten: 15, when: DateTime(2026, 12, 1));

    test('the tip always; the board\'s #1 and the best streak only when there are any', () {
      expect(TitleTicker.lines(streak: WinStreak()), ['One clean hit wins!']);
      final streak = WinStreak()
        ..recordWin(2)
        ..recordWin(2);
      expect(TitleTicker.lines(top: entry, streak: streak),
          ['One clean hit wins!', 'King of the Booth: WCW - 15', 'Best streak today: EMBER 2']);
    });

    test('changes every 6 s, over and over, from the moment the title appears', () {
      final flow = setup();
      flow.leaderboard.add(entry);
      for (var i = 0; i < 5; i++) {
        flow.match.streak.recordWin(2);
      }
      flow.update(dt);
      expect(flow.titleLine, 'One clean hit wins!');
      run(flow, TitleTicker.lineTime);
      expect(flow.titleLine, 'King of the Booth: WCW - 15');
      run(flow, TitleTicker.lineTime);
      expect(flow.titleLine, 'Best streak today: EMBER 5');
      run(flow, TitleTicker.lineTime);
      expect(flow.titleLine, 'One clean hit wins!');
    });
  });

  test('Test Lab "Demo stats" shows the demo matches played and the component count', () {
    final flow = setup();
    final lab = TestLab(flow.match, flow: flow, componentCount: () => 42, enabled: true);
    final line = lab.lines.firstWhere((l) => l.title == 'Demo stats');
    expect(lab.statusLabels, isEmpty);
    line.change(1);
    flow.update(dt);
    expect(lab.statusLabels, ['DEMO 0 matches, 42 components']);
    playDemoMatches(flow, 1);
    expect(lab.statusLabels, ['DEMO 1 matches, 42 components']);
    press(flow, [FlowKey.choose]);
    expect(lab.statusLabels, ['DEMO 1 matches, 42 components (not running)']);
  });

  test('silenced sounds play nothing, and the SOUND setting stays as it was', () {
    final played = <String>[];
    final sounds = Sounds(player: (file, volume) async => played.add(file), loader: (_) async {})..unlock();
    sounds.silenced = true;
    sounds.play(Sfx.punch);
    expect(played, isEmpty);
    expect(sounds.muted, isFalse);
    sounds.silenced = false;
    sounds.play(Sfx.punch);
    expect(played, [ShippedSound.hit]);
  });

  // The booth soak test: the demo left running for hours must not pile anything up.
  final played = <String>[];
  testWithGame<FighterGame>(
    '200 demo matches: components and items stay few, the sounds play, nothing is recorded',
    () => FighterGame(sounds: Sounds(player: (file, volume) async => played.add(file), loader: (_) async {})..unlock()),
    (game) async {
      await game.ready();
      const matches = 200;
      const componentLimit = 12; // more than at the start: a few sparks or a burst at once
      const itemLimit = 3 + Fighter.dartsPerBundle * 2 + 1; // items on the floor, darts, one bomb
      const droneDartLimit = 12; // a quadcopter's darts at once (one every 0.15 s at most; each flies and lies there under 2 s)
      final m = game.match;
      game.update(dt);
      final atStart = game.componentCount;
      const segmentLimit = 60; // gasoline stretches on the ground at once (one can pours at most ~25-40; a new round clears them)
      var mostComponents = atStart, mostItems = 0, frames = 0, mostSegments = 0, mostDroneDarts = 0;
      final arenasSeen = <String>{};
      while (m.demoMatchesPlayed < matches) {
        game.update(dt);
        frames++;
        mostComponents = max(mostComponents, game.componentCount);
        mostItems = max(mostItems, m.itemsOnFloor.length + m.darts.where((d) => d.drone == null).length + (m.bomb == null ? 0 : 1));
        mostDroneDarts = max(mostDroneDarts, m.darts.where((d) => d.drone != null).length);
        mostSegments = max(mostSegments, m.trails.fold(0, (n, t) => n + t.segments.length));
        arenasSeen.add(game.arena.id); // (each demo match is in the next arena)
        if (m.phase == MatchPhase.countdown) expect(m.trails, isEmpty); // every round starts clean
        expect(game.flow.screen, Screen.title);
        expect(frames, lessThan(matches * 300 * 60), reason: 'demo matches should keep ending');
      }
      expect(mostComponents, lessThanOrEqualTo(atStart + componentLimit));
      expect(mostItems, lessThanOrEqualTo(itemLimit));
      expect(mostDroneDarts, lessThanOrEqualTo(droneDartLimit));
      expect(mostSegments, lessThanOrEqualTo(segmentLimit));
      expect(arenasSeen, {for (final a in Arenas.playable) a.id}); // across every playable arena, never a retired one
      expect(game.componentCount, lessThanOrEqualTo(atStart + componentLimit));
      expect(played, isNotEmpty); // the demo has its sound effects...
      expect(game.sounds.muted, isFalse); // ...and the SOUND setting untouched
      expect((m.streak.bestCount, m.run.best), (0, 0));
      expect(game.leaderboard.entries, isEmpty);
      // ignore: avoid_print
      print('soak: $matches matches in ${(frames * dt / 60).toStringAsFixed(0)} min of game time, '
          'components $atStart at start, at most $mostComponents; at most $mostItems items; at most $mostSegments gasoline stretches; arenas: ${arenasSeen.join(', ')}');
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}

/// What happened over a run of demo matches (see [simulateDemo]).
class DemoStats {
  int matches = 0, rounds = 0, timeOuts = 0, pitEndings = 0, fanPitEndings = 0, shovePitEndings = 0, mineEndings = 0;
  int fireEndings = 0, pours = 0; // rounds ended by fire; gas cans poured
  double fightTime = 0; // seconds of fighting, countdowns and round-over pauses left out
  int pickups = 0, bombThrows = 0, dartThrows = 0, stickSwings = 0;
  int roundsWithItemUse = 0; // rounds in which someone threw a bomb or a dart, or swung a stick
  double longest = 0;

  double get averageRound => fightTime / rounds;

  @override
  String toString() => '$matches matches, $rounds rounds, average round ${averageRound.toStringAsFixed(1)} s '
      '(longest ${longest.toStringAsFixed(1)} s, $timeOuts timed out); items picked up $pickups times '
      '(${(pickups / rounds).toStringAsFixed(2)} per round), used: $bombThrows grenades thrown, $dartThrows darts thrown, '
      '$stickSwings stick swings; an item was used in ${(100 * roundsWithItemUse / rounds).round()}% of rounds; '
      '$pitEndings rounds (${(100 * pitEndings / rounds).round()}%) ended in a spike pit '
      '(${(100 * fanPitEndings / rounds).round()}% blown in by a paper fan, ${(100 * shovePitEndings / rounds).round()}% shoved in), ${(100 * mineEndings / rounds).round()}% by a mine, '
      '${(100 * fireEndings / rounds).round()}% by fire ($pours gas cans poured)';
}

/// Play [matches] demo matches with the real CPU (no drawing) and count what happened.
DemoStats simulateDemo(int matches, {required int seed}) {
  final stats = DemoStats();
  final m = MatchController(make(Arena.desk.p1StartX), make(Arena.desk.p2StartX, facingRight: false),
      random: Random(seed),
      cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 1)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 2)));
  var usedThisRound = false, roundTime = 0.0, mineThisRound = false;
  final swinging = {m.p1: false, m.p2: false};
  m
    ..onPickup = ((_) => stats.pickups++)
    ..onThrow = ((_) {
      stats.bombThrows++;
      usedThisRound = true;
    })
    ..onDartThrow = ((_) {
      stats.dartThrows++;
      usedThisRound = true;
    });
  m.onMineBurst = (_, caught) => mineThisRound |= caught.isNotEmpty;
  var burnedThisRound = false;
  m.onBurn = (_) => burnedThisRound = true;
  m.startDemo();
  while (m.demoMatchesPlayed < matches) {
    final wasFighting = m.phase == MatchPhase.fighting;
    m.update(dt);
    if (wasFighting) {
      roundTime += dt;
      stats.pours += m.trails.where((t) => t.age == dt).length; // (a trail's first frame)
      for (final f in [m.p1, m.p2]) {
        if (f.isStickSwing && !swinging[f]!) {
          stats.stickSwings++;
          usedThisRound = true;
        }
        swinging[f] = f.isStickSwing;
      }
      if (m.phase == MatchPhase.roundOver) {
        stats
          ..rounds += 1
          ..fightTime += roundTime
          ..longest = max(stats.longest, roundTime);
        if (m.roundTimeLeft <= 0) stats.timeOuts++;
        if (m.p1.fellInPit || m.p2.fellInPit) stats.pitEndings++;
        if ((m.p1.fellInPit && m.p1.sinceBlown < 1) || (m.p2.fellInPit && m.p2.sinceBlown < 1)) stats.fanPitEndings++;
        if ((m.p1.fellInPit && m.p1.sinceShoved < 1) || (m.p2.fellInPit && m.p2.sinceShoved < 1)) stats.shovePitEndings++;
        if (mineThisRound) stats.mineEndings++;
        if (burnedThisRound) stats.fireEndings++;
        mineThisRound = burnedThisRound = false;
        if (usedThisRound) stats.roundsWithItemUse++;
        usedThisRound = false;
        roundTime = 0;
      }
    }
  }
  stats.matches = m.demoMatchesPlayed;
  return stats;
}
