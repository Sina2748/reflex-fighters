import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';

const dt = 1 / 60;
const world = ArenaLayout.standard;
const floor = worldFloorY;
final leftWall = world.walls.firstWhere((w) => w.centreX < worldWidth / 2);
final leftSpring = world.springs.firstWhere((s) => s.centreX < worldWidth / 2);
final leftPit = world.pits.firstWhere((p) => p.centreX < worldWidth / 2);
final leftFan = world.fans.firstWhere((f) => f.blowsRight);

/// A fighter on the floor at [x] in [layout], feeling [hazards].
Fighter make(double x, Hazards? hazards, {ArenaLayout layout = world, bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, floor),
    arena: layout)
  ..hazards = hazards;

/// Hazards with only the kinds named switched on.
Hazards only({bool walls = false, bool springs = false, bool fans = false, bool pits = false, ArenaLayout layout = world}) =>
    Hazards(layout)
      ..wallsOn = walls
      ..springsOn = springs
      ..fansOn = fans
      ..pitsOn = pits;

/// Step [f] (and the hazards' clock) for [seconds], against an opponent who stands far away.
void run(Fighter f, Hazards h, double seconds, {Fighter? other, void Function()? each}) {
  final o = other ?? make(f.position.x < worldWidth / 2 ? world.maxX : world.minX, null);
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    h.update(dt);
    f.step(dt, o);
  }
}

