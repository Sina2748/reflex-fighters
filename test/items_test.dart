import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_art.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';

const dt = 1 / 60;
const floor = 600.0;

Fighter make(double x, {bool facingRight = true, ArenaLayout layout = ArenaLayout.empty, double floorY = floor}) =>
    Fighter(
        color: const Color(0xFF000000),
        input: PlayerInput(),
        facingRight: facingRight,
        startPosition: Vector2(x, floorY),
        arena: layout);

/// A 2 PLAYERS match with fighters at [x1] and [x2], skipped to "FIGHT!".
MatchController fight(double x1, double x2, {ArenaLayout layout = ArenaLayout.empty}) {
  final m = MatchController(make(x1, layout: layout), make(x2, facingRight: false, layout: layout), random: Random(1))
    ..start(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  return m;
}

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    m.update(dt);
  }
}

/// P1 swings the fan at P2 (just in reach); returns P2's biggest one-frame move.
double swingFan(MatchController m, {double seconds = 0.8}) {
  m.p1.pickUpFan();
  m.p1.input.attackPressed = true;
  var biggest = 0.0;
  for (var t = 0.0; t < seconds; t += dt) {
    final before = m.p2.position.x;
    m.update(dt);
    biggest = max(biggest, (m.p2.position.x - before).abs());
  }
  return biggest;
}

