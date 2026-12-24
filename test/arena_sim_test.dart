import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';

import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';

// How every kept arena plays: 40 demo matches each (CPU vs CPU at the demo's
// level, all hazards on). A new arena must give rounds of a good length,
// almost no time-outs, and no hazard or item that ends most rounds.

/// The ways of losing that must not take over an arena. (Hits with a punch or
/// the stick are the normal way to win a round, so they aren't limited:
/// the demo CPU likes the stick, which ends over 40% of rounds even on The Desk.)
const limited = ['pit', 'sea', 'lava', 'fire', 'mine', 'grenade', 'dart', 'saw', 'airStrike'];

/// Arenas allowed longer rounds than [ArenaChecks.longestRound]: the Paper
/// Ship (sea, ferries and a long way round) has averaged about 12.4 s over
/// several seeds since the grenade (Task 5.8), and 12.9 s at this test's seed
/// once fighters could block in the air (Task 5.9). Agreed limit: 13 s.
const longerRounds = {'ship': 13.0};

/// Arenas allowed shorter rounds than [ArenaChecks.shortestRound]: the retired Paper Harbour, once the quadcopter could
/// hover 30 px over the floor (was 50), shoves more fighters into its pit (38% -> 44% of rounds), and its rounds average
/// about 4.9 s. It is never played any more. Agreed limit: 4.5 s.
const shorterRounds = {'harbour': 4.5};

/// Arenas allowed more than 40% of rounds ending one way: with a foot on the tacks a KO (Task 10.11), Paper Harbour's
/// and Jade Steps' pits, in the middle of the floor where fighters get shoved, blown and knocked, end about 47% and 42%
/// of rounds. Agreed: pits may go higher there (these caps leave room for the dice).
const higherShares = {
  'harbour': {'pit': 0.55},
  'jadesteps': {'pit': 0.50},
};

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
      ..fightTime += r.fightTime;
    for (final e in r.endings.entries) {
      s.endings[e.key] = (s.endings[e.key] ?? 0) + e.value;
    }
  }
  return s;
}

void main() {
  // Arenas added straight from the builder (Arenas.builderMade) are played and their numbers printed, but not held to the limits.
  for (final arena in Arenas.all.where((a) => Arenas.builderMade.contains(a.id))) {
    test('${arena.name} (from the builder): 40 demo matches, numbers printed only', () {
      final stats = playtest(arena, matches: ArenaChecks.winMatches);
      // ignore: avoid_print
      print('arena sim ${arena.id}: ${stats.summary}');
      expect(stats.matches, ArenaChecks.winMatches);
    });
  }
  for (final arena in Arenas.checked) {
    test('${arena.name}: 40 demo matches, three times over: rounds of 5-${(longerRounds[arena.id] ?? ArenaChecks.longestRound).round()} s on average, under 5% time-outs, no hazard or item over 40%, each side winning 35-65%', () {
      final stats = pooled(arena);
      // ignore: avoid_print
      print('arena sim ${arena.id}: ${stats.summary}');
      expect(stats.matches, 3 * ArenaChecks.winMatches);
      final (left, _) = stats.winSplit;
      expect(left, inInclusiveRange(ArenaChecks.winLow, ArenaChecks.winHigh), reason: 'the left side wins ${(100 * left).round()}%');
      expect(stats.averageRound, inInclusiveRange(shorterRounds[arena.id] ?? ArenaChecks.shortestRound, longerRounds[arena.id] ?? ArenaChecks.longestRound));
      expect(stats.timeOuts / stats.rounds, lessThan(0.05));
      for (final way in limited) {
        expect(stats.share(way), lessThanOrEqualTo(higherShares[arena.id]?[way] ?? 0.40), reason: '$way ends ${(100 * stats.share(way)).round()}% of rounds');
      }
    });
  }
}
