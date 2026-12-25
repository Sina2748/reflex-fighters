import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';

import 'support/arena_sim.dart';

// Quarter 1 of the arena simulations (see support/arena_sim.dart).
void main() {
  simTests(0);
  test('the four simulation files together run every simulated arena exactly once', () {
    final all = [for (var s = 0; s < simShards; s++) ...shardArenas(s).map((a) => a.id)];
    expect(all.toSet(), hasLength(all.length)); // (each once)
    expect(all.toSet(), simulated.map((a) => a.id).toSet());
    expect(simulated.map((a) => a.id).toSet(), Arenas.playable.map((a) => a.id).toSet());
  });
}
