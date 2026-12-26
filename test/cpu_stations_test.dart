import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/stations.dart';

// The CPU (at Survival opponent 3's level) against a player's station
// missile and quadcopter: it dodges missiles, blocks quadcopter darts and punches quadcopters that come low.

const dt = 1 / 60;
const floor = 1230.0;
const tries = 20;
final level3 = CpuLevel.forOpponent(3);

/// A Survival match: the player (p1) inside a [kind] station at x 600, the CPU (p2) at [cpuX]; nothing drops.
(MatchController, StationState) setUp(PieceKind kind, double cpuX, int seed, {double cpuHeight = 0}) {
  final a = Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
    Piece(kind, {'x': 600.0, 'height': 0.0}),
    Piece(Pieces.p1, {'x': 600.0, 'height': 0.0}),
    Piece(Pieces.p2, {'x': cpuX, 'height': cpuHeight}),
    if (cpuHeight > 0) Piece(Pieces.ledge, {'x': cpuX, 'height': cpuHeight, 'width': 320.0}),
  ]);
  Fighter make(double x, bool right) =>
      Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: a.layout);
  final m = MatchController(make(600, true), make(cpuX, false), cpu: CpuBrain(level3, random: Random(seed)), levelFor: (_) => level3, random: Random(seed))
    ..setArena(a)
    ..start(GameMode.survival);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  run(m, 0.25, each: () => m.p1.input.down = true); // in
  m.p1.input.down = false;
  run(m, dt);
  final s = m.stations.stateOf(m.p1)!;
  return (m, s);
}

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    m.update(dt);
  }
}

void main() {
  for (final onLedge in [false, true]) {
    test('a missile flown straight at the CPU from 600 px${onLedge ? ' (it on a ledge)' : ''}: it survives at least 70% of 20 tries (it never blocks one)', () {
      var survived = 0;
      for (var seed = 0; seed < tries; seed++) {
        final (m, s) = setUp(Pieces.missile, 1200, seed, cpuHeight: onLedge ? 150 : 0);
        m.p1.input.attackPressed = true;
        run(m, dt);
        s.missile!.y = m.p2.body.center.dy; // straight at its chest
        var blocked = false;
        for (var t = 0.0; t < 6 && s.missile != null && m.p2.koCause == null; t += dt) {
          m.update(dt);
          blocked |= m.p2.isBlocking;
        }
        expect(blocked, isFalse, reason: 'seed $seed: no blocking a missile');
        if (m.p2.koCause != KoCause.missile) survived++;
      }
      // ignore: avoid_print
      print('survived the missile${onLedge ? ' on a ledge' : ''} $survived of $tries');
      expect(survived, greaterThanOrEqualTo((0.7 * tries).ceil()));
    });
  }

  test('a quadcopter shooting darts at the CPU: it blocks at least 70% of them', () {
    var blocked = 0, shots = 0;
    for (var seed = 0; seed < tries; seed++) {
      final (m, s) = setUp(Pieces.quadcopter, 1150, seed);
      var blocks = 0;
      m.onBlock = (_) => blocks++;
      m.p1.input.attackPressed = true; // one dart, straight at it
      run(m, dt);
      expect(m.darts.where((d) => d.drone == s.drone), isNotEmpty);
      run(m, 1.5);
      shots++;
      if (blocks > 0 && m.p2.koCause == null) blocked++;
    }
    // ignore: avoid_print
    print('blocked $blocked of $shots quadcopter darts');
    expect(blocked, greaterThanOrEqualTo((0.7 * shots).ceil()));
  });

  test('a quadcopter flying low at the CPU: it punches it out of the air at least 70% of the time', () {
    var broke = 0;
    for (var seed = 0; seed < tries; seed++) {
      final (m, s) = setUp(Pieces.quadcopter, 1300, seed);
      final r = s.drone!;
      var punched = false;
      m.stations.onDroneBroken = (b) => punched |= b == r;
      run(m, 0.15, each: () => m.p1.input.right = true); // (off its own booth's roof)
      run(m, 0.15, each: () => m.p1.input
        ..down = true
        ..right = true); // (down to its chest)
      m.p1.input.down = false;
      run(m, 6, each: () => m.p1.input.right = true);
      if (punched && m.p2.koCause == null) broke++;
    }
    // ignore: avoid_print
    print('broke the quadcopter $broke of $tries times');
    expect(broke, greaterThanOrEqualTo((0.7 * tries).ceil()));
  });

  for (final kind in [Pieces.missile, Pieces.quadcopter]) {
    test('it runs from ${kind == Pieces.missile ? 'a missile' : 'a quadcopter'} coming at it: 2 s later it is further from the booth, still in the round, in at least 80% of 20 tries', () {
      var ran = 0;
      for (var seed = 0; seed < tries; seed++) {
        final (m, s) = setUp(kind, 1300, seed);
        if (kind == Pieces.missile) {
          m.p1.input.attackPressed = true;
          run(m, dt);
          s.missile!.y = m.p2.body.center.dy;
          run(m, 2);
        } else {
          run(m, 2, each: () => m.p1.input.right = true); // (high over it, out of its fists' reach)
        }
        if (m.p2.koCause == null && m.p2.position.x > 1300) ran++;
      }
      // ignore: avoid_print
      print('ran from the ${kind == Pieces.missile ? 'missile' : 'quadcopter'} $ran of $tries times');
      expect(ran, greaterThanOrEqualTo((0.8 * tries).ceil()));
    });
  }

  test('a walking fighter is faster than a missile and a quadcopter (so running from them works)', () {
    expect(Fighter.walkSpeed, greaterThan(Missile.speed));
    expect(Fighter.walkSpeed, greaterThan(Drone.flySpeed));
  });

  test('it notices a station\'s missile or a robot\'s dart more often than an item dart (they are easy to see coming)', () {
    expect(CpuBrain.stationThreatBonus, 0.5);
    expect(min(1.0, level3.blockChance + CpuBrain.stationThreatBonus), greaterThan(0.85));
  });
}
