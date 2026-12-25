import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/test_lab.dart';

// The 12 original arenas are retired from play: the game only ever picks the country arenas. They stay in
// Arenas.all for the tests, the arena builder and the Test Lab (marked "(retired)").

const dt = 1 / 60;

const retiredIds = {'desk', 'dungeon', 'temple', 'ship', 'volcano', 'volcano2', 'test001', 'treehouse', 'mall', 'harbour', 'jadesteps', 'keep'};

Fighter make(bool right) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: right,
    startPosition: Vector2(0, Arena.desk.floorY),
    arena: Arena.desk.layout);

/// A match with the game's own arena loop (its default list, as the game uses it).
MatchController gameMatch({int seed = 1, int fighters = 2}) {
  final fs = [for (var i = 0; i < fighters; i++) make(i.isEven)];
  return MatchController(fs[0], fs[1],
      more: fs.sublist(2),
      random: Random(seed),
      cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 1)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 2)))
    ..useArenas();
}

/// End the round in progress (P1 wins it) and wait for the next one to start (if the match goes on).
void nextRound(MatchController m) {
  final rounds = m.roundsStarted;
  m.labEndRound(1);
  for (var t = 0.0; t < 3 && m.roundsStarted == rounds && m.phase != MatchPhase.matchOver; t += dt) {
    m.update(dt);
  }
}

/// The playable (country) arenas so far: 50, plus five per batch of Tasks 13.1-13.10.
const playableCount = 100;

