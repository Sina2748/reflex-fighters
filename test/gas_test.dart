import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/gas.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';

const dt = 1 / 60;
const floor = 600.0;

Fighter make(double x, {bool facingRight = true, ArenaLayout layout = ArenaLayout.empty}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, floor),
    arena: layout);

/// A match with fighters at [x1] and [x2], skipped to "FIGHT!" (2 PLAYERS, or
/// Survival with [cpuLevel] playing P2).
MatchController fight(double x1, double x2, {ArenaLayout layout = ArenaLayout.empty, CpuLevel? cpuLevel, int seed = 1}) {
  final p1 = make(x1, layout: layout), p2 = make(x2, facingRight: false, layout: layout);
  final m = cpuLevel == null
      ? MatchController(p1, p2, random: Random(seed))
      : MatchController(p1, p2,
          random: Random(seed), cpu: CpuBrain(cpuLevel, random: Random(seed)), levelFor: (_) => cpuLevel);
  m.start(cpuLevel == null ? GameMode.twoPlayer : GameMode.survival);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  return m;
}

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9 && m.phase == MatchPhase.fighting; t += dt) {
    each?.call();
    m.update(dt);
  }
}

/// The CPU stands still for a moment (a dash it started on the first frame
/// is over), goes back to where it started, [setUp] runs, then it plays on.
void cpuPause(MatchController m, void Function() setUp) {
  final start = m.p2.position.x;
  m.labSetCpuFrozen(true);
  run(m, 0.3);
  m.p2.position.x = start;
  setUp();
  m.labSetCpuFrozen(false);
}

/// [owner] starts pouring (the trail it makes).
GasTrail startPour(MatchController m, Fighter owner) {
  owner.pickUpGasCan();
  owner.input.attackPressed = true;
  m.update(dt);
  expect(owner.isPouring, isTrue);
  return m.trails.last;
}

/// A trail of gasoline on the floor from [from] to [to] (poured by [owner],
/// who is put back where they were), already burning end to end unless [lit] is false.
GasTrail gasAt(MatchController m, Fighter owner, double from, double to, {bool lit = true}) {
  final home = owner.position.x;
  owner.position.x = from;
  final t = GasTrail.pouredBy(owner);
  for (var x = from; (to - x).abs() > 0.01;) {
    x += (to - x).clamp(-5.0, 5.0);
    owner.position.x = x;
    t.pourAt(owner);
  }
  owner.position.x = home;
  t.endPour();
  if (lit) {
    t
      ..light()
      ..age += GasTrail.fuseTime + dt; // the fuse has run to the end
  }
  m.trails.add(t);
  return t;
}

