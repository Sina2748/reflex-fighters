import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/scale.dart';

void main() {
  test('fighters are 25% smaller than the first version', () {
    expect(fighterScale, 0.75);
    final f = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 600));
    expect((f.size.x, f.size.y), (60, 120));
    expect(Fighter.attackReach, 52.5);
    expect(Fighter.stickReach, 120); // (97.5 before Task 5.10)
  });

  // Each size is the first version's number times fighterScale, so trying
  // 0.8 or 0.7 in scale.dart changes all of them together.
  test('every size, reach and push follows fighterScale', () {
    expect((Fighter.bodyWidth, Fighter.bodyHeight), (80 * fighterScale, 160 * fighterScale));
    expect(Fighter.attackReach, 70 * fighterScale);
    expect(Fighter.stickReach, 160 * fighterScale);
    expect(Fighter.sawReach, closeTo(54, 1e-9)); // (the drawn blade's tip: 45 px long, starting 9 px past the body)
    expect(Fighter.stickBlockPush, 60 * fighterScale);
    expect(Fighter.blockedKnockBack, 40 * fighterScale);
    expect(Bomb.blastRadius, 150 * fighterScale);
    expect(BombPickup.size, 36 * fighterScale);
    expect((StickPickup.stickWidth, StickPickup.stickHeight), (110 * fighterScale, 14 * fighterScale));
    expect((DartPickup.bundleWidth, DartPickup.bundleHeight), (40 * fighterScale, 22 * fighterScale));
    expect((Dart.width, Dart.height), (24 * fighterScale, 8 * fighterScale));
    expect(CpuBrain.threatRange, 160 * fighterScale);
    expect((CpuLevel.easy.attackRange, CpuLevel.hardest.attackRange), (130 * fighterScale, 140 * fighterScale));
  });

  test('speeds and the time in the air do not change', () {
    expect(Fighter.walkSpeed, 440);
    expect(Fighter.airSpeed, 400);
    expect(Fighter.dashSpeed, 1430);
    expect(2 * Fighter.jumpSpeed / Fighter.gravity, closeTo(0.70, 0.01)); // seconds in the air
    expect(Dart.speed, 900);
    expect(Bomb.maxDistance, 1000); // (Task 10.2: longer grenade throws)
  });
}
