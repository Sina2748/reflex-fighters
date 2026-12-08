import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_browser.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_gen.dart';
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
          [(2000.0, 1350.0), (1800.0, 1800.0), (2800.0, 1100.0), (2400.0, 1350.0)]);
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

    test('every layout is mirrored left to right', () {
      for (final t in ArenaThemes.generated) {
        for (var seed = 0; seed < 10; seed++) {
          final a = ArenaGenerator.build(t, seed), l = a.layout, w = a.width;
          bool mirrored(Iterable<(double, double, double)> all) =>
              all.every((x) => all.any((y) => (y.$1 - (w - x.$1)).abs() < 1e-6 && y.$2 == x.$2 && y.$3 == x.$3));
          expect(mirrored([for (final x in l.ledges) (x.centreX, x.width, x.height)]), isTrue, reason: '${t.id} $seed ledges');
          expect(mirrored([for (final x in l.walls) (x.centreX, x.width, x.height)]), isTrue, reason: '${t.id} $seed walls');
          expect(mirrored([for (final x in l.pits) (x.centreX, x.width, 0)]), isTrue, reason: '${t.id} $seed pits');
          expect(a.p1StartX + a.p2StartX, closeTo(w, 1e-6));
        }
      }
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

    test('the kept arenas are exactly what the generator makes from their seeds', () {
      for (final a in Arenas.all.where((a) => a.seed != null)) {
        final theme = ArenaThemes.generated.firstWhere((t) => t.id == a.id);
        expect(ArenaCode.of(a), ArenaCode.of(ArenaGenerator.build(theme, a.seed!)), reason: a.id);
      }
    });

    test('every arena in the game passes the checks, The Desk included', () {
      expect(Arenas.all.map((a) => a.id), ['desk', 'dungeon', 'temple', 'ship', 'volcano']);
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
      expect(lab.handleKey(LogicalKeyboardKey.enter), isTrue); // keep
      expect(lab.browser.keptCount, 1);
      lab.handleKey(LogicalKeyboardKey.escape);
      expect((lab.browserOpen, m.arena, m.cpuVsCpu, m.phase), (false, Arena.desk, false, MatchPhase.title));
      expect(lab.lines.map((l) => l.title), containsAll(['Arena browser', 'Copy kept arenas', 'Clear kept arenas']));
    });
  });
}
