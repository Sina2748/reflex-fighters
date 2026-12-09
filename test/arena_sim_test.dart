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
const limited = ['pit', 'sea', 'lava', 'fire', 'mine', 'bomb', 'dart'];

void main() {
  for (final arena in Arenas.all) {
    test('${arena.name}: 40 demo matches: rounds of 5-12 s on average, under 5% time-outs, no hazard or item over 40%, each side winning 35-65%', () {
      final stats = playtest(arena, matches: ArenaChecks.winMatches);
      // ignore: avoid_print
      print('arena sim ${arena.id}: ${stats.summary}');
      expect(stats.matches, ArenaChecks.winMatches);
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
