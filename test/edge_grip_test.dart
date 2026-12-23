import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/hazards.dart';

// Task 8.2: edge grip. Surfaces hold a fighter a little past their ends ([Fighter.edgeGrip]), a walk off an
// edge leaves [Fighter.coyoteTime] to jump, and a fall lands up to [Fighter.landingGrip] past an end.

const dt = 1 / 60;
const floor = 600.0;
const ledge = Ledge(centreX: 500, width: 300, height: 120); // 350-650, top at 480

/// A fighter at [x], standing on [layout]'s floor (or [startHeight] up, on a ledge there), with its hazards.
Fighter make(double x, {ArenaLayout layout = const ArenaLayout(ledges: [ledge]), double startHeight = 0, bool right = true}) {
  final f = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: layout);
  if (startHeight > 0) f.moveToArena(layout, Vector2(x, floor), startHeight: startHeight);
  f.hazards = Hazards(layout);
  return f;
}

/// Far away: the other fighter, standing still.
Fighter nobody(ArenaLayout layout) => make(layout.maxX, layout: layout, right: false);

void step(Fighter f, Fighter other, {int frames = 1}) {
  for (var i = 0; i < frames; i++) {
    f.hazards!.update(dt);
    f.step(dt, other);
  }
}

void main() {
  test('the tuning numbers', () {
    expect((Fighter.edgeGrip, Fighter.coyoteTime, Fighter.landingGrip), (18, 0.10, 12));
  });

  test('standing still with the middle 17 px past a ledge end: still standing; 19 px past: it falls', () {
    for (final (past, stands) in [(17.0, true), (19.0, false)]) {
      const layout = ArenaLayout(ledges: [ledge]);
      final f = make(ledge.right + past, startHeight: ledge.height);
      step(f, nobody(layout), frames: 10);
      expect(f.standingLedge == ledge, stands, reason: '$past px past');
      expect(f.isAirborne || f.heightAboveFloor < ledge.height, !stands, reason: '$past px past');
    }
  });

  test('the left end too, and a floor block and a lift the same way', () {
    const block = SolidLedge(centreX: 900, height: 100, width: 160); // 820-980
    const layout = ArenaLayout(ledges: [ledge, block]);
    for (final (x, on) in [(ledge.left - 17, ledge), (block.right + 17, block), (block.left - 17, block)]) {
      final f = make(x, layout: layout, startHeight: on.height);
      step(f, nobody(layout), frames: 10);
      expect(f.standingLedge, on, reason: 'x $x');
    }
    const lift = MovingPlatform(fromX: 400, fromHeight: 100, toX: 400, toHeight: 300, width: 200); // 300-500
    const withLift = ArenaLayout(platforms: [lift]);
    final f = make(lift.fromX + lift.width / 2 + 17, layout: withLift, startHeight: lift.fromHeight);
    step(f, nobody(withLift), frames: 30);
    expect(f.standingLedge, isA<PlatformLedge>());
  });

  test('at the edge of a sea island: 17 px past dry ground is safe, 19 px is a SPLASH', () {
    const layout = ArenaLayout(sea: [Sea(fromX: 700, toX: 1000)]);
    for (final (past, falls) in [(17.0, false), (19.0, true)]) {
      final f = make(700 + past, layout: layout);
      step(f, nobody(layout), frames: 5);
      expect(f.fellInSea, falls, reason: '$past px past the water\'s edge');
      expect(f.state == FighterState.defeated, falls);
    }
    // Lava and the far side of the water the same.
    const lava = ArenaLayout(sea: [Sea(fromX: 200, toX: 500, lava: true)]);
    expect((make(500 - 17, layout: lava)..step(dt, nobody(lava))).fellInSea, isFalse);
    expect((make(500 - 19, layout: lava)..step(dt, nobody(lava))).fellInSea, isTrue);
  });

  test('Task 10.11: a pit of tacks has no grip: a foot on it is a knockout (each foot Fighter.footReach from the middle)', () {
    const pit = Pit(centreX: 640, width: 150); // 565-715
    const layout = ArenaLayout(pits: [pit]);
    expect(Fighter.footReach, 18);
    for (final (out, falls) in [
      (Fighter.footReach + 1, false), // both feet just outside its left edge: safe
      (Fighter.footReach - 1, true), // the front foot just over it: KO
      (-5.0, true), // (the middle over it)
    ]) {
      final f = make(pit.left - out, layout: layout);
      step(f, nobody(layout), frames: 5);
      expect(f.fellInPit, falls, reason: 'the middle $out px outside its left edge');
    }
    for (final (out, falls) in [(Fighter.footReach + 1, false), (Fighter.footReach - 1, true)]) {
      final f = make(pit.right + out, layout: layout); // (the right edge: the back foot)
      step(f, nobody(layout), frames: 5);
      expect(f.fellInPit, falls, reason: 'the middle $out px outside its right edge');
    }
  });

  test('Task 10.11: landing with one foot on a pit is a knockout; up on a ledge over it, or held up by a steady updraft, it isn\'t', () {
    const pit = Pit(centreX: 640, width: 150); // 565-715
    const layout = ArenaLayout(pits: [pit]);
    final f = make(pit.left - Fighter.footReach + 5, layout: layout)..position.y = 500; // (up in the air: one foot will come down on it)
    f.state = FighterState.jumping;
    var t = 0;
    while (!f.fellInPit && t++ < 120) {
      step(f, nobody(layout));
    }
    expect(f.fellInPit, isTrue);
    // Over it on a ledge: safe.
    const ledge = Ledge(centreX: 640, width: 240, height: 100);
    const above = ArenaLayout(pits: [pit], ledges: [ledge]);
    final g = make(640, layout: above)..position.y = 600 - 100;
    step(g, nobody(above), frames: 10);
    expect(g.fellInPit, isFalse);
  });

  /// Walk [f] right off [ledge]'s end, until coyote time starts.
  int walkOff(Fighter f, Fighter other) {
    var frames = 0;
    f.input.right = true;
    while (!f.inCoyoteTime) {
      step(f, other);
      expect(f.isAirborne, isFalse);
      expect(++frames, lessThan(120));
    }
    return frames;
  }

  test('walking off: a jump pressed 0.08 s after leaving the edge works; 0.12 s does not', () {
    const layout = ArenaLayout(ledges: [ledge]);
    for (final (wait, jumps) in [(0.08, true), (0.12, false)]) {
      final f = make(ledge.right - 40, startHeight: ledge.height), other = nobody(layout);
      walkOff(f, other);
      expect(f.position.x, greaterThan(ledge.right + Fighter.edgeGrip)); // (past the grip: off the edge)
      expect(f.heightAboveFloor, ledge.height); // ...but not falling yet
      step(f, other, frames: (wait / dt).round() - 1);
      f.input.jumpPressed = true;
      step(f, other);
      if (jumps) {
        expect(f.state, FighterState.jumping, reason: 'jump at $wait s');
        expect(f.verticalSpeed, lessThan(0)); // going up, from the ledge's height...
        step(f, other);
        expect(f.heightAboveFloor, greaterThan(ledge.height)); // ...(it rises from the next frame)
      } else {
        expect(f.verticalSpeed, greaterThan(0), reason: 'too late at $wait s: falling, no jump');
        expect(f.heightAboveFloor, lessThan(ledge.height));
      }
    }
  });

  test('walking off and not jumping: the fall starts once the coyote time is up', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final f = make(ledge.right - 40, startHeight: ledge.height), other = nobody(layout);
    walkOff(f, other);
    var held = 0;
    while (!f.isAirborne) {
      step(f, other);
      held++;
    }
    expect(held * dt, closeTo(Fighter.coyoteTime, dt + 1e-9));
    step(f, other, frames: 60);
    expect(f.heightAboveFloor, 0); // down on the floor
  });

  test('no coyote time after a shove: it falls at once', () {
    final victim = make(ledge.right - 60, startHeight: ledge.height, right: false);
    final shover = make(ledge.right - 200, startHeight: ledge.height);
    shover.input.dashPressed = true;
    var coyote = false;
    for (var i = 0; i < 40; i++) {
      victim.hazards!.update(dt);
      shover.step(dt, victim);
      victim.step(dt, shover);
      coyote = coyote || victim.inCoyoteTime;
    }
    expect(victim.isShoved || victim.sinceShoved < 1, isTrue);
    expect(coyote, isFalse);
    expect(victim.heightAboveFloor, lessThan(ledge.height));
  });

  test('a shove still knocks a fighter off a ledge into the sea', () {
    const high = Ledge(centreX: 500, width: 300, height: 100); // 350-650, the sea beyond its right end
    const layout = ArenaLayout(ledges: [high], sea: [Sea(fromX: 660, toX: 1100)]);
    final h = Hazards(layout);
    final victim = make(high.right - 60, layout: layout, startHeight: high.height, right: false)..hazards = h;
    final shover = make(high.right - 200, layout: layout, startHeight: high.height)..hazards = h;
    shover.input.dashPressed = true;
    for (var i = 0; i < 90; i++) {
      h.update(dt);
      shover.step(dt, victim);
      victim.step(dt, shover);
    }
    expect(victim.fellInSea, isTrue);
  });

  test('no coyote time after a spring or when the floor block under you breaks', () {
    // A spring up on the ledge, near its end: walking onto it throws you straight up.
    const spring = Spring(centreX: 610, baseHeight: 120);
    const withSpring = ArenaLayout(ledges: [ledge], springs: [spring]);
    final f = make(ledge.right - 120, layout: withSpring, startHeight: ledge.height);
    f.input.right = true;
    var coyote = false, thrown = false;
    for (var i = 0; i < 90; i++) {
      step(f, nobody(withSpring));
      coyote = coyote || f.inCoyoteTime;
      thrown = thrown || f.heightAboveFloor > ledge.height + 300;
      if (f.isAirborne) f.input.right = false;
    }
    expect(thrown, isTrue);
    expect(coyote, isFalse);

    // A paper floor block breaking under the feet: down at once.
    const block = SolidLedge(centreX: 640, height: 120, width: 160, material: WallMaterial.paper);
    const withBlock = ArenaLayout(ledges: [block]);
    final g = make(640, layout: withBlock, startHeight: block.height);
    step(g, nobody(withBlock), frames: 5);
    expect(g.standingLedge, block);
    g.hazards!.hit(block, blast: true);
    step(g, nobody(withBlock));
    expect(g.inCoyoteTime, isFalse);
    expect(g.isAirborne, isTrue);
  });

  test('landing with the middle 10 px past a ledge end lands on it; 14 px past misses it', () {
    const layout = ArenaLayout(ledges: [ledge]);
    for (final (past, lands) in [(10.0, true), (14.0, false)]) {
      final f = make(ledge.right + past);
      f.position.y = floor - ledge.height - 60; // above the ledge's top, dropping straight down
      final other = nobody(layout);
      final xs = <double>[];
      for (var i = 0; i < 60; i++) {
        step(f, other);
        xs.add(f.position.x);
      }
      expect(f.standingLedge == ledge, lands, reason: '$past px past');
      expect(f.heightAboveFloor, lands ? ledge.height : 0, reason: '$past px past');
      expect(xs.every((x) => x == ledge.right + past), isTrue); // (no sideways snap onto it)
    }
  });

  test('a hop straight up from 15 px past the end comes down on the same ledge again (the standing grip holds it)', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final f = make(ledge.right + 15, startHeight: ledge.height), other = nobody(layout);
    step(f, other, frames: 3);
    f.input.jumpPressed = true;
    step(f, other);
    expect(f.isAirborne, isTrue);
    step(f, other, frames: 60);
    expect(f.isAirborne, isFalse);
    expect(f.standingLedge, ledge);
    expect(f.heightAboveFloor, ledge.height);
    // From coyote time (already off the edge), a hop straight up does not save you: you come down past it.
    final g = make(ledge.right - 40, startHeight: ledge.height);
    walkOff(g, other);
    g.input
      ..right = false
      ..jumpPressed = true;
    step(g, other, frames: 80);
    expect(g.heightAboveFloor, 0);
  });

  test('the feet hold, but the drawn body stays where it is (only the standing check changed)', () {
    const layout = ArenaLayout(ledges: [ledge]);
    final f = make(ledge.right + 15, startHeight: ledge.height);
    step(f, nobody(layout), frames: 5);
    expect(f.position.x, ledge.right + 15);
    expect(f.heightAboveGround, 0); // its shadow on the ledge
  });
}
