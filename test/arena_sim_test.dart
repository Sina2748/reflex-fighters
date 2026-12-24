import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';
import 'package:reflex_fighters/game/arenas.dart';

import 'arena_sim.dart';

// The arena simulations (see arena_sim.dart): the retired arenas' short smoke runs, and the first quarter of the
// playable arenas' full runs (the other quarters are in arena_sim_shard_*_test.dart, so they run side by side).

/// Demo matches in each retired arena's smoke run.
const int smokeMatches = 4;

void main() {
  for (final arena in Arenas.all.where((a) => Arenas.retired.contains(a.id))) {
    test('${arena.name} (retired): a short smoke run of $smokeMatches demo matches ends without trouble', () {
      final stats = playtest(arena, matches: smokeMatches);
      // ignore: avoid_print
      print('arena smoke ${arena.id}: ${stats.summary}');
      expect(stats.matches, smokeMatches);
      expect(stats.rounds, greaterThanOrEqualTo(smokeMatches * 2));
    });
  }
  playableSimTests(0);
}
