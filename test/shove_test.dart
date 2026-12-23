import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

const dt = 1 / 60;
const floor = 600.0;

Fighter make(double x, {bool facingRight = true, ArenaLayout layout = ArenaLayout.empty}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, floor),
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

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    m.update(dt);
  }
}

/// P1 (at 600) dashes right into P2; returns how many times it shoved.
int dashIn(MatchController m, {double seconds = 1, void Function()? each}) {
  var shoves = 0;
  m.p1.onShove = (_) => shoves++;
  m.p1.input.dashPressed = true;
  run(m, seconds, each: each);
  return shoves;
}

void main() {
  const gap = Fighter.bodyWidth + 40; // P2 just ahead: the dash reaches it on its second frame

  test('a dash into the other fighter shoves them 250 px, shield up or not', () {
    for (final blocking in [false, true]) {
      final m = fight(600, 600 + gap);
      m.p2.input.block = blocking;
      run(m, dt);
      expect(m.p2.isBlocking, blocking);
      final start = m.p2.position.x;
      expect(dashIn(m), 1);
      expect(m.p2.position.x - start, closeTo(Fighter.shoveDistance, 0.5), reason: 'blocking: $blocking');
      expect(m.p2.state, isNot(FighterState.defeated)); // a shove never knocks out by itself
      expect(m.p1.position.x, lessThan(m.p2.position.x - Fighter.bodyWidth + 0.01)); // never through them
    }
  });

  test('it is a slide: no frame moves either fighter more than 40 px, and the dasher stays right behind', () {
    final m = fight(600, 600 + gap);
    var biggest = 0.0, mostApart = 0.0;
    double? x1, x2;
    dashIn(m, seconds: Fighter.shoveTime, each: () {
      if (x1 != null) biggest = max(biggest, max((m.p1.position.x - x1!).abs(), (m.p2.position.x - x2!).abs()));
      x1 = m.p1.position.x;
      x2 = m.p2.position.x;
      if (m.p1.state == FighterState.dashing && m.p2.isShoved) mostApart = max(mostApart, m.p2.body.left - m.p1.body.right);
    });
    expect(biggest, lessThanOrEqualTo(40));
    expect(biggest, greaterThan(20)); // (about 25 px a frame)
    expect(mostApart, lessThan(Fighter.bodyWidth / 2)); // a shoulder charge: about a frame's move behind them for the rest of the dash
  });

  test('the shoved fighter can\'t act during the shove and 0.1 s after; an attack winding up is cancelled', () {
    final m = fight(600, 600 + gap);
    m.p2.input.attackPressed = true; // P2 starts a punch...
    m.p1.input.dashPressed = true; // ...as P1 dashes in
    for (var i = 0; i < 10 && !m.p2.isShoved; i++) {
      m.update(dt);
    }
    expect(m.p2.isShoved, isTrue);
    expect((m.p2.state, m.p2.attackPhase), (FighterState.stunned, null)); // the punch is gone
    while (m.p2.sinceShoved < Fighter.shoveTime + Fighter.shoveRecovery - dt) {
      m.p2.input
        ..attackPressed = true
        ..jumpPressed = true
        ..dashPressed = true
        ..block = true;
      m.update(dt);
      expect(m.p2.state, FighterState.stunned, reason: '${m.p2.sinceShoved.toStringAsFixed(3)} s into the shove');
      expect(m.p2.canPickUp, isFalse);
    }
    expect(m.p1.state, isNot(FighterState.defeated)); // the cancelled punch never landed
    m.p2.input.block = false;
    run(m, 2 * dt);
    m.p2.input.attackPressed = true; // and now it can
    run(m, dt);
    expect(m.p2.state, FighterState.attacking);
  });

  test('a barrier or the world edge stops the shove early', () {
    const layout = ArenaLayout(barriers: [Barrier(centreX: 800, width: 24, height: 80)]);
    final m = fight(600, 600 + gap, layout: layout);
    dashIn(m);
    expect(m.p2.body.right, closeTo(layout.barriers.single.left, 0.001));
    final edge = fight(ArenaLayout.empty.maxX - 200, ArenaLayout.empty.maxX - 200 + gap);
    edge.p1.input.dashPressed = true;
    run(edge, 1);
    expect(edge.p2.position.x, closeTo(ArenaLayout.empty.maxX, 0.001));
  });

  test('shoved into a pit: a KO, and the round goes to the shover', () {
    const layout = ArenaLayout(pits: [Pit(centreX: 900)]);
    final m = fight(600, 600 + gap, layout: layout);
    dashIn(m);
    expect((m.p2.state, m.p2.fellInPit), (FighterState.defeated, true));
    expect(m.p2.sinceShoved, lessThan(1)); // (how the simulations tell a shove into a pit)
    expect((m.phase, m.lastRoundWinner), (MatchPhase.roundOver, 1));
  });

  test('shoved off the end of a ledge: they fall to the floor', () {
    const ledge = Ledge(centreX: 700, width: 300, height: 120); // 550-850
    const layout = ArenaLayout(ledges: [ledge]);
    final m = fight(600, 600 + gap, layout: layout);
    m.p1.position.y = m.p2.position.y = floor - ledge.height;
    run(m, dt);
    expect((m.p1.standingLedge, m.p2.standingLedge), (ledge, ledge));
    var fell = false;
    dashIn(m, each: () => fell |= m.p2.isAirborne);
    expect(fell, isTrue);
    expect(m.p2.heightAboveFloor, closeTo(0, 0.001));
    expect(m.p2.state, isNot(FighterState.defeated));
  });

  test('a shove into the player\'s armed mine sets it off', () {
    final m = fight(600, 600 + gap);
    m.p1.position.x = 1050; // P1's mine, set down at 1050 (P1 back at 600 after)
    m.mines.add(Mine.placedBy(m.p1)..age = Mine.armTime);
    m.p1.position.x = 600;
    run(m, dt);
    expect(m.mines.length, 1);
    dashIn(m);
    expect(m.mines, isEmpty);
    expect(m.p2.state, FighterState.defeated);
  });

  test('no shove in the air: a fighter jumping over the dash is not shoved', () {
    final m = fight(600, 600 + gap);
    m.p2.input.jumpPressed = true;
    run(m, 4 * dt);
    expect(m.p2.isAirborne, isTrue);
    expect(dashIn(m, seconds: 0.3), 0);
    expect(m.p2.sinceShoved, double.infinity);
  });

  test('one shove per dash, even if the bodies touch again (pinned against a barrier)', () {
    const layout = ArenaLayout(barriers: [Barrier(centreX: 600 + gap + 45, width: 24, height: 80)]);
    final m = fight(600, 600 + gap, layout: layout);
    expect(dashIn(m), 1);
    run(m, Fighter.dashCooldown); // the next dash can shove again
    expect(dashIn(m), 1);
  });

  test('held items stay held', () {
    final pickUps = <String, (void Function(Fighter), bool Function(Fighter))>{
      'stick': ((f) => f.pickUpStick(), (f) => f.holdsStick),
      'bomb': ((f) => f.pickUpBomb(), (f) => f.holdsBomb),
      'darts': ((f) => f.pickUpDarts(), (f) => f.holdsDarts),
      'jetpack': ((f) => f.pickUpJetpack(), (f) => f.holdsJetpack),
      'mine': ((f) => f.pickUpMine(), (f) => f.holdsMine),
    };
    pickUps.forEach((name, item) {
      final m = fight(600, 600 + gap);
      item.$1(m.p2);
      dashIn(m);
      expect(item.$2(m.p2), isTrue, reason: name);
    });
  });

  group('the CPU', () {
    const shover = CpuLevel(reactionTime: 0.07, blockChance: 0, attackRange: 97.5, aggression: 0, shoveChance: 1);

    /// The CPU (at 600) against a player at [px] for [seconds]; how often it shoved.
    int cpuShoves({required bool playerBlocks, double px = 750, ArenaLayout layout = ArenaLayout.empty, double seconds = 3}) {
      final me = make(600, layout: layout), player = make(px, facingRight: false, layout: layout);
      final brain = CpuBrain(shover, random: Random(3));
      var shoves = 0;
      me.onShove = (_) => shoves++;
      for (var t = 0.0; t < seconds; t += dt) {
        player.input.block = playerBlocks;
        brain.think(dt, me, player);
        me.step(dt, player);
        player.step(dt, me);
      }
      return shoves;
    }

    test('shoves a player who keeps blocking in dash range (never more often than the cooldown allows)', () {
      final n = cpuShoves(playerBlocks: true, seconds: 3);
      expect(n, greaterThan(0));
      expect(n, lessThanOrEqualTo((3 / Fighter.dashCooldown).ceil()));
    });

    test('does not shove for nothing: the player not blocking, nothing behind them', () {
      expect(cpuShoves(playerBlocks: false), 0);
    });

    test('shoves even a player who isn\'t blocking with a pit right behind them', () {
      const layout = ArenaLayout(pits: [Pit(centreX: 920)]);
      // (the CPU needs the pits switched on in its hazards to see them)
      // (Task 10.11: the CPU a little further back: with a foot on the tacks a KO, its own dash guard keeps 18 px more off them)
      final me = make(560, layout: layout), player = make(750, facingRight: false, layout: layout);
      final m = MatchController(me, player, random: Random(1))..start(GameMode.twoPlayer);
      run(m, MatchController.countdownTime + dt);
      final brain = CpuBrain(shover, random: Random(4));
      var shoves = 0;
      me.onShove = (_) => shoves++;
      for (var t = 0.0; t < 2 && m.phase == MatchPhase.fighting; t += dt) {
        brain.think(dt, me, player);
        m.update(dt);
      }
      expect(shoves, 1);
      expect(player.fellInPit, isTrue);
    });

    test('the levels: a small chance, more for harder opponents, and the demo shoves too', () {
      expect(CpuLevel.easy.shoveChance, greaterThan(0));
      expect(CpuLevel.easy.shoveChance, lessThan(CpuLevel.hardest.shoveChance));
      expect(CpuLevel.hardest.shoveChance, lessThanOrEqualTo(0.5));
      expect(CpuLevel.forOpponent(5).shoveChance, inExclusiveRange(CpuLevel.easy.shoveChance, CpuLevel.hardest.shoveChance));
      expect(CpuLevel.demo.shoveChance, greaterThan(0));
    });
  });
}
