import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';

import 'materials_test.dart' show everyPiece;

// Task 6.1: CPU vs CPU in an arena with every new piece: the CPU breaks paper
// and brick, goes round cement, climbs the tree, stays off the spike wall.
void main() {
  test('every new piece in one arena: 30 demo matches play out (rounds 5-12 s, few time-outs, spikes rare)', () {
    final a = everyPiece();
    final stats = playtest(a, matches: 30);
    // ignore: avoid_print
    print('arena sim pieces61: ${stats.summary}');
    expect(stats.averageRound, inInclusiveRange(ArenaChecks.shortestRound, ArenaChecks.longestRound));
    expect(stats.timeOuts / stats.rounds, lessThan(0.05));
    expect(stats.share('spikes'), lessThanOrEqualTo(0.15));
  });
}
