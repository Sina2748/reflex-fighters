import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';

// Task 6.3: CPU vs CPU in an arena with raised walls: a cement wall on a
// cement floor block, a paper wall on a paper block, a brick wall on a
// ledge and a spike wall on a ledge (both high enough to walk under).
Arena raisedWalls() => Arena.fromPieces(id: 'raised63', name: 'Raised walls', width: 2400, height: 1350, pieces: [
      Piece(Pieces.floor, {'x': 700.0, 'height': 150.0, 'material': 'cement'}),
      Piece(Pieces.wall, {'x': 760.0, 'base': 150.0, 'material': 'cement'}),
      Piece(Pieces.floor, {'x': 1200.0, 'height': 150.0, 'material': 'paper'}),
      Piece(Pieces.wall, {'x': 1200.0, 'base': 150.0, 'material': 'paper'}),
      Piece(Pieces.ledge, {'x': 1700.0, 'height': 150.0, 'width': 320.0}),
      Piece(Pieces.wall, {'x': 1640.0, 'base': 150.0, 'material': 'brick'}),
      Piece(Pieces.ledge, {'x': 1700.0, 'height': 450.0, 'width': 240.0}),
      Piece(Pieces.spikes, {'x': 1700.0, 'base': 450.0}),
      Piece(Pieces.p1, {'x': 400.0, 'height': 0.0}),
      Piece(Pieces.p2, {'x': 2000.0, 'height': 0.0}),
    ]);

void main() {
  test('raised walls in one arena: 30 demo matches play out (rounds 5-12 s, few time-outs, spikes rare)', () {
    final stats = playtest(raisedWalls(), matches: 30);
    // ignore: avoid_print
    print('arena sim raised63: ${stats.summary}');
    expect(stats.averageRound, inInclusiveRange(ArenaChecks.shortestRound, ArenaChecks.longestRound));
    expect(stats.timeOuts / stats.rounds, lessThan(0.05));
    expect(stats.share('spikes'), lessThanOrEqualTo(0.15));
  });
}