/// A 2 PLAYERS match in [layout] with fighters at [x1] and [x2], skipped to "FIGHT!".
MatchController fight(double x1, double x2, {ArenaLayout layout = world}) {
  final m = MatchController(make(x1, null, layout: layout), make(x2, null, layout: layout, facingRight: false),
      random: Random(1))
    ..start(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  return m;
}

void main() {
  group('the layout', () {
    test('everything is mirrored around the middle', () {
      bool mirrored(double x, Iterable<double> all) => all.any((o) => (o - (worldWidth - x)).abs() < 1e-9);
      for (final w in world.walls) {
        expect(mirrored(w.centreX, world.walls.map((o) => o.centreX)), isTrue);
      }
      for (final s in world.springs) {
        expect(mirrored(s.centreX, world.springs.map((o) => o.centreX)), isTrue);
      }
      for (final p in world.pits) {
        expect(mirrored(p.centreX, world.pits.map((o) => o.centreX)), isTrue);
      }
      expect(world.fans.map((f) => (f.x, f.blowsRight)).toSet(), {(leftFan.x, true), (worldWidth - leftFan.x, false)});
    });

    test('walls: 30 x 220 (too tall to jump), between each start and its outer wall, never between the fighters', () {
      for (final w in world.walls) {
        expect((w.width, w.height), (30, 220));
        expect(w.height, greaterThan(LedgeGraph.jumpPeak));
        final outside = w.centreX < FighterGame.p1StartX || w.centreX > FighterGame.p2StartX;
        expect(outside, isTrue);
      }
    });

    test('pits: 150 wide, at least 200 from the starts and the springs, never under a ledge end you walk off', () {
      final graph = LedgeGraph.of(world);
      for (final p in world.pits) {
        expect(p.width, 150);
        for (final x in [FighterGame.p1StartX, FighterGame.p2StartX, ...world.springs.map((s) => s.centreX)]) {
          expect((p.centreX - x).abs(), greaterThanOrEqualTo(200));
        }
        for (final l in world.ledges) {
          for (final left in [true, false]) {
            if (graph.landingAfterWalkOff(l, left: left) != null) continue; // lands on another ledge
            final x = left ? l.left - 1 : l.right + 1;
            expect(x < p.left - 30 || x > p.right + 30, isTrue, reason: 'walking off x ${l.centreX} lands in the pit');
          }
        }
      }
    });
  });

  group('breakable walls', () {
    test('a punch does 1, a stick 2, a dart 1, a blast 3; 3 breaks it, and the scraps fade in 0.5 s', () {
      final h = Hazards(world);
      expect(h.damageWall(leftWall, Hazards.punchDamage), isFalse);
      expect(h.damageWall(leftWall, Hazards.dartDamage), isFalse);
      expect((h.damageOf(leftWall), h.isStanding(leftWall)), (2, true));
      expect(h.damageWall(leftWall, Hazards.punchDamage), isTrue);
      expect(h.isStanding(leftWall), isFalse);
      expect(h.standingWalls, isNot(contains(leftWall)));
      expect(h.crumbleAge(leftWall), 0);
      h.update(Hazards.crumbleTime + 0.01);
      expect(h.crumbleAge(leftWall), isNull); // gone for the rest of the round
      expect(Hazards.stickDamage, 2);
      final other = world.walls.last;
      expect(h.damageWall(other, Hazards.bombDamage), isTrue); // a blast breaks one at once
    });

    test('it stops a fighter, who turns to face it when walking into it (whoever is behind)', () {
      final h = only(walls: true);
      final f = make(leftWall.right + 60, h, facingRight: true);
      f.input.left = true;
      run(f, h, 0.5, other: make(1550, null)); // the opponent is to the right
      expect(f.body.left, closeTo(leftWall.right, 0.001));
      expect(f.facingRight, isFalse); // facing the wall, to punch it
    });

    test('punching it damages it and never counts as a hit on anyone; three punches knock it down', () {
      final m = fight(leftWall.left - 30 - 10, FighterGame.p2StartX); // in the corner, right next to the wall
      final w = leftWall;
      for (var punch = 1; punch <= 3; punch++) {
        m.p1.input.attackPressed = true;
        for (var t = 0.0; t < 0.6; t += dt) {
          m.update(dt);
        }
        expect(m.hazards.damageOf(w), punch);
      }
      expect(m.hazards.isStanding(w), isFalse);
      expect((m.phase, m.p2.state != FighterState.defeated), (MatchPhase.fighting, true));
      m.p1.input.right = true; // and the way is open
      for (var t = 0.0; t < 0.5; t += dt) {
        m.update(dt);
      }
      expect(m.p1.position.x, greaterThan(w.right));
    });

    test('a fan\'s wind blows over it: someone right behind it is blown away, the wall untouched', () {
      final m = fight(leftWall.left - 30 - 2, leftWall.right + 30 + 2) // the wall between them, both touching it
        ..hazards.pitsOn = false;
      final start = m.p2.position.x;
      m.p1.pickUpFan();
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < 0.7; t += dt) {
        m.update(dt);
      }
      expect(m.p2.position.x - start, closeTo(Fighter.fanPush, 0.5));
      expect(m.hazards.damageOf(leftWall), 0);
    });

    test('a fan swing with nobody behind it does 1, like a punch', () {
      final m = fight(leftWall.left - 40, FighterGame.p2StartX);
      m.p1.pickUpFan();
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < 0.7; t += dt) {
        m.update(dt);
      }
      expect(m.hazards.damageOf(leftWall), 1);
    });

    test('a stick swing does 2', () {
      final m = fight(leftWall.left - 40, FighterGame.p2StartX);
      m.p1.pickUpStick();
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < 0.7; t += dt) {
        m.update(dt);
      }
      expect(m.hazards.damageOf(leftWall), 2);
    });

    test('a dart stops at it and does 1', () {
      final h = only(walls: true);
      final thrower = make(leftWall.left - 200, h, facingRight: true);
      final d = Dart.thrownBy(thrower);
      for (var t = 0.0; t < 1 && !d.landed; t += dt) {
        d.update(dt);
      }
      expect(d.x, lessThanOrEqualTo(leftWall.left));
      expect(h.damageOf(leftWall), 1);
    });

    test('a bomb bounces off it, and a blast that reaches it breaks it', () {
      final h = only(walls: true);
      final thrower = make(leftWall.left - 150, h, facingRight: true);
      final b = Bomb.thrownBy(thrower);
      var maxX = b.x;
      while (!b.update(dt)) {
        maxX = max(maxX, b.x);
      }
      expect(maxX, lessThanOrEqualTo(leftWall.left)); // never got through, bounced back

      // One lob away, on the other side, facing the opponent (in the corner): it comes down by the wall.
      final m = fight(leftWall.right + 400, 60);
      m.p1.pickUpBomb();
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < Bomb.fuseTime + 0.1; t += dt) {
        m.update(dt);
      }
      expect(m.hazards.isStanding(leftWall), isFalse);
    });

    test('every wall is whole again at the start of each round', () {
      final m = fight(FighterGame.p1StartX, FighterGame.p2StartX);
      m.hazards.damageWall(leftWall, Hazards.bombDamage);
      m.labEndRound(1);
      for (var t = 0.0; t < MatchController.roundOverTime + dt; t += dt) {
        m.update(dt);
      }
      expect(m.phase, MatchPhase.countdown);
      expect(m.hazards.isStanding(leftWall), isTrue);
    });
  });

  group('springs', () {
    /// Walk [f] onto the spring and record the highest it gets.
    double peakAfterSpring(Fighter f, Hazards h) {
      var peak = 0.0;
      f.input.left = true;
      run(f, h, 2.5, each: () {
        if (f.isAirborne) f.input.left = false; // no steering: straight up and down
        peak = max(peak, f.heightAboveFloor);
      });
      return peak;
    }

    test('walking onto one throws you straight up, above the high row (450)', () {
      final h = only(springs: true);
      final peak = peakAfterSpring(make(leftSpring.centreX + 60, h), h);
      expect(peak, greaterThan(ArenaLayout.highRow + 100));
      expect(peak, closeTo(LedgeGraph.springPeak, 15));
    });

    test('in the air you steer as in a jump, and you pass up through ledges and can land on them', () {
      const ledge = Ledge(centreX: 640, width: 240, height: 300);
      const layout = ArenaLayout(ledges: [ledge], springs: [Spring(centreX: 640)]);
      final h = only(springs: true, layout: layout);
      final f = make(700, h, layout: layout);
      f.input.left = true;
      var peak = 0.0;
      run(f, h, 2.5, each: () {
        if (f.isAirborne) f.input.left = false;
        peak = max(peak, f.heightAboveFloor);
      });
      expect(peak, greaterThan(ledge.height));
      expect(f.standingLedge, ledge); // came down onto it

      final g = make(leftSpring.centreX + 60, only(springs: true));
      g.input.left = true;
      final start = g.position.x;
      var steered = false;
      run(g, g.hazards!, 1.5, each: () {
        if (g.isAirborne) {
          g.input.left = false;
          g.input.right = true;
          steered = g.position.x > start;
        }
      });
      expect(steered, isTrue);
    });

    test('a fighter must spend 0.5 s on the ground before the same spring throws them again', () {
      final h = only(springs: true);
      final f = make(leftSpring.centreX, h); // standing right on it
      var launches = 0, groundSinceLanding = 0.0, wasAirborne = false;
      final waits = <double>[];
      f.onSpring = () {
        launches++;
        if (launches > 1) waits.add(groundSinceLanding);
      };
      run(f, h, 5, each: () {
        if (wasAirborne && !f.isAirborne) groundSinceLanding = 0;
        if (!f.isAirborne) groundSinceLanding += dt;
        wasAirborne = f.isAirborne;
      });
      expect(launches, greaterThan(1));
      for (final w in waits) {
        expect(w, closeTo(Hazards.springCooldown, 2 * dt));
      }
    });

    test('the squash: flat when it fires, back up after a moment', () {
      final h = Hazards(world);
      expect(h.tryLaunch('someone', leftSpring), isTrue);
      expect(h.squash(leftSpring), 1);
      h.update(Hazards.squashTime);
      expect(h.squash(leftSpring), closeTo(0, 1e-9));
    });

    test('the ledge graph has spring moves, and every one works for a real fighter', () {
      final graph = LedgeGraph.of(world);
      var moves = 0;
      for (final s in world.springs) {
        for (final to in world.ledges) {
          if (!graph.canSpring(s, to)) continue;
          moves++;
          final h = only(springs: true);
          final me = make(s.centreX + (s.centreX < worldWidth / 2 ? 100 : -100), h);
          final brain = CpuBrain(CpuLevel.easy, random: Random(1));
          var there = false;
          run(me, h, 5, each: () {
            there |= !me.isAirborne && me.standingLedge == to;
            if (!there) brain.travel(me, to.centreX, to);
          });
          expect(there, isTrue, reason: 'spring at ${s.centreX} to the ledge at x ${to.centreX}, ${to.height} high');
        }
      }
      expect(moves, greaterThanOrEqualTo(4));
      final highOverLow = world.ledges.firstWhere((l) => l.height == ArenaLayout.highRow && l.centreX < 1000);
      expect(graph.canSpring(leftSpring, highOverLow), isTrue); // the spring reaches the high row
    });

    test('the CPU takes the spring when it is the shortest way up, but not through a standing wall', () {
      final graph = LedgeGraph.of(world);
      final high = world.ledges.firstWhere((l) => l.height == ArenaLayout.highRow && l.centreX < 1000);
      final inCorner = graph.nextMove(null, high, towardsX: high.centreX)!;
      expect(inCorner.isSpring, isTrue);
      final walledOff = graph.nextMove(null, high, towardsX: high.centreX, skipSprings: world.springs.toSet())!;
      expect(walledOff.isJump, isTrue);
    });
  });

  group('fans', () {
    test('they take turns: calm start, left warns 1 s then blows 3 s, 2 s still, right warns then blows 3 s...', () {
      final h = Hazards(world);
      final right = world.fans.firstWhere((f) => !f.blowsRight);
      (Fan?, bool, bool) at(double t) {
        h.fanClock = t;
        return (h.blowingFan, h.isWarning(leftFan), h.isWarning(right));
      }

      expect(at(0.5), (null, false, false));
      expect(at(1.5), (null, true, false));
      expect(at(2.5), (leftFan, false, false));
      expect(at(4.9), (leftFan, false, false));
      expect(at(5.5), (null, false, false));
      expect(at(6.5), (null, false, true));
      expect(at(7.5), (right, false, false));
      expect(at(10.5), (null, false, false));
      expect(at(11.5), (null, true, false));
      expect(at(12.5), (leftFan, false, false));
      expect(h.isSpinning(leftFan), isTrue);
    });

    test('the fan is drawn as tall as its wind, inside the world, and never over a spring', () {
      for (final fan in world.fans) {
        final drawn = FighterGame.fanDrawingBounds(fan);
        expect(floor - drawn.top, closeTo(Fan.zoneHeight, 15)); // as tall as the wind zone
        expect(floor - FighterGame.fanHeadCentre(fan).dy, closeTo(Fan.zoneHeight / 2, 1)); // guard centred ~130 up
        expect((drawn.left >= 0, drawn.right <= worldWidth), (true, true));
        final guard = Rect.fromCircle(center: FighterGame.fanHeadCentre(fan), radius: FighterGame.fanHeadRadius);
        final base = Rect.fromCenter(center: Offset(fan.x, floor - 5), width: FighterGame.fanBaseWidth, height: 10);
        for (final s in world.springs) {
          final spring = Rect.fromLTRB(s.left, floor - Spring.height - 5, s.right, floor); // the zigzag and its plate
          expect(guard.overlaps(spring), isFalse, reason: 'the guard covers the spring at ${s.centreX}');
          expect(base.overlaps(spring), isFalse, reason: 'the base covers the spring at ${s.centreX}');
        }
      }
      // Only a drawing: nothing about the fan is solid.
      expect(Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true,
              startPosition: Vector2(100, floor), arena: world)
          .solidBarriers
          .any((b) => b.centreX < 300 && b != leftWall), isFalse);
    });

    test('the Test Lab can make one blow all the time', () {
      final h = Hazards(world)..fanMode = FanMode.alwaysRight;
      for (final t in [0.0, 2.5, 6.0, 9.0]) {
        h.fanClock = t;
        expect(h.blowingFan!.blowsRight, isFalse);
      }
    });

    test('wind pushes a fighter on the ground at 220 px/s (half walking), in the air at 380 px/s, only in its zone', () {
      final h = only(fans: true)..fanMode = FanMode.alwaysLeft;
      final f = make(300, h);
      run(f, h, 1);
      expect(f.position.x, closeTo(300 + Hazards.groundPush, 1));

      final g = make(300, h);
      g.input.jumpPressed = true;
      final startX = g.position.x;
      var airTime = 0.0;
      run(g, h, 0.4, each: () {
        if (g.isAirborne) airTime += dt;
      });
      expect((g.position.x - startX) / airTime, closeTo(Hazards.airPush, 25));

      final outside = make(leftFan.x + Fan.reach + 200, h);
      run(outside, h, 1);
      expect(outside.position.x, leftFan.x + Fan.reach + 200);

      final walker = make(600, h);
      walker.input.left = true;
      run(walker, h, 1);
      expect(walker.position.x, closeTo(600 - (Fighter.walkSpeed - Hazards.groundPush), 1)); // still gets through, slowly
    });

    test('a thrown bomb is only nudged a little, so it still lands roughly where aimed', () {
      double landing(Hazards h) {
        final b = Bomb.thrownBy(make(150, h, facingRight: true));
        while (!b.landed) {
          b.update(dt);
        }
        return b.x;
      }

      final calm = landing(only());
      final windy = landing(only(fans: true)..fanMode = FanMode.alwaysLeft);
      expect(windy - calm, inExclusiveRange(5, 45));
    });
  });

  group('pits', () {
    test('walking into one is a KO ("POP!")', () {
      final h = only(pits: true);
      final f = make(leftPit.right + 80, h);
      var popped = 0;
      f.onPit = () => popped++;
      f.input.left = true;
      run(f, h, 1);
      expect((f.state, f.fellInPit, popped), (FighterState.defeated, true, 1));
      expect(f.position.x, lessThanOrEqualTo(leftPit.right));
    });

    test('landing in one is a KO', () {
      const pit = Pit(centreX: 640);
      const layout = ArenaLayout(pits: [pit]);
      final h = only(pits: true, layout: layout);
      final f = make(400, h, layout: layout);
      f.input
        ..right = true
        ..jumpPressed = true;
      var flewOver = false;
      run(f, h, 1.2, each: () => flewOver |= f.isAirborne && pit.isOver(f.position.x));
      expect(flewOver, isTrue);
      expect((f.state, f.fellInPit), (FighterState.defeated, true));
    });

    test('being blown into one by a fan is a KO', () {
      final h = only(fans: true, pits: true)..fanMode = FanMode.alwaysLeft;
      final f = make(leftPit.left - 30, h);
      run(f, h, 1);
      expect((f.state, f.fellInPit), (FighterState.defeated, true));
    });

    test('both falling in on the same frame is a draw; one falling in gives the round to the other', () {
      const layout = ArenaLayout(pits: [Pit(centreX: 400), Pit(centreX: 880)]);
      final m = fight(520, 760, layout: layout);
      m.p1.input.left = true;
      m.p2.input.right = true;
      while (m.phase == MatchPhase.fighting) {
        m.update(dt);
      }
      expect((m.lastRoundWinner, m.p1.fellInPit, m.p2.fellInPit), (0, true, true));
      expect(m.banner, 'DOUBLE KO! DRAW'); // (not "TIME!": the clock didn't run out)

      final n = fight(520, 760, layout: layout);
      n.p1.input.left = true;
      while (n.phase == MatchPhase.fighting) {
        n.update(dt);
      }
      expect((n.lastRoundWinner, n.p2Wins), (2, 1));
    });

    test('in Survival, losing to a pit ends the run like losing to a punch', () {
      final m = MatchController(make(leftPit.right + 60, null), make(FighterGame.p2StartX, null, facingRight: false),
          random: Random(1), cpu: CpuBrain(const CpuLevel(reactionTime: 1, blockChance: 0, attackRange: 50, aggression: 0)))
        ..start(GameMode.survival);
      for (var t = 0.0; t < 6 && m.phase != MatchPhase.matchOver; t += dt) {
        if (m.phase == MatchPhase.fighting) m.p1.input.left = true;
        m.update(dt);
      }
      expect((m.phase, m.run.beaten, m.p1.fellInPit), (MatchPhase.matchOver, 0, true));
    });

    test('items never appear over a pit', () {
      final p1 = make(FighterGame.p1StartX, null), p2 = make(FighterGame.p2StartX, null);
      for (var seed = 0; seed < 400; seed++) {
        final s = StickPickup(random: Random(seed));
        final x = s.spawnX(p1.position.x, p2.position.x,
            from: world.minX, to: world.maxX, barriers: world.walls, pits: world.pits)!;
        for (final pit in world.pits) {
          expect(x < pit.left - StickPickup.stickWidth / 2 || x > pit.right + StickPickup.stickWidth / 2, isTrue);
        }
      }
    });
  });

  group('the CPU', () {
    test('walking back and forth across the world 50 times (fans off), it never falls in a pit', () {
      final h = only(springs: true, pits: true);
      final me = make(FighterGame.p1StartX, h);
      final brain = CpuBrain(CpuLevel.easy, random: Random(2));
      final r = Random(3);
      var crossings = 0;
      for (var trip = 0; trip < 50; trip++) {
        final goRight = trip.isEven;
        final tx = goRight ? 2000 + r.nextDouble() * 150 : 250 + r.nextDouble() * 150;
        var t = 0.0;
        while (t < 15 && !(me.standingLedge == null && !me.isAirborne && (me.position.x - tx).abs() < 20)) {
          brain.travel(me, tx, null);
          brain.guardPits(me);
          h.update(dt);
          me.step(dt, make(goRight ? world.minX : world.maxX, null));
          t += dt;
          expect(me.state, isNot(FighterState.defeated), reason: 'fell in at x ${me.position.x} on trip $trip');
        }
        expect(t, lessThan(15), reason: 'trip $trip did not get there');
        crossings += 2; // both pits lie between the two ends
      }
      expect(crossings, 100);
    });

    test('a standing wall in its way: it punches through', () {
      final m = fight(FighterGame.p1StartX, FighterGame.p2StartX);
      final brain = CpuBrain(CpuLevel.easy, random: Random(4));
      final target = leftWall.left - 50; // in the corner behind the wall (clear of the spring)
      var t = 0.0;
      while (t < 12 && !(m.p1.standingLedge == null && !m.p1.isAirborne && (m.p1.position.x - target).abs() < 20)) {
        brain.travel(m.p1, target, null);
        brain.guardPits(m.p1);
        m.update(dt);
        t += dt;
      }
      expect(m.hazards.isStanding(leftWall), isFalse);
      expect((m.p1.position.x - target).abs(), lessThan(20));
      expect(m.p1.state, isNot(FighterState.defeated));
    });
  });
}