void main() {
  test('12 retired arenas, still in Arenas.all; the $playableCount playable ones are the rest, in the same order', () {
    expect(Arenas.retired, retiredIds);
    expect(Arenas.all.map((a) => a.id), containsAll(retiredIds));
    expect(Arenas.all.length, playableCount + 12);
    expect(Arenas.playable.length, playableCount);
    expect(Arenas.playable, [for (final a in Arenas.all) if (!retiredIds.contains(a.id)) a]);
    expect(Arenas.playable.first.id, 'heronkeep');
    expect(Arenas.byId('no such arena'), Arenas.playable.first); // (an unknown id: the first playable arena, not The Desk)
    expect(Arenas.byId('desk'), Arena.desk); // (the old ones are still there by id)
  });

  test('the game\'s arena loop is the playable list', () {
    expect(gameMatch().arenas, Arenas.playable);
  });

  test('2 PLAYERS: 120 rounds (and their random first arenas) never in a retired arena', () {
    for (final seed in [1, 2, 3]) {
      final m = gameMatch(seed: seed)..start(GameMode.twoPlayer);
      for (var i = 0; i < 120; i++) {
        expect(retiredIds, isNot(contains(m.arena!.id)), reason: 'seed $seed, round ${i + 1}');
        nextRound(m);
        if (m.phase == MatchPhase.matchOver) m.restart();
      }
    }
    final firsts = {for (var seed = 0; seed < 200; seed++) (gameMatch(seed: seed)..start(GameMode.twoPlayer)).arena!.id};
    expect(firsts.intersection(retiredIds), isEmpty);
  });

  test('Survival: opponents 1-60 never in a retired arena (and the runs\' random starts neither)', () {
    for (final seed in [1, 2, 3]) {
      final m = gameMatch(seed: seed)..start(GameMode.survival);
      for (var opponent = 1; opponent <= 60; opponent++) {
        expect(retiredIds, isNot(contains(m.arena!.id)), reason: 'seed $seed, opponent $opponent');
        expect(m.arenaLine, m.arena!.name); // (just the name: no place in the run)
        nextRound(m);
      }
    }
  });

  test('the demo: 60 matches never in a retired arena', () {
    final m = gameMatch(seed: 5)..startDemo();
    final seen = <String>{};
    for (var frames = 0; m.demoMatchesPlayed < 60; frames++) {
      expect(frames, lessThan(60 * 300 * 60), reason: 'demo matches should keep ending');
      m.update(dt); // (the demo plays itself: CPU against CPU)
      seen.add(m.arena!.id);
    }
    expect(seen.intersection(retiredIds), isEmpty);
    expect(seen.length, greaterThanOrEqualTo(playableCount)); // (one after another through the playable ones)
  });

  test('4 PLAYERS: 60 rounds with 3 and 4 fighters never in a retired arena', () {
    for (final count in [3, 4]) {
      final m = gameMatch(seed: count, fighters: 4);
      m.startParty(m.fighters.take(count).toList());
      final fs = m.fighters.toList();
      var rounds = 0;
      var last = m.phase;
      for (var frames = 0; rounds < 60; frames++) {
        expect(frames, lessThan(60 * 60 * 60), reason: 'stuck');
        if (m.phase == MatchPhase.fighting) m.roundTimeLeft = min(m.roundTimeLeft, 0.3);
        m.update(dt);
        if (m.phase == MatchPhase.countdown && last != MatchPhase.countdown) {
          rounds++;
          expect(retiredIds, isNot(contains(m.arena!.id)), reason: '$count fighters, round $rounds');
        }
        if (m.phase == MatchPhase.matchOver) {
          m.leave();
          m.startParty(fs);
        }
        last = m.phase;
      }
    }
  });

  test('the Test Lab lists all ${playableCount + 12} (the retired ones marked) and can still pin a retired one; Normal rotates the playable ones', () {
    final m = gameMatch();
    final lab = TestLab(m, enabled: true);
    final line = lab.lines.firstWhere((l) => l.title == 'Arena');
    expect(line.values.length, 1 + playableCount + 12);
    expect(line.values[1 + Arenas.all.indexOf(Arena.desk)], 'The Desk (retired)');
    expect(line.values[1 + Arenas.all.indexOf(Arenas.byId('heronkeep'))], 'White Heron Keep');
    expect(line.values.where((v) => v.endsWith(' (retired)')), hasLength(12));
    line.run(1 + Arenas.all.indexOf(Arenas.byId('volcano2'))); // Paper Volcano II (retired)
    expect((m.pinnedArena?.id, m.arena?.id), ('volcano2', 'volcano2'));
    m.start(GameMode.twoPlayer);
    expect(m.arena?.id, 'volcano2'); // (pinned: every round there)
    line.run(0); // Normal (rotating)
    m.start(GameMode.twoPlayer);
    expect(retiredIds, isNot(contains(m.arena!.id)));
  });

  testWithGame<FighterGame>('in the game: the loop is the playable arenas, and no round of a 2 PLAYERS match is in a retired one', () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})), (game) async {
    await game.ready();
    expect(game.match.arenas, unorderedEquals(Arenas.playable)); // (shuffled each time the page opens)
    game.match.labStartMatch(GameMode.twoPlayer);
    for (var i = 0; i < 10; i++) {
      game.update(dt);
      expect(retiredIds, isNot(contains(game.arena.id)));
      nextRound(game.match);
      if (game.match.phase == MatchPhase.matchOver) game.match.restart();
    }
  });

  test('Arenas.shuffled: for 1000 seeds, every playable arena once, no retired one, and no two of a country side by side (last and first too)', () {
    final playable = Arenas.playable;
    final orders = <String>{};
    for (var seed = 0; seed < 1000; seed++) {
      final order = Arenas.shuffled(Random(seed));
      expect(order, unorderedEquals(playable), reason: 'seed $seed');
      expect(order.length, playable.length);
      expect(order.map((a) => a.id).where(retiredIds.contains), isEmpty, reason: 'seed $seed');
      for (var i = 0; i < order.length; i++) {
        final a = order[i], b = order[(i + 1) % order.length];
        expect(a.themeId, isNot(b.themeId), reason: 'seed $seed: ${a.id} then ${b.id}');
      }
      orders.add(order.map((a) => a.id).join(','));
    }
    expect(Arenas.shuffled(Random(1)).map((a) => a.id), isNot(orderedEquals(Arenas.shuffled(Random(2)).map((a) => a.id)))); // two seeds, two orders
    expect(orders.length, greaterThan(990)); // (practically every seed its own order)
    expect(playable.length, 100);
    expect(Arenas.playable.map((a) => a.id), playable.map((a) => a.id)); // (the fixed order is untouched)
  });
}
