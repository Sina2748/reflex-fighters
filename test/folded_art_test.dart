import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/env.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/folded/folded_poses.dart';
import 'package:reflex_fighters/game/folded/folded_prism_art.dart';
import 'package:reflex_fighters/game/folded/folded_skeleton.dart';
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

/// Where the real attack box's front is, in the drawing's feet space.
final double boxFront = Fighter.bodyWidth / 2 / fighterScale + Fighter.attackReach / fighterScale;

void main() {
  group('joints', () {
    test('with ext = 1 the upper arm and forearm are 46 long (24 + 22), in any pose', () {
      for (final p in [guardPose, coilPose, blockPose, jumpPose, idlePose(0.4)]) {
        final c = FoldedPose.copy(p)..ext = 1;
        final j = FoldedJoints(c);
        expect((j.elbowF - j.shoulderF).distance + (j.handF - j.elbowF).distance, closeTo(46, 1e-9));
      }
    });

    test('the strike stretches the arm so the drawn fist tip reaches the attack box front (within 2 units)', () {
      const s = FoldedPrismArt.figureScale;
      final ext = extToReach(strikePose, boxFront / s);
      final p = FoldedPose.copy(strikePose)..ext = ext;
      expect(FoldedJoints(p).fistTip(p).dx * s, closeTo(boxFront, 2));
      expect(ext, inInclusiveRange(1.2, 2.0));
      // (The reference's 1.38 falls short in this skeleton: the reach is about 110 units.)
      final at138 = FoldedJoints(strikePose).fistTip(strikePose).dx;
      // ignore: avoid_print
      print('strike: ext ${ext.toStringAsFixed(2)} reaches the box front ${boxFront.toStringAsFixed(1)}; ext 1.38 reaches ${at138.toStringAsFixed(1)}');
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
      expect(FoldedJoints(p).fistTip(p).dx * FoldedPrismArt.figureScale, closeTo(boxFront, 2));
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
      final w = WalkCycle();
      w.advance(0);
      expect(w.phase, 0);
      w.advance(10);
      final after10 = w.phase;
      w.advance(20);
      expect(w.phase - after10, closeTo(2 * after10, 1e-9));
      w.advance(-30); // backing off moves it on just as much, the other way round
      expect(w.dir, -1);
      expect(w.phase, closeTo(6 * after10, 1e-9));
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

  test('drawing into a picture never throws: every state, both ways, with each item, folded and classic', () {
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
            for (final MapEntry(key: name, value: give) in items.entries) {
              final f = make(right: right);
              give(f);
              f
                ..state = state
                ..attackPhase = phase;
              if (state == FighterState.defeated) f.flash();
              for (var i = 0; i < 4; i++) {
                f.art.update(dt, f);
                f.position.x += 3;
              }
              f.art.impact();
              final recorder = PictureRecorder();
              expect(() => f.art.render(Canvas(recorder), f), returnsNormally, reason: '$state $phase ${right ? 'right' : 'left'} $name folded $folded');
              recorder.endRecording().dispose();
            }
          }
        }
      }
    }
    FoldedArt.useFoldedArt = true;
  });

  test('the switch starts on the folded art in QA and dev, and on the classic art in prod', () {
    expect(FoldedArt.defaultFor('qa'), isTrue);
    expect(FoldedArt.defaultFor('dev'), isTrue);
    expect(FoldedArt.defaultFor('prod'), isFalse);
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
