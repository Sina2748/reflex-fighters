import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_builder.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/test_lab.dart';

const dt = 1 / 60;
final arena = ArenaLayout.standard;

Fighter make(double x, {bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, 600),
    arena: arena);

/// A match on the title screen, with a Test Lab that is switched on (like QA and dev).
(MatchController, TestLab) setup({bool enabled = true}) {
  final m = MatchController(make(300), make(980, facingRight: false),
      random: Random(1),
      cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(2)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(3)));
  return (m, TestLab(m, enabled: enabled));
}

/// Step the match the way the game does, through the Test Lab's clock.
void run(MatchController m, TestLab lab, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    m.update(lab.gameTime(dt));
  }
}

/// Open the panel, choose the line called [title], move its value [steps] to the right, press Enter.
void runLine(TestLab lab, String title, {int steps = 0}) {
  if (!lab.open) lab.handleKey(LogicalKeyboardKey.backquote);
  lab.selected = lab.lines.indexWhere((l) => l.title == title);
  expect(lab.selected, isNot(-1), reason: 'no line called $title');
  for (var i = 0; i < steps; i++) {
    lab.handleKey(LogicalKeyboardKey.arrowRight);
  }
  lab.handleKey(LogicalKeyboardKey.enter);
}

void main() {
  group('on prod', () {
    test('the panel keys and the switches do nothing at all', () {
      final (m, lab) = setup(enabled: false);
      for (final key in [
        LogicalKeyboardKey.backquote,
        LogicalKeyboardKey.digit8,
        LogicalKeyboardKey.digit9,
        LogicalKeyboardKey.digit0,
        LogicalKeyboardKey.escape,
        LogicalKeyboardKey.enter,
      ]) {
        expect(lab.handleKey(key), isFalse, reason: '$key');
      }
      expect(lab.open, isFalse);
      expect((lab.slowMotion, lab.showHitboxes, lab.showFps), (false, false, false));
      expect(lab.statusLabels, isEmpty);
      expect(lab.gameTime(1), 1); // full speed, never paused
      expect(m.phase, MatchPhase.title);
    });
  });

  group('keys', () {
    test('` opens and closes the panel; 8, 9 and 0 are the switches (no F-keys)', () {
      expect(TestLab.keyFor(LogicalKeyboardKey.backquote), LabKey.panel);
      expect(TestLab.keyFor(LogicalKeyboardKey.digit8), LabKey.slowMotion);
      expect(TestLab.keyFor(LogicalKeyboardKey.digit9), LabKey.hitboxes);
      expect(TestLab.keyFor(LogicalKeyboardKey.digit0), LabKey.fps);
      for (final f in [LogicalKeyboardKey.f1, LogicalKeyboardKey.f3, LogicalKeyboardKey.f5, LogicalKeyboardKey.f7]) {
        expect(TestLab.keyFor(f), isNull);
      }
    });

    test('the switches work with the panel closed too, and show a label while on', () {
      final (_, lab) = setup();
      expect(lab.handleKey(LogicalKeyboardKey.digit9), isTrue);
      expect(lab.handleKey(LogicalKeyboardKey.digit0), isTrue);
      expect(lab.open, isFalse);
      expect(lab.showHitboxes, isTrue);
      expect(lab.statusLabels, ['HITBOXES ON', 'FPS 0']);
      lab.handleKey(LogicalKeyboardKey.digit9);
      lab.handleKey(LogicalKeyboardKey.digit0);
      expect(lab.statusLabels, isEmpty);
    });

    test("with the panel closed, game keys go to the game; with it open, every key is the panel's", () {
      final (_, lab) = setup();
      expect(lab.handleKey(LogicalKeyboardKey.keyA), isFalse);
      expect(lab.handleKey(LogicalKeyboardKey.arrowUp), isFalse);
      lab.handleKey(LogicalKeyboardKey.backquote);
      expect(lab.handleKey(LogicalKeyboardKey.keyA), isTrue);
      expect(lab.handleKey(LogicalKeyboardKey.space), isTrue);
    });

    test('Up/Down choose a line (wrapping round), Esc closes', () {
      final (_, lab) = setup();
      lab.handleKey(LogicalKeyboardKey.backquote);
      lab.handleKey(LogicalKeyboardKey.arrowDown);
      expect(lab.selected, 1);
      lab
        ..handleKey(LogicalKeyboardKey.arrowUp)
        ..handleKey(LogicalKeyboardKey.arrowUp);
      expect(lab.selected, lab.lines.length - 1);
      lab.handleKey(LogicalKeyboardKey.escape);
      expect(lab.open, isFalse);
    });

    test('the list scrolls: it shows at most shownLines lines, and the highlighted one is always among them', () {
      final (_, lab) = setup();
      expect(lab.lines.length, greaterThan(TestLab.shownLines)); // (more lines than fit, so this test means something)
      lab.handleKey(LogicalKeyboardKey.backquote);
      expect(lab.visibleLines.first.$1, 0);
      expect((lab.moreAbove, lab.moreBelow), (false, true));
      // Down through every line and round again: the list follows, one line at a time, never jumping ahead.
      var lastFirst = 0;
      for (var n = 0; n < lab.lines.length * 2; n++) {
        lab.handleKey(LogicalKeyboardKey.arrowDown);
        final shown = lab.visibleLines;
        expect(shown.length, lessThanOrEqualTo(TestLab.shownLines));
        expect(shown.map((e) => e.$1), contains(lab.selected));
        if (lab.selected != 0) expect(lab.firstShown - lastFirst, inInclusiveRange(0, 1));
        lastFirst = lab.firstShown;
      }
      // Up from the top wraps to the last line: the end of the list shows.
      lab.selected = 0;
      lab.handleKey(LogicalKeyboardKey.arrowUp);
      expect(lab.visibleLines.last.$1, lab.lines.length - 1);
      expect((lab.moreAbove, lab.moreBelow), (true, false));
      // Moving up inside the shown lines doesn't scroll.
      final first = lab.firstShown;
      lab.handleKey(LogicalKeyboardKey.arrowUp);
      expect(lab.firstShown, first);
    });
  });

  test('the game is paused while the panel is open, and opening and closing it changes nothing', () {
    final (m, lab) = setup();
    m.labStartMatch(GameMode.twoPlayer);
    run(m, lab, MatchController.countdownTime + dt);
    m.p1.input.right = true;
    run(m, lab, 0.2);
    final before = (m.phase, m.roundTimeLeft, m.p1.position.x, m.p2.position.x, m.p1.state);

    lab.handleKey(LogicalKeyboardKey.backquote);
    run(m, lab, 2); // two seconds pass with the panel open...
    lab.handleKey(LogicalKeyboardKey.backquote);
    expect((m.phase, m.roundTimeLeft, m.p1.position.x, m.p2.position.x, m.p1.state), before); // ...and nothing moved
  });

  group('go to', () {
    test('title', () {
      final (m, lab) = setup();
      m.labStartMatch(GameMode.survival);
      runLine(lab, 'Go to title');
      expect(m.phase, MatchPhase.title);
      expect(lab.open, isFalse); // a "go to" closes the panel to show the result
    });

    test('2 Players fight: the countdown, then a normal fight', () {
      final (m, lab) = setup();
      runLine(lab, 'Go to 2 Players fight');
      expect((m.phase, m.mode, m.round), (MatchPhase.countdown, GameMode.twoPlayer, 1));
      run(m, lab, MatchController.countdownTime + dt);
      expect(m.phase, MatchPhase.fighting);
    });

    test('Survival at opponent 7 gives the CPU the level of opponent 7, and carries on to 8', () {
      final (m, lab) = setup();
      runLine(lab, 'Go to Survival at opponent', steps: 6);
      expect(m.mode, GameMode.survival);
      expect(m.run.opponent, 7);
      expect(m.run.beaten, 6);
      expect(m.banner, 'OPPONENT 7');
      final seven = CpuLevel.forOpponent(7);
      expect((m.cpu.level.reactionTime, m.cpu.level.blockChance, m.cpu.level.attackRange, m.cpu.level.aggression),
          (seven.reactionTime, seven.blockChance, seven.attackRange, seven.aggression));

      run(m, lab, MatchController.countdownTime + dt);
      m.labEndRound(1); // beat opponent 7
      run(m, lab, MatchController.roundOverTime + dt);
      expect(m.run.opponent, 8);
      expect(m.cpu.level.blockChance, CpuLevel.forOpponent(8).blockChance);
    });

    test('round over: the round ends with that winner and the match goes on to round 2', () {
      final (m, lab) = setup();
      m.labStartMatch(GameMode.twoPlayer);
      run(m, lab, MatchController.countdownTime + dt);
      runLine(lab, 'Go to round over', steps: 1); // P2 won
      expect(m.phase, MatchPhase.roundOver);
      expect((m.lastRoundWinner, m.p1Wins, m.p2Wins), (2, 0, 1));
      expect(m.p1.state, FighterState.defeated);
      run(m, lab, MatchController.roundOverTime + dt);
      expect((m.phase, m.round), (MatchPhase.countdown, 2));
    });

    test('winner screen: P1 won 2 - 1, then back to the title after the usual idle time', () {
      final (m, lab) = setup();
      runLine(lab, 'Go to winner screen'); // P1 won
      expect(m.phase, MatchPhase.matchOver);
      expect(m.matchWinner, 1);
      expect(m.score, '2 - 1');
      expect(m.banner, 'PRISM WINS!');
      expect(m.streak.count, 1);
      run(m, lab, MatchController.idleReturnTime - 0.5);
      expect(m.phase, MatchPhase.matchOver);
      run(m, lab, 0.5 + dt);
      expect(m.phase, MatchPhase.title);
    });

    test('run over: N beaten, as a new best or not; play again starts a fresh run', () {
      final (m, lab) = setup();
      m.run.best = 5;
      m.labRunOver(3, newBest: true);
      expect((m.phase, m.mode, m.run.beaten, m.run.isNewBest, m.run.best), (MatchPhase.matchOver, GameMode.survival, 3, true, 3));
      expect(m.run.resultText, 'YOU BEAT 3 OPPONENTS');
      expect(m.celebrates, isTrue);

      m.labRunOver(2, newBest: false);
      expect((m.run.beaten, m.run.isNewBest), (2, false));
      expect(m.run.bestLine, 'Best run: 3');

      m.restart();
      expect((m.phase, m.run.opponent), (MatchPhase.countdown, 1));
    });

    test('the run-over line lists every N with and without a new best', () {
      final (m, lab) = setup();
      final line = lab.lines.firstWhere((l) => l.title == 'Go to run over');
      expect(line.values.first, '0 beaten, not a new best'); // nobody beats their best with 0
      expect(line.values, contains('15 beaten, new best'));
      runLine(lab, 'Go to run over', steps: 2); // "1 beaten, not a new best"
      expect((m.run.beaten, m.run.isNewBest), (1, false));
    });
  });

  group('items', () {
    test('drop item puts it at the chosen place: floor centre (beside the screen), floor left and right, a low and a top ledge', () {
      final (m, lab) = setup();
      expect([for (final p in lab.places) p.$1], ['floor centre', 'floor left', 'floor right', 'low ledge', 'top ledge']);
      final lowest = [...arena.ledges.where((l) => !l.isOver(arena.barriers.single.centreX))]
        ..sort((a, b) => a.height.compareTo(b.height));
      lab.dropItem(LabItem.darts, 'low ledge');
      expect(m.dartPickup.onFloor, isTrue);
      expect(m.dartPickup.ledge, lowest.first);
      expect(m.dartPickup.ledge!.isOver(arena.barriers.single.centreX), isFalse); // not the step over the screen

      lab.dropItem(LabItem.bomb, 'top ledge');
      final topHeight = arena.ledges.map((l) => l.height).reduce(max);
      expect(m.bombPickup.ledge!.height, topHeight);

      lab.dropItem(LabItem.stick, 'floor centre');
      final barrier = arena.barriers.single;
      expect(m.stick.ledge, isNull);
      expect(m.stick.rect(600).overlaps(barrier.rect(600)), isFalse); // never under the screen

      runLine(lab, 'Drop item', steps: 1); // "Stick at floor left"
      expect((m.stick.ledge, m.stick.x! < arena.width / 2), (null, true));
      runLine(lab, 'Drop item', steps: 1); // one more: "Stick at floor right"
      expect((m.stick.ledge, m.stick.x! > arena.width / 2), (null, true));
    });

    test('a dropped item can be picked up as usual', () {
      final (m, lab) = setup();
      m.labStartMatch(GameMode.twoPlayer);
      run(m, lab, MatchController.countdownTime + dt);
      lab.dropItem(LabItem.stick, 'floor centre');
      m.p1.position.x = m.stick.x!;
      run(m, lab, dt);
      expect(m.p1.holdsStick, isTrue);
      expect(m.stick.onFloor, isFalse);
    });

    test('give item puts it in the chosen hand, instead of what was there', () {
      final (m, lab) = setup();
      lab.giveItem(2, LabItem.bomb);
      expect(m.p2.holdsBomb, isTrue);
      lab.giveItem(2, LabItem.darts);
      expect((m.p2.holdsBomb, m.p2.dartsLeft), (false, Fighter.dartsPerBundle));
      runLine(lab, 'Give item'); // "Stick to P1"
      expect(m.p1.holdsStick, isTrue);
      expect(m.p2.holdsDarts, isTrue);
    });
  });

  test('slow motion: the match advances at a quarter speed, and toggling again restores it', () {
    final (m, lab) = setup();
    m.labStartMatch(GameMode.twoPlayer);
    run(m, lab, MatchController.countdownTime + dt);
    final before = m.roundTimeLeft;
    lab.handleKey(LogicalKeyboardKey.digit8);
    expect(lab.statusLabels, ['SLOW MOTION ON']);
    run(m, lab, 1);
    expect(m.roundTimeLeft, closeTo(before - 0.25, 0.02));
    lab.handleKey(LogicalKeyboardKey.digit8);
    run(m, lab, 1);
    expect(m.roundTimeLeft, closeTo(before - 1.25, 0.04));
  });

  test('the FPS counter averages over the last second', () {
    final (_, lab) = setup();
    for (var i = 0; i < 120; i++) {
      lab.noteFrame(1 / 30); // 4 seconds at 30 fps...
    }
    for (var i = 0; i < 60; i++) {
      lab.noteFrame(1 / 60); // ...then a second at 60
    }
    expect(lab.fps, closeTo(60, 1));
  });

  group('CPU', () {
    test('CPU vs CPU plays both fighters, and switches off cleanly', () {
      final (m, lab) = setup();
      m.labStartMatch(GameMode.twoPlayer);
      run(m, lab, MatchController.countdownTime + dt);
      runLine(lab, 'CPU vs CPU');
      expect(m.cpuVsCpu, isTrue);
      expect(lab.open, isTrue); // a switch leaves the panel open
      expect(lab.lines.firstWhere((l) => l.title == 'CPU vs CPU').text, 'CPU vs CPU:  < ON >');
      lab.handleKey(LogicalKeyboardKey.escape);

      final starts = (m.p1.position.x, m.p2.position.x);
      var moved = (false, false);
      for (var t = 0.0; t < 1; t += dt) {
        m.update(lab.gameTime(dt));
        moved = (moved.$1 || m.p1.position.x != starts.$1, moved.$2 || m.p2.position.x != starts.$2);
      }
      expect(moved, (true, true)); // nobody pressed a key, yet both moved

      runLine(lab, 'CPU vs CPU'); // off again
      expect(m.cpuVsCpu, isFalse);
      expect((m.p1.input.left, m.p1.input.right, m.p2.input.left, m.p2.input.right), (false, false, false, false));
    });

    test('a new match from the menu turns CPU vs CPU off', () {
      final (m, _) = setup();
      m.labSetCpuVsCpu(true);
      m.start(GameMode.twoPlayer);
      expect(m.cpuVsCpu, isFalse);
    });

    test('Freeze CPU: the CPU stands still and does nothing; switched off, it plays again', () {
      final (m, lab) = setup();
      m.labStartMatch(GameMode.survival);
      m.labSetCpuFrozen(true); // (frozen mid-move, it would first finish a dash it had started)
      run(m, lab, MatchController.countdownTime + dt);
      final start = m.p2.position.x;
      run(m, lab, 2);
      expect(m.p2.position.x, start);
      expect(m.p2.state, FighterState.idle);

      m.labSetCpuFrozen(false);
      run(m, lab, 1);
      expect(m.p2.position.x, isNot(start));
    });
  });

  test('reset best streak and best survival run', () {
    final (m, lab) = setup();
    m.streak.recordWin(1);
    m.run
      ..recordWin()
      ..end();
    expect((m.streak.bestCount, m.run.best), (1, 1));
    runLine(lab, 'Reset best streak and best survival run');
    expect((m.streak.bestCount, m.streak.bestText, m.run.best, m.run.bestText), (0, '', 0, ''));
  });

  group('hazards', () {
    test('each hazard switch turns its hazard off and back on', () {
      final (m, lab) = setup();
      final h = m.hazards;
      final switches = <String, bool Function()>{
        'Hazards: walls': () => h.wallsOn,
        'Hazards: springs': () => h.springsOn,
        'Hazards: fans': () => h.fansOn,
        'Hazards: pits': () => h.pitsOn,
      };
      for (final MapEntry(key: title, value: isOn) in switches.entries) {
        expect(isOn(), isTrue, reason: '$title starts on');
        runLine(lab, title);
        expect(isOn(), isFalse, reason: '$title turns off');
        runLine(lab, title);
        expect(isOn(), isTrue, reason: '$title turns back on');
      }
      runLine(lab, 'Hazards: walls');
      expect(h.standingWalls, isEmpty);
      expect(h.isStanding(arena.walls.first), isFalse);
    });

    test('the fans can be set to the left one always, the right one always, or taking turns', () {
      final (m, lab) = setup();
      expect(m.hazards.fanMode, FanMode.normal);
      runLine(lab, 'Fans');
      expect(m.hazards.fanMode, FanMode.alwaysLeft);
      expect(m.hazards.blowingFan!.blowsRight, isTrue); // the left fan, blowing towards the middle
      runLine(lab, 'Fans');
      expect(m.hazards.fanMode, FanMode.alwaysRight);
      runLine(lab, 'Fans');
      expect(m.hazards.fanMode, FanMode.normal);
    });

    test('repair walls puts every wall back up', () {
      final (m, lab) = setup();
      for (final w in arena.walls) {
        m.hazards.hitWall(w, blast: true);
      }
      expect(m.hazards.standingWalls, isEmpty);
      runLine(lab, 'Repair walls');
      expect(m.hazards.standingWalls.length, arena.walls.length);
    });
  });

  test('the jetpack and mine can be dropped and given too; the parked paper fan is not offered', () {
    final (m, lab) = setup();
    final drops = lab.lines.firstWhere((l) => l.title == 'Drop item').values;
    final gives = lab.lines.firstWhere((l) => l.title == 'Give item').values;
    for (final name in ['Jetpack', 'Mine']) {
      expect(drops.any((v) => v.startsWith('$name at')), isTrue, reason: name);
      expect(gives, containsAll(['$name to P1', '$name to P2']));
    }
    expect(MatchController.fanItemOn, isFalse);
    expect([...drops, ...gives].any((v) => v.startsWith('Paper fan')), isFalse);
    lab.dropItem(LabItem.jetpack, 'floor right');
    expect(m.jetpackPickup.onFloor, isTrue);
    lab.giveItem(1, LabItem.mine);
    expect(m.p1.holdsMine, isTrue);
    lab.giveItem(2, LabItem.jetpack);
    expect(m.p2.holdsJetpack, isTrue);
  });

  test('the gas can can be dropped and given, and "Light all gasoline now" lights every trail', () {
    final (m, lab) = setup();
    final drops = lab.lines.firstWhere((l) => l.title == 'Drop item').values;
    final gives = lab.lines.firstWhere((l) => l.title == 'Give item').values;
    expect(drops.any((v) => v.startsWith('Gas can at')), isTrue);
    expect(gives, containsAll(['Gas can to P1', 'Gas can to P2']));
    runLine(lab, 'Go to 2 Players fight');
    run(m, lab, MatchController.countdownTime + 0.1);
    lab.dropItem(LabItem.gasCan, 'floor right');
    expect(m.gasCanPickup.onFloor, isTrue);
    lab.giveItem(1, LabItem.stick);
    lab.giveItem(1, LabItem.gasCan); // instead of the stick
    expect((m.p1.holdsGasCan, m.p1.holdsStick), (true, false));
    m.p1.input.attackPressed = true;
    run(m, lab, 0.5); // pours for a bit...
    expect(m.trails.length, 1);
    lab.giveItem(1, LabItem.mine); // (giving something else stops a pour)
    expect((m.p1.isPouring, m.p1.holdsMine), (false, true));
    run(m, lab, dt);
    expect(m.trails.single.isLit, isFalse);
    runLine(lab, 'Light all gasoline now');
    expect(m.trails.single.isLit, isTrue);
  });

  group('arena builder test matches', () {
    test('watch, vs CPU and 2 players: every round in the builder\'s arena, and nothing counts towards a streak', () {
      final (m, lab) = setup();
      final arena = ArenaBuilder().toArena();
      lab.startBuilderTest(arena, BuilderTest.vsCpu);
      expect((m.mode, m.practice, m.cpuPlaysP2, m.p2IsCpu, m.p1IsCpu, m.pinnedArena), (GameMode.twoPlayer, true, true, true, false, arena));
      m.labEndRound(1);
      run(m, lab, MatchController.roundOverTime + dt);
      m.labEndRound(1);
      run(m, lab, MatchController.roundOverTime + dt);
      expect(m.phase, MatchPhase.matchOver);
      expect(m.streak.count, 0); // a test match never starts a streak
      lab.endBuilderTest();
      expect((m.practice, m.cpuPlaysP2, m.cpuVsCpu, m.phase), (false, false, false, MatchPhase.title));
      lab.startBuilderTest(arena, BuilderTest.watch);
      expect((m.p1IsCpu, m.p2IsCpu, m.cpuLoop), (true, true, true));
      lab.endBuilderTest();
      lab.startBuilderTest(arena, BuilderTest.twoPlayers);
      expect((m.p1IsCpu, m.p2IsCpu), (false, false));
    });

    test('the Test Lab has an "Arena builder" line (and no arena browser)', () {
      var opened = 0;
      final m = MatchController(make(300), make(980, facingRight: false), random: Random(1));
      final lab = TestLab(m, enabled: true, openBuilder: () => opened++);
      final line = lab.lines.indexWhere((l) => l.title == 'Arena builder');
      expect(line, greaterThanOrEqualTo(0));
      expect(lab.lines.any((l) => l.title.toLowerCase().contains('browser')), isFalse);
      lab.handleKey(LogicalKeyboardKey.backquote); // open the panel
      lab.selected = line;
      lab.handleKey(LogicalKeyboardKey.enter);
      expect(opened, 1);
      expect(lab.open, isFalse); // (the builder takes over the screen)
    });
  });

  test('"Log skipped sounds" and "Log fan swings": off by default (nothing in the console), and they switch on', () {
    final lines = <String>[];
    final sounds = Sounds(player: (_, _) async {}, loader: (_) async {}, exists: (_) async => false, log: lines.add)..logSkips = false;
    final m = MatchController(make(300), make(980, facingRight: false), random: Random(1));
    final lab = TestLab(m, enabled: true, sounds: sounds);
    LabLine line(String title) => lab.lines.firstWhere((l) => l.title == title);
    expect((line('Log skipped sounds').text, line('Log fan swings').text), ('Log skipped sounds:  < OFF >', 'Log fan swings:  < OFF >'));
    line('Log skipped sounds').run(1);
    line('Log fan swings').run(1);
    expect((sounds.logSkips, lab.logFanSwings), (true, true));
    sounds.play(Sfx.dash); // (not unlocked: skipped, and now told)
    expect(lines, ['[sound] skipped dash: not unlocked']);
  });
}
