import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/stations.dart';

// Blocking faces what's coming (a dart from behind, a quadcopter), for humans and the CPU; the CPU throws darts point-blank.

const dt = 1 / 60;
const floor = 1230.0;

Fighter make(ArenaLayout l, double x, {bool right = true}) =>
    Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: l);

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    m.update(dt);
  }
}

/// A match in [a] (starts from its P1 / P2 pieces), skipped to "FIGHT!", nothing dropping.
MatchController start(Arena a, GameMode mode, {CpuBrain? cpu}) {
  final m = MatchController(make(a.layout, a.p1StartX), make(a.layout, a.p2StartX, right: false), cpu: cpu, random: Random(1))
    ..setArena(a)
    ..start(mode);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

Arena arena(List<Piece> pieces, {required double p1, required double p2}) => Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
      ...pieces,
      Piece(Pieces.p1, {'x': p1, 'height': 0.0}),
      Piece(Pieces.p2, {'x': p2, 'height': 0.0}),
    ]);

void main() {
  test('a human holding block, a dart coming from behind: they turn, block it, and turn back afterwards', () {
    final m = start(arena(const [], p1: 1000, p2: 1400), GameMode.twoPlayer);
    expect(m.p1.facingRight, isTrue); // (facing the other fighter, on the right)
    // A dart from the left (behind), as if thrown by the other fighter from over there.
    final x = m.p2.position.x;
    m.p2
      ..position.x = 600
      ..facingRight = true;
    final dart = Dart.thrownBy(m.p2);
    m.p2
      ..position.x = x
      ..facingRight = false;
    m.darts.add(dart);
    var blocks = 0;
    m.onBlock = (_) => blocks++;
    var turned = false;
    run(m, 1.2, each: () {
      m.p1.input.block = true;
      if (!dart.done && dart.goingRight) turned |= !m.p1.facingRight;
    });
    expect((turned, blocks, m.p1.koCause), (true, 1, null));
    m.p1.input.block = false;
    run(m, 0.2);
    expect(m.p1.facingRight, isTrue); // back to the opponent once the block ends
  });

  test('with nothing coming, a blocking fighter faces the opponent as before', () {
    final m = start(arena(const [], p1: 1000, p2: 1400), GameMode.twoPlayer);
    run(m, 0.5, each: () => m.p1.input.block = true);
    expect((m.p1.isBlocking, m.p1.facingRight), (true, true));
  });

  test('the CPU blocking, the player on its left and the player\'s robot shooting from its right: it blocks at least 70% of 20 darts', () {
    var blocked = 0;
    const tries = 20;
    for (var seed = 0; seed < tries; seed++) {
      final level = CpuLevel.forOpponent(3);
      final m = start(arena([Piece(Pieces.quadcopter, {'x': 600.0, 'height': 0.0})], p1: 600, p2: 1100), GameMode.survival,
          cpu: CpuBrain(level, random: Random(seed)));
      run(m, 0.25, each: () => m.p1.input.down = true); // the player gets in...
      m.p1.input.down = false;
      final s = m.stations.stateOf(m.p1)!;
      final r = s.drone!
        ..x = m.p2.position.x + 250 // ...and the quadcopter is just on the CPU's other side, facing it
        ..facingRight = false;
      expect(m.p2.facingRight, isFalse, reason: 'it faces the player, on its left');
      var blocks = 0;
      m.onBlock = (_) => blocks++;
      m.p1.input.attackPressed = true; // one dart from the right
      run(m, dt);
      expect(m.darts.where((d) => d.drone == r), isNotEmpty);
      run(m, 1.5);
      if (blocks > 0 && m.p2.koCause == null) blocked++;
    }
    // ignore: avoid_print
    print('blocked $blocked of $tries quadcopter darts from behind');
    expect(blocked, greaterThanOrEqualTo(14));
  });

  test('the CPU with darts throws them at a player 60 px away (no minimum distance)', () {
    final level = CpuLevel.forOpponent(3);
    final m = start(arena(const [], p1: 1000, p2: 1000 + Fighter.bodyWidth + 60), GameMode.survival, cpu: CpuBrain(level, random: Random(2)));
    m.p2.pickUpDarts();
    final before = m.p2.dartsLeft;
    var thrown = 0;
    run(m, 3, each: () {
      if (m.p2.dartsLeft < before) thrown = before - m.p2.dartsLeft;
    });
    expect(thrown, greaterThan(0));
    expect((m.p2.position.x - m.p1.position.x).abs(), lessThan(Fighter.bodyWidth + 120)); // (it didn't back off to throw)
    expect(Stations.useTime, 20); // (Task 8.5: 20 s inside)
  });
}