void main() {
  group('pouring', () {
    test('walking for 2 s pours a trail about walk speed x 2 long, in short stretches on the floor', () {
      final m = fight(100, 1200);
      final trail = startPour(m, m.p1);
      m.p1.input.right = true;
      run(m, 2.5);
      expect(trail.pouring, isFalse);
      expect(trail.pouredLength, closeTo(Fighter.walkSpeed * GasTrail.pourTime, 15));
      expect(trail.segments.last.right - trail.segments.first.left,
          closeTo(Fighter.walkSpeed * GasTrail.pourTime + GasTrail.puddleWidth, 15));
      for (final s in trail.segments) {
        expect(s.length, lessThanOrEqualTo(GasTrail.segmentLength + 1e-6));
        expect(s.ledge, isNull);
      }
      expect(m.p1.isPouring, isFalse); // the can is empty...
      expect(m.p1.holdsItem, isFalse); // ...and the hands are free again
    });

    test('walking back and forth over the same gasoline adds no new stretches', () {
      final m = fight(400, 1100);
      final trail = startPour(m, m.p1);
      for (var i = 0; i < 20; i++) {
        m.p1.input
          ..right = i.isEven
          ..left = i.isOdd;
        run(m, 0.08); // ~35 px one way, then back
      }
      expect(trail.segments.length, lessThanOrEqualTo(2));
      expect(trail.pouredLength, lessThan(GasTrail.segmentLength + 10));
    });

    test('standing still for 2 s makes one small puddle about 40 px wide', () {
      final m = fight(400, 1000);
      final trail = startPour(m, m.p1);
      run(m, 2.5);
      expect(trail.segments.length, 1);
      expect(trail.segments.single.right - trail.segments.single.left, closeTo(GasTrail.puddleWidth, 0.01));
    });

    test('a jump leaves a gap: nothing is poured in the air', () {
      final m = fight(100, 1200);
      final trail = startPour(m, m.p1);
      m.p1.input.right = true;
      run(m, 0.5);
      final takeOff = m.p1.position.x;
      m.p1.input.jumpPressed = true;
      run(m, 0.2);
      expect(m.p1.isAirborne, isTrue);
      run(m, 1.5);
      final landed = trail.segments.where((s) => s.lo > takeOff + 100).first.lo;
      // No gasoline anywhere between take-off and landing.
      for (final s in trail.segments) {
        expect(s.right <= takeOff + GasTrail.puddleWidth / 2 + 1 || s.left >= landed - GasTrail.puddleWidth / 2 - 1, isTrue);
      }
      expect(landed - takeOff, greaterThan(200)); // (a jump carries ~280 px)
      expect(trail.pouredLength, lessThan(Fighter.walkSpeed * GasTrail.pourTime - 150));
    });

    test('a trail can go from the floor onto a ledge and back down', () {
      const ledge = Ledge(centreX: 700, width: 300, height: 120); // 550-850
      const layout = ArenaLayout(ledges: [ledge]);
      final m = fight(400, 1200, layout: layout);
      final trail = startPour(m, m.p1);
      m.p1.input.right = true;
      run(m, 0.3);
      m.p1.input.jumpPressed = true; // up onto the ledge, walking on, then off its far end
      run(m, 1.7);
      final on = {for (final s in trail.segments) s.ledge};
      expect(on, containsAll([null, ledge]));
      final onLedge = trail.segments.where((s) => s.ledge == ledge);
      expect(onLedge.every((s) => s.lo >= ledge.left - 1 && s.hi <= ledge.right + 1), isTrue);
      expect(trail.surfaceY(onLedge.first), floor - ledge.height);
      // When it burns, feet on the ledge are caught; someone on the floor under it is not.
      run(m, GasTrail.igniteDelay + GasTrail.fuseTime + dt);
      expect(trail.isLit, isTrue);
      final onTop = make(ledge.centreX, layout: layout)..position.y = floor - ledge.height;
      final below = make(ledge.centreX, layout: layout);
      onTop.step(0, below); // (settles it standing on the ledge)
      expect(onTop.standingLedge, ledge);
      expect(trail.burns(onTop), trail.segments.any((s) => s.ledge == ledge && trail.touches(onTop, s)));
      expect(trail.burns(below), isFalse);
    });

    test('while pouring: no punching and no picking up, but walking, dashing, jumping and blocking all work', () {
      final m = fight(400, 1100);
      startPour(m, m.p1);
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(m.p1.state, isNot(FighterState.attacking));
      expect(m.p1.isPouring, isTrue);
      expect(m.p1.canPickUp, isFalse);
      m.p1.input.block = true;
      run(m, dt);
      expect(m.p1.isBlocking, isTrue);
      m.p1.input.block = false;
      m.p1.input.dashPressed = true;
      run(m, dt);
      expect(m.p1.state, FighterState.dashing);
      run(m, 0.7);
      m.p1.input.jumpPressed = true;
      run(m, dt);
      expect(m.p1.isAirborne, isTrue);
      expect(m.p1.isPouring, isTrue);
    });

    test('punched while pouring: a KO as usual, and what was poured stays (it still lights)', () {
      final m = fight(400, 1100);
      final trail = startPour(m, m.p1);
      m.p1.input.right = true;
      run(m, 0.5);
      m.p1.takeHit();
      run(m, dt);
      expect(m.p1.isPouring, isFalse);
      expect(trail.pouring, isFalse);
      expect(trail.pouredLength, greaterThan(150));
      expect(m.trails, contains(trail));
    });
  });

  group('fire', () {
    test('it lights exactly 1 s after the pour ends (flickering for the 0.5 s before) and burns 6 s', () {
      final m = fight(400, 1000);
      final trail = startPour(m, m.p1);
      run(m, GasTrail.pourTime + 0.1);
      expect(trail.pouring, isFalse);
      m.p1.position.x = 200; // (out of the way of its own fire)
      final ended = trail.pourEndedAt!;
      var warnedAt = double.infinity;
      while (!trail.isLit && m.phase == MatchPhase.fighting) {
        if (trail.isWarning) warnedAt = min(warnedAt, trail.age);
        run(m, dt);
      }
      expect(trail.age - ended, closeTo(GasTrail.igniteDelay, dt + 1e-9));
      expect(trail.igniteAt! - warnedAt, closeTo(GasTrail.warnTime, dt + 1e-9));
      final litAt = trail.age;
      while (trail.isBurningAnywhere && m.phase == MatchPhase.fighting) {
        run(m, dt);
      }
      expect(trail.age - litAt, closeTo(GasTrail.burnTime, dt + 1e-9));
      run(m, GasTrail.ashTime + dt); // the ash fades, then it's gone
      expect(m.trails, isEmpty);
    });

    test('the fire runs along the trail like a fuse, first drop to last, over 0.3 s', () {
      final m = fight(100, 1200);
      final trail = startPour(m, m.p1);
      m.p1.input.right = true;
      run(m, 2.5);
      final first = trail.litAt(trail.segments.first)!, last = trail.litAt(trail.segments.last)!;
      expect(first, trail.igniteAt);
      expect(last - first, closeTo(GasTrail.fuseTime, 0.02));
    });

    test('walking into fire is a KO ("WHOOSH!"): it can\'t be blocked, and the round goes to the other fighter', () {
      final m = fight(200, 600);
      gasAt(m, m.p1, 380, 420);
      final burned = <Fighter>[];
      m.onBurn = burned.add;
      m.p2.input
        ..left = true
        ..block = false;
      run(m, 2);
      expect(burned, [m.p2]);
      expect((m.p2.state, m.p2.fellInFire), (FighterState.defeated, true));
      expect(m.p2.position.x, closeTo(420 + GasTrail.puddleWidth / 2 + GasTrail.footHalfWidth, 8)); // as soon as the feet touch it
      expect((m.phase, m.lastRoundWinner), (MatchPhase.roundOver, 1));
    });

    test('blocking doesn\'t help', () {
      final m = fight(200, 400);
      gasAt(m, m.p1, 380, 420);
      m.p2.input.block = true;
      run(m, dt);
      expect(m.p2.state, FighterState.defeated);
    });

    test('landing in fire is a KO, but not while still in the air', () {
      final m = fight(100, 700);
      gasAt(m, m.p1, 300, 500);
      final inAir = <bool>[];
      m.onBurn = (f) => inAir.add(f.isAirborne);
      m.p2.input
        ..left = true
        ..jumpPressed = true;
      run(m, 1.5);
      expect(m.p2.fellInFire, isTrue);
      expect(inAir, [false]);
    });

    test('jumping over fire is safe', () {
      final m = fight(100, 700);
      gasAt(m, m.p1, 520, 580); // fire from 500 to 600
      m.p2.input
        ..left = true
        ..jumpPressed = true;
      run(m, 1.0);
      expect(m.p2.state, isNot(FighterState.defeated));
      expect(m.p2.position.x, lessThan(500 - GasTrail.footHalfWidth));
    });

    test('shoved into fire is a KO', () {
      final m = fight(600, 600 + Fighter.bodyWidth + 40);
      gasAt(m, m.p1, 880, 960);
      m.p1.input.dashPressed = true;
      run(m, 1);
      expect((m.p2.state, m.p2.fellInFire), (FighterState.defeated, true));
      expect(m.p2.sinceShoved, lessThan(1));
    });

    test('blown into fire by a desk fan is a KO', () {
      const layout = ArenaLayout(fans: [Fan(x: 80, blowsRight: true)]);
      final m = fight(1150, 400, layout: layout);
      m.hazards.fanMode = FanMode.alwaysLeft; // the left fan blows right, all the time
      gasAt(m, m.p1, 660, 700);
      run(m, 3);
      expect((m.p2.state, m.p2.fellInFire), (FighterState.defeated, true));
      expect(m.p1.state, isNot(FighterState.defeated));
    });

    test('the pourer is burned by their own fire too', () {
      final m = fight(400, 1000);
      startPour(m, m.p1);
      run(m, 6); // stands in the puddle the whole time
      expect((m.p1.state, m.p1.fellInFire), (FighterState.defeated, true));
      expect(m.lastRoundWinner, 2);
    });

    test('both in fire on the same frame: a draw (DOUBLE KO! DRAW)', () {
      final m = fight(300, 700);
      final a = gasAt(m, m.p1, 300, 300, lit: false), b = gasAt(m, m.p2, 700, 700, lit: false);
      run(m, dt);
      expect(m.phase, MatchPhase.fighting);
      a.light();
      b.light(); // two puddles, each lighting whole at once
      run(m, dt);
      expect((m.p1.state, m.p2.state), (FighterState.defeated, FighterState.defeated));
      expect((m.lastRoundWinner, m.banner), (0, 'DOUBLE KO! DRAW'));
    });

    test('a bomb blast that reaches unlit gasoline lights it at once', () {
      final m = fight(100, 700);
      final trail = gasAt(m, m.p1, 300, 340, lit: false);
      m.bomb = Bomb.thrownBy(m.p2, hold: Bomb.holdFor(384)); // P2 faces left: it lands ~384 px ahead, around x 316
      expect(m.p2.facingRight, isFalse);
      run(m, 1);
      expect(m.bomb, isNull);
      expect(trail.isLit, isTrue);
      expect(trail.igniteAt!, lessThan(trail.pourEndedAt! + GasTrail.igniteDelay - 0.2)); // before it would have
    });

    test('fire that reaches an armed mine sets it off', () {
      final m = fight(200, 1100);
      m.p1.position.x = 520;
      final mine = Mine.placedBy(m.p1)..age = Mine.armTime;
      m.mines.add(mine);
      m.p1.position.x = 200;
      final trail = gasAt(m, m.p1, 480, 500, lit: false);
      final bursts = <Mine>[];
      m.onMineBurst = (b, _) => bursts.add(b);
      run(m, 0.2);
      expect(m.mines, [mine]); // unlit gasoline does nothing to it
      trail.light();
      run(m, 2 * dt);
      expect(bursts, [mine]);
      expect(m.mines, isEmpty);
    });

    test('fire and gasoline pass under paper walls and the screen, and don\'t harm them', () {
      const wall = Barrier(centreX: 640, width: 30, height: 400);
      const layout = ArenaLayout(walls: [wall], barriers: [Barrier(centreX: 900, width: 40, height: 100)]);
      final m = fight(100, 1200, layout: layout);
      gasAt(m, m.p1, 560, 980);
      run(m, 1);
      expect(m.hazards.isStanding(wall), isTrue);
      expect(m.hazards.hitsOf(wall), 0);
    });

    test('nothing is left at the end of the round: no gasoline, fire, can or pour', () {
      final m = fight(300, 1000);
      startPour(m, m.p1);
      m.p1.input.right = true;
      run(m, 1);
      gasAt(m, m.p2, 900, 950);
      m.gasCanPickup.place(600);
      m.labEndRound(2);
      expect(m.trails, isNotEmpty); // (still burning on screen under the round-over banner...)
      for (var t = 0.0; t < MatchController.roundOverTime + dt; t += dt) {
        m.update(dt);
        expect(m.p2.state, isNot(FighterState.defeated)); // ...but it can't hurt anyone now
      }
      expect(m.phase, MatchPhase.countdown);
      expect(m.trails, isEmpty);
      expect(m.gasCanPickup.onFloor, isFalse);
      expect((m.p1.isPouring, m.p1.holdsGasCan), (false, false));
    });
  });

  group('gas can on the floor', () {
    test('the first one comes 4-7 s into a round; later ones 6-9 s after the last one\'s trail is gone', () {
      final a = make(100), b = make(1200);
      final can = GasCanPickup(random: Random(3));
      expect(can.waitLeft, inInclusiveRange(GasCanPickup.minWait, GasCanPickup.maxWait));
      while (!can.onFloor) {
        can.update(dt, [a, b]);
      }
      a.position.x = can.x!; // walks over it
      can.update(dt, [a, b]);
      expect(a.holdsGasCan, isTrue);
      a
        ..holdsGasCan = false
        ..pourLeft = 1; // pouring: still "out"
      for (var t = 0.0; t < 15; t += dt) {
        can.update(dt, [a, b], inUse: true); // ...and while its trail is on the ground
        expect(can.onFloor, isFalse);
      }
      a.pourLeft = 0;
      var wait = 0.0;
      while (!can.onFloor) {
        can.update(dt, [a, b]);
        wait += dt;
      }
      expect(wait, inInclusiveRange(GasCanPickup.laterMinWait, GasCanPickup.laterMaxWait + dt));
    });

    test('it drops in a match like the other items and counts towards the 5 on the floor', () {
      final m = fight(100, 1200, layout: ArenaLayout.standard);
      expect(m.items, contains(m.gasCanPickup));
      for (final other in m.items.where((i) => i != m.gasCanPickup)) {
        other
          ..dropWeight = 0 // (the quicker items would fill the 5 places on the floor before the can's first wait is over)
          ..reset();
      }
      run(m, GasCanPickup.maxWait + 0.1);
      expect(m.gasCanPickup.onFloor, isTrue);
    });
  });

  group('CPU and gas', () {
    test('how likely it notices gasoline (and mines): 30% at opponent 1, 10% more each, up to 85%; the demo 60%', () {
      expect(CpuLevel.forOpponent(1).noticeChance, closeTo(0.3, 1e-9));
      expect(CpuLevel.forOpponent(2).noticeChance, closeTo(0.4, 1e-9));
      expect(CpuLevel.forOpponent(6).noticeChance, closeTo(0.8, 1e-9));
      expect(CpuLevel.forOpponent(7).noticeChance, closeTo(0.85, 1e-9));
      expect(CpuLevel.forOpponent(15).noticeChance, closeTo(0.85, 1e-9));
      expect(CpuLevel.demo.noticeChance, 0.6);
    });

    const keen = CpuLevel(reactionTime: 0.07, blockChance: 0, attackRange: 100, aggression: 1);

    test('a CPU that noticed the fire never walks into it: it waits at a wide one...', () {
      for (var seed = 0; seed < 10; seed++) {
        final m = fight(300, 1000, cpuLevel: keen, seed: seed);
        late final GasTrail fire;
        cpuPause(m, () => fire = gasAt(m, m.p1, 550, 800));
        var touched = false;
        run(m, 5, each: () {
          touched |= fire.segments.any((s) => fire.touches(m.p2, s));
          fire.age = min(fire.age, GasTrail.fuseTime + 1); // (keeps it burning)
        });
        expect(touched, isFalse, reason: 'seed $seed');
        expect(m.p2.state, isNot(FighterState.defeated));
        expect(m.p2.position.x, greaterThan(800));
      }
    });

    test('...and jumps over a narrow one to get to you', () {
      for (var seed = 0; seed < 10; seed++) {
        final m = fight(300, 1000, cpuLevel: keen, seed: seed);
        late final GasTrail fire;
        cpuPause(m, () => fire = gasAt(m, m.p1, 640, 700));
        var crossed = false;
        run(m, 4, each: () {
          fire.age = min(fire.age, GasTrail.fuseTime + 1);
          crossed |= m.p2.position.x < 600;
        });
        expect(m.p2.fellInFire, isFalse, reason: 'seed $seed');
        expect(crossed, isTrue, reason: 'seed $seed');
      }
    });

    test('one that didn\'t notice it walks straight in', () {
      const blind = CpuLevel(reactionTime: 0.07, blockChance: 0, attackRange: 100, aggression: 1, noticeChance: 0);
      final m = fight(300, 1000, cpuLevel: blind);
      late final GasTrail fire;
      cpuPause(m, () => fire = gasAt(m, m.p1, 550, 800));
      run(m, 5, each: () => fire.age = min(fire.age, GasTrail.fuseTime + 1));
      expect(m.p2.fellInFire, isTrue);
    });

    test('with a gas can it pours while backing away from you, then gets off its trail before it lights', () {
      for (var seed = 0; seed < 10; seed++) {
        final m = fight(700, 1000, cpuLevel: keen, layout: const ArenaLayout(width: 2400), seed: seed);
        cpuPause(m, m.p2.pickUpGasCan);
        GasTrail? trail;
        run(m, 8, each: () {
          trail ??= m.trails.where((t) => t.owner == m.p2).firstOrNull;
          if (m.p2.isPouring) m.p1.input.left = m.p1.input.right = false;
        });
        expect(trail, isNotNull, reason: 'seed $seed');
        expect(trail!.pouredLength, greaterThan(300), reason: 'seed $seed');
        expect(trail!.segments.last.hi, greaterThan(trail!.segments.first.hi), reason: 'away from P1');
        expect(m.p2.fellInFire, isFalse, reason: 'seed $seed');
      }
    });

    test('poured into a corner, it walks back out along the trail (not into the wall)', () {
      final m = fight(100, 1000, cpuLevel: keen);
      late final GasTrail trail;
      cpuPause(m, () {
        m.p2.position.x = 1200;
        trail = gasAt(m, m.p2, 1000, ArenaLayout.empty.maxX, lit: false);
      });
      run(m, GasTrail.igniteDelay + 1);
      expect(trail.isLit, isTrue);
      expect(m.p2.fellInFire, isFalse);
    });
  });

  group('lit by the Test Lab', () {
    test('light all gasoline now', () {
      final m = fight(100, 1200);
      final a = gasAt(m, m.p1, 400, 500, lit: false), b = gasAt(m, m.p1, 700, 800, lit: false);
      m.labLightAllGas();
      expect((a.isLit, b.isLit), (true, true));
    });
  });
}
