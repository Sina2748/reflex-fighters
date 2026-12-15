import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_art.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/scale.dart';

// Task 5.10: the paper chainsaw.

const dt = 1 / 60;
const floor = 600.0;

Fighter make(double x, {bool facingRight = true, ArenaLayout layout = ArenaLayout.empty}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, floor),
    arena: layout);

/// A 2 PLAYERS match with p1 at [x1] and p2 at [x2], skipped to "FIGHT!", with nothing dropping.
MatchController fight(double x1, double x2, {ArenaLayout layout = ArenaLayout.empty}) {
  final m = MatchController(make(x1, layout: layout), make(x2, facingRight: false, layout: layout), random: Random(1))
    ..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    m.update(dt);
  }
}

void step(Fighter f, double seconds, {Fighter? other}) {
  final o = other ?? make(2000, facingRight: false);
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    f.step(dt, o);
  }
}

/// [gap] px between the two bodies (p1 on the left facing p2).
double apart(double gap) => Fighter.bodyWidth + gap;

void main() {
  test('one size everywhere: the blade is 45 px held and on the floor; held, it starts just in front of the body and its tip is at sawReach (54)', () {
    expect(Fighter.sawBladeLength, 45);
    // On the floor: drawPaperSaw at fighterScale.
    expect((sawBladeEnd - sawBladeStart) * fighterScale, closeTo(45, 1e-9));
    expect(SawPickup.sawWidth, sawArtWidth * fighterScale); // (the pickup's box is the drawing)
    expect(SawPickup.sawHeight, sawArtHeight * fighterScale);
    // Held: the same drawing, placed at the fist's rest spot plus sawOffset (in the drawing's units from the feet).
    final front = Fighter.bodyWidth / 2 / fighterScale;
    final middle = front + FighterArt.restReach + FighterArt.sawOffset.dx;
    expect(middle - sawCentre.dx + sawBladeStart, closeTo(Fighter.sawBladeArt.left, 1e-9));
    expect(middle - sawCentre.dx + sawBladeEnd, closeTo(Fighter.sawBladeArt.right, 1e-9));
    expect(Fighter.sawBladeArt.width * fighterScale, closeTo(45, 1e-9));
    expect(Fighter.sawBladeArt.left * fighterScale - Fighter.bodyWidth / 2, closeTo(9, 1e-9)); // (where it started before)
    // The tip is at sawReach: 54 px past the body, just more than a punch, less than the stick.
    expect(Fighter.sawBladeArt.right * fighterScale - Fighter.bodyWidth / 2, closeTo(Fighter.sawReach, 1e-9));
    expect(Fighter.sawReach, closeTo(54, 1e-9));
    expect(Fighter.sawReach, greaterThan(Fighter.attackReach));
    expect(Fighter.sawReach, lessThan(Fighter.stickReach));
  });

  test('holding attack runs it; a touch before 0.15 s does nothing, after it is a KO at once', () {
    final m = fight(600, 600 + apart(20)); // well inside the blade
    m.p1.pickUpSaw();
    m.p1.input
      ..attackPressed = true
      ..attack = true;
    var t = 0.0;
    while (m.p2.state != FighterState.defeated && t < 1) {
      m.update(dt);
      t += dt;
      if (t < Fighter.sawStartup - dt / 2) expect(m.p2.state, isNot(FighterState.defeated), reason: 'cut too soon, at $t');
    }
    expect(m.p1.sawRunning || m.p1.state != FighterState.defeated, isTrue);
    expect(t, closeTo(Fighter.sawStartup + dt, dt + 1e-9));
    expect(m.p2.koCause, KoCause.saw);
    expect(Fighter.sawStartup, 0.15);
  });

  test('it reaches out to sawReach past the body, not further', () {
    for (final (gap, cuts) in [(Fighter.sawReach - 5, true), (Fighter.sawReach + 5, false)]) {
      final m = fight(600, 600 + apart(gap));
      m.p1.pickUpSaw();
      m.p1.input.attack = true;
      run(m, 0.4);
      expect(m.p2.state == FighterState.defeated, cuts, reason: 'gap $gap');
    }
  });

  test('blocking does nothing against it', () {
    final m = fight(600, 600 + apart(30));
    m.p2.input.block = true;
    run(m, dt);
    expect(m.p2.isBlocking, isTrue);
    m.p1.pickUpSaw();
    m.p1.input.attack = true;
    run(m, 0.3);
    expect(m.p2.state, FighterState.defeated);
  });

  test('while it runs the holder walks at 60% speed and can\'t jump; normal again after letting go', () {
    final f = make(400)..pickUpSaw();
    f.input
      ..attack = true
      ..right = true;
    step(f, dt);
    final x = f.position.x;
    step(f, 0.5);
    expect(f.position.x - x, closeTo(Fighter.walkSpeed * Fighter.sawSpeedFactor * 0.5, 5));
    f.input.jumpPressed = true;
    step(f, dt);
    expect(f.isAirborne, isFalse);
    expect(Fighter.sawSpeedFactor, 0.6);
    f.input.attack = false; // let go
    step(f, dt);
    expect(f.sawRunning, isFalse);
    final x2 = f.position.x;
    step(f, 0.5);
    expect(f.position.x - x2, closeTo(Fighter.walkSpeed * 0.5, 5));
    f.input.jumpPressed = true;
    step(f, dt);
    expect(f.isAirborne, isTrue);
  });

  test('2.0 s of fuel in all: it runs out and is gone; letting go keeps the rest for later', () {
    final f = make(400)..pickUpSaw();
    var empty = 0;
    f.onSawEmpty = () => empty++;
    f.input.attack = true;
    step(f, 0.5); // half a second...
    f.input.attack = false;
    step(f, 2); // ...a rest (no fuel used)...
    expect(f.sawFuel, closeTo(Fighter.sawFuelTime - 0.5, dt + 1e-9));
    f.input.attack = true;
    var t = 0.0;
    while (f.holdsSaw && t < 5) {
      step(f, dt);
      t += dt;
    }
    expect(t, closeTo(1.5, 2 * dt)); // ...then the remaining 1.5 s
    expect((f.holdsSaw, f.holdsItem, f.sawRunning, empty), (false, false, false, 1));
    expect(Fighter.sawFuelTime, 2);
  });

  test('it cuts a wall one hit per 0.25 s: paper at once, brick in 3 hits, cement never', () {
    for (final (material, standsAfter) in [
      (WallMaterial.paper, 0.0),
      (WallMaterial.brick, 2 * Hazards.sawHitEvery),
      (WallMaterial.cement, double.infinity),
    ]) {
      final wall = Barrier(centreX: 700, width: 30, height: 220, material: material);
      final m = fight(700 - 15 - 30 - 20, 1200, layout: ArenaLayout(walls: [wall])); // right up against it
      expect(m.hazards.isStanding(wall), isTrue);
      m.p1.pickUpSaw();
      m.p1.input.attack = true;
      // Until the blade first touches (start-up), then one hit per 0.25 s.
      var t = 0.0;
      double? touched;
      for (; t < 3 && m.hazards.isStanding(wall); t += 1 / 120) {
        m.update(1 / 120);
        if (touched == null && (m.hazards.hitsOf(wall) > 0 || !m.hazards.isStanding(wall) || (m.p1.sawCutting && m.p1.sawBox.overlaps(wall.rect(m.p1.floorY))))) touched = t;
      }
      if (standsAfter.isInfinite) {
        expect(m.hazards.isStanding(wall), isTrue, reason: '$material');
        expect(m.hazards.hitsOf(wall), 0, reason: '$material');
      } else {
        expect(m.hazards.isStanding(wall), isFalse, reason: '$material');
        expect(t - touched!, closeTo(standsAfter, 0.03), reason: '$material');
      }
    }
  });

  test('a punch from behind beats a running saw; a punch into its front loses', () {
    // From behind: p2 comes up behind p1, whose saw points the other way.
    final back = fight(600, 600 + apart(20));
    back.p1
      ..pickUpSaw()
      ..facingRight = false;
    back.p1.input.attack = true; // standing still with the saw running, pointing left (away from p2)
    back.p2.input.attackPressed = true;
    run(back, 0.4);
    expect(back.p1.state, FighterState.defeated);
    expect(back.p2.state, isNot(FighterState.defeated));

    // Into the front: the saw holder walks in, the other punches the moment it is in punch range: the blade (54 px) is longer, so it cuts first.
    final front = fight(600, 600 + apart(120));
    front.p1.pickUpSaw();
    front.p1.input.attack = true;
    run(front, Fighter.sawStartup + dt);
    var punched = false;
    for (var t = 0.0; t < 1 && front.p2.state != FighterState.defeated; t += dt) {
      front.p1.input.right = true;
      final gap = front.p2.position.x - front.p1.position.x - Fighter.bodyWidth;
      if (!punched && gap <= Fighter.attackReach) {
        front.p2.input.attackPressed = true;
        punched = true;
      }
      front.update(dt);
    }
    expect(front.p2.state, FighterState.defeated);
    expect(front.p2.koCause, KoCause.saw);
    expect(front.p1.state, isNot(FighterState.defeated));
  });

  test('a shove stops it, and it never runs while stunned', () {
    final f = make(400)..pickUpSaw();
    final shover = make(340);
    f.input.attack = true;
    step(f, 0.2, other: shover);
    expect(f.sawRunning, isTrue);
    f.shovedBy(shover);
    step(f, dt, other: shover);
    expect(f.sawRunning, isFalse);
  });

  test('only one chainsaw in the world at a time: none drops while one is held', () {
    final m = fight(300, 1200);
    m.sawPickup
      ..dropWeight = 1
      ..reset();
    m.p1.pickUpSaw();
    run(m, SawPickup.maxWait + SawPickup.laterMaxWait + 1);
    expect(m.sawPickup.onFloor, isFalse);
    expect(m.items.where((i) => i.kind == ItemKind.saw).length, 1);
  });

  test('S / Down throws it away (gone; its spawner starts the later wait)', () {
    final m = fight(300, 1200);
    m.sawPickup
      ..dropWeight = 1
      ..reset();
    m.p1.pickUpSaw();
    run(m, 0.5);
    expect(m.sawPickup.waitLeft, isNull);
    m.p1.input.throwAwayPressed = true;
    run(m, 2 * dt);
    expect((m.p1.holdsSaw, m.p1.holdsItem), (false, false));
    expect(m.sawPickup.waitLeft, inInclusiveRange(SawPickup.laterMinWait - 0.1, SawPickup.laterMaxWait));
  });

  test('in the air it runs at normal air steering, and it counts as the jump\'s air attack', () {
    final f = make(400)..pickUpSaw();
    f.input.jumpPressed = true;
    step(f, dt);
    f.input
      ..attack = true
      ..right = true;
    final x = f.position.x;
    step(f, 0.2);
    expect((f.isAirborne, f.sawRunning, f.airAttackUsed), (true, true, true));
    expect(f.position.x - x, closeTo(Fighter.airSpeed * 0.2, 6));
  });

  group('CPU', () {
    const keen = CpuLevel(reactionTime: 0.05, blockChance: 1, attackRange: 130 * fighterScale, aggression: 1);

    test('it keeps away from a player holding a chainsaw (and never blocks it)', () {
      final human = make(500)..pickUpSaw();
      final cpu = make(650, facingRight: false);
      final brain = CpuBrain(keen, random: Random(1));
      var blocked = false;
      for (var t = 0.0; t < 1; t += dt) {
        brain.think(dt, cpu, human);
        cpu.step(dt, human);
        human.step(dt, cpu);
        blocked |= cpu.isBlocking;
      }
      expect(cpu.position.x - human.position.x, greaterThanOrEqualTo(CpuBrain.sawKeepAway - 5));
      expect(blocked, isFalse);
    });

    test('with a chainsaw it walks at the player and runs it once they are close', () {
      final m = MatchController(make(300), make(900, facingRight: false),
          cpu: CpuBrain(keen, random: Random(1)), levelFor: (_) => keen, random: Random(1))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      m.p2.pickUpSaw();
      var ranFar = false;
      for (var t = 0.0; t < 4 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
        final d = (m.p2.position.x - m.p1.position.x).abs();
        if (m.p2.sawRunning && d > m.p2.size.x + Fighter.sawReach + CpuBrain.sawRunRange + 5) ranFar = true;
      }
      expect(m.p1.state, FighterState.defeated);
      expect(m.p1.koCause, KoCause.saw);
      expect(ranFar, isFalse); // it saves its fuel while the player is far
    });
  });

  group('its cutting zone is exactly the drawn blade (Task 6.5)', () {
    test('the zone is the blade, teeth included: in front of the body at hand height, the way it faces', () {
      final f = make(600)..pickUpSaw();
      final b = f.sawBox;
      expect(b.left, closeTo(600 + 52 * fighterScale, 1e-9));
      expect(b.right, closeTo(600 + Fighter.bodyWidth / 2 + Fighter.sawReach, 1e-9));
      expect((floor - b.bottom, floor - b.top), (94 * fighterScale, 110 * fighterScale));
      f.facingRight = false;
      expect(f.sawBox.right, closeTo(600 - 52 * fighterScale, 1e-9));
    });

    test('a fighter 1 px beyond the blade tip is safe; one overlapping the blade is knocked out', () {
      for (final (gap, cut) in [(Fighter.sawReach + 1, false), (Fighter.sawReach - 1, true)]) {
        final m = fight(600, 600 + apart(gap));
        m.p1.pickUpSaw();
        m.p1.input.attack = true;
        run(m, 0.5);
        expect(m.p2.state == FighterState.defeated, cut, reason: 'gap $gap');
      }
    });

    test('a fighter above the blade or below it is safe (and right in front of it is cut)', () {
      // Above: the other fighter on a low ledge just over the blade's top (100 px up; the blade is 70-83 px up).
      const ledgeAbove = ArenaLayout(width: 1280, edgeMargin: 60, ledges: [Ledge(centreX: 760, width: 180, height: 100)]);
      final above = fight(600, 600 + apart(10), layout: ledgeAbove);
      above.p2.position.y = floor - 100;
      above.p1.pickUpSaw();
      above.p1.input.attack = true;
      run(above, 0.5);
      expect(above.p2.body.bottom, lessThan(above.p1.sawBox.top));
      expect(above.p2.state, isNot(FighterState.defeated));
      // Below: the saw's holder up on a ledge 150 px high, the other on the floor beside it: the blade passes over their head.
      const ledgeBelow = ArenaLayout(width: 1280, edgeMargin: 60, ledges: [Ledge(centreX: 600, width: 180, height: 150)]);
      final below = fight(600, 600 + apart(10), layout: ledgeBelow);
      below.p1.position.y = floor - 150;
      below.p1.pickUpSaw();
      below.p1.input.attack = true;
      run(below, 0.5);
      expect(below.p1.sawBox.bottom, lessThan(below.p2.body.top));
      expect(below.p2.state, isNot(FighterState.defeated));
    });
  });
}
