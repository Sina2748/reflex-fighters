import 'dart:math';
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
// Task 6.5 (5): the CPU doesn't repeat itself or mirror the other fighter.

const dt = 1 / 60;

/// What the CPU is thinking when a move is an emergency (it may repeat then: see CpuBrain._noRepeats).
const emergencies = {'dodge missile', 'flee grenade', 'punch robot', 'jump dart'};
/// The move [f] started this frame (it was [was], in the air if [wasAir]), as CpuBrain names them, or null.
String? moveOf(Fighter f, FighterState was, bool wasAir) {
  final dir = f.input.left ? 'L' : (f.input.right ? 'R' : '-');
  if (f.state == was) return null;
  return switch (f.state) {
    FighterState.jumping when !wasAir && (f.verticalSpeed + Fighter.jumpSpeed).abs() < 60 => 'jump$dir',
    FighterState.dashing => 'dash',
    FighterState.attacking => 'attack',
    FighterState.throwing => 'throw',
    FighterState.blocking => 'block',
    _ => null,
  };
}
void main() {
  test('60 s of CPU vs CPU on 5 arenas (3 seeds each): no move more than 3 times in a row, both starting the same move within 0.05 s under 10%', () {
    var moves = 0, mirrored = 0, worstStreak = 0;
    final kinds = <String, int>{};
    for (final arena in Arenas.checked.take(5)) {
      for (final seed in [7, 11, 13]) {
        Fighter mk(bool r) => Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: r, startPosition: Vector2(0, arena.floorY), arena: arena.layout);
        final m = MatchController(mk(true), mk(false), random: Random(seed), cpu: CpuBrain(CpuLevel.demo, random: Random(seed + 1)), p1Cpu: CpuBrain(CpuLevel.demo, random: Random(seed + 2)));
        m.setArena(arena);
        m.startDemo();
        final hist = {m.p1: <String>[], m.p2: <String>[]};
        final urgent = {m.p1: <bool>[], m.p2: <bool>[]}; // (a dodge or a flight from danger: never held back, see CpuBrain._noRepeats)
        final brains = {m.p1: m.p1Cpu, m.p2: m.cpu};
        final starts = {m.p1: <(double, String)>[], m.p2: <(double, String)>[]};
        var t = 0.0;
        for (var i = 0; i < 60 * 60; i++) {
          final was = {m.p1: (m.p1.state, m.p1.isAirborne), m.p2: (m.p2.state, m.p2.isAirborne)};
          m.update(dt);
          t += dt;
          for (final f in [m.p1, m.p2]) {
            final mv = moveOf(f, was[f]!.$1, was[f]!.$2);
            if (mv != null) {
              hist[f]!.add(mv);
              urgent[f]!.add(emergencies.contains(brains[f]!.thought));
              starts[f]!.add((t, mv));
            }
          }
        }
        for (final f in [m.p1, m.p2]) {
          var cur = 0;
          String? last;
          for (var j = 0; j < hist[f]!.length; j++) {
            final x = hist[f]![j];
            cur = x == last ? cur + 1 : 1;
            last = x;
            if (!urgent[f]![j]) worstStreak = max(worstStreak, cur); // (an emergency move may repeat)
          }
        }
        String k(String s) => s.startsWith('jump') ? 'jump' : s;
        for (final (t1, mv) in starts[m.p1]!) {
          moves++;
          if (starts[m.p2]!.any((e) => k(e.$2) == k(mv) && (e.$1 - t1).abs() <= 0.05)) {
            mirrored++;
            kinds[k(mv)] = (kinds[k(mv)] ?? 0) + 1;
          }
        }
      }
    }
    // ignore: avoid_print
    print('CPU variety: $moves moves (p1), mirrored ${(100 * mirrored / moves).toStringAsFixed(1)}% $kinds, longest same-move streak $worstStreak');
    expect(worstStreak, lessThanOrEqualTo(CpuBrain.maxRepeats));
    expect(mirrored / moves, lessThan(0.10));
  });
}
