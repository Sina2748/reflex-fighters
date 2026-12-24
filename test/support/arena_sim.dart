import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';

import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';

// Shared by arena_sim_1_test.dart to arena_sim_4_test.dart (four files, so they run side by side on different cores).
// How every arena the game plays performs: 40 demo matches each, three times over (CPU vs CPU at the demo's level, all
// hazards on). An arena must give rounds of a good length, almost no time-outs, and no hazard or item that ends most
// rounds. The 12 retired arenas are never played, so they aren't simulated (they keep their layout checks).

/// The ways of losing that must not take over an arena. (A punch is the normal way to win a round, so it isn't limited.
/// The stick is, since it lasts 2 swings: an arena where it still ends over 40% of rounds drops fewer sticks.)
const limited = ['pit', 'sea', 'lava', 'fire', 'mine', 'grenade', 'dart', 'saw', 'airStrike', 'stick'];

/// [ArenaChecks.winMatches] demo matches in [arena], three times over (three dice): one run's averages swing by a second
/// or 10% of the wins with any change to the CPU or the dice (Task 9.0), so the limits hold for the three pooled.
ArenaPlaytest pooled(Arena arena) {
  final s = ArenaPlaytest();
  for (final dice in [7, 11, 13]) {
    final r = playtest(arena, matches: ArenaChecks.winMatches, dice: dice);
    s
      ..matches += r.matches
      ..rounds += r.rounds
      ..timeOuts += r.timeOuts
      ..airKos += r.airKos
      ..leftWins += r.leftWins
      ..rightWins += r.rightWins
      ..fightTime += r.fightTime
      ..leftStation += r.leftStation
      ..rightStation += r.rightStation;
    for (final e in r.endings.entries) {
      s.endings[e.key] = (s.endings[e.key] ?? 0) + e.value;
    }
  }
  return s;
}

/// How many test files share the playable arenas' simulations (they run side by side, one per core).
const int simShards = 4;

/// The arenas simulated: every checked one ([Arenas.checked]) but the retired ones (in short: the playable ones).
List<Arena> get simulated => [for (final a in Arenas.checked) if (!Arenas.retired.contains(a.id)) a];

/// Shard [shard]'s arenas (0 to [simShards] - 1): every fourth one of [simulated].
List<Arena> shardArenas(int shard) => [for (var i = shard; i < simulated.length; i += simShards) simulated[i]];

/// The full simulation test for every arena in shard [shard].
void simTests(int shard) {
  for (final arena in shardArenas(shard)) {
    test('${arena.name}: 40 demo matches, three times over: rounds of 5-${ArenaChecks.longestRound.round()} s on average, under 5% time-outs, no hazard or item over 40%, each side winning 35-65%', () {
      final stats = pooled(arena);
      // ignore: avoid_print
      print('arena sim ${arena.id}: ${stats.summary}${stats.leftStation + stats.rightStation > 0 ? '; station entries left/right ${stats.leftStation}/${stats.rightStation}' : ''}');
      expect(stats.matches, 3 * ArenaChecks.winMatches);
      final (left, _) = stats.winSplit;
      expect(left, inInclusiveRange(ArenaChecks.winLow, ArenaChecks.winHigh), reason: 'the left side wins ${(100 * left).round()}%');
      expect(stats.averageRound, inInclusiveRange(ArenaChecks.shortestRound, ArenaChecks.longestRound));
      expect(stats.timeOuts / stats.rounds, lessThan(0.05));
      for (final way in limited) {
        expect(stats.share(way), lessThanOrEqualTo(0.40), reason: '$way ends ${(100 * stats.share(way)).round()}% of rounds');
      }
    });
  }
}
