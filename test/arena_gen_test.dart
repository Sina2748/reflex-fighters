import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_browser.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_gen.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/follow_camera.dart';
import 'package:reflex_fighters/game/leaderboard.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/test_lab.dart';

const dt = 1 / 60;

MatchController matchIn(Arena arena) {
  Fighter make(bool right) => Fighter(
      color: const Color(0xFF000000),
      input: PlayerInput(),
      facingRight: right,
      startPosition: Vector2(0, arena.floorY),
      arena: arena.layout);
  final m = MatchController(make(true), make(false),
      random: Random(1),
      cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(2)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(3)));
  m.setArena(arena);
  return m;
}

void main() {
  group('themes', () {
    test('four generated places, each with its own world size that fits the camera fully zoomed out', () {
      expect(ArenaThemes.generated.map((t) => t.id), ['dungeon', 'temple', 'ship', 'volcano']);
      expect([for (final t in ArenaThemes.generated) (t.width, t.height)],
          [(2000.0, 1350.0), (2200.0, 1800.0), (2800.0, 1100.0), (2800.0, 1350.0)]);
      for (final t in ArenaThemes.generated) {
        final cam = FollowCamera(worldWidth: t.width, worldHeight: t.height);
        expect(cam.lowestZoom * t.width, lessThanOrEqualTo(FollowCamera.viewWidth + 1e-6), reason: t.id);
        expect(cam.lowestZoom * t.height, lessThanOrEqualTo(FollowCamera.viewHeight + 1e-6), reason: t.id);
      }
    });

    test('the theme\'s items drop more there', () {
      expect(ArenaTheme.dungeon.itemWeights.keys, containsAll([ItemKind.darts, ItemKind.mine]));
      expect(Arena.ship.itemWeight(ItemKind.bomb), greaterThan(1));
      expect(Arena.temple.itemWeight(ItemKind.jetpack), greaterThan(1));
      expect(Arena.volcano.itemWeight(ItemKind.gasCan), greaterThan(1));
      expect(Arena.ship.layout.windScale, greaterThan(1)); // the sea wind blows harder
    });
  });

  group('generator', () {
    test('the same seed always gives the same arena; another seed a different one', () {
      for (final t in ArenaThemes.generated) {
        final a = ArenaGenerator.build(t, 12), b = ArenaGenerator.build(t, 12), c = ArenaGenerator.build(t, 13);
        expect(ArenaCode.of(a), ArenaCode.of(b), reason: t.id);
        expect(ArenaCode.of(a), isNot(ArenaCode.of(c)), reason: t.id);
      }
    });

    test('layouts are not mirrored, but every one that passes is fair: starts 600 px apart, routes and danger even', () {
      var unmirrored = 0;
      for (final t in ArenaThemes.generated) {
        for (var seed = 0; seed < 12; seed++) {
          final a = ArenaGenerator.build(t, seed);
          final l = a.layout;
          final mirrored = l.ledges.every((x) => l.ledges.any((y) => (y.centreX - (a.width - x.centreX)).abs() < 1e-6 && y.height == x.height));
          if (!mirrored) unmirrored++;
          if (!ArenaGenerator.passes(t, a)) continue;
          expect(ArenaChecks.fairness(a), isEmpty, reason: '${t.id} $seed');
          expect(a.p2StartX - a.p1StartX, greaterThanOrEqualTo(ArenaChecks.minStartGap));
          final there = ArenaChecks.movesBetween(a, a.p1StartX, a.p2StartX)!, back = ArenaChecks.movesBetween(a, a.p2StartX, a.p1StartX)!;
          expect((there - back).abs(), lessThanOrEqualTo(ArenaChecks.routeSlack));
        }
      }
      expect(unmirrored, greaterThan(40)); // (almost all of the 48)
    });

    test('every layout that passes keeps the layout rules: ledges at least 180 wide, gaps 0 or at least 140', () {
      for (final t in ArenaThemes.generated) {
        for (var seed = 0; seed < 15; seed++) {
          final a = ArenaGenerator.build(t, seed);
          if (!ArenaGenerator.passes(t, a)) continue;
          expect(ArenaChecks.layoutRules(a), isEmpty);
          final ledges = a.layout.ledges;
          for (final x in ledges) {
            expect(x.width, greaterThanOrEqualTo(ArenaChecks.minLedgeWidth));
            for (final y in ledges) {
              if (x == y || (x.height - y.height).abs() >= ArenaChecks.sameRow) continue;
              final gap = max(x.left - y.right, y.left - x.right);
              expect(gap == 0 || gap >= ArenaChecks.minGap, isTrue, reason: '${t.id} $seed: gap $gap');
            }
          }
        }
      }
    });

    test('each theme uses its own tools', () {
      final found = <String, Set<String>>{};
      for (final t in ArenaThemes.generated) {
        for (var seed = 0; seed < 40; seed++) {
          final a = ArenaGenerator.build(t, seed);
          if (!ArenaGenerator.passes(t, a, simulate: false)) continue;
          final l = a.layout, tools = found.putIfAbsent(t.id, () => {});
          if (l.fans.any((f) => f.isUp)) tools.add('updraft');
          if (l.fans.any((f) => f.isDown)) tools.add('down fan');
          if (l.fans.any((f) => !f.isVertical)) tools.add('side fans');
          if (l.pits.any((p) => l.fans.any((f) => f.isUp && (f.x - p.centreX).abs() < 1))) tools.add('updraft over a pit');
          for (final x in l.ledges) {
            for (final y in l.ledges) {
              if ((x.height - y.height).abs() < ArenaChecks.sameRow && y.left - x.right >= ArenaChecks.bigBreak) tools.add('big break');
            }
          }
        }
      }
      expect(found['dungeon'], containsAll(['down fan', 'big break']));
      expect(found['temple'], contains('updraft'));
      expect(found['ship'], containsAll(['side fans', 'big break']));
      expect(found['volcano'], containsAll(['updraft over a pit', 'big break']));
    });

    test('make gives the first seed from there that passes every check (and says which)', () {
      for (final t in ArenaThemes.generated) {
        final a = ArenaGenerator.make(t, 0);
        expect(ArenaGenerator.passes(t, a), isTrue);
        expect(ArenaChecks.problems(a), isEmpty);
        for (var s = 0; s < a.seed!; s++) {
          expect(ArenaGenerator.passes(t, ArenaGenerator.build(t, s)), isFalse); // the ones before it didn't pass
        }
        expect(ArenaGenerator.makeBefore(t, a.seed! + 1)!.seed, a.seed);
      }
    });

    test('the kept arenas (picked in task 5.5) still load, keep their seeds and pass every check', () {
      expect([for (final a in Arenas.all) a.seed], [null, 44, 35, 6, 14, 1]);
      for (final a in Arenas.all) {
        expect(ArenaChecks.problems(a), isEmpty, reason: a.id);
      }
    });

    test('nothing may cut through a fan\'s drawing: a ledge, a wall or a spring (the ledge it stands on or hangs from is fine)', () {
      Arena withFan(Fan fan, {List<Ledge> ledges = const [], List<Barrier> walls = const [], List<Spring> springs = const []}) => Arena(
            id: 't',
            name: 'T',
            width: 2000,
            height: 1350,
            p1StartX: 600,
            p2StartX: 1400,
            backgroundColour: const Color(0xFF000000),
            floorColour: const Color(0xFF000000),
            layout: ArenaLayout(width: 2000, edgeMargin: 30, ceiling: 1230, fans: [fan], ledges: ledges, walls: walls, springs: springs),
          );
      const side = Fan(x: 40, blowsRight: true); // its guard: 115 +- 105 across, 25-235 up
      expect(ArenaChecks.fanOverlaps(withFan(side, ledges: const [Ledge(centreX: 120, width: 200, height: 130)])).single,
          contains('cuts through the fan'));
      expect(ArenaChecks.fanOverlaps(withFan(side, ledges: const [Ledge(centreX: 120, width: 200, height: 300)])), isEmpty); // above it
      expect(ArenaChecks.fanOverlaps(withFan(side, walls: const [Barrier(centreX: 150, width: 30, height: 220)])).single, contains('the wall'));
      expect(ArenaChecks.fanOverlaps(withFan(side, springs: const [Spring(centreX: 120)])), isEmpty); // under the round guard's edge, like The Desk
      expect(ArenaChecks.fanOverlaps(withFan(side, springs: const [Spring(centreX: 60)])).single, contains('spring')); // on its base
      const hanging = Fan(x: 1000, direction: FanDirection.down, height: 400, length: 400);
      expect(ArenaChecks.fanOverlaps(withFan(hanging, ledges: const [Ledge(centreX: 1000, width: 300, height: 400)])), isEmpty); // hangs from it
      expect(ArenaChecks.fanOverlaps(withFan(hanging, ledges: const [Ledge(centreX: 1000, width: 300, height: 360)])).single,
          contains('cuts through')); // just under it: through the guard
      for (final a in Arenas.all) {
        expect(ArenaChecks.fanOverlaps(a), isEmpty, reason: a.id);
      }
    });

    test('the Paper Temple: 8-11 ledges, its top row no higher than 620, and more sticks, bombs and darts', () {
      final t = ArenaTheme.temple;
      expect((t.ledgeCount, t.topRow), ((8, 11), 620));
      expect(t.itemWeights, {ItemKind.jetpack: 2.5, ItemKind.stick: 1.3, ItemKind.bomb: 1.3, ItemKind.darts: 1.3});
      var passed = 0;
      for (var seed = 0; seed < 20; seed++) {
        final a = ArenaGenerator.build(t, seed);
        expect(a.layout.ledges.length, lessThanOrEqualTo(11)); // the rows stop growing at 11
        if (!ArenaGenerator.passes(t, a, simulate: false)) continue;
        passed++;
        expect(a.layout.ledges.length, greaterThanOrEqualTo(8));
        expect(a.layout.ledges.map((l) => l.height).reduce(max), lessThanOrEqualTo(620));
      }
      expect(passed, greaterThan(3));
    });

    test('the layout rules catch a narrow ledge, small gaps and an unfair start', () {
      const bad = Arena(
        id: 'bad',
        name: 'Bad',
        width: 2000,
        height: 1350,
        p1StartX: 800,
        p2StartX: 1300,
        backgroundColour: Color(0xFF000000),
        floorColour: Color(0xFF000000),
        layout: ArenaLayout(
          width: 2000,
          edgeMargin: 30,
          ceiling: 1230,
          walls: [Barrier(centreX: 500, width: 30, height: 220)],
          pits: [Pit(centreX: 1000), Pit(centreX: 1700)],
          ledges: [
            Ledge(centreX: 160, width: 150, height: 130), // narrow, and 85 px from the left wall
            Ledge(centreX: 380, width: 200, height: 130), // 45 px from the one before
            Ledge(centreX: 1200, width: 200, height: 130),
          ],
        ),
      );
      final rules = ArenaChecks.layoutRules(bad).join(' | ');
      expect(rules, contains('only 150.0 wide'));
      expect(rules, contains('85.0 px gap between the left wall'));
      expect(rules, contains('45 px gap between the ledges'));
      expect(rules, contains('too close to the wall at 500.0')); // (the ledge at 380 ends 105 px from it)
      final fair = ArenaChecks.fairness(bad).join(' | ');
      expect(fair, contains('only 500.0 px apart'));
      expect(fair, contains('the nearest pit or sea is')); // 125 px from the left start, 225 from the right
    });

    test('every arena in the game passes the checks, The Desk included', () {
      expect(Arenas.all.map((a) => a.id), ['desk', 'dungeon', 'temple', 'ship', 'volcano', 'volcano2']);
      for (final a in Arenas.all) {
        expect(ArenaChecks.problems(a), isEmpty, reason: a.id);
      }
    });

    test('the checks catch a broken arena', () {
      const broken = Arena(
        id: 'broken',
        name: 'Broken',
        width: 1600,
        height: 1350,
        p1StartX: 500,
        p2StartX: 1100,
        backgroundColour: Color(0xFF000000),
        floorColour: Color(0xFF000000),
        layout: ArenaLayout(
          width: 1600,
          edgeMargin: 30,
          ceiling: 1230,
          barriers: [Barrier(centreX: 800, width: 24, height: 200)],
          pits: [Pit(centreX: 560)],
          ledges: [Ledge(centreX: 300, width: 200, height: 400)],
        ),
      );
      final problems = ArenaChecks.problems(broken);
      expect(problems.any((p) => p.contains('no way up')), isTrue); // a ledge far too high
      expect(problems.any((p) => p.contains('near the pit')), isTrue); // a pit right by a start
      expect(problems.any((p) => p.contains('too tall to jump')), isTrue); // a tall screen between the starts
    });
  });

  group('arena browser', () {
    test('Left/Right change the theme, Up/Down the seed (only seeds that pass); it counts how rounds end', () {
      final b = ArenaBrowser();
      final first = b.generate(0);
      expect(first.id, 'dungeon');
      final next = b.nextSeed();
      expect(next.seed, greaterThan(first.seed!));
      expect(b.previousSeed().seed, first.seed);
      expect(b.changeTheme(1).id, 'temple');
      expect(b.changeTheme(-2).id, 'volcano'); // wraps round
      expect(b.title, contains('Paper Volcano  seed '));
      final m = matchIn(b.arena!)..labStartMatch(GameMode.twoPlayer);
      m.labSetCpuLoop(true);
      for (var t = 0.0; t < 120 && b.rounds < 3; t += dt) {
        m.update(dt);
        b.update(m, dt);
      }
      expect(b.rounds, greaterThanOrEqualTo(3));
      expect(b.endings.values.fold(0, (a, c) => a + c), b.rounds);
      expect(b.statsLine, startsWith('rounds ${b.rounds}  average '));
    });

    test('Enter first plays 20 quick matches: fine, it is kept; otherwise a warning, and Enter again keeps it anyway', () {
      final b = ArenaBrowser()..changeTheme(1); // a Paper Temple
      expect(b.enter(), isNull);
      expect((b.checking, b.notice), (true, 'checking: 0/20 matches...'));
      expect(b.enter(), isNull); // (Enter while it checks does nothing)
      b.stepCheck(frames: 20 * PlaytestRun.framesPerMatchAtMost);
      expect(b.checking, isFalse);
      final check = playtest(b.arena!, matches: ArenaBrowser.checkMatches); // (the same matches)
      final problems = ArenaChecks.playProblems(check);
      if (problems.isEmpty) {
        expect((b.keptCount, b.takeKept()), (1, ArenaCode.of(b.arena!)));
        expect(b.notice, startsWith('check passed'));
        expect(b.takeKept(), isNull); // (printed once)
      } else {
        expect((b.keptCount, b.notice), (0, 'WARNING: ${problems.join(', ')}. Enter again keeps it anyway'));
        expect(b.enter(), ArenaCode.of(b.arena!));
        expect((b.keptCount, b.notice), (1, 'kept anyway'));
      }
      b.nextSeed();
      b.resetStats(); // (a new arena: the Test Lab does this when it shows one)
      expect((b.checking, b.notice), (false, ''));
      expect(b.enter(), isNull); // checks the new one afresh
      expect(b.checking, isTrue);
    });

    test('the play rules: each side wins 35-65% and rounds last 5-12 s on average', () {
      ArenaPlaytest stats(int left, int right, double seconds) => ArenaPlaytest()
        ..leftWins = left
        ..rightWins = right
        ..rounds = left + right
        ..fightTime = seconds * (left + right);
      expect(ArenaChecks.playProblems(stats(10, 10, 9)), isEmpty);
      expect(ArenaChecks.playProblems(stats(7, 13, 9)), isEmpty); // 35% is fine
      expect(ArenaChecks.playProblems(stats(6, 14, 9)), ['left/right wins 30/70% (want 35-65%)']);
      expect(ArenaChecks.playProblems(stats(10, 10, 13)), ['average round 13.0 s (want 5-12 s)']);
      expect(ArenaChecks.playProblems(stats(10, 10, 4)).single, contains('4.0 s'));
    });

    test('keep saves the arena as Dart code with the others (no repeats); clear forgets them', () {
      final store = MemoryScoreStore();
      final b = ArenaBrowser(store: store)..generate(0);
      final code = b.keep()!;
      expect(code, startsWith("Arena(\n  id: 'dungeon',\n  name: 'Paper Dungeon',"));
      b.keep(); // the same one again
      b.nextSeed();
      b.keep();
      expect((b.kept.length, b.keptCount), (2, 2));
      expect(ArenaBrowser(store: store).kept.length, 2); // still there next time
      expect(b.keptCode, contains("id: 'dungeon'"));
      b.clearKept();
      expect((b.kept.length, b.keptCount), (0, 0));
    });
  });

  group('Test Lab', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('"Arena browser" plays CPU vs CPU in a generated arena; the keys browse; Esc closes back to the arena before', () {
      final m = matchIn(Arena.desk);
      final lab = TestLab(m, enabled: true, store: MemoryScoreStore());
      lab.selected = lab.lines.indexWhere((l) => l.title == 'Arena browser');
      lab.handleKey(LogicalKeyboardKey.backquote);
      lab.handleKey(LogicalKeyboardKey.enter);
      expect((lab.browserOpen, lab.open), (true, false));
      expect((m.arena!.id, m.cpuVsCpu, m.cpuLoop), ('dungeon', true, true));
      final seed = m.arena!.seed!;
      lab.handleKey(LogicalKeyboardKey.arrowUp);
      expect(m.arena!.seed, greaterThan(seed));
      lab.handleKey(LogicalKeyboardKey.arrowRight);
      expect(m.arena!.id, 'temple');
      lab.handleKey(LogicalKeyboardKey.keyF); // anything else does nothing (and doesn't reach the game)
      expect(lab.handleKey(LogicalKeyboardKey.enter), isTrue); // keep: first the quick check...
      expect((lab.browser.checking, lab.browser.keptCount), (true, 0));
      for (var i = 0; i < 2000 && lab.browser.checking; i++) {
        lab.update(dt); // (a bit more of it every frame)
      }
      expect(lab.browser.checking, isFalse);
      if (lab.browser.keptCount == 0) {
        expect(lab.browser.notice, startsWith('WARNING'));
        lab.handleKey(LogicalKeyboardKey.enter); // ...keep it anyway
      }
      expect(lab.browser.keptCount, 1);
      lab.handleKey(LogicalKeyboardKey.escape);
      expect((lab.browserOpen, m.arena, m.cpuVsCpu, m.phase), (false, Arena.desk, false, MatchPhase.title));
      expect(lab.lines.map((l) => l.title), containsAll(['Arena browser', 'Copy kept arenas', 'Clear kept arenas']));
    });
  });
}