void main() {
  group('paper fan', () {
    const gap = Fighter.bodyWidth + Fighter.fanReach - 10; // in reach of a fan swing, out of reach of a punch

    test('a hit does not knock out: it blows the other fighter back 260 px, as a slide (no frame over 40 px)', () {
      final m = fight(300, 300 + gap);
      final start = m.p2.position.x;
      final biggest = swingFan(m);
      expect(m.p2.state, isNot(FighterState.defeated));
      expect(m.phase, MatchPhase.fighting);
      expect(m.p2.position.x - start, closeTo(Fighter.fanPush, 0.5));
      expect(biggest, lessThanOrEqualTo(40));
      expect(biggest, closeTo(Fighter.fanPush / Fighter.fanPushTime * dt, 1)); // spread evenly over 0.25 s
    });

    test('a fighter in the air is blown 340 px', () {
      final m = fight(300, 300 + gap);
      final start = m.p2.position.x;
      m.p1.pickUpFan();
      m.p1.input.attackPressed = true;
      run(m, Fighter.windupTime - dt);
      m.p2.input.jumpPressed = true; // just off the floor as the swing comes out
      var wasAirborneWhenHit = false;
      for (var t = 0.0; t < 1; t += dt) {
        m.update(dt);
        if (m.p2.state == FighterState.stunned && m.p2.sinceBlown < dt / 2) wasAirborneWhenHit = m.p2.isAirborne;
      }
      expect(wasAirborneWhenHit, isTrue);
      expect(m.p2.position.x - start, closeTo(Fighter.fanAirPush, 0.5));
    });

    test('a pushed fighter can\'t act during the push, then recovers', () {
      final m = fight(300, 300 + gap);
      m.p1.pickUpFan();
      m.p1.input.attackPressed = true;
      var stunned = 0.0;
      for (var t = 0.0; t < 1; t += dt) {
        m.update(dt);
        if (m.p2.state == FighterState.stunned) stunned += dt;
      }
      expect(stunned, closeTo(Fighter.fanPushTime, 2 * dt));
      expect(m.p2.canAct, isTrue);
    });

    test('blocking a swing still pushes the blocker back a third as far, and the swinger is not stunned', () {
      final m = fight(300, 300 + gap);
      m.p2.input.block = true;
      run(m, dt);
      final start = m.p2.position.x;
      m.p1.pickUpFan();
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < 0.8; t += dt) {
        m.update(dt);
        expect(m.p1.state, isNot(FighterState.stunned));
      }
      expect(m.p2.position.x - start, closeTo(Fighter.fanBlockPush, 0.5));
      expect(m.p2.state, FighterState.blocking);
    });

    test('a barrier (or wall, or the world edge) stops the push', () {
      const layout = ArenaLayout(barriers: [Barrier(centreX: 500, width: 24, height: 80)]);
      final m = fight(300, 300 + gap, layout: layout);
      swingFan(m);
      expect(m.p2.body.right, closeTo(layout.barriers.single.left, 0.001));
    });

    test('blown into a pit: a KO for the one blown, and the round goes to the swinger', () {
      const layout = ArenaLayout(pits: [Pit(centreX: 560)]);
      final m = fight(300, 300 + gap, layout: layout);
      swingFan(m);
      expect((m.p2.state, m.p2.fellInPit), (FighterState.defeated, true));
      expect(m.p2.sinceBlown, lessThan(1)); // (how the simulations tell a fan push into a pit)
      expect((m.phase, m.lastRoundWinner), (MatchPhase.roundOver, 1));
    });

    /// P1 swings a fan with P2 standing at [dx], [dy] from P1 (dy < 0: higher);
    /// what the swing did, as the QA log says it ("hit", "missed: ...").
    String swingAt(double dx, {double dy = 0, ArenaLayout layout = ArenaLayout.empty}) {
      final m = fight(600, 1200, layout: layout);
      m.p2.position
        ..x = 600 + dx
        ..y = floor + dy;
      final said = <String>[];
      m.onFanSwing = (_, what) => said.add(what);
      m.p1.pickUpFan();
      m.p1.input.attackPressed = true;
      run(m, 0.6);
      expect(said.length, 1, reason: 'one line per swing');
      return said.single.split(' [').first;
    }

    test('it hits someone touching or overlapping you (even right on top of you)', () {
      for (final dx in <double>[0, 10, 30, Fighter.bodyWidth]) {
        expect(swingAt(dx), 'hit', reason: 'dx $dx');
      }
    });

    test('it hits someone a step above you, or below you', () {
      const step = Ledge(centreX: 700, width: 120, height: 120);
      const layout = ArenaLayout(ledges: [step]);
      expect(swingAt(100, dy: -step.height, layout: layout), 'hit'); // standing on the step next to you
      // You on the step, them on the floor next to it.
      final m = fight(700, 1200, layout: layout);
      m.p1.position.y = floor - step.height;
      m.p2.position.x = 820;
      var hit = false;
      m.onFanHit = (_) => hit = true;
      m.p1.pickUpFan();
      m.p1.input.attackPressed = true;
      run(m, 0.6);
      expect(m.p1.standingLedge, step);
      expect(hit, isTrue);
    });

    test('it hits wherever a punch from the same spot would hit, and 90 px past the body', () {
      Rect boxOf(bool fan, Fighter other) {
        final f = make(600)..input.attackPressed = true;
        if (fan) f.pickUpFan();
        f.step(dt, other);
        while (!f.isAttackActive) {
          f.step(dt, other);
        }
        return f.attackBox;
      }

      for (var dx = 0.0; dx <= 250; dx += 5) {
        for (var dy = -200.0; dy <= 200; dy += 10) {
          final other = make(600 + dx)..position.y = floor + dy;
          final punch = boxOf(false, other).overlaps(other.body);
          final fan = boxOf(true, other).overlaps(other.body);
          if (punch) expect(fan, isTrue, reason: 'dx $dx dy $dy');
          if (dy == 0) expect(fan, dx < Fighter.bodyWidth + Fighter.fanReach, reason: 'dx $dx');
        }
      }
    });

    test('the open fan is drawn as big as the area its swing hits (in front of the body)', () {
      for (final facingRight in [true, false]) {
        final f = make(600, facingRight: facingRight)
          ..pickUpFan()
          ..input.attackPressed = true;
        final other = make(facingRight ? 1200 : 0);
        while (!f.isAttackActive) {
          f.step(dt, other);
        }
        final box = f.attackBox, drawn = swingingFanBounds(f);
        final frontPart = facingRight
            ? Rect.fromLTRB(f.body.right, box.top, box.right, box.bottom)
            : Rect.fromLTRB(box.left, box.top, f.body.left, box.bottom);
        for (final (a, b) in [(drawn.left, frontPart.left), (drawn.top, frontPart.top), (drawn.right, frontPart.right), (drawn.bottom, frontPart.bottom)]) {
          expect(a, closeTo(b, 0.001), reason: 'facing ${facingRight ? 'right' : 'left'}: drawn $drawn, hits $frontPart');
        }
      }
    });

    test('the QA log line says why a swing missed', () {
      expect(swingAt(Fighter.bodyWidth + Fighter.fanReach + 40), 'missed: too far (40 px short)');
      expect(swingAt(100, dy: -300), 'missed: different height');
      expect(swingAt(Fighter.bodyWidth + 10), 'hit');
    });

    test('2 swings, then it crumples', () {
      final m = fight(300, 900);
      var crumpled = 0;
      m.p1.onFanBreak = () => crumpled++;
      m.p1.pickUpFan();
      for (var swing = 1; swing <= 2; swing++) {
        expect(m.p1.holdsFan, isTrue);
        m.p1.input.attackPressed = true;
        run(m, 0.6);
      }
      expect((m.p1.holdsFan, crumpled), (false, 1));
      m.p1.input.attackPressed = true; // and now it's a punch again
      run(m, dt);
      expect(m.p1.isFanSwing, isFalse);
    });
  });

  group('jetpack', () {
    test('holding attack flies: it lifts off the ground and climbs at about 900 px/s', () {
      final f = make(400), other = make(1200);
      f.pickUpJetpack();
      f.input.attack = true;
      for (var t = 0.0; t < 0.5; t += dt) {
        f.step(dt, other);
      }
      expect(f.isAirborne, isTrue);
      expect(f.verticalSpeed, closeTo(-Fighter.jetClimbSpeed + Fighter.gravity * dt, 5));
      expect(f.heightAboveFloor, greaterThan(300));
    });

    test('1.8 s of fuel, burned only while thrusting; then it falls off and the hands are free', () {
      final f = make(400), other = make(1200);
      var emptied = 0;
      f.onJetpackEmpty = () => emptied++;
      f.pickUpJetpack();
      expect(f.jetFuel, Fighter.jetFuelTime);
      for (var t = 0.0; t < 1; t += dt) {
        f.step(dt, other); // not holding attack: no fuel used
      }
      expect(f.jetFuel, Fighter.jetFuelTime);
      f.input.attack = true;
      var flown = 0.0;
      while (f.holdsJetpack && flown < 5) {
        f.step(dt, other);
        flown += dt;
      }
      expect(flown, closeTo(Fighter.jetFuelTime, 2 * dt));
      expect((f.holdsJetpack, f.holdsItem, f.thrusting, emptied), (false, false, false, 1));
    });

    test('let go and you fall as normal; the jump key still jumps exactly as before', () {
      final f = make(400), other = make(1200);
      f.pickUpJetpack();
      f.input.jumpPressed = true;
      var peak = 0.0;
      for (var t = 0.0; t < 1; t += dt) {
        f.step(dt, other);
        peak = max(peak, f.heightAboveFloor);
      }
      final plain = make(400);
      plain.input.jumpPressed = true;
      var plainPeak = 0.0;
      for (var t = 0.0; t < 1; t += dt) {
        plain.step(dt, other);
        plainPeak = max(plainPeak, plain.heightAboveFloor);
      }
      expect(peak, closeTo(plainPeak, 0.001));
      expect(f.jetFuel, Fighter.jetFuelTime); // a jump uses no fuel
    });

    test('jump first, then hold attack to keep going up, steering as normal', () {
      final f = make(400), other = make(1200);
      f.pickUpJetpack();
      f.input.jumpPressed = true;
      f.step(dt, other);
      f.input
        ..attack = true
        ..right = true;
      for (var t = 0.0; t < 0.6; t += dt) {
        f.step(dt, other);
      }
      expect(f.heightAboveFloor, greaterThan(400));
      expect(f.position.x, closeTo(400 + Fighter.airSpeed * 0.6, 10));
    });

    test('no punching while you have it', () {
      final f = make(400), other = make(1200);
      f.pickUpJetpack();
      f.input.attackPressed = true;
      f.step(dt, other);
      expect(f.state, isNot(FighterState.attacking));
    });

    test('lost on a KO, and at the end of the round', () {
      final f = make(400);
      f.pickUpJetpack();
      f.takeHit();
      expect(f.holdsJetpack, isFalse);
      final m = fight(300, 900);
      m.p1.pickUpJetpack();
      m.labEndRound(2);
      run(m, MatchController.roundOverTime + dt);
      expect(m.p1.holdsJetpack, isFalse);
    });

    test('the top of the world stops it', () {
      final f = make(400, layout: ArenaLayout.standard, floorY: worldFloorY), other = make(2000, layout: ArenaLayout.standard);
      f.pickUpJetpack();
      f.input.attack = true;
      for (var t = 0.0; t < 2; t += dt) {
        f.step(dt, other);
      }
      expect(f.body.top, greaterThanOrEqualTo(-0.001));
    });
  });

  group('mine', () {
    /// P1 sets a mine down at x 400 (P2 far away at 1000).
    MatchController withMine({double p2x = 1000, ArenaLayout layout = ArenaLayout.empty}) {
      final m = fight(400, p2x, layout: layout);
      m.p1.pickUpMine();
      m.p1.input.attackPressed = true;
      run(m, dt);
      expect(m.mines.length, 1);
      return m;
    }

    test('attack sets it down at your feet; it arms after 0.8 s', () {
      final m = withMine();
      final mine = m.mines.single;
      expect((mine.x, mine.ledge, mine.owner, m.p1.minesLeft), (400, null, m.p1, 2)); // 2 left in the pack
      run(m, Mine.armTime - 2 * dt);
      expect(mine.armed, isFalse);
      run(m, 3 * dt);
      expect(mine.armed, isTrue);
    });

    test('the owner walks over it safely; the opponent coming into its blast circle sets it off and is knocked out', () {
      final m = withMine();
      run(m, Mine.armTime + dt); // the owner stood on it while it armed: nothing
      m.p1.input.right = true; // walks on it a bit...
      run(m, 0.15);
      m.p1.input
        ..right = false
        ..left = true; // ...and back across it and off the other side
      run(m, 0.6);
      m.p1.input.left = false;
      expect(m.mines.length, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      final burst = <List<Fighter>>[];
      m.onMineBurst = (_, caught) => burst.add(caught);
      m.p1.position.x = 150; // (the owner out of the blast)
      m.p2.input.left = true; // the opponent walks towards it
      for (var t = 0.0; t < 3 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
      }
      expect(burst.length, 1);
      expect(m.p2.state, FighterState.defeated);
      expect(m.p1.state, isNot(FighterState.defeated));
      // It went off as soon as their body came into the circle, well before their feet reached it.
      expect(m.p2.body.left - 400, closeTo(Mine.blastRadius, 8));
      expect(m.mines, isEmpty);
    });

    test('its trigger area is its blast circle: on the ground or in the air, it can\'t be jumped over', () {
      final owner = make(400);
      final mine = Mine.placedBy(owner)..age = Mine.armTime;
      // Standing: sets it off when the body is within 112.5 px, not further.
      expect(mine.setOffBy(make(400 + Mine.triggerHalfWidth(owner) - 1)), isTrue);
      expect(mine.setOffBy(make(400 + Mine.triggerHalfWidth(owner) + 1)), isFalse);
      // Jumping right over it, from anywhere: always caught.
      for (var start = 100.0; start < 400; start += 5) {
        final f = make(start)..input.right = true;
        final far = make(1500);
        f.input.jumpPressed = true;
        var caught = false;
        for (var t = 0.0; t < 1.2; t += dt) {
          f.step(dt, far);
          f.input.jumpPressed = false;
          caught |= mine.setOffBy(f);
        }
        if (f.position.x > 400) expect(caught, isTrue, reason: 'jumped over from $start');
      }
      expect(mine.setOffBy(owner), isFalse); // never by its owner
    });

    test('not set off before it is armed', () {
      final m = withMine(p2x: 400 + Fighter.bodyWidth + 2);
      final mine = m.mines.single;
      m.p2.input.left = true; // walks straight onto it before it arms
      run(m, 0.3);
      expect(mine.armed, isFalse);
      expect(m.mines.length, 1);
      expect(m.p2.state, isNot(FighterState.defeated));
    });

    test('its burst is as big as a bomb\'s (112.5 px): whoever stands in it is caught, the owner too', () {
      final owner = make(400);
      final mine = Mine.placedBy(owner)..age = Mine.armTime;
      for (final (x, caught) in [(400.0 + 30 + 105, true), (400.0 + 30 + 120, false)]) {
        final f = make(x);
        expect(mine.reaches(f.body), caught, reason: 'body ${f.body.left - 400} px away');
      }
      expect(mine.reaches(owner.body), isTrue);
      expect(Mine.blastRadius, Bomb.blastRadius);
      expect(Mine.blastRadius, 112.5);
    });

    /// P1 waits out the short "throw" of the last one, steps to [x] and presses attack.
    void pressAt(MatchController m, double x) {
      run(m, 0.15);
      m.p1.position.x = x;
      m.p1.input.attackPressed = true;
      run(m, dt);
    }

    test('a pack has 3 mines: one set down per press, used up after the third', () {
      final m = withMine(p2x: 1150);
      expect(Fighter.minesPerPack, 3);
      expect((m.p1.minesLeft, m.p1.holdsMine), (2, true));
      pressAt(m, 550);
      expect((m.mines.length, m.p1.minesLeft), (2, 1));
      pressAt(m, 700);
      expect((m.mines.length, m.p1.minesLeft, m.p1.holdsMine, m.p1.holdsItem), (3, 0, false, false));
      expect([for (final x in m.mines) x.x], [400, 550, 700]);
      run(m, 0.15);
      m.p1.input.attackPressed = true; // the pack is used up: attack is a punch again
      run(m, dt);
      expect(m.p1.state, FighterState.attacking);
    });

    test('up to 3 of your own mines down at once: a 4th press shakes and keeps the mine', () {
      final m = withMine(p2x: 1150);
      pressAt(m, 550);
      pressAt(m, 700);
      m.minePickup.place(850); // a new pack...
      m.p1.position.x = 850;
      run(m, dt);
      expect(m.p1.minesLeft, 3); // ...picked up with 3 mines still down
      var refused = 0;
      m.p1.onMineRefused = () => refused++;
      pressAt(m, 850);
      expect((m.mines.length, m.p1.minesLeft, refused), (3, 3, 1));
      expect(m.p1.mineRefusedLeft, greaterThan(0)); // the little shake
      // The other player can still set theirs down: the limit is each.
      m.p2.pickUpMine();
      m.p2.input.attackPressed = true;
      run(m, 0.15);
      expect(m.mines.where((x) => x.owner == m.p2).length, 1);
    });

    test('once one of yours has gone off, a 4th fits', () {
      final m = withMine(p2x: 1150);
      pressAt(m, 550);
      pressAt(m, 700);
      m.p1.pickUpMine();
      run(m, Mine.armTime);
      m.p1.position.x = 150; // (out of the way)
      m.p2.position.x = 400 + 384 + 20 + 300; // a grenade thrown from here lands near 700: that mine goes off
      m.bomb = Bomb.thrownBy(m.p2, hold: Bomb.holdFor(384));
      run(m, 1.2);
      expect(m.mines.length, lessThan(3));
      final before = m.mines.length;
      pressAt(m, 150);
      expect(m.mines.length, before + 1);
    });

    test('never within 120 px of one of your own: the press shakes and keeps the mine', () {
      final m = withMine(p2x: 1150);
      expect(Fighter.mineSpacing, 120);
      pressAt(m, 400 + 119);
      expect((m.mines.length, m.p1.minesLeft), (1, 2));
      expect(m.p1.mineRefusedLeft, greaterThan(0));
      pressAt(m, 400 - 119); // the other side too
      expect((m.mines.length, m.p1.minesLeft), (1, 2));
      pressAt(m, 400 + 121);
      expect((m.mines.length, m.p1.minesLeft), (2, 1));
      // The other player's mine doesn't count: theirs can go right next to yours.
      m.p2
        ..position.x = 600
        ..pickUpMine()
        ..input.attackPressed = true;
      run(m, 0.15);
      expect(m.mines.where((x) => x.owner == m.p2).length, 1);
    });

    test('a new pack can be picked up while your mines are down (the CPU goes for it too)', () {
      final m = withMine();
      m.p1.throwAway(); // the 2 left in the pack go; the one set down stays
      m.minePickup.place(m.p1.position.x);
      expect(m.itemsFor(m.p1), contains(m.minePickup.x));
      run(m, dt);
      expect((m.p1.minesLeft, m.mines.length), (3, 1));
    });

    test('a mine set down stays until it goes off or the round ends: not when the owner picks up something else or is knocked out', () {
      final m = withMine();
      final mine = m.mines.single;
      run(m, 30); // far longer than any floor item lasts
      expect(m.mines, [mine]);
      m.p1.pickUpStick(); // the owner picks up another item...
      run(m, 1);
      expect(m.mines, [mine]);
      m.p1.takeHit(); // ...and is knocked out: the round ends, and only then is it gone
      expect(m.mines, [mine]);
      run(m, dt);
      expect(m.phase, MatchPhase.roundOver);
      expect(m.mines, isEmpty);
      expect(m.p1.ownMines, isEmpty);
    });

    test('darts and bombs flying over it don\'t set it off, but a bomb blast that reaches it does', () {
      final m = withMine(p2x: 1100);
      run(m, Mine.armTime + dt);
      m.bomb = Bomb.thrownBy(m.p2, hold: Bomb.holdFor(384)); // from 1100 it lands ~384 px ahead, near 716: out of reach of the mine at 400
      run(m, 1.2);
      expect(m.mines.length, 1);
      m.p2.position.x = 400 + 384 + 20; // now it comes down right by the mine
      final bursts = <Mine>[];
      m.onMineBurst = (mine, _) => bursts.add(mine);
      m.bomb = Bomb.thrownBy(m.p2, hold: Bomb.holdFor(384));
      run(m, 1.2);
      expect(m.mines, isEmpty);
      expect(bursts.length, 1);
    });

    /// A CPU that always notices mines (and one that never does).
    const noticing = CpuLevel(reactionTime: 0.07, blockChance: 0.3, attackRange: 97.5, aggression: 0.5, noticeChance: 1);
    const blind = CpuLevel(reactionTime: 0.07, blockChance: 0.3, attackRange: 97.5, aggression: 0.5, noticeChance: 0);

    test('a CPU that noticed the player\'s mine never sets it off: it stops at the edge of its circle instead of jumping (20 tries)', () {
      final owner = make(100);
      final mine = Mine.placedBy(owner..position.x = 640)..age = Mine.armTime;
      for (var trip = 0; trip < 20; trip++) {
        final fromLeft = trip.isEven;
        final me = make(fromLeft ? 300.0 + trip * 3 : 1000.0 - trip * 3);
        final brain = CpuBrain(noticing, random: Random(trip));
        for (var t = 0.0; t < 3; t += dt) {
          brain.travel(me, fromLeft ? 1000 : 300, null); // its goal is past the mine
          brain.guardPits(me, mines: [mine]);
          me.step(dt, make(fromLeft ? 60 : 1220));
          expect(mine.setOffBy(me), isFalse, reason: 'set it off on try $trip at x ${me.position.x}');
        }
        expect((me.position.x - 640).abs(), lessThan(Mine.triggerHalfWidth(me) + CpuBrain.pitJumpDistance + 10));
      }
    });

    test('a CPU that didn\'t notice the mine walks on as normal and sets it off', () {
      final owner = make(100);
      final mine = Mine.placedBy(owner..position.x = 640)..age = Mine.armTime;
      final me = make(300);
      final brain = CpuBrain(blind, random: Random(1));
      var setOff = false;
      for (var t = 0.0; t < 3 && !setOff; t += dt) {
        brain.travel(me, 1000, null);
        brain.guardPits(me, mines: [mine]);
        me.step(dt, make(1220));
        setOff = mine.setOffBy(me);
      }
      expect(setOff, isTrue);
    });

    test('it decides once per mine, when it first comes near: about 30% of opponent-1 CPUs notice', () {
      final owner = make(100);
      var noticed = 0;
      const tries = 400;
      for (var i = 0; i < tries; i++) {
        final mine = Mine.placedBy(owner..position.x = 640)..age = Mine.armTime;
        final me = make(200);
        final brain = CpuBrain(CpuLevel.forOpponent(1), random: Random(i));
        var setOff = false;
        for (var t = 0.0; t < 3 && !setOff; t += dt) {
          brain.travel(me, 1100, null);
          brain.guardPits(me, mines: [mine]); // (asked every frame: the answer must not change)
          me.step(dt, make(1220));
          setOff = mine.setOffBy(me);
        }
        if (!setOff) noticed++; // it stopped at the edge
      }
      expect(noticed / tries, closeTo(CpuLevel.noticeFirst, 0.06));
    });

    test('far from the mine it hasn\'t decided yet', () {
      final owner = make(100);
      final mine = Mine.placedBy(owner..position.x = 1000)..age = Mine.armTime;
      final me = make(200);
      final brain = CpuBrain(blind, random: Random(1));
      for (var t = 0.0; t < 0.5; t += dt) {
        brain.travel(me, 1200, null);
        brain.guardPits(me, mines: [mine]);
        me.step(dt, make(60));
      }
      // Now a level that always notices: a mine not yet decided gets noticed when it comes near.
      brain.level = noticing;
      for (var t = 0.0; t < 3; t += dt) {
        brain.travel(me, 1200, null);
        brain.guardPits(me, mines: [mine]);
        me.step(dt, make(60));
        expect(mine.setOffBy(me), isFalse);
      }
    });

    test('a CPU standing in the player\'s mine before it arms walks out in time (if it noticed it)', () {
      final owner = make(640);
      final mine = Mine.placedBy(owner);
      final me = make(700);
      final brain = CpuBrain(noticing, random: Random(1));
      for (var t = 0.0; t < Mine.armTime + 0.2; t += dt) {
        mine.update(dt);
        brain.guardPits(me, mines: [mine]);
        me.step(dt, make(1220));
        expect(mine.setOffBy(me), isFalse, reason: 'caught at ${t.toStringAsFixed(2)} s');
      }
    });

    test('the CPU backs out of its own blast after setting a mine down', () {
      final m = MatchController(make(300), make(700, facingRight: false), random: Random(1), cpu: CpuBrain(CpuLevel.easy, random: Random(2)))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      m.p2.pickUpMine();
      m.p1.input.right = true; // the player walks towards it, from 400 px
      var placedAt = <double>[];
      for (var t = 0.0; t < 3 && placedAt.isEmpty; t += dt) {
        m.update(dt);
        if (m.mines.isNotEmpty) placedAt = [m.mines.single.x];
        if (m.p1.position.x > 380) m.p1.input.right = false;
      }
      expect(placedAt, isNotEmpty);
      run(m, 0.6);
      expect((m.p2.position.x - placedAt.single).abs(), greaterThan(Mine.triggerHalfWidth(m.p2)));
      expect(m.mines.single.reaches(m.p2.body), isFalse); // its own blast wouldn't reach it
    });
  });

  test('the paper fan is parked: it never drops in a match (its rules above stay for later)', () {
    final m = fight(600, 1800);
    expect(m.items, isNot(contains(m.fanPickup)));
    run(m, 30);
    expect(m.fanPickup.onFloor, isFalse);
  });

  group('spawning', () {
    /// A long 2 PLAYERS match in the real world with both fighters standing still (no hazards in the way).
    MatchController standingStill() {
      Fighter real(double x, bool right) => make(x, facingRight: right, layout: ArenaLayout.standard, floorY: worldFloorY);
      // (Away from the starts: an item keeps 200 px from both fighters, and the top ledges are right above the starts.)
      final m = MatchController(real(300, true), real(2100, false), random: Random(3))
        ..start(GameMode.twoPlayer);
      m.hazards
        ..fansOn = false
        ..pitsOn = false;
      return m;
    }

    test('every item drops more often: all waits about a third shorter', () {
      expect((StickPickup.minWait, StickPickup.maxWait, StickPickup.laterMinWait, StickPickup.laterMaxWait), (0.7, 2, 2, 4));
      expect((BombPickup.minWait, BombPickup.laterMaxWait), (1.3, 4.7));
      expect((DartPickup.minWait, DartPickup.laterMaxWait), (2, 4.7));
      expect((FanPickup.minWait, FanPickup.maxWait), (3, 5));
      expect((JetpackPickup.minWait, JetpackPickup.maxWait), (3, 6));
      expect((MinePickup.minWait, MinePickup.maxWait), (3, 5));
      for (final later in [FanPickup.laterMinWait, JetpackPickup.laterMinWait, MinePickup.laterMinWait]) {
        expect(later, 5);
      }
    });

    test('never more than 5 items on the floor at once, at most one of each kind', () {
      final m = standingStill();
      var most = 0;
      for (var t = 0.0; t < 120; t += dt) {
        if (m.phase != MatchPhase.fighting && m.phase != MatchPhase.countdown) break;
        m.roundTimeLeft = MatchController.roundTime; // (keep the round going)
        m.update(dt);
        most = max(most, m.items.where((i) => i.onFloor).length);
      }
      expect(most, FloorPickup.maxOnFloor);
    });

    test('items appear all across the world: on the floor and on every row of ledges, never on a pit, wall, spring or fan', () {
      final m = standingStill();
      final rows = <double>{};
      final xs = <double>[];
      var onFloor = 0, onLedges = 0;
      final seen = <FloorPickup, double?>{};
      for (var t = 0.0; t < 600; t += dt) {
        if ((t - 300).abs() < dt / 2) {
          m.p1.position.x = 850; // halfway through, the fighters move to the middle (so the corners are free too)
          m.p2.position.x = 1550;
        }
        m.roundTimeLeft = MatchController.roundTime;
        m.update(dt);
        for (final item in m.items) {
          if (!item.onFloor || seen[item] == item.x) continue;
          seen[item] = item.x;
          xs.add(item.x!);
          if (item.ledge == null) {
            onFloor++;
            final x = item.x!;
            for (final p in ArenaLayout.standard.pits) {
              expect(x < p.left || x > p.right, isTrue);
            }
            for (final w in [...ArenaLayout.standard.walls, ...ArenaLayout.standard.barriers]) {
              expect(x < w.left - item.width / 2 || x > w.right + item.width / 2, isTrue);
            }
            for (final s in ArenaLayout.standard.springs) {
              expect(x < s.left - item.width / 2 || x > s.right + item.width / 2, isTrue);
            }
            for (final f in ArenaLayout.standard.fans) {
              expect((x - f.x).abs(), greaterThan(FloorPickup.fanClearance));
            }
          } else {
            onLedges++;
            rows.add(item.ledge!.height);
          }
        }
      }
      expect(rows, containsAll([ArenaLayout.lowRow, ArenaLayout.midRow, ArenaLayout.highRow, ArenaLayout.topRow]));
      expect(onLedges / (onFloor + onLedges), inInclusiveRange(0.4, 0.75)); // about 60% on ledges (less when they're crowded)
      expect(xs.reduce(min), lessThan(300));
      expect(xs.reduce(max), greaterThan(2100));
    });
  });

  group('throw away (S / Down)', () {
    /// Give [f] an item of [kind] (as if picked up).
    void give(Fighter f, ItemKind kind) => switch (kind) {
          ItemKind.stick => f.pickUpStick(),
          ItemKind.bomb => f.pickUpBomb(),
          ItemKind.darts => f.pickUpDarts(),
          ItemKind.fan => f.pickUpFan(),
          ItemKind.jetpack => f.pickUpJetpack(),
          ItemKind.mine => f.pickUpMine(),
          ItemKind.gasCan => f.pickUpGasCan(),
          ItemKind.saw => f.pickUpSaw(),
        };

    FloorPickup spawnerOf(MatchController m, ItemKind kind) =>
        [...m.items, m.fanPickup].firstWhere((i) => i.kind == kind);

    test('every item is gone for good: hands free, nothing on the floor, nothing flying', () {
      for (final kind in ItemKind.values) {
        final m = fight(400, 1100);
        final thrown = <ItemKind>[];
        m.p1.onThrowAway = thrown.add;
        give(m.p1, kind);
        expect(m.p1.heldKind, kind);
        m.p1.input.throwAwayPressed = true;
        run(m, dt);
        expect((m.p1.holdsItem, m.p1.heldKind), (false, null), reason: '$kind');
        expect(thrown, [kind], reason: '$kind');
        expect(spawnerOf(m, kind).onFloor, isFalse, reason: '$kind: no pickup left behind');
        expect((m.bomb, m.darts.length, m.mines.length, m.trails.length), (null, 0, 0, 0), reason: '$kind');
      }
    });

    test('nobody can pick it up: P2 walking over where it went finds nothing', () {
      final m = fight(400, 800);
      m.p1.pickUpStick();
      m.p1.input.throwAwayPressed = true;
      run(m, dt);
      m.p2.input.left = true; // walks right through where P1 stood
      run(m, 0.3);
      expect(m.p2.holdsStick, isFalse);
    });

    test('hands are free straight away: a stick under your feet is picked up the next frame', () {
      final m = fight(400, 1100);
      m.p1.pickUpGasCan();
      m.p1.input.throwAwayPressed = true;
      run(m, dt);
      m.stick.place(400);
      run(m, dt);
      expect(m.p1.holdsStick, isTrue);
    });

    test('its spawner treats it as used up: the "later" wait starts, then a new one drops', () {
      final m = fight(400, 1100);
      for (final other in m.items.where((i) => i != m.stick)) {
        other
          ..dropWeight = 0 // (only the stick drops: the small test floor has no room for all the others too)
          ..reset();
      }
      m.stick.place(400);
      run(m, dt);
      expect(m.p1.holdsStick, isTrue);
      run(m, 0.5);
      expect(m.stick.waitLeft, isNull); // held: no new one on its way
      m.p1.input.throwAwayPressed = true;
      run(m, 2 * dt);
      final w = m.stick.dropWeight;
      expect(m.stick.waitLeft, inInclusiveRange(StickPickup.laterMinWait / w - 0.1, StickPickup.laterMaxWait / w));
      run(m, StickPickup.laterMaxWait / w + 0.1);
      expect(m.stick.onFloor, isTrue);
    });

    test('a thrown-away grenade never goes off', () {
      final m = fight(400, 600);
      var bursts = 0;
      m.onBurst = (_, _) => bursts++;
      m.p1.pickUpBomb();
      m.p1.input.throwAwayPressed = true;
      run(m, 3);
      expect((bursts, m.bomb, m.phase), (0, null, MatchPhase.fighting));
      expect([m.p1.state, m.p2.state], everyElement(isNot(FighterState.defeated)));
    });

    test('mines already set down stay; only the ones left in the pack go', () {
      final m = fight(400, 1150);
      m.p1.pickUpMine();
      m.p1.input.attackPressed = true;
      run(m, 0.15);
      expect((m.mines.length, m.p1.minesLeft), (1, 2));
      m.p1.input.throwAwayPressed = true;
      run(m, dt);
      expect((m.mines.length, m.p1.minesLeft, m.p1.holdsItem), (1, 0, false));
    });

    test('works in the air too', () {
      final m = fight(400, 1100);
      m.p1.pickUpDarts();
      m.p1.input.jumpPressed = true;
      run(m, 0.2);
      expect(m.p1.isAirborne, isTrue);
      m.p1.input.throwAwayPressed = true;
      run(m, dt);
      expect(m.p1.holdsDarts, isFalse);
    });

    test('not while attacking, pouring, stunned, being shoved or knocked out: the press does nothing', () {
      final cases = <String, void Function(Fighter f, Fighter other)>{
        'attacking': (f, _) => f
          ..pickUpStick()
          ..input.attackPressed = true,
        'pouring': (f, _) => f
          ..pickUpGasCan()
          ..input.attackPressed = true,
        'stunned': (f, _) => f
          ..pickUpBomb()
          ..getBlocked(),
        'shoved': (f, other) => f
          ..pickUpDarts()
          ..shovedBy(other),
      };
      for (final MapEntry(key: name, value: setUp) in cases.entries) {
        final f = make(400), other = make(1100);
        setUp(f, other);
        f.step(dt, other); // (the attack or pour starts)
        final held = f.heldKind;
        expect(held, isNotNull, reason: name);
        var thrown = 0;
        f.onThrowAway = (_) => thrown++;
        f.input.throwAwayPressed = true;
        f.step(dt, other);
        expect((f.heldKind, thrown), (held, 0), reason: name);
        expect(f.input.throwAwayPressed, isFalse, reason: '$name: the press is used up, not kept for later');
      }
      // Knocked out: whatever is put in the hand stays there.
      final f = make(400);
      f.takeHit();
      f.pickUpStick();
      expect(f.canThrowAway, isFalse);
      f.throwAway();
      expect(f.holdsStick, isTrue);
    });

    test('an empty-handed press does nothing', () {
      final f = make(400), other = make(1100);
      var thrown = 0;
      f.onThrowAway = (_) => thrown++;
      f.input.throwAwayPressed = true;
      f.step(dt, other);
      expect((thrown, f.state, f.position.x), (0, FighterState.idle, 400));
    });
  });
}
