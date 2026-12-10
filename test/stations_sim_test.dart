import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';
import 'package:reflex_fighters/game/arenas.dart';

// Task 6.2: the builder's 20-match quick check on an arena with one of each
// station. The rounds stay a good length, and no station takes over (the
// task asks to report any over 30% of KOs; this test fails over 40%, like the arena sims).

/// A test arena: the floor, a ledge, and one of each station (the launcher up on the ledge).
Arena stationsArena() => Arena.fromPieces(id: 'stations', name: 'Stations', width: 2400, height: 1350, pieces: [
      Piece(Pieces.p1, {'x': 700.0, 'height': 0.0}),
      Piece(Pieces.p2, {'x': 1700.0, 'height': 0.0}),
      Piece(Pieces.missile, {'x': 450.0, 'height': 0.0}),
      Piece(Pieces.robot, {'x': 1950.0, 'height': 0.0}),
      Piece(Pieces.ledge, {'x': 1200.0, 'height': 150.0, 'width': 320.0}),
      Piece(Pieces.launcher, {'x': 1200.0, 'height': 150.0}),
    ]);

void main() {
  test('20 matches on an arena with one of each station: rounds of 5-12 s, under 10% time-outs, no station over 40% of KOs', () {
    final run = PlaytestRun(stationsArena(), matches: 20);
    while (!run.done) {
      run.step(6000);
    }
    final s = run.stats;
    // ignore: avoid_print
    print('stations quick check: ${s.summary}');
    expect(s.matches, 20);
    expect(s.averageRound, inInclusiveRange(5, 12));
    expect(s.timeOuts / s.rounds, lessThan(0.10));
    for (final way in ['missile', 'robot', 'grenade']) {
      expect(s.share(way), lessThanOrEqualTo(0.40), reason: '$way ends ${(100 * s.share(way)).round()}% of rounds');
    }
  });
}
