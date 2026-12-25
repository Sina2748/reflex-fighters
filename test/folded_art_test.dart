import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/env.dart';
import 'package:reflex_fighters/game/fighter_art.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/folded/folded_items.dart';
import 'package:reflex_fighters/game/folded/folded_poses.dart';
import 'package:reflex_fighters/game/folded/folded_prism_art.dart';
import 'package:reflex_fighters/game/folded/folded_skeleton.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/scale.dart';

// Task 7.0: the folded Prism art (drawing only).

const dt = 1 / 60;

Fighter make({bool right = true}) => Fighter(
    color: const Color(0xFF3FA9F5),
    art: FoldedSwitchArt(),
    input: PlayerInput(),
    facingRight: right,
    startPosition: Vector2(600, 1230),
    arena: const ArenaLayout(width: 2400, edgeMargin: 60));

/// Someone far away, for Fighter.step.
final far = make(right: false)..position.x = 2300;

/// Jump [f] (one frame of the real jump), so it is in the air.
void takeOff(Fighter f) {
  f.input.jumpPressed = true;
  f.step(dt, far);
  expect(f.isAirborne, isTrue);
}

/// Where the real attack box's front is, in the drawing's feet space.
final double boxFront = Fighter.bodyWidth / 2 / fighterScale + Fighter.attackReach / fighterScale;

