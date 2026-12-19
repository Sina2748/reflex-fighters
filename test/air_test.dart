import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/scale.dart';

// Task 5.9: attack, block and pick up in mid-air.

const dt = 1 / 60;
const floor = 600.0;

/// Close enough for a punch to reach (body width + reach = 112.5 apart).
const near = 110 * fighterScale;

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

/// Step [f] alone for [seconds] (the other fighter far away).
void step(Fighter f, double seconds, {Fighter? other}) {
  final o = other ?? make(2000, facingRight: false);
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    f.step(dt, o);
  }
}

/// P1 jumps, waits [frames] frames, then presses attack. Returns the match after 0.8 s.
MatchController jumpPunch(MatchController m, int frames) {
  m.p1.input.jumpPressed = true;
  run(m, dt);
  run(m, frames * dt);
  m.p1.input.attackPressed = true;
  run(m, 0.8);
  return m;
}

void main() {
  // (Grenades land exactly where they are aimed here, as before Task 9.0: the spread has its own tests, grenade_zone_test.dart.)
  setUp(() => Bomb.grenadeSpreadOn = false);
  tearDown(() => Bomb.grenadeSpreadOn = true);

  group('air attack', () {
    test('a jump-in punch hits a standing fighter (with the right timing), straight forward', () {
      final hitFrames = <int>[];
      for (var k = 0; k < 40; k++) {
        final m = jumpPunch(fight(400, 400 + near), k);
        if (m.p2.state == FighterState.defeated) {
          hitFrames.add(k);
          expect(m.p2.koByAirAttack, isTrue);
        }
      }
      expect(hitFrames, isNotEmpty); // pressed late in the jump, the fist comes down onto them
      expect(hitFrames.length, lessThan(40)); // ...but not any time: too early it passes over their head
    });

    test('...and a fighter standing on a ledge just above, who a ground punch can\'t reach', () {
      const ledge = Ledge(centreX: 560, width: 200, height: 100);
      const layout = ArenaLayout(ledges: [ledge]);
      MatchController setUp() {
        final m = fight(400, 400 + near, layout: layout);
        m.p2.position.y = floor - ledge.height; // standing on the ledge
        m.p2.input.clear();
        run(m, dt);
        expect(m.p2.standingLedge, ledge);
        return m;
      }

      // From the ground: the punch passes under their feet.
      final ground = setUp();
      ground.p1.input.attackPressed = true;
      run(ground, 0.6);
      expect(ground.p2.state, isNot(FighterState.defeated));

      var hit = false;
      for (var k = 0; k < 30 && !hit; k++) {
        hit = jumpPunch(setUp(), k).p2.state == FighterState.defeated;
      }
      expect(hit, isTrue);
    });

    test('it keeps the jump\'s arc: no dive, no hover', () {
      final plain = make(400)..input.jumpPressed = true;
      final puncher = make(400)..input.jumpPressed = true;
      step(plain, dt);
      step(puncher, dt);
      puncher.input.attackPressed = true;
      for (var i = 0; i < 25; i++) {
        step(plain, dt);
        step(puncher, dt);
        expect(puncher.position.y, closeTo(plain.position.y, 0.001));
      }
      expect(puncher.isAirAttack || puncher.state == FighterState.jumping, isTrue);
    });

    test('one attack per jump, given back by landing, a spring and an updraft', () {
      // Landing.
      final f = make(400)..input.jumpPressed = true;
      step(f, dt);
      f.input.attackPressed = true;
      step(f, dt);
      expect((f.isAirAttack, f.airAttackUsed), (true, true));
      while (f.isAirborne) {
        step(f, dt);
      }
      expect(f.airAttackUsed, isFalse);

      // A spring: used on the way down, launched again, and it can attack again.
      const spring = Spring(centreX: 400);
      const springy = ArenaLayout(springs: [spring]);
      final s = make(400, layout: springy)..hazards = Hazards(springy);
      s.input.jumpPressed = true;
      step(s, dt);
      s.input.attackPressed = true;
      step(s, dt);
      expect(s.airAttackUsed, isTrue);
      var relaunched = false;
      for (var t = 0.0; t < 1.5 && !relaunched; t += dt) {
        step(s, dt);
        relaunched = s.isAirborne && s.verticalSpeed < -Spring.launchSpeed * 0.8;
      }
      expect(relaunched, isTrue);
      expect(s.airAttackUsed, isFalse);

      // An updraft lifting it.
      const fan = Fan(x: 700, direction: FanDirection.up, alwaysOn: true);
      const windy = ArenaLayout(fans: [fan]);
      final u = make(500, layout: windy)..hazards = Hazards(windy);
      u.input.jumpPressed = true;
      step(u, dt);
      u.input.attackPressed = true;
      step(u, dt);
      expect(u.airAttackUsed, isTrue);
      u.position.x = 700; // into the updraft, still in the air
      step(u, dt);
      expect(u.airAttackUsed, isFalse);
    });

    test('landing lag: landing while an air attack winds up or recovers, you can\'t act for 0.15 s', () {
      final f = make(400)..input.jumpPressed = true;
      step(f, dt);
      // Wait until the punch's wind-up would still be going at the landing.
      while (f.verticalSpeed < 0 || f.position.y < floor - 40) {
        step(f, dt);
      }
      f.input.attackPressed = true;
      step(f, dt);
      expect(f.isAirAttack, isTrue);
      while (f.isAirborne) {
        step(f, dt);
      }
      expect(f.state, FighterState.stunned);
      expect(f.stateTimeLeft, closeTo(Fighter.landingLag, dt + 1e-9));
      final x = f.position.x;
      f.input
        ..right = true
        ..attackPressed = true;
      step(f, Fighter.landingLag - 2 * dt);
      expect((f.position.x, f.state), (x, FighterState.stunned)); // can't move or attack
      step(f, 3 * dt);
      expect(f.canAct, isTrue);
      expect(Fighter.landingLag, 0.15);
    });

    test('with a mine you can\'t set it down in the air: the press does nothing and you shake', () {
      final f = make(400)..pickUpMine();
      var refused = 0;
      f.onMineRefused = () => refused++;
      f.input.jumpPressed = true;
      step(f, 0.1);
      f.input.attackPressed = true;
      step(f, dt);
      expect((f.placedMine, f.minesLeft, refused), (false, Fighter.minesPerPack, 1));
      expect(f.mineRefusedLeft, greaterThan(0));
      expect(f.airAttackUsed, isFalse);
    });

    test('a grenade thrown in the air lands where its aiming arc says', () {
      final m = fight(300, 1200);
      m.p1.pickUpBomb();
      m.p1.input.jumpPressed = true;
      run(m, dt);
      m.p1.input
        ..attackPressed = true
        ..attack = true; // wind up in the air
      run(m, 0.25);
      expect((m.p1.isAirborne, m.p1.isWindingUp), (true, true));
      final aim = Bomb.preview(m.p1, m.p1.throwHold);
      m.p1.input.attack = false; // let go, still in the air
      run(m, dt);
      expect(m.p1.isAirborne, isTrue);
      Bomb? burst;
      m.onBurst = (b, _) => burst = b;
      run(m, 1.5);
      expect(burst, isNotNull);
      expect((burst!.centre - aim.landing).distance, lessThan(10));
    });

    test('the dash shove stays on the ground: no dash in the air', () {
      final f = make(400)..input.jumpPressed = true;
      step(f, 0.1);
      f.input.dashPressed = true;
      step(f, dt);
      expect(f.state, isNot(FighterState.dashing));
    });
  });

  group('air block', () {
    test('it stops a punch: the attacker is stunned, the blocker keeps falling', () {
      final m = fight(400, 400 + near);
      m.p2.input
        ..jumpPressed = true
        ..block = true;
      run(m, dt);
      // Punch as the jumper comes back down, low enough for the fist to reach them.
      while (m.p2.verticalSpeed <= 0 || m.p2.heightAboveFloor > 70) {
        run(m, dt);
      }
      var blocked = 0;
      m.onBlock = (_) => blocked++;
      m.p1.input.attackPressed = true;
      run(m, 0.3);
      expect(blocked, 1);
      expect(m.p2.state, isNot(FighterState.defeated));
      expect(m.p1.state, FighterState.stunned); // the punch was blocked: the attacker is stunned (it may still be)
    });

    test('it stops a dart coming at the front', () {
      final m = fight(300, 600);
      m.p2.input
        ..jumpPressed = true
        ..block = true;
      run(m, 2 * dt); // just off the ground: the dart is at chest height for its body
      expect((m.p2.isAirborne, m.p2.isBlocking), (true, true));
      final d = Dart.thrownBy(m.p1)..x = m.p2.body.left - 30;
      m.darts.add(d);
      var blocked = 0;
      m.onBlock = (_) => blocked++;
      run(m, 0.15);
      expect(blocked, 1);
      expect(m.p2.state, isNot(FighterState.defeated));
    });

    test('a grenade can\'t be blocked in the air', () {
      final m = fight(300, 800);
      m.p2.input
        ..jumpPressed = true
        ..block = true;
      run(m, 2 * dt);
      expect((m.p2.isAirborne, m.p2.isBlocking), (true, true));
      m.bomb = Bomb.droppedAt(m.p1, 800, m.p2.position.y + 5);
      run(m, 0.2);
      expect(m.p2.state, FighterState.defeated);
    });

    test('a blocked air attacker loses its upward speed and falls', () {
      const ledge = Ledge(centreX: 560, width: 200, height: 100);
      const layout = ArenaLayout(ledges: [ledge]);
      final m = fight(400, 400 + near, layout: layout);
      m.p2.position.y = floor - ledge.height; // on the ledge, blocking towards p1
      m.p2.input.block = true;
      run(m, dt);
      m.p1.input.jumpPressed = true;
      run(m, dt);
      m.p1.input.attackPressed = true; // straight away: the fist comes out while still rising
      var blocked = false;
      m.onBlock = (_) => blocked = true;
      for (var t = 0.0; t < 0.3 && !blocked; t += dt) {
        m.update(dt);
      }
      expect(blocked, isTrue);
      expect(m.p1.state, FighterState.stunned);
      expect(m.p1.verticalSpeed, greaterThanOrEqualTo(0)); // not rising any more
      run(m, dt);
      expect(m.p1.verticalSpeed, greaterThan(0)); // falling
    });
  });

  group('picking up in the air', () {
    test('touching an item in the air picks it up with free hands: jump up through one on a ledge', () {
      const ledge = Ledge(centreX: 600, width: 200, height: 100);
      const layout = ArenaLayout(ledges: [ledge]);
      final m = fight(600, 1200, layout: layout);
      m.stick.place(600, ledge: ledge);
      m.p1.input.jumpPressed = true; // straight up through the ledge
      var gotItInTheAir = false;
      for (var t = 0.0; t < 0.4 && !m.p1.holdsStick; t += dt) {
        m.update(dt);
        gotItInTheAir = m.p1.holdsStick && m.p1.isAirborne;
      }
      expect(gotItInTheAir, isTrue);
      expect(m.stick.onFloor, isFalse);
    });

    test('...but not with full hands', () {
      const ledge = Ledge(centreX: 600, width: 200, height: 100);
      const layout = ArenaLayout(ledges: [ledge]);
      final m = fight(600, 1200, layout: layout);
      m.p1.pickUpDarts();
      m.stick.place(600, ledge: ledge);
      m.p1.input.jumpPressed = true;
      run(m, 0.5);
      expect((m.p1.holdsStick, m.stick.onFloor), (false, true));
    });
  });

  group('CPU', () {
    const keen = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 130 * fighterScale, aggression: 1);

    test('it jump-attacks a player standing on a low ledge just above it', () {
      const ledge = Ledge(centreX: 560, width: 240, height: 110);
      const layout = ArenaLayout(ledges: [ledge]);
      final m = MatchController(make(560, layout: layout), make(700, facingRight: false, layout: layout),
          cpu: CpuBrain(keen, random: Random(1)), levelFor: (_) => keen, random: Random(1))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      m.p1.position.y = floor - ledge.height; // the player on the ledge
      var jumped = false;
      for (var t = 0.0; t < 4 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
        jumped |= m.p2.isAirborne;
      }
      expect(jumped, isTrue);
      expect(m.p1.state, FighterState.defeated);
      expect(m.p1.koByAirAttack, isTrue);
    });

    test('it blocks in the air when the player attacks it mid-jump (at its reaction time)', () {
      final level = const CpuLevel(reactionTime: 0.05, blockChance: 1, attackRange: 97.5, aggression: 0);
      final human = make(400), cpu = make(400 + near, facingRight: false);
      final brain = CpuBrain(level, random: Random(1));
      cpu.input.jumpPressed = true;
      cpu.step(dt, human);
      human.input.attackPressed = true;
      human.step(dt, cpu); // the player starts a punch while it is in the air, low enough to be reached
      var blockedInAir = false;
      for (var t = 0.0; t < 0.2; t += dt) {
        brain.think(dt, cpu, human);
        cpu.step(dt, human);
        human.step(dt, cpu);
        blockedInAir |= cpu.isAirborne && cpu.isBlocking;
      }
      expect(blockedInAir, isTrue);
    });
  });
}
