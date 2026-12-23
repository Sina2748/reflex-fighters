import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/camera_fx.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/stations.dart';

import 'stations_test.dart' show dt, fight, floor, layoutOf, make, run, station, wall;

// The air strike, bigger and longer: 8 missiles over a 600 px band (300 either side), one every 0.28 s from 2.5 s
// after the call, spread evenly over the band; the band stays until the last one lands, then fades.

void main() {
  /// A strike on open floor at [target] (the fighters far off at the edges), its missiles' drops and blasts recorded.
  (MatchController, AirStrike, List<StrikeMissile>, List<Offset>, List<double>) strikeOnOpenFloor({Offset target = const Offset(1200, floor - 60), bool? fromLeft}) {
    final m = fight(layoutOf([station(Pieces.airStrike, 100)]), 60, 2340);
    final drops = <StrikeMissile>[];
    final blasts = <Offset>[];
    final blastTimes = <double>[];
    m.stations.onStrikeMissileDrop = drops.add;
    m.stations.labCallStrike(m.p1, target, fromLeft: fromLeft);
    final a = m.stations.airStrikes.single;
    m.onStrikeBlast = (b, _) {
      blasts.add(b.centre);
      blastTimes.add(a.age);
    };
    for (var t = 0.0; t < Stations.airStrikeLastImpact + 1; t += dt) {
      m.update(dt);
    }
    return (m, a, drops, blasts, blastTimes);
  }

  test('8 missiles per call, landing over about 2 s: the first 2.5 s after the call, the last about 4.46 s', () {
    for (final fromLeft in [true, false]) {
      final (_, a, drops, blasts, times) = strikeOnOpenFloor(fromLeft: fromLeft);
      expect((a.offsets.length, drops.length, blasts.length), (8, 8, 8));
      times.sort();
      expect(times.first, closeTo(Stations.airStrikeImpact, 0.05));
      expect(times.last, closeTo(Stations.airStrikeLastImpact, 0.05));
    }
  });

  test('every missile lands inside the yellow band (the band is exactly where they can land), on both sides', () {
    for (final fromLeft in [true, false]) {
      for (var i = 0; i < 6; i++) {
        final target = Offset(700.0 + 200 * i, floor - 60 - 40 * i);
        final (m, a, _, blasts, _) = strikeOnOpenFloor(target: target, fromLeft: fromLeft);
        final hits = m.stations.strikeBand(a).skip(2).map((p) => p.dx).toList(); // (where its lines meet the floor)
        final lo = hits.reduce(min), hi = hits.reduce(max);
        expect(hi - lo, closeTo(2 * Stations.airStrikeSpread / cos(Stations.airStrikeAngle * pi / 180), 1)); // (600 px across the lines)
        expect(blasts, hasLength(8));
        for (final b in blasts) {
          expect(b.dx, inInclusiveRange(lo - 1, hi + 1), reason: 'from the ${fromLeft ? 'left' : 'right'}, target $target');
        }
      }
    }
  });

  test('spread evenly: the band cut into 8 slices has one missile in each (no holes, no clumps), the slices in a random order', () {
    final m = fight(layoutOf([station(Pieces.airStrike, 100)]), 60, 2340);
    const slice = 2 * Stations.airStrikeSpread / Stations.airStrikeMissiles;
    final orders = <String>{};
    for (var call = 0; call < 200; call++) {
      m.stations.labCallStrike(m.p1, const Offset(1200, floor - 60));
      final a = m.stations.airStrikes.last;
      final slices = [for (final o in a.offsets) ((o + Stations.airStrikeSpread) / slice).floor()];
      expect(slices.toSet(), {for (var i = 0; i < 8; i++) i}, reason: 'call $call');
      for (final o in a.offsets) {
        expect(o, inInclusiveRange(-Stations.airStrikeSpread, Stations.airStrikeSpread));
      }
      orders.add(slices.join(','));
    }
    expect(orders.length, greaterThan(150)); // (a different order almost every time)
  });

  test('the band stays (full) until the last missile has landed, then fades out over 0.5 s and is gone; the crosshair until then', () {
    final m = fight(layoutOf([station(Pieces.airStrike, 100)]), 60, 2340);
    m.stations.labCallStrike(m.p1, const Offset(1200, floor - 60));
    final a = m.stations.airStrikes.single;
    var lastBlast = 0.0, blastCount = 0;
    double? landedAt;
    m.onStrikeBlast = (_, _) {
      lastBlast = a.age;
      blastCount++;
    };
    for (var t = 0.0; t < Stations.airStrikeLastImpact + 1.5; t += dt) {
      final shown = m.stations.airStrikes.contains(a);
      if (!a.landed) {
        expect(shown, isTrue, reason: 'at ${a.age} s: the band must show until the last missile lands');
        if (a.age >= Stations.airStrikeImpact) expect(a.bandStrength, closeTo(1, 1e-9), reason: 'full from the first hit to the last');
      } else {
        landedAt ??= a.age;
        if (shown) expect(a.bandStrength, closeTo(1 - a.sinceLanded / Stations.strikeBandFade, 1e-6)); // (fading)
      }
      m.update(dt);
    }
    expect(landedAt, isNotNull);
    expect(blastCount, 8);
    expect(landedAt!, greaterThanOrEqualTo(lastBlast));
    expect(landedAt, closeTo(Stations.airStrikeLastImpact, 0.1));
    expect(m.stations.airStrikes, isEmpty); // (faded out and gone)
  });

  test('the CPU takes cover and stays in it until the last missile has landed (not just the first)', () {
    final l = layoutOf([
      station(Pieces.airStrike, 2200),
      wall(380, 'cement'), // (no way out to the left)
      Piece(Pieces.ledge, {'x': 1300.0, 'height': 300.0, 'width': 1100.0}), // 750-1850: cover
    ]);
    var covered = 0;
    for (final left in [true, false]) {
      for (var seed = 1; seed <= 10; seed++) {
        final m = MatchController(make(l, 200), make(l, 600, facingRight: false),
            cpu: CpuBrain(CpuLevel.hardest, random: Random(seed)), levelFor: (_) => CpuLevel.hardest, random: Random(1))
          ..start(GameMode.survival);
        run(m, MatchController.countdownTime + dt);
        for (final item in m.items) {
          item
            ..dropWeight = 0
            ..reset();
        }
        m.stations.labCallStrike(m.p1, const Offset(600, floor - 60), fromLeft: left);
        final a = m.stations.airStrikes.single;
        var inCover = false, leftEarly = false;
        for (var t = 0.0; t < 6 && !a.landed && m.p2.state != FighterState.defeated; t += dt) {
          m.update(dt);
          final under = m.p2.position.x >= 750 && m.p2.position.x <= 1850 && m.p2.heightAboveFloor < 1;
          if (under && a.age > Stations.airStrikeImpact) inCover = true;
          if (inCover && !under && !a.landed) leftEarly = true;
        }
        if (m.p2.state == FighterState.defeated) continue;
        if (inCover) covered++;
        expect(leftEarly, isFalse, reason: 'seed $seed from the ${left ? 'left' : 'right'}: it left cover before the last missile');
      }
    }
    expect(covered, greaterThanOrEqualTo(10)); // (most of the 20 tries)
  });

  test('the camera: each strike blast shakes as before, but 8 in 2 s don\'t pile up past one blast\'s shake or kick', () {
    final fx = CameraFx(random: Random(1));
    const at = Offset(1000, 900), view = at; // (in the middle of the view: its full shake)
    fx.event(CameraEvent.airStrikeBlast, at: at, viewCentre: view, onScreen: true);
    final one = fx.blastTrauma;
    expect(one, closeTo(CameraFx.traumaFor(CameraEvent.airStrikeBlast), 1e-9)); // (a single blast: as before)
    fx.clear();
    for (var i = 0; i < 8; i++) {
      fx.event(CameraEvent.airStrikeBlast, at: at, viewCentre: view, onScreen: true);
      fx.kick(view - at, CameraFx.blastKick, cap: CameraFx.blastKick);
      expect(fx.blastTrauma, lessThanOrEqualTo(one + 1e-9), reason: 'blast ${i + 1}');
      expect(fx.kickOffset.distance, lessThanOrEqualTo(CameraFx.blastKick + 1e-9));
      fx.update(Stations.airStrikeStagger);
    }
    // Other blasts still add up to 1, as before.
    fx.clear();
    fx.event(CameraEvent.blast, at: at, viewCentre: view, onScreen: true);
    fx.event(CameraEvent.blast, at: at, viewCentre: view, onScreen: true);
    expect(fx.blastTrauma, 1);
  });
}
