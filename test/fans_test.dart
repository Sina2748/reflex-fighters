import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';

// Fans anywhere, any direction: updrafts lift, down fans push down, and the
// ledge graph (and the CPU) can ride an updraft up to a ledge.

const dt = 1 / 60;
const floor = 1230.0;

/// A tower: an updraft on the floor at x 600 lifting up to the ledge at 640 high (its wind stops 60 below it).
const updraft = Fan(x: 600, direction: FanDirection.up, alwaysOn: true, length: 580);
const target = Ledge(centreX: 600, width: 300, height: 640);
const tower = ArenaLayout(width: 2000, edgeMargin: 30, ceiling: floor, fans: [updraft], ledges: [target]);

Fighter make(double x, ArenaLayout layout, Hazards? hazards, {double height = 0}) {
  final f = Fighter(
      color: const Color(0xFF000000),
      input: PlayerInput(),
      facingRight: true,
      startPosition: Vector2(x, floor),
      arena: layout)
    ..hazards = hazards;
  f.position.y = floor - height;
  return f;
}

void step(Fighter f, Hazards h, double seconds, {void Function()? each}) {
  final other = make(1900, f.arena, null);
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    h.update(dt);
    f.step(dt, other);
  }
}

void main() {
  group('the wind zones', () {
    test('sideways fans keep 700 x 260 from what they stand on; up and down fans are 200 wide', () {
      expect(const Fan(x: 40, blowsRight: true).zone(floor), const Rect.fromLTWH(40, floor - 260, 700, 260));
      expect(const Fan(x: 900, blowsRight: false, height: 150).zone(floor), const Rect.fromLTWH(200, floor - 410, 700, 260));
      expect(updraft.zone(floor), const Rect.fromLTWH(500, floor - 580, 200, 580));
      const down = Fan(x: 1000, direction: FanDirection.down, height: 500, length: 500);
      expect(down.zone(floor), const Rect.fromLTWH(900, floor - 500, 200, 500));
      expect(const Fan(x: 0, direction: FanDirection.down, height: 300, length: 700).zone(floor).height, 300); // never below the floor
    });
  });

  group('updraft', () {
    test('it lifts a fighter standing in it at about 900 px/s, and they land on the ledge above', () {
      final h = Hazards(tower);
      final f = make(600, tower, h);
      step(f, h, 2 * dt);
      expect(f.isAirborne, isTrue);
      expect(f.verticalSpeed, closeTo(-Fan.upSpeed, 60));
      var landed = false;
      step(f, h, 3, each: () => landed |= !f.isAirborne && f.standingLedge == target);
      expect(landed, isTrue);
      expect(f.standingLedge, target);
      step(f, h, 1); // standing on it, it is not lifted off again
      expect((f.isAirborne, f.standingLedge), (false, target));
    });

    test('items in the air are nudged up a little; a fighter beside the wind is not lifted', () {
      final h = Hazards(tower);
      final thrower = make(400, tower, h);
      final d = Dart.thrownBy(thrower);
      final y0 = d.y;
      d.x = 600;
      d.update(dt * 2);
      expect(d.y, lessThan(y0)); // (it flies level at first: only the wind moved it up)
      final beside = make(900, tower, h);
      step(beside, h, 0.5);
      expect(beside.isAirborne, isFalse);
    });

    test('the ledge graph can ride it to the ledge, and the CPU does', () {
      final graph = LedgeGraph(tower);
      expect(graph.canJump(null, target), isFalse); // far too high to jump to
      expect(graph.canUpdraft(updraft, null, target), isTrue);
      expect(graph.route(null, target)!.single.isUpdraft, isTrue);
      expect(graph.route(null, target, updrafts: false), isNull); // (fans off)
      final h = Hazards(tower);
      final me = make(1100, tower, h);
      final brain = CpuBrain(const CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 1), random: Random(1));
      var there = false;
      step(me, h, 6, each: () {
        there |= !me.isAirborne && me.standingLedge == target;
        if (!there) brain.travel(me, target.centreX, target);
      });
      expect(there, isTrue);
    });

    test('a pit under an updraft that blows all the time is safe: the wind floats you over it', () {
      const layout = ArenaLayout(width: 2000, edgeMargin: 30, ceiling: floor, fans: [updraft], pits: [Pit(centreX: 600, width: 130)], ledges: [target]);
      final h = Hazards(layout);
      expect(h.steadyUpdraftOver(600), isTrue);
      final f = make(400, layout, h)..input.right = true;
      step(f, h, 1);
      expect(f.state, isNot(FighterState.defeated));
    });
  });

  group('down fan', () {
    const down = Fan(x: 1000, direction: FanDirection.down, height: 600, length: 600, alwaysOn: true);
    const layout = ArenaLayout(width: 2000, edgeMargin: 30, ceiling: floor, fans: [down]);

    test('it pushes a fighter in the air down at least 600 px/s (a jump under it hardly leaves the ground), and does nothing to one on the ground', () {
      final h = Hazards(layout);
      final falling = make(1000, layout, h, height: 400); // in the air over the floor (it finds out on its first frame)
      step(falling, h, 2 * dt);
      expect(falling.verticalSpeed, greaterThanOrEqualTo(Fan.downSpeed));
      final jumper = make(1000, layout, h)..input.jumpPressed = true;
      var highest = 0.0;
      step(jumper, h, 0.5, each: () => highest = max(highest, jumper.heightAboveFloor));
      expect(highest, lessThan(30)); // (a jump climbs ~195 px)
      final stander = make(1000, layout, h);
      step(stander, h, 0.5);
      expect((stander.isAirborne, stander.position.y), (false, floor));
    });

    test('the CPU won\'t jump a pit while a down fan over it blows (or is about to); it does in the calm', () {
      const pitFan = Fan(x: 1000, direction: FanDirection.down, height: 600, length: 600); // takes turns
      const pitLayout = ArenaLayout(width: 2000, edgeMargin: 30, ceiling: floor, fans: [pitFan], pits: [Pit(centreX: 1000)]);
      final h = Hazards(pitLayout)..fanClock = Hazards.firstBlowAt + 0.5; // blowing
      expect(h.downDraftOver(1000, floor), isTrue);
      final me = make(700, pitLayout, h);
      final brain = CpuBrain(CpuLevel.easy, random: Random(1));
      for (var t = 0.0; t < 2; t += dt) {
        brain.travel(me, 1400, null);
        brain.guardPits(me);
        me.step(dt, make(1900, pitLayout, null));
        h.fanClock = Hazards.firstBlowAt + 0.5; // (kept blowing)
      }
      expect(me.position.x, lessThan(1000 - 75)); // waited at the edge
      h.fanClock = Hazards.firstBlowAt + Hazards.blowTime + 0.2; // calm (and not warning)
      expect(h.downDraftOver(1000, floor), isFalse);
      var crossed = false;
      for (var t = 0.0; t < 3 && !crossed; t += dt) {
        brain.travel(me, 1400, null);
        brain.guardPits(me);
        me.step(dt, make(1900, pitLayout, null));
        crossed = me.position.x > 1100 && !me.isAirborne;
      }
      expect(crossed, isTrue);
      expect(me.state, isNot(FighterState.defeated));
    });
  });

  group('taking turns', () {
    test('fans that take turns blow in pairs, one after the other; one that blows all the time never stops or warns', () {
      const a = Fan(x: 40, blowsRight: true), b = Fan(x: 1960, blowsRight: false);
      const steady = Fan(x: 1000, direction: FanDirection.up, alwaysOn: true, length: 300);
      final h = Hazards(const ArenaLayout(width: 2000, fans: [a, b, steady]));
      h.fanClock = Hazards.firstBlowAt + 1;
      expect((h.isBlowing(a), h.isBlowing(b), h.isBlowing(steady)), (true, false, true));
      h.fanClock = Hazards.firstBlowAt + Hazards.blowTime + Hazards.pauseTime + 1;
      expect((h.isBlowing(a), h.isBlowing(b), h.isBlowing(steady)), (false, true, true));
      h.fanClock = Hazards.firstBlowAt + Hazards.blowTime + 0.5; // the calm
      expect((h.isBlowing(a), h.isBlowing(b), h.isBlowing(steady), h.isWarning(steady)), (false, false, true, false));
      h.onlySteadyFans = true;
      h.fanClock = Hazards.firstBlowAt + 1;
      expect((h.isBlowing(a), h.isBlowing(steady)), (false, true));
    });
  });

  test('an arena writes its fans as JSON, up and down ones included, and reads them back the same', () {
    final a = Arena.volcano2; // (it has an updraft)
    final text = a.toJsonText();
    expect(text, contains('"kind":"fan","x":2149,"height":0,"direction":"up","alwaysOn":true,"length":547'));
    final back = Arena.parse(text).layout.fans.single;
    expect((back.isUp, back.alwaysOn, back.length, back.x), (true, true, 547, 2149));
  });
}