void main() {
  setUp(FoldedArt.resetParticles); // (the particle budget is shared by every art: start each test empty)
  group('joints', () {
    test('with ext = 1 the upper arm and forearm are 46 long (24 + 22), in any pose', () {
      for (final p in [guardPose, coilPose, blockPose, jumpPose, idlePose(0.4)]) {
        final c = FoldedPose.copy(p)..ext = 1;
        final j = FoldedJoints(c);
        expect((j.elbowF - j.shoulderF).distance + (j.handF - j.elbowF).distance, closeTo(46, 1e-9));
      }
    });

    test('the strike pose: a stretch of at most 1.3 plus the lunge puts the drawn fist tip at the attack box front', () {
      const s = FoldedPrismArt.figureScale;
      final ext = extToReach(strikePose, boxFront / s, maxStretch: FoldedPrismArt.punchMaxStretch);
      final p = FoldedPose.copy(strikePose)..ext = ext;
      final short = boxFront / s - FoldedJoints(p).fistTip(p).dx;
      expect(ext, lessThanOrEqualTo(1.3));
      expect(short, inInclusiveRange(0, FoldedPrismArt.maxLunge)); // (the lunge covers it)
      // ignore: avoid_print
      print('strike: ext ${ext.toStringAsFixed(2)}, lunge ${short.toStringAsFixed(1)} units to the box front ${boxFront.toStringAsFixed(1)}');
    });

    test('in a real punch, while the attack is active, the drawn fist tip is at the attack box front', () {
      final f = make();
      final art = (f.art as FoldedSwitchArt).folded;
      f
        ..state = FighterState.attacking
        ..attackPhase = AttackPhase.active;
      for (var i = 0; i < 5; i++) {
        art.update(dt, f);
      }
      final p = art.pose;
      expect((FoldedJoints(p).fistTip(p).dx + art.lunge) * FoldedPrismArt.figureScale, closeTo(boxFront, 2));
      expect(p.ext, lessThanOrEqualTo(FoldedPrismArt.punchMaxStretch + 1e-9));
    });

    test('the drawn figure stands as tall as the hitbox (160 units), in guard and in block', () {
      for (final pose in [FreezePose.guard, FreezePose.block, FreezePose.off]) {
        FoldedArt.freezePose = pose;
        final f = make();
        final art = (f.art as FoldedSwitchArt).folded;
        for (var i = 0; i < 120; i++) {
          art.update(dt, f);
        }
        final recorder = PictureRecorder();
        art.render(Canvas(recorder), f);
        recorder.endRecording().dispose();
        final top = (art.outlineBounds.top + FoldedJoints(art.pose).groundLift) * FoldedPrismArt.figureScale;
        expect(-top, closeTo(Fighter.bodyHeight / fighterScale, 2), reason: pose.name);
      }
      FoldedArt.freezePose = FreezePose.off;
    });
  });

  group('IK', () {
    test('a foot target within reach: the ankle lands within 1 unit of it', () {
      const hip = Offset(3, -70);
      for (final t in const [Offset(0, -5), Offset(30, -5), Offset(-30, -10), Offset(20, -25), Offset(-10, -40), Offset(40, -15)]) {
        final (th, sh) = legIk(hip, t);
        final ankle = hip + dir(th, thighLength) + dir(sh, shinLength);
        expect((ankle - t).distance, lessThan(1), reason: '$t');
      }
    });

    test('targets out of reach (or right on the hip) give numbers, never NaN', () {
      const hip = Offset(3, -70);
      for (final t in const [Offset(200, 50), Offset(-300, -70), Offset(3, -70), Offset(0, 500), Offset(3, -69.999)]) {
        final (th, sh) = legIk(hip, t);
        expect(th.isFinite && sh.isFinite, isTrue, reason: '$t');
      }
      for (var ph = 0.0; ph < 2 * pi; ph += 0.3) {
        for (final d in [1.0, -1.0]) {
          expect(walkPose(ph, d).v.every((x) => x.isFinite), isTrue);
        }
      }
    });
  });

  group('walk', () {
    test('the walk phase stays still when the fighter does not move, and moves in step with the distance', () {
      final w = WalkCycle(style: WalkStyle.reference); // (one stride both ways; the run's is shorter backing off, see below)
      w.advance(0);
      expect(w.phase, 0);
      w.advance(10);
      final after10 = w.phase;
      w.advance(20);
      expect(w.phase - after10, closeTo(2 * after10, 1e-9));
      w.advance(-30); // backing off moves it on just as much, the other way round
      expect(w.dir, -1);
      expect(w.phase, closeTo(6 * after10, 1e-9));
      final run = WalkCycle()..advance(10);
      final forward10 = run.phase;
      run.advance(-10);
      expect(run.phase - forward10, closeTo(forward10 * RunStyle.forward.stride / RunStyle.backward.stride, 1e-9)); // (shorter steps backing off)
      // In the game: a fighter pushing against a wall (walking, not moving) keeps its phase.
      final f = make();
      final art = (f.art as FoldedSwitchArt).folded;
      f.state = FighterState.walking;
      art.update(dt, f);
      final before = art.walk.phase;
      for (var i = 0; i < 30; i++) {
        art.update(dt, f);
      }
      expect(art.walk.phase, before);
      f.position.x += 30;
      art.update(dt, f);
      expect(art.walk.phase, greaterThan(before));
    });
  });

  test('drawing never throws and the pose never has a NaN: every state, every item, both ways, on the ground and in the air, folded and classic', () {
    final items = <String, void Function(Fighter)>{
      'nothing': (_) {},
      'stick': (f) => f.pickUpStick(),
      'darts': (f) => f.pickUpDarts(),
      'grenade': (f) => f.pickUpBomb(),
      'jetpack': (f) => f.pickUpJetpack(),
      'chainsaw': (f) => f.pickUpSaw(),
      'mines': (f) => f.pickUpMine(),
      'gas can': (f) => f.pickUpGasCan(),
      'fan': (f) => f.pickUpFan(),
    };
    for (final folded in [true, false]) {
      FoldedArt.useFoldedArt = folded;
      for (final state in FighterState.values) {
        for (final phase in state == FighterState.attacking ? AttackPhase.values : <AttackPhase?>[null]) {
          for (final right in [true, false]) {
            for (final air in [false, true]) {
              for (final MapEntry(key: name, value: give) in items.entries) {
                final f = make(right: right);
                give(f);
                if (air) takeOff(f);
                f
                  ..state = state
                  ..attackPhase = phase;
                if (state == FighterState.defeated) f.flash();
                final why = '$state $phase ${right ? 'right' : 'left'} ${air ? 'air' : 'ground'} $name folded $folded';
                for (var i = 0; i < 6; i++) {
                  f.art.update(dt, f);
                  f.position.x += 3;
                  if (i == 2) {
                    f.art
                      ..impact()
                      ..shoveLanded()
                      ..blocked();
                  }
                }
                final recorder = PictureRecorder();
                expect(() => f.art.render(Canvas(recorder), f), returnsNormally, reason: why);
                recorder.endRecording().dispose();
                expect((f.art as FoldedSwitchArt).folded.pose.v.every((x) => x.isFinite), isTrue, reason: why);
              }
            }
          }
        }
      }
    }
    FoldedArt.useFoldedArt = true;
  });

  group('Task 7.1 moves', () {
    test('chainsaw: carried angled up (tip above the head), level exactly on its hit zone once it can cut, back up when it stops; both fists always on the handle', () {
      final f = make()..pickUpSaw();
      final art = (f.art as FoldedSwitchArt).folded;
      final headTop = -Fighter.bodyHeight / fighterScale; // (the figure is as tall as its hitbox)
      void hands(String what) {
        final p = art.pose, j = FoldedJoints(p), lift = Offset(0, j.groundLift);
        const s = FoldedPrismArt.figureScale;
        expect(((j.fistCentreF(p) + lift) * s - art.sawGripFrontNow).distance, lessThan(3), reason: '$what front');
        expect(((j.fistCentreB(p) + lift) * s - art.sawGripBackNow).distance, lessThan(3), reason: '$what back');
      }

      void carried(String what) {
        expect(art.sawLevel, 0, reason: what);
        expect(art.sawTipNow.dy, lessThan(headTop), reason: '$what: the tip above the head');
        hands(what);
      }

      for (var i = 0; i < 30; i++) {
        art.update(dt, f);
      }
      carried('standing');
      f.state = FighterState.walking;
      for (var i = 0; i < 20; i++) {
        f.position.x += Fighter.walkSpeed * 0.6 * dt;
        art.update(dt, f);
        carried('walking $i');
      }
      // Running it: level by the end of the start-up, then exactly where it cuts.
      f.state = FighterState.idle;
      f.input.attack = f.input.attackPressed = true;
      var cut = 0;
      for (var i = 0; i < 20; i++) {
        f.step(dt, far);
        art.update(dt, f);
        hands('starting $i');
        if (f.sawCutting) {
          expect(art.sawLevel, 1);
          final blade = Rect.fromPoints(art.sawPoint(const Offset(sawBladeStart, -8)), art.sawPoint(const Offset(sawBladeEnd, 8)));
          for (final (a, b) in [(blade.left, Fighter.sawBladeArt.left), (blade.top, Fighter.sawBladeArt.top), (blade.right, Fighter.sawBladeArt.right), (blade.bottom, Fighter.sawBladeArt.bottom)]) {
            expect(a, closeTo(b, 0.01), reason: 'frame $i: the drawn blade is the hit zone');
          }
          expect((art.sawGripFrontNow - FoldedPrismArt.sawGripFront).distance, lessThan(0.01));
          cut++;
        }
      }
      expect(cut, greaterThan(5));
      // Let go: back up to the carry angle within about 0.2 s.
      f.input.attack = false;
      for (var i = 0; i < 13; i++) {
        f.step(dt, far);
        art.update(dt, f);
        hands('stopping $i');
      }
      carried('stopped');
      takeOff(f);
      for (var i = 0; i < 10; i++) {
        f.step(dt, far);
        art.update(dt, f);
        hands('in the air $i');
      }
    });

    test('stick: at the active moment the stick\'s tip is at the attack box front (within 2 units)', () {
      final f = make()..pickUpStick();
      final art = (f.art as FoldedSwitchArt).folded;
      f.input.attackPressed = true;
      var checked = 0;
      for (var i = 0; i < 40; i++) {
        f.step(dt, far);
        art.update(dt, f);
        if (f.isStickSwing && f.attackPhase == AttackPhase.active) {
          final p = art.pose, end = art.stickEnd!;
          expect(end.dx, closeTo(Fighter.bodyWidth / 2 / fighterScale + Fighter.stickReach / fighterScale, 2)); // the drawn stick's far end
          expect(end.dy, closeTo(-Fighter.bodyHeight * 0.625 / fighterScale, Fighter.bodyHeight * 0.125 / fighterScale)); // (inside the box's height)
          expect(p.ext, lessThanOrEqualTo(FoldedPrismArt.stickMaxStretch + 1e-9));
          checked++;
        }
      }
      expect(checked, greaterThan(0));
    });

    test('held items: the grip point is in the fist (within 2 units) for every item, in every state, both ways, on the ground and in the air', () {
      final items = <HeldItem, void Function(Fighter)>{
        HeldItem.stick: (f) => f.pickUpStick(),
        HeldItem.grenade: (f) => f.pickUpBomb(),
        HeldItem.darts: (f) => f.pickUpDarts(),
        HeldItem.fan: (f) => f.pickUpFan(),
        HeldItem.gasCan: (f) => f.pickUpGasCan(),
        HeldItem.mines: (f) => f.pickUpMine(),
      };
      var checked = 0;
      for (final MapEntry(key: item, value: give) in items.entries) {
        for (final state in FighterState.values.where((s) => s != FighterState.defeated)) {
          for (final phase in state == FighterState.attacking ? AttackPhase.values : <AttackPhase?>[null]) {
            for (final right in [true, false]) {
              for (final air in [false, true]) {
                final f = make(right: right);
                give(f);
                if (air) takeOff(f);
                f
                  ..state = state
                  ..attackPhase = phase;
                final art = (f.art as FoldedSwitchArt).folded;
                for (var i = 0; i < 8; i++) {
                  art.update(dt, f);
                  f.position.x += 4;
                }
                final why = '$item $state $phase ${right ? 'right' : 'left'} ${air ? 'air' : 'ground'}';
                expect(art.held, item, reason: why);
                final (grip, fist) = art.heldPointAndFist(art.heldGrip!)!;
                expect((grip - fist).distance, lessThan(2), reason: why);
                expect(grip.dx.isFinite && grip.dy.isFinite, isTrue, reason: why);
                checked++;
              }
            }
          }
        }
      }
      expect(checked, 240); // 6 items x 12 states and phases x 2 ways x ground and air
    });

    test('carry poses: each item has its own arm pose while standing, and the stick rests back over the shoulder', () {
      final carried = <HeldItem, double>{};
      for (final (item, give) in <(HeldItem, void Function(Fighter))>[
        (HeldItem.stick, (f) => f.pickUpStick()),
        (HeldItem.grenade, (f) => f.pickUpBomb()),
        (HeldItem.darts, (f) => f.pickUpDarts()),
        (HeldItem.gasCan, (f) => f.pickUpGasCan()),
        (HeldItem.mines, (f) => f.pickUpMine()),
      ]) {
        final f = make();
        give(f);
        final art = (f.art as FoldedSwitchArt).folded;
        for (var i = 0; i < 90; i++) {
          art.update(dt, f);
        }
        final g = gripFor(item, f)!, p = art.pose;
        expect(g.front ? p.uaF : p.uaB, closeTo(g.upper, 8), reason: '$item upper arm');
        expect(g.front ? p.faF : p.faB, closeTo(g.fore, 8), reason: '$item forearm');
        carried[item] = g.front ? p.faF : p.faB;
        if (item == HeldItem.stick) {
          final (end, fist) = art.heldPointAndFist(const Offset(stickLength / 2, 0))!;
          expect(end.dx, lessThan(fist.dx)); // the far end back behind the hand...
          expect(end.dy, lessThan(fist.dy - 40)); // ...and up over the shoulder
        }
      }
      expect(carried.length, 5);
    });

    test('air punch: at the active moment the fist tip is at the attack box front (within 2 units), the legs tucked', () {
      final f = make();
      final art = (f.art as FoldedSwitchArt).folded;
      takeOff(f);
      f.step(dt, far);
      f.input.attackPressed = true;
      var checked = 0;
      for (var i = 0; i < 20; i++) {
        f.step(dt, far);
        art.update(dt, f);
        if (f.isAirAttack && f.attackPhase == AttackPhase.active) {
          final p = art.pose;
          expect((FoldedJoints(p).fistTip(p).dx + art.lunge) * FoldedPrismArt.figureScale, closeTo(boxFront, 2));
          expect(p.ext, lessThanOrEqualTo(FoldedPrismArt.punchMaxStretch + 1e-9));
          expect(p.thF, greaterThan(50)); // (the front knee up)
          checked++;
        }
      }
      expect(checked, greaterThan(0));
    });

    test('the strike keeps both feet on the floor, lunge and all (punch and stick)', () {
      for (final stick in [false, true]) {
        final f = make();
        if (stick) f.pickUpStick();
        final art = (f.art as FoldedSwitchArt).folded;
        f.input.attackPressed = true;
        var checked = 0;
        for (var i = 0; i < 40; i++) {
          f.step(dt, far);
          art.update(dt, f);
          if (art.lunge > 0 || f.isAttackActive) {
            final j = FoldedJoints(art.pose), floor = max(j.ankleF.dy, j.ankleB.dy);
            expect(floor - j.ankleB.dy, lessThan(4), reason: '${stick ? 'stick' : 'punch'} frame $i back foot');
            expect(floor - j.ankleF.dy, lessThan(4), reason: '${stick ? 'stick' : 'punch'} frame $i front foot');
            checked++;
          }
        }
        expect(checked, greaterThan(0));
      }
    });

    for (final forward in [true, false]) {
      test('the run ${forward ? 'forward' : 'backing off'}: long bouncy steps, hips near guard height, the standing knee nearly straight, planted feet never slide', () {
        final f = make();
        final art = (f.art as FoldedSwitchArt).folded;
        final ref = PoseSpring(guardPose), refWalk = WalkCycle();
        final run = forward ? RunStyle.forward : RunStyle.backward;
        final guard = FoldedJoints(guardPose), guardHips = guard.pelvis.dy + guard.groundLift; // (y down is positive)
        final side = forward ? 1.0 : -1.0;
        double? lastX;
        var low = double.infinity, high = -double.infinity, planted = 0;
        final footAt = <bool, double>{}; // a planted foot's place on the floor (world units), front and back
        final touched = <bool, bool>{};
        f.state = FighterState.walking;
        for (var i = 0; i < 150; i++) {
          f.position.x += Fighter.walkSpeed * dt * side;
          art.update(dt, f);
          // The pose is exactly runPose (phase from the distance moved) on the walk spring.
          final moved = lastX == null ? 0.0 : f.position.x - lastX;
          lastX = f.position.x;
          refWalk.advance(moved / fighterScale);
          ref
            ..aim(refWalk.pose, runSpring.$1, runSpring.$2)
            ..step(dt);
          for (var k = 0; k < FoldedPose.count; k++) {
            expect(art.pose.v[k], closeTo(ref.current.v[k], 1e-9), reason: 'frame $i number $k');
          }
          if (i < 30) continue; // (settled into the run)
          final p = art.pose, j = FoldedJoints(p), lift = j.groundLift + max(0.0, -0.0) - max(0.0, j.groundLift); // (level in the air)
          final below = j.pelvis.dy + lift - guardHips; // how far below the guard's hips (y down)
          low = min(low, below);
          high = max(high, below);
          final share = run.contact / (2 * run.stride); // each foot is planted for this share of a turn
          for (final front in [true, false]) {
            final ankle = front ? j.ankleF : j.ankleB;
            final u = ((art.walk.phase + (front ? 0 : pi)) % (2 * pi)) / (2 * pi);
            if (u > share) {
              footAt.remove(front);
              touched.remove(front);
              continue;
            }
            planted++;
            expect(ankle.dy + lift, closeTo(-5, 1.5), reason: 'frame $i ${front ? 'front' : 'back'} foot on the floor');
            final bend = ((front ? p.thF - p.shF : p.thB - p.shB)).abs();
            expect(bend, lessThanOrEqualTo(25), reason: 'frame $i ${front ? 'front' : 'back'} knee');
            final x = f.position.x / fighterScale + ankle.dx * FoldedPrismArt.figureScale;
            final landed = touched[front] ?? false; // (from the frame after it touches down: the spring is a frame behind)
            touched[front] = true;
            if (!landed) continue;
            final was = footAt.putIfAbsent(front, () => x);
            expect(x, closeTo(was, 1.5), reason: 'frame $i ${front ? 'front' : 'back'} foot slid');
          }
        }
        expect(high, lessThanOrEqualTo(5)); // never more than 5 below the guard's hips
        expect(high - low, inInclusiveRange(2.5, 4.5)); // a bouncy bob: up to about 4 (up in the float)
        expect(planted, greaterThan(10));
        expect(art.walk.stride, run.stride);
        // ignore: avoid_print
        print('run ${forward ? 'forward' : 'back'}: hips from ${low.toStringAsFixed(1)} to ${high.toStringAsFixed(1)} below guard (minus: above), ${(Fighter.walkSpeed / fighterScale / run.stride).toStringAsFixed(1)} steps a second');
      });
    }

    test('a dart flick and a mine crouch are held 0.2 s in the drawing (the game\'s throw is 0.1 s)', () {
      for (final mine in [false, true]) {
        final f = make();
        mine ? f.pickUpMine() : f.pickUpDarts();
        final art = (f.art as FoldedSwitchArt).folded;
        art.update(dt, f);
        f.input.attackPressed = true;
        var drawnFor = 0.0, gameFor = 0.0;
        for (var i = 0; i < 30; i++) {
          f.step(dt, far);
          art.update(dt, f);
          if (f.state == FighterState.throwing) gameFor += dt;
          final want = mine ? minePlacePose : dartFlickPose;
          if ((art.spring.target.uaF - want.uaF).abs() < 1e-9 || (art.spring.target.uaF - dartCockPose.uaF).abs() < 1e-9) drawnFor += dt;
        }
        expect(gameFor, closeTo(Fighter.dartThrowTime, dt + 1e-9), reason: mine ? 'mine' : 'dart');
        expect(drawnFor, greaterThanOrEqualTo(0.2 - 1e-9), reason: mine ? 'mine' : 'dart');
      }
    });

    test('particles: never more than the budget (120), even after 200 frames of dashing and landing', () {
      final f = make();
      final art = (f.art as FoldedSwitchArt).folded;
      var most = 0;
      for (var i = 0; i < 200; i++) {
        if (i % 12 == 0) f.input.dashPressed = true;
        if (i % 12 == 6) f.input.jumpPressed = true;
        if (f.position.x > 2000) f.position.x = 600;
        f.step(dt, far);
        art.update(dt, f);
        art.impact(); // (an impact star every frame too)
        if (i % 5 == 0) art.shoveLanded();
        most = max(most, art.particleCount);
        expect(art.particleCount, lessThanOrEqualTo(FoldedPrismArt.maxParticles));
      }
      expect(most, greaterThan(20)); // (there really was a lot of dust)
    });

    test('the shoved fighter whips back', () {
      final f = make();
      final art = (f.art as FoldedSwitchArt).folded;
      final pusher = make(right: false)..position.x = 600 + Fighter.bodyWidth * 0.9;
      f.shovedBy(pusher);
      for (var i = 0; i < 6; i++) {
        f.step(dt, far);
        art.update(dt, f);
      }
      expect(art.pose.lean, lessThan(-10)); // whipped back
    });
  });

  group('after the round', () {
    for (final stick in [false, true]) {
      test('a knockout ${stick ? 'stick swing' : 'punch'}: the winner settles, dances, and 0.3 s after the dance is back in its guard (stretch 1, no lunge, the stick at rest)', () {
        Fighter fighter(double x, bool right) => Fighter(
            color: const Color(0xFF3FA9F5),
            art: FoldedSwitchArt(),
            input: PlayerInput(),
            facingRight: right,
            startPosition: Vector2(x, 1230),
            arena: const ArenaLayout(width: 2400, edgeMargin: 60));
        final reach = stick ? Fighter.stickReach : Fighter.attackReach;
        final m = MatchController(fighter(600, true), fighter(600 + Fighter.bodyWidth + reach * 0.8, false), random: Random(1))..start(GameMode.twoPlayer);
        void frame() {
          m.update(dt);
          m.p1.update(dt); // (Fighter.update runs the art, as the game does every frame)
          m.p2.update(dt);
        }

        for (final item in m.items) {
          item
            ..dropWeight = 0
            ..reset();
        }
        for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
          frame();
        }
        expect(m.phase, MatchPhase.fighting);
        if (stick) m.p1.pickUpStick();
        m.p1.input.attackPressed = true;
        for (var i = 0; i < 60 && m.phase == MatchPhase.fighting; i++) {
          frame();
        }
        expect(m.phase, isNot(MatchPhase.fighting), reason: 'the knockout');
        expect(m.p2.state, FighterState.defeated);
        expect(m.p1.state, FighterState.attacking); // (its real state is left as the round ended)
        for (var t = 0.0; t < 0.5; t += dt) {
          frame();
        }
        expect(m.p1.dancing, isTrue); // (the winner's dance)
        for (var i = 0; i < 200 && m.p1.dancing; i++) {
          frame();
        }
        for (var t = 0.0; t < 0.3; t += dt) {
          frame();
        }
        expect(m.phase, MatchPhase.roundOver); // (all still before the next round)
        final art = (m.p1.art as FoldedSwitchArt).folded, p = art.pose;
        expect(p.ext, closeTo(1, 0.02));
        expect(art.lunge, 0);
        for (final i in [FoldedPose.iLean, FoldedPose.iUaF, FoldedPose.iFaF, FoldedPose.iUaB, FoldedPose.iFaB, FoldedPose.iThF, FoldedPose.iThB]) {
          expect(p.v[i], closeTo(guardPose.v[i], 7), reason: 'pose number $i'); // (the guard breathes a few degrees)
        }
        expect(art.particleCount, 0); // the impact star is gone
        expect(m.p1.state, FighterState.attacking); // gameplay untouched
      });
    }

    test('an air punch out when the round ends: the arm is back within 0.3 s, and 0.3 s after landing (and any dance) the winner is in its guard', () {
      final m = MatchController(make(), make(right: false)..position.x = 900, random: Random(1))..start(GameMode.twoPlayer);
      void frame() {
        m.update(dt);
        m.p1.update(dt);
        m.p2.update(dt);
      }

      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
        frame();
      }
      m.p1.input.jumpPressed = true;
      frame();
      frame();
      m.p1.input.attackPressed = true;
      for (var i = 0; i < 60 && !(m.p1.isAirAttack && m.p1.attackPhase == AttackPhase.active); i++) {
        frame();
      }
      expect(m.p1.isAirAttack && m.p1.attackPhase == AttackPhase.active, isTrue);
      final art = (m.p1.art as FoldedSwitchArt).folded;
      expect(art.pose.ext, greaterThan(1.1)); // (stretched out right now)
      m.labEndRound(1); // the round ends with the punch out, in the air
      for (var t = 0.0; t < 0.3; t += dt) {
        frame();
      }
      expect(m.p1.isAirborne, isTrue); // (still falling: its normal pose there is the jump's)
      expect(art.pose.ext, closeTo(1, 0.03)); // the arm is back already
      expect(art.lunge, 0);
      for (var i = 0; i < 120 && m.p1.isAirborne; i++) {
        frame();
      }
      expect(m.p1.isAirborne, isFalse);
      for (var t = 0.0; t < 0.3 || m.p1.dancing; t += dt) {
        frame();
      }
      for (var t = 0.0; t < 0.3; t += dt) {
        frame();
      }
      final p = art.pose;
      expect(p.ext, closeTo(1, 0.02));
      for (final i in [FoldedPose.iLean, FoldedPose.iUaF, FoldedPose.iFaF, FoldedPose.iUaB, FoldedPose.iFaB, FoldedPose.iThF, FoldedPose.iThB]) {
        expect(p.v[i], closeTo(guardPose.v[i], 7), reason: 'pose number $i');
      }
    });
  });

  test('the switch starts on the folded art everywhere: QA, dev and prod', () {
    expect(FoldedArt.defaultFor('qa'), isTrue);
    expect(FoldedArt.defaultFor('dev'), isTrue);
    expect(FoldedArt.defaultFor('prod'), isTrue);
    expect(FoldedArt.useFoldedArt, FoldedArt.defaultFor(appEnv));
  });

  group('block shield', () {
    test('folds out while blocking, folds away after, and lights up when it stops a hit', () {
      final f = make();
      final art = (f.art as FoldedSwitchArt).folded;
      art.update(dt, f);
      expect(art.shieldShown, 0);
      f.state = FighterState.blocking;
      for (var i = 0; i < 10; i++) {
        art.update(dt, f);
      }
      expect(art.shieldShown, 1);
      expect(art.shieldFlash, 0);
      f.art.blocked(); // (through the switch, as the game calls it)
      expect(art.shieldFlash, 1);
      final recorder = PictureRecorder();
      expect(() => f.art.render(Canvas(recorder), f), returnsNormally);
      recorder.endRecording().dispose();
      for (var i = 0; i < 15; i++) {
        art.update(dt, f);
      }
      expect(art.shieldFlash, 0);
      f.state = FighterState.idle;
      for (var i = 0; i < 10; i++) {
        art.update(dt, f);
      }
      expect(art.shieldShown, 0);
    });

    test('sits in front of the forearms, never behind them', () {
      FoldedArt.freezePose = FreezePose.block;
      final f = make();
      final art = (f.art as FoldedSwitchArt).folded;
      for (var i = 0; i < 60; i++) {
        art.update(dt, f);
      }
      final p = art.pose, j = FoldedJoints(p);
      expect(art.shieldShown, 1);
      expect(art.shieldBackEdge, greaterThan(max(j.handF.dx, j.elbowF.dx)));
      FoldedArt.freezePose = FreezePose.off;
    });
  });

  test('every frozen pose draws', () {
    for (final pose in FreezePose.values) {
      FoldedArt.freezePose = pose;
      final f = make();
      for (var i = 0; i < 20; i++) {
        f.art.update(dt, f);
      }
      final recorder = PictureRecorder();
      f.art.render(Canvas(recorder), f);
      recorder.endRecording().dispose();
      expect((f.art as FoldedSwitchArt).folded.pose.v.every((x) => x.isFinite), isTrue, reason: pose.name);
    }
    FoldedArt.freezePose = FreezePose.off;
  });
}
