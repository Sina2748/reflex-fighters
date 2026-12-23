import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

// Follow-up to Task 9.0: a grenade pickup holds 3 grenades, each its own hold-and-release throw with its own landing
// spot, 0.4 s apart.

const dt = 1 / 60;
const floor = 600.0;
const flat = ArenaLayout(width: 4000); // (room for the longest throw, nothing in the way)

Fighter make(double x, {bool facingRight = true}) =>
    Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor), arena: flat);

/// A 2 PLAYERS match past its countdown (p1 at 300, p2 at [p2x]), nothing dropping; [cpu] plays p2 if given (a Survival match then).
MatchController setUp({double p2x = 1500, CpuBrain? cpu, CpuLevel Function(int)? levelFor}) {
  final m = MatchController(make(300), make(p2x, facingRight: false), random: Random(3), cpu: cpu, levelFor: levelFor ?? (_) => CpuLevel.forOpponent(1))
    ..start(cpu == null ? GameMode.twoPlayer : GameMode.survival);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    m.update(dt);
  }
}

/// p1 presses attack, holds it [hold] s and lets go: the grenade thrown (or null if no throw came).
Bomb? throwOne(MatchController m, {double hold = 0.3}) {
  Bomb? thrown;
  m.onThrow = (f) => thrown = f == m.p1 ? m.bombs.last : thrown;
  m.p1.input
    ..attackPressed = true
    ..attack = true;
  run(m, hold);
  m.p1.input.attack = false;
  for (var t = 0.0; t < 0.1 && thrown == null; t += dt) {
    m.update(dt);
  }
  m.onThrow = null;
  return thrown;
}

void main() {
  test('the numbers: 3 grenades a pickup, 0.4 s between throws', () {
    expect((Fighter.grenadesPerPickup, Fighter.grenadeReload), (3, 0.4));
  });

  test('a pickup gives exactly 3 throws, each landing inside its own zone; then the hand is empty and attack punches', () {
    final m = setUp();
    m.p1.pickUpBomb();
    expect((m.p1.holdsBomb, m.p1.bombsLeft), (true, 3));
    final thrown = <Bomb>[];
    for (var i = 0; i < Fighter.grenadesPerPickup; i++) {
      final b = throwOne(m, hold: 0.15 + 0.2 * i)!; // (three different lengths)
      thrown.add(b);
      expect(m.p1.bombsLeft, Fighter.grenadesPerPickup - 1 - i);
      expect(m.p1.holdsBomb, i < Fighter.grenadesPerPickup - 1); // (one stays in the hand till the last is thrown)
      expect(b.zoneShortPath, isNotNull); // (the folded look's area between its shortest and longest arcs)
      run(m, Fighter.grenadeReload);
    }
    expect(m.p1.heldKind, isNull);
    expect(throwOne(m), isNull); // nothing left: no fourth grenade
    expect(m.p1.isWindingUp, isFalse);
    // Each came down inside its own zone (its own random spot).
    final landings = <double>[];
    for (final b in thrown) {
      final lo = min(b.zoneNear!.dx, b.zoneFar!.dx), hi = max(b.zoneNear!.dx, b.zoneFar!.dx);
      for (var i = 0; i < Bomb.maxFlightSteps && !b.landed && !b.burst; i++) {
        b.update(dt);
      }
      expect(b.centre.dx, inInclusiveRange(lo - 2, hi + 2));
      landings.add(b.centre.dx);
    }
    expect(landings.toSet().length, 3);
  });

  test('more than one grenade can be in the air at once, and each bursts on its own', () {
    final m = setUp(p2x: 3000);
    var bursts = 0;
    m.onBurst = (_, _) => bursts++;
    m.p1.pickUpBomb();
    throwOne(m, hold: Bomb.fullHoldTime - 0.05); // (a long one: still flying...)
    run(m, Fighter.grenadeReload);
    throwOne(m, hold: 0.05); // (...as a short one goes)
    expect(m.bombs.length, 2);
    run(m, 3);
    expect(m.bombs, isEmpty);
    expect(bursts, 2);
  });

  test('the 0.4 s wait between throws: pressing attack sooner winds nothing up; after it, it does', () {
    final m = setUp();
    m.p1.pickUpBomb();
    throwOne(m);
    run(m, Fighter.throwTime + dt); // (the throw itself over)
    expect(m.p1.grenadeReloading, isTrue);
    m.p1.input
      ..attackPressed = true
      ..attack = true;
    run(m, dt);
    expect(m.p1.isWindingUp, isFalse); // too soon: nothing
    m.p1.input.attack = false;
    run(m, Fighter.grenadeReload - Fighter.throwTime - 4 * dt);
    expect(m.p1.grenadeReloading, isTrue); // still just inside the 0.4 s
    run(m, 3 * dt);
    expect(m.p1.grenadeReloading, isFalse);
    m.p1.input
      ..attackPressed = true
      ..attack = true;
    run(m, dt);
    expect(m.p1.isWindingUp, isTrue); // ready: winding the next one up
    expect(m.p1.bombsLeft, 2);
  });

  test('dropping the held item (S / Down) throws all the grenades left away', () {
    final m = setUp();
    m.p1.pickUpBomb();
    throwOne(m);
    run(m, Fighter.grenadeReload);
    expect(m.p1.bombsLeft, 2);
    m.p1.input.throwAwayPressed = true;
    run(m, dt);
    expect((m.p1.bombsLeft, m.p1.holdsBomb, m.p1.heldKind), (0, false, null));
    expect(throwOne(m), isNull);
  });

  test('a KO or the round ending clears the grenades left', () {
    final m = setUp();
    m.p1.pickUpBomb();
    throwOne(m);
    m.p1.takeHit();
    expect(m.p1.bombsLeft, 0);
    final n = setUp();
    n.p2.pickUpBomb();
    n.p1.takeHit(); // (p2 wins the round with all 3 still in hand)
    run(n, MatchController.roundOverTime + MatchController.countdownTime + 0.5);
    expect(n.p2.bombsLeft, 0);
  });

  test('the CPU uses all 3: each throw comes soon after the last while the player is in range', () {
    final level = CpuLevel.forOpponent(3);
    final m = setUp(p2x: 750, cpu: CpuBrain(level, random: Random(2)), levelFor: (_) => level);
    final throws = <double>[];
    var time = 0.0;
    m.onThrow = (f) {
      if (f == m.p2) throws.add(time);
    };
    m.p2.pickUpBomb();
    // (The player stands still. Each grenade is taken away once thrown, so none knocks anyone out and nobody runs
    // from one: this checks only that it throws again, and how soon.)
    for (; time < 8 && m.p2.holdsBomb; time += dt) {
      m.update(dt);
      m.bombs.clear();
    }
    // ignore: avoid_print
    print('CPU grenade throws at ${[for (final t in throws) t.toStringAsFixed(2)]} s');
    expect(throws.length, Fighter.grenadesPerPickup);
    for (var i = 1; i < throws.length; i++) {
      expect(throws[i] - throws[i - 1], inInclusiveRange(Fighter.grenadeReload - 1e-6, 1.5));
    }
  });
}
