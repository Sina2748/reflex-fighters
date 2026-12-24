import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/starts.dart';

// 4 PLAYERS starts: every start (P1, P2 and P3 / P4, by hand or picked by startsFor) can reach every other one, walking
// and jumping by the CPU route finder's rules; none is boxed in behind a wall. (Hall of Kings had two fighters trapped
// behind its cement walls near the world's edges.)

const dt = 1 / 60;

/// A test arena 2400 wide with these [pieces] (P1 at 600 and P2 at 1800 unless given).
Arena arenaOf(List<Piece> pieces) => Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
      if (!pieces.any((p) => p.kind == Pieces.p1)) Piece(Pieces.p1, {'x': 600.0, 'height': 0.0}),
      if (!pieces.any((p) => p.kind == Pieces.p2)) Piece(Pieces.p2, {'x': 1800.0, 'height': 0.0}),
      ...pieces,
    ]);

Piece wall(double x, String material) => Piece(Pieces.wall, {'x': x, 'base': 0.0, 'material': material});

void main() {
  test('every playable arena: in 4 PLAYERS each of the 4 starts can reach every other one, and none is behind a wall', () {
    for (final a in Arenas.playable) {
      expect(ArenaChecks.partyStartProblems(a), isEmpty, reason: a.id);
      final starts = startsFor(a, 4);
      for (var i = 0; i < 4; i++) {
        for (var j = 0; j < 4; j++) {
          if (i != j) expect(ArenaChecks.movesBetweenSpots(a, starts[i], starts[j]), isNotNull, reason: '${a.id}: P${i + 1} to P${j + 1}');
        }
      }
      for (final s in starts.sublist(2)) {
        expect(safeStart(a, s), isTrue, reason: '${a.id}: $s');
      }
    }
  });

  test('Hall of Kings: no walls; its P3 and P4 start on the open floor and every start reaches every other', () {
    final a = Arenas.byId('hallofkings');
    expect(a.layout.walls, isEmpty);
    expect(a.layout.blocks, hasLength(2)); // (the rest of the layout as it was: its two cement floor blocks...)
    expect(a.layout.ledges.where((l) => l.height > 0).length, greaterThanOrEqualTo(9)); // (...and its ledges)
    final starts = startsFor(a, 4);
    expect(starts.sublist(0, 2), [StartSpot(750, 0), StartSpot(1850, 0)]);
    expect(ArenaChecks.partyStartProblems(a), isEmpty);
  });

  test('the check catches a start boxed in behind a cement wall (as Hall of Kings had)', () {
    final a = arenaOf([wall(100, 'cement'), wall(2300, 'cement')]);
    final trapped = [StartSpot(a.p1StartX, 0), StartSpot(a.p2StartX, 0), const StartSpot(40, 0), const StartSpot(2360, 0)];
    final problems = ArenaChecks.partyStartProblems(a, starts: trapped);
    expect(problems, contains('in 4 PLAYERS, P1 (x 600) cannot reach P3 (x 40)'));
    expect(problems, contains('in 4 PLAYERS, P4 (x 2360) cannot reach P2 (x 1800)'));
    expect(ArenaChecks.problems(a, simulate: false), isEmpty); // (startsFor itself now picks safe spots)
  });

  test('startsFor never puts P3 / P4 between a wall and the world\'s edge, cement, brick or paper, nor anywhere it can\'t reach', () {
    for (final material in ['cement', 'brick', 'paper']) {
      final a = arenaOf([wall(200, material), wall(2200, material)]);
      final starts = startsFor(a, 4);
      for (final s in starts.sublist(2)) {
        expect(s.x, inInclusiveRange(200, 2200), reason: '$material: $s is behind a wall');
        expect(safeStart(a, s), isTrue);
      }
      expect(ArenaChecks.partyStartProblems(a), isEmpty, reason: material);
    }
    // A ledge nobody can get up to (far too high): never a start, however far from the others.
    final high = arenaOf([Piece(Pieces.ledge, {'x': 200.0, 'height': 900.0, 'width': 300.0})]);
    for (final s in startsFor(high, 4).sublist(2)) {
      expect(s.height, 0, reason: '$s');
    }
  });

  test('a hand-placed P3 behind a wall gives way to the next safe spot; a safe one is kept', () {
    final boxed = arenaOf([wall(200, 'cement'), Piece(Pieces.p3, {'x': 80.0, 'height': 0.0})]);
    expect(boxed.p3Start, const StartSpot(80, 0));
    expect(startsFor(boxed, 3)[2], isNot(const StartSpot(80, 0)));
    expect(startsFor(boxed, 3)[2].x, greaterThan(200));
    final open = arenaOf([wall(200, 'cement'), Piece(Pieces.p3, {'x': 1200.0, 'height': 0.0})]);
    expect(startsFor(open, 3)[2], const StartSpot(1200, 0));
  });

  test('the route search rides a lift from its island even when the lift stops over the sea (Liberty Harbour, Twelve Stacks)', () {
    for (final id in ['liberty', 'twelvestacks']) {
      final a = Arenas.byId(id);
      final right = startsFor(a, 4).reduce((s, t) => s.x > t.x ? s : t);
      expect(ArenaChecks.movesBetweenSpots(a, StartSpot(a.p1StartX, 0), right), isNotNull, reason: id);
      expect(ArenaChecks.movesBetweenSpots(a, right, StartSpot(a.p1StartX, 0)), isNotNull, reason: id);
    }
  });

  test('a 4 PLAYERS match on Hall of Kings, four CPUs: every fighter meets the others, rounds end in knockouts', () {
    final a = Arenas.byId('hallofkings');
    final fs = [for (var i = 0; i < 4; i++) Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: i.isEven, startPosition: Vector2.zero(), arena: a.layout)];
    final m = MatchController(fs[0], fs[1], more: fs.sublist(2), random: Random(3));
    expect(m.setArena(a), isTrue);
    m.startParty(fs);
    final brains = [for (var i = 0; i < 4; i++) CpuBrain(CpuLevel.forOpponent(3), random: Random(10 + i))];
    expect([for (final f in fs) f.position.x], [for (final s in startsFor(a, 4)) s.x]);
    var rounds = 0, timeOuts = 0;
    final causes = <String, int>{};
    final met = <int>{};
    var last = m.phase;
    for (var t = 0.0; t < 600 && m.phase != MatchPhase.matchOver; t += dt) {
      if (m.phase == MatchPhase.fighting) {
        for (var i = 0; i < 4; i++) {
          final me = fs[i];
          if (me.isOut || me.state == FighterState.defeated) continue;
          final enemies = [for (final f in fs) if (f != me && !f.isOut && f.state != FighterState.defeated) f];
          if (enemies.isEmpty) continue;
          enemies.sort((p, q) => (p.position.x - me.position.x).abs().compareTo((q.position.x - me.position.x).abs()));
          brains[i].think(dt, me, enemies.first, enemies: enemies);
          if ((enemies.first.position - me.position).length < 150) met.add(i);
        }
      }
      m.update(dt);
      if (m.phase == MatchPhase.roundOver && last == MatchPhase.fighting) {
        rounds++;
        final down = [for (final f in fs) if (f.koCause != null) f.koCause!.name];
        if (down.isEmpty) timeOuts++;
        for (final c in down) {
          causes[c] = (causes[c] ?? 0) + 1;
        }
      }
      last = m.phase;
    }
    // ignore: avoid_print
    print('Hall of Kings 4 PLAYERS (4 CPUs): $rounds rounds, $timeOuts time-outs, wins ${m.wins}, KOs $causes, match over: ${m.phase == MatchPhase.matchOver}');
    expect(rounds, greaterThanOrEqualTo(3));
    expect(met, {0, 1, 2, 3}, reason: 'every fighter got within reach of another');
    expect(timeOuts, lessThan(rounds));
  });
}
