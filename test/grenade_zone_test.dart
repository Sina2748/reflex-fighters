import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/stations.dart';

// Task 9.0: grenades (thrown and launched) land somewhere inside a shown zone, never on an exact spot.

const dt = 1 / 60;
const floor = 600.0;
const flat = ArenaLayout(width: 4000); // (room for the longest throw, nothing in the way)

Fighter make(double x, {bool facingRight = true, ArenaLayout layout = flat}) =>
    Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor), arena: layout);

/// Fly [b] until it touches the ground; where its middle is then.
Offset fly(Bomb b) {
  for (var i = 0; i < Bomb.maxFlightSteps && !b.landed; i++) {
    b.update(dt);
  }
  expect(b.landed || b.burst, isTrue);
  return b.centre;
}

void main() {
  test('the numbers: +-30 px at the shortest throw, plus 0.12 per px of throw (a tap +-48, 650 px +-108), never over +-120', () {
    expect((Bomb.spreadBase, Bomb.spreadPerDistance, Bomb.spreadMax, Bomb.grenadeSpreadOn), (30, 0.12, 120, true));
    expect(Bomb.spreadFor(Bomb.tapDistance), closeTo(48, 1e-9));
    expect(Bomb.spreadFor(650), closeTo(108, 1e-9));
    expect(Bomb.spreadFor(Bomb.maxDistance), 120); // (a full 1000 px throw would be +-150: capped)
    for (var d = 0.0; d <= 1500; d += 10) {
      expect(Bomb.spreadFor(d), lessThanOrEqualTo(120));
    }
    expect(Stations.launcherSpread, 80);
  });

  test('with a fixed seed, 200 thrown grenades all land inside their shown zone (flat ground: between the shortest and longest landing, 2 px slack), the same every time; let go anywhere in a 4 s hold (the aim sliding out and back)', () {
    List<double> throwAll(int seed) {
      final random = Random(seed), holds = Random(seed + 1);
      final out = <double>[];
      for (var i = 0; i < 200; i++) {
        final f = make(120); // (room for a full 1000 px throw and its spread)
        final hold = holds.nextDouble() * 4 * Bomb.fullHoldTime;
        final aim = Bomb.preview(f, hold);
        final lo = min(aim.shortLanding.dx, aim.longLanding.dx), hi = max(aim.shortLanding.dx, aim.longLanding.dx);
        final x = fly(Bomb.thrownBy(f, hold: hold, random: random)).dx;
        expect(x, inInclusiveRange(lo - 2, hi + 2), reason: 'throw $i (hold $hold)');
        expect(hi - lo, closeTo(2 * Bomb.spreadFor(Bomb.distanceFor(hold)), 16)); // (the zone is the spread both ways; landings fall on whole frames, up to ~15 px apart)
        out.add(x);
      }
      return out;
    }

    expect(throwAll(5), throwAll(5)); // (a fixed seed: the same landings)
  });

  test('different seeds land in different places, spread over most of a full throw\'s zone (at least 5 of its 20 px buckets)', () {
    final buckets = <int>{}, spots = <double>{};
    for (var seed = 0; seed < 40; seed++) {
      final f = make(300);
      final aim = Bomb.preview(f, Bomb.fullHoldTime);
      final x = fly(Bomb.thrownBy(f, hold: Bomb.fullHoldTime, random: Random(seed))).dx;
      spots.add(x.roundToDouble());
      buckets.add(((x - min(aim.shortLanding.dx, aim.longLanding.dx)) / 20).floor());
    }
    expect(spots.length, greaterThan(20)); // (not all the same spot)
    expect(buckets.length, greaterThanOrEqualTo(5)); // (a full throw's zone is ~216 px: 11 buckets)
  });

  test('grenadeSpreadOn = false: exactly where it is aimed, as before (and the zone is just that spot)', () {
    Bomb.grenadeSpreadOn = false;
    addTearDown(() => Bomb.grenadeSpreadOn = true);
    for (final hold in [0.0, 0.3, Bomb.fullHoldTime]) {
      final f = make(300);
      final aim = Bomb.preview(f, hold);
      expect(fly(Bomb.thrownBy(f, hold: hold, random: Random(1))), aim.landing);
      expect((aim.shortLanding, aim.longLanding), (aim.landing, aim.landing));
    }
  });

  test('in a match the thrown grenade carries its zone (from the preview at the moment of the throw), never its landing', () {
    final m = MatchController(make(300), make(1500, facingRight: false), random: Random(3))..start(GameMode.twoPlayer);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    m.p1.pickUpBomb();
    m.p1.input
      ..attackPressed = true
      ..attack = true;
    for (var t = 0.0; t < 0.5; t += dt) {
      m.update(dt);
    }
    final aim = Bomb.preview(m.p1, m.p1.throwHold);
    m.p1.input.attack = false;
    for (var t = 0.0; t < 0.5 && m.bomb == null; t += dt) {
      m.update(dt);
    }
    final b = m.bomb!;
    expect((b.zoneNear!.dx - aim.shortLanding.dx).abs(), lessThan(40));
    expect((b.zoneFar!.dx - aim.longLanding.dx).abs(), lessThan(40));
    final x = fly(b).dx;
    expect(x, inInclusiveRange(min(b.zoneNear!.dx, b.zoneFar!.dx) - 2, max(b.zoneNear!.dx, b.zoneFar!.dx) + 2));
  });

  test('launchers: on every arena with one, 200 grenades land within +-launcherSpread of the target (a few px slack), and none ever reaches its own booth', () {
    final withLauncher = Arenas.all.where((a) => a.layout.stations.any((s) => s.kind == StationKind.launcher)).toList();
    expect(withLauncher.map((a) => a.id), containsAll(['treehouse', 'jadesteps', 'keep']));
    for (final arena in withLauncher) {
      Fighter mk(bool right) => Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(0, arena.floorY), arena: arena.layout);
      final m = MatchController(mk(true), mk(false), random: Random(4))
        ..setArena(arena)
        ..start(GameMode.twoPlayer);
      for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
        m.update(dt);
      }
      expect(m.stations.labEnter(m.p1, StationKind.launcher), isTrue);
      final s = m.stations.stateOf(m.p1)!;
      final booth = s.station.rect(arena.floorY);
      final targets = Random(9);
      var counted = 0, thrown = 0;
      for (var i = 0; i < 200; i++) {
        // A target somewhere on the floor or a surface (as the player could put it), clear of the booth.
        final p = m.stations.clampTarget(s, Offset(arena.layout.minX + targets.nextDouble() * (arena.layout.maxX - arena.layout.minX), arena.floorY - targets.nextDouble() * 700),
            floorY: arena.floorY);
        s
          ..targetX = p.dx
          ..targetY = p.dy;
        final b = m.stations.launchScattered(s);
        if (b == null) continue; // (no safe spot at all: nothing thrown)
        thrown++;
        final land = b.landingSpot;
        expect(Bomb.blastAt(land, booth, margin: Stations.launcherBoothClear), isFalse, reason: '${arena.id} grenade $i: its own booth');
        expect(b.fromStation && b.thrower == m.p1, isTrue); // (it can't hurt its user)
        m.stations.launchFor(s); // (does the target's own arc reach it? only then is its landing held to the zone)
        if (s.aimMiss) continue;
        counted++;
        expect((land.dx - s.targetX).abs(), lessThanOrEqualTo(Stations.launcherSpread + 8), reason: '${arena.id} grenade $i');
      }
      expect(thrown, greaterThan(150), reason: arena.id);
      expect(counted, greaterThan(50), reason: arena.id);
    }
  });

  test('a launcher\'s grenades scatter round its target (each picks its own spot)', () {
    final arena = Arenas.byId('keep');
    Fighter mk(bool right) => Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(0, arena.floorY), arena: arena.layout);
    final m = MatchController(mk(true), mk(false), random: Random(2))
      ..setArena(arena)
      ..start(GameMode.twoPlayer);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    m.stations.labEnter(m.p1, StationKind.launcher);
    final s = m.stations.stateOf(m.p1)!;
    s
      ..targetX = 1950
      ..targetY = arena.floorY;
    final xs = {for (var i = 0; i < 20; i++) m.stations.launchScattered(s)!.landingSpot.dx.round()};
    expect(xs.length, greaterThan(10));
    expect(xs.reduce(max) - xs.reduce(min), greaterThan(Stations.launcherSpread)); // (spread across the zone)
  });

  group('the CPU', () {
    const keen = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 130, aggression: 1, aimError: 0);

    test('a grenade in the air: it runs from its zone, not from where it will really land', () {
      // Its real landing is far off (x 200), but the zone shown is round the CPU: it runs out of the zone.
      final human = make(100), cpu = make(1000, facingRight: false);
      final bomb = Bomb.droppedAt(human, 200, floor - 600)
        ..zoneNear = const Offset(920, floor - BombPickup.size / 2)
        ..zoneFar = const Offset(1060, floor - BombPickup.size / 2);
      final brain = CpuBrain(keen, random: Random(1));
      final x0 = cpu.position.x;
      var fled = false;
      for (var t = 0.0; t < 0.6; t += dt) {
        brain.think(dt, cpu, human, bomb: bomb);
        fled |= brain.thought == 'flee grenade';
        cpu.step(dt, human);
      }
      expect(fled, isTrue);
      expect((cpu.position.x - x0).abs(), greaterThan(60));
      expect(Bomb.zoneCatches(bomb.zoneNear!, bomb.zoneFar!, cpu.body), isFalse); // (out of the zone and its blast)
      // The other way round: its real landing right on the CPU, but the zone far off: it doesn't run.
      final cpu2 = make(1000, facingRight: false);
      final bomb2 = Bomb.droppedAt(human, 1000, floor - 600)
        ..zoneNear = const Offset(150, floor - BombPickup.size / 2)
        ..zoneFar = const Offset(250, floor - BombPickup.size / 2);
      final brain2 = CpuBrain(keen, random: Random(1));
      brain2.think(dt, cpu2, human, bomb: bomb2);
      expect(brain2.thought, isNot('flee grenade'));
    });

    test('in a very wide zone it can\'t get out of quickly, it runs for the nearer end (no freezing, no jitter)', () {
      final human = make(100), cpu = make(1000, facingRight: false);
      final bomb = Bomb.droppedAt(human, 1000, floor - 900) // (a long way up: time to run)
        ..zoneNear = const Offset(760, floor - BombPickup.size / 2) // (wide: 240 px to its left end, 340 to its right)
        ..zoneFar = const Offset(1340, floor - BombPickup.size / 2);
      final brain = CpuBrain(keen, random: Random(1));
      final xs = <double>[];
      for (var t = 0.0; t < 0.7; t += dt) {
        brain.think(dt, cpu, human, bomb: bomb);
        cpu.step(dt, human);
        bomb.update(dt);
        xs.add(cpu.position.x);
      }
      expect(xs.last, lessThan(1000 - 150)); // (towards the nearer, left end)
      var turns = 0;
      for (var i = 2; i < xs.length; i++) {
        if ((xs[i] - xs[i - 1]) * (xs[i - 1] - xs[i - 2]) < 0) turns++;
      }
      expect(turns, lessThanOrEqualTo(1)); // (one way, not back and forth)
    });
  });
}
