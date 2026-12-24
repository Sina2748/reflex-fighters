import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/gas.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/roster.dart';
import 'package:reflex_fighters/game/starts.dart';
import 'package:reflex_fighters/game/stations.dart';

// Task 10.0: a match can hold any number of fighters (2 PLAYERS, Survival and the demo still have two).

const dt = 1 / 60;
const floor = 1230.0;
const flat = ArenaLayout(width: 2400, edgeMargin: 30);

Fighter make(double x, {bool right = true, ArenaLayout layout = flat}) =>
    Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: layout);

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    m.update(dt);
  }
}

/// [xs.length] fighters on a flat floor at [xs], past the countdown, nothing dropping.
MatchController fight(List<double> xs) {
  final fs = [for (var i = 0; i < xs.length; i++) make(xs[i], right: i.isEven)];
  final m = MatchController(fs[0], fs[1], more: fs.sublist(2), random: Random(1))..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

void main() {
  test('two fighters: the helpers give exactly what "the other one" was; the roster has Prism and Ember', () {
    final m = fight([600, 1200]);
    expect(m.fighters, [m.p1, m.p2]);
    expect(m.enemiesOf(m.p1), [m.p2]);
    expect(m.enemiesOf(m.p2), [m.p1]);
    expect((m.nearestEnemy(m.p1), m.nearestEnemy(m.p2)), (m.p2, m.p1));
    expect((m.playerOf(m.p1), m.playerOf(m.p2)), (1, 2));
    expect(m.wins, [0, 0]);
    expect(m.score, '0 - 0');
    expect([for (final r in roster) r.name], ['PRISM', 'EMBER', 'MOSS', 'VIOLET']); // (Moss and Violet: Task 10.1)
    expect(fighterNames, {1: 'PRISM', 2: 'EMBER', 3: 'MOSS', 4: 'VIOLET'});
    expect(keysFor(GameMode.twoPlayer, 3), isNull); // (players 3 and 4: controllers only)
  });

  for (final count in [3, 4]) {
    test('$count fighters driven by scripted keys play 200 rounds on every arena without an error', () {
      final rng = Random(count);
      final fs = [for (var i = 0; i < count; i++) make(0, right: i.isEven, layout: Arenas.all.first.layout)];
      final m = MatchController(fs[0], fs[1], more: fs.sublist(2), random: Random(count + 10))..useArenas();
      m.start(GameMode.twoPlayer);
      var rounds = 0, outs = 0, frames = 0;
      final koCauses = <Fighter, Object?>{};
      var lastPhase = m.phase;
      while (rounds < 200) {
        frames++;
        expect(frames, lessThan(200 * 70 * 60), reason: 'stuck'); // (room for 200 rounds of a full minute each: the scripted keys rarely end one sooner)
        if (m.phase == MatchPhase.countdown) m.roundEndsAtFirstKo = m.round.isOdd; // (half the rounds: the last one standing wins)
        if (m.phase == MatchPhase.fighting && lastPhase == MatchPhase.countdown) m.roundTimeLeft = min(m.roundTimeLeft, 10); // (short rounds)
        for (final f in fs) {
          final i = f.input;
          if (rng.nextDouble() < 0.05) {
            i.left = rng.nextDouble() < 0.4;
            i.right = !i.left && rng.nextDouble() < 0.6;
          }
          i.block = rng.nextDouble() < 0.1;
          i.attack = rng.nextDouble() < 0.3;
          i.down = rng.nextDouble() < 0.05;
          if (rng.nextDouble() < 0.06) i.attackPressed = true;
          if (rng.nextDouble() < 0.02) i.jumpPressed = true;
          if (rng.nextDouble() < 0.01) i.dashPressed = true;
          if (rng.nextDouble() < 0.004) i.throwAwayPressed = true;
        }
        m.update(dt);
        for (final f in fs) {
          expect(f.position.x.isFinite && f.position.y.isFinite, isTrue);
          if (f.isOut) {
            koCauses.putIfAbsent(f, () => f.koCause); // (out: never knocked out again)
            expect(f.koCause, koCauses[f]);
            expect(m.enemiesOf(fs.firstWhere((g) => g != f)), isNot(contains(f)));
          }
        }
        if (m.phase == MatchPhase.roundOver && lastPhase == MatchPhase.fighting) {
          rounds++;
          outs += fs.where((f) => f.isOut).length;
          koCauses.clear();
        }
        if (m.phase == MatchPhase.matchOver) m.restart();
        lastPhase = m.phase;
      }
      // ignore: avoid_print
      print('$count fighters: 200 rounds in ${(frames / 60).round()} s of play; $outs fighters went out along the way; wins ${m.wins}');
      expect(outs, greaterThan(0)); // (the "last one standing" rounds put some out)
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  group('with four fighters anyone can be hit', () {
    test('a grenade blast catches every fighter it reaches, whoever threw it', () {
      final m = fight([300, 1000, 1080, 1800]);
      m.bomb = Bomb.droppedAt(m.p1, 1040, floor - BombPickup.size / 2 - 1);
      run(m, 0.2);
      expect([for (final f in m.fighters) f.koCause], [null, KoCause.bomb, KoCause.bomb, null]);
      expect(m.fighters[2].koBy, m.p1);
    });

    test('a mine goes off under any other fighter, never its owner; a dart hits whoever it meets first', () {
      final m = fight([300, 2100, 900, 1800]);
      m.p1.position.x = 1500;
      m.mines.add(Mine.placedBy(m.p1));
      m.p1.position.x = 300;
      run(m, Mine.armTime + 0.1); // armed: nobody on it yet
      expect(m.mines.length, 1);
      m.fighters[2].position.x = 1500; // player 3 walks onto it
      run(m, dt * 2);
      expect((m.fighters[2].koCause, m.fighters[2].koBy), (KoCause.mine, m.p1));

      final n = fight([300, 2100, 700, 1100]);
      n.darts.add(Dart.thrownBy(n.p1)); // flying right: player 3 (at 700) is first in its way, player 4 behind
      run(n, 0.6);
      expect([for (final f in n.fighters) f.koCause], [null, null, KoCause.dart, null]);
      expect(n.fighters[2].koBy, n.p1);
    });

    test('a running chainsaw cuts any fighter in front; fire burns any fighter in it', () {
      final m = fight([800, 2100, 300, 860]);
      m.p1
        ..facingRight = true
        ..pickUpSaw();
      m.p1.input.attack = true;
      run(m, 1);
      expect((m.fighters[3].koCause, m.fighters[3].koBy), (KoCause.saw, m.p1));

      final n = fight([300, 2100, 1200, 1700]);
      n.p1.position.x = 1200;
      n.trails.add(GasTrail.pouredBy(n.p1)..light());
      n.p1.position.x = 300;
      run(n, 0.5);
      expect((n.fighters[2].koCause, n.fighters[2].koBy), (KoCause.fire, n.p1));
    });

    test('a station\'s missile blast catches any fighter but its sender', () {
      final m = fight([300, 2100, 1200, 1260]);
      m.stations.blasts.add(MissileBlast(Offset(1230, floor - 60), m.p1));
      run(m, dt);
      expect([for (final f in m.fighters) f.koCause], [null, null, KoCause.missile, KoCause.missile]);
      expect(m.fighters[3].koBy, m.p1);
    });
  });

  test('out of the round: a fighter knocked out (when the round goes on) is out, can\'t be hit again, isn\'t aimed at, and the last one standing wins', () {
    final m = fight([300, 2100, 1200, 1700])..roundEndsAtFirstKo = false;
    final p3 = m.fighters[2];
    p3.takeHit(by: m.p1);
    run(m, dt);
    expect((m.phase, p3.isOut), (MatchPhase.fighting, true));
    expect(m.enemiesOf(m.p1), [m.p2, m.fighters[3]]);
    expect(m.inRound, isNot(contains(p3)));
    expect(m.nearestEnemy(m.fighters[3]), m.p2); // (not p3, though p3 is nearer)
    m.bomb = Bomb.droppedAt(m.p1, 1200, floor - BombPickup.size / 2 - 1); // a blast right on it: nothing
    run(m, 0.2);
    expect((p3.koCause, p3.koBy), (KoCause.punch, m.p1));
    m.p2.takeHit();
    run(m, dt);
    expect(m.phase, MatchPhase.fighting); // two left
    m.fighters[3].takeHit(by: m.p1);
    run(m, dt);
    expect((m.phase, m.lastRoundWinner), (MatchPhase.roundOver, 1));
    expect(m.wins, [1, 0, 0, 0]);
    // A new round: everyone back in.
    run(m, MatchController.roundOverTime + MatchController.countdownTime + 0.1);
    expect(m.fighters.where((f) => f.isOut), isEmpty);
  });

  test('the first knockout still ends the round (today\'s rule) with any number of fighters; a double KO is a draw', () {
    final m = fight([300, 2100, 1200, 1700]);
    m.fighters[3].takeHit();
    run(m, dt);
    expect((m.phase, m.lastRoundWinner), (MatchPhase.roundOver, 0)); // (three still standing: nobody won)
    final n = fight([300, 2100]);
    n.p2.takeHit();
    run(n, dt);
    expect((n.phase, n.lastRoundWinner, n.p1Wins), (MatchPhase.roundOver, 1, 1));
  });

  group('startsFor', () {
    test('two: exactly the arena\'s own P1 and P2 starts, on every arena', () {
      for (final a in Arenas.all) {
        expect(startsFor(a, 2), [StartSpot(a.p1StartX, a.p1StartHeight), StartSpot(a.p2StartX, a.p2StartHeight)], reason: a.id);
      }
    });

    test('three and four on every arena: on a floor or ledge, 400 px from every other start, never over sea, lava, pits or spikes, nor in a wall or station; the same every time', () {
      for (final a in Arenas.all) {
        final l = a.layout;
        for (final count in [3, 4]) {
          final s = startsFor(a, count);
          expect(s.length, count);
          expect(startsFor(a, count), s, reason: 'the same every time');
          for (var i = 2; i < count; i++) {
            final spot = s[i];
            final why = '${a.id}: start ${i + 1} at $spot';
            for (var j = 0; j < count; j++) {
              if (j != i) expect(Offset(spot.x - s[j].x, spot.height - s[j].height).distance, greaterThanOrEqualTo(minStartGap - 1e-6), reason: why);
            }
            expect(spot.x, inInclusiveRange(l.minX, l.maxX), reason: why);
            if (spot.height == 0) {
              expect(l.seaUnder(spot.x), isNull, reason: why);
            } else {
              expect(l.ledges.any((e) => e.height == spot.height && e.isOver(spot.x)), isTrue, reason: '$why: on a ledge');
            }
            expect(l.seaUnder(spot.x - Fighter.bodyWidth / 2) ?? l.seaUnder(spot.x + Fighter.bodyWidth / 2), isNull, reason: why);
            expect(l.pits.any((p) => p.isOver(spot.x)), isFalse, reason: why);
            final feet = a.floorY - spot.height;
            final body = Rect.fromLTRB(spot.x - Fighter.bodyWidth / 2, feet - Fighter.bodyHeight, spot.x + Fighter.bodyWidth / 2, feet - 1);
            for (final r in [for (final w in l.walls) w.rect(a.floorY), for (final st in l.stations) st.rect(a.floorY), for (final w in l.spikeWalls) w.rect(a.floorY), for (final b in l.barriers) b.rect(a.floorY)]) {
              expect(r.overlaps(body), isFalse, reason: '$why: inside $r');
            }
          }
        }
      }
    });

    test('hand-placed P3 and P4 starts win over the automatic ones, and survive the JSON round trip', () {
      final a = Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
        Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
        Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
        Piece(Pieces.p3, {'x': 900.0, 'height': 0.0}),
      ]);
      expect(startsFor(a, 3)[2], const StartSpot(900, 0));
      expect(startsFor(a, 4)[3], isNot(const StartSpot(900, 0)));
      final back = Arena.parse(a.toJsonText());
      expect((back.p3Start, back.p4Start), (const StartSpot(900, 0), null));
      expect(startsFor(Arena.parse(Arena.desk.toJsonText()), 2), startsFor(Arena.desk, 2)); // (old arenas load as before)
    });
  });
}
