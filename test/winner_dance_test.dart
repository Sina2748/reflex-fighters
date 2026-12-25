import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/folded/folded_prism_art.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

// The winner's dance: after a knockout that ends the round, the winner dances once it stands on something (drawing
// only: it never moves the fighter or its hit box), a different dance from its last one, done before the next round.

const dt = 1 / 60;
const floor = 1230.0;
const layout = ArenaLayout(width: 2400, edgeMargin: 60);

Fighter make(double x, {bool right = true}) => Fighter(
    color: const Color(0xFF3FA9F5), art: FoldedSwitchArt(), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: layout);

/// A match with [count] fighters past its countdown, nothing dropping.
MatchController fight({int count = 2, GameMode mode = GameMode.twoPlayer}) {
  final fs = [for (var i = 0; i < count; i++) make(400.0 + 500 * i, right: i.isEven)];
  final m = MatchController(fs[0], fs[1], more: fs.sublist(2), random: Random(1))..start(mode);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  run(m, MatchController.countdownTime + dt);
  expect(m.phase, MatchPhase.fighting);
  return m;
}

void frame(MatchController m) {
  m.update(dt);
  for (final f in m.fighters) {
    f.update(dt); // (the art, as the game runs it every frame)
  }
}

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    frame(m);
  }
}

void main() {
  test('the round-over pause is 2.4 s (3.0 s after a sea or lava knockout, for the float)', () {
    expect(MatchController.roundOverTime, 2.4);
    expect(MatchController.waterRoundOverTime, 3.0);
    for (final d in DanceMove.values) {
      expect(d.length, inInclusiveRange(1.2, 1.6));
      expect(MatchController.danceDelay + d.length + MatchController.danceSpare, lessThan(MatchController.roundOverTime)); // (it fits)
    }
  });

  test('after a knockout the winner dances within 0.5 s, and the dance is over before the next round', () {
    final m = fight();
    m.p2.takeHit(cause: KoCause.punch);
    frame(m);
    expect(m.phase, MatchPhase.roundOver);
    var t = 0.0;
    while (!m.p1.dancing && t < 1) {
      frame(m);
      t += dt;
    }
    expect(m.p1.dancing, isTrue);
    expect(t, lessThanOrEqualTo(0.5));
    expect(m.p2.dancing, isFalse); // (only the winner)
    while (m.p1.dancing) {
      expect(m.phase, MatchPhase.roundOver);
      frame(m);
    }
    expect(m.phase, MatchPhase.roundOver); // the dance ended first; then a moment of guard
    run(m, MatchController.roundOverTime);
    expect(m.phase, MatchPhase.countdown);
    expect(m.p1.dancing, isFalse);
  });

  test('never the same dance twice in a row for a fighter (and every dance comes up)', () {
    final m = fight();
    final seen = <DanceMove>[];
    for (var round = 0; round < 30; round++) {
      if (m.phase == MatchPhase.matchOver) {
        m.restart(); // (a new match, the same fighters: each keeps its last dance)
        run(m, MatchController.countdownTime + dt);
      }
      expect(m.phase, MatchPhase.fighting, reason: 'round ${round + 1}');
      m.p2.takeHit(cause: KoCause.punch);
      for (var i = 0; i < 60 && !m.p1.dancing; i++) {
        frame(m);
      }
      seen.add(m.p1.dance!);
      while (m.phase == MatchPhase.roundOver) {
        frame(m);
      }
      if (m.phase == MatchPhase.countdown) run(m, MatchController.countdownTime + dt);
    }
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], isNot(seen[i - 1]), reason: 'dance ${i + 1}');
    }
    expect(seen.toSet(), DanceMove.values.toSet());
  });

  test('a winner in the air dances only after landing', () {
    final m = fight();
    m.p1.input.jumpPressed = true;
    run(m, 4 * dt);
    expect(m.p1.isAirborne, isTrue);
    m.p2.takeHit(cause: KoCause.punch);
    var landedAt = -1.0, t = 0.0;
    while (!m.p1.dancing && t < 2) {
      frame(m);
      t += dt;
      if (m.p1.isAirborne) expect(m.p1.dancing, isFalse);
      if (!m.p1.isAirborne && landedAt < 0) landedAt = t;
    }
    expect(m.p1.dancing, isTrue);
    expect(landedAt, greaterThan(MatchController.danceDelay)); // (it really was still in the air when it could have danced)
    expect(t - landedAt, lessThanOrEqualTo(0.5));
  });

  test('the dance is drawing only: the position and the hit box never move (and the drawing does)', () {
    final m = fight();
    m.p2.takeHit(cause: KoCause.punch);
    for (var i = 0; i < 60 && !m.p1.dancing; i++) {
      frame(m);
    }
    expect(m.p1.dancing, isTrue);
    final pos = m.p1.position.clone(), body = m.p1.body;
    final art = (m.p1.art as FoldedSwitchArt).folded;
    var moved = false;
    while (m.p1.dancing) {
      frame(m);
      expect(m.p1.position, pos);
      expect(m.p1.body, body);
      final (rise, sway, turn) = art.danceShift;
      if (rise != 0 || sway != 0 || turn != 0) moved = true;
      final recorder = PictureRecorder();
      m.p1.art.render(Canvas(recorder), m.p1); // (draws without trouble all the way through)
      recorder.endRecording().dispose();
    }
    expect(moved, isTrue);
    expect(art.danceShift, (0.0, 0.0, 0.0)); // back on the floor, square on, when it ends
  });

  test('each dance moves the figure its own way: the hop lifts it, the shuffle sways it, the spin turns it', () {
    for (final move in DanceMove.values) {
      final f = make(600);
      final art = (f.art as FoldedSwitchArt).folded;
      f.art.roundOver = true; // (the round is over: the art settles, and dances when told to)
      f.startDance(move);
      var rise = 0.0, sway = 0.0, turn = 0.0;
      while (f.dancing) {
        f.stepDance(dt);
        f.update(dt);
        final (r, s, t) = art.danceShift;
        rise = max(rise, r);
        sway = max(sway, s.abs());
        turn = max(turn, t);
      }
      final (big, still) = switch (move) {
        DanceMove.hop => (rise > 15, turn == 0),
        DanceMove.shuffle => (sway > 8, rise == 0 && turn == 0),
        DanceMove.spin => (turn > 0.9, rise == 0),
      };
      expect((big, still), (true, true), reason: '$move: rise $rise, sway $sway, turn $turn');
    }
  });

  test('holding a stick it dances with it, carried', () {
    final m = fight();
    m.p1.pickUpStick();
    m.p2.takeHit(cause: KoCause.punch);
    for (var i = 0; i < 60 && !m.p1.dancing; i++) {
      frame(m);
    }
    expect(m.p1.dancing, isTrue);
    expect(m.p1.holdsStick, isTrue); // (nothing dropped)
    final art = (m.p1.art as FoldedSwitchArt).folded;
    run(m, 0.5);
    final held = art.heldPointAndFist(Offset.zero);
    expect(held, isNotNull);
    expect((held!.$1 - held.$2).distance, lessThan(30)); // the grip is still in the fist
  });

  test('4 PLAYERS: nobody dances at a knockout that doesn\'t end the round; the last one standing does', () {
    final m = fight(count: 4, mode: GameMode.party);
    m.fighters[3].takeHit(cause: KoCause.punch);
    run(m, 1);
    expect(m.phase, MatchPhase.fighting);
    expect(m.fighters.any((f) => f.dancing), isFalse);
    m.fighters[2].takeHit(cause: KoCause.punch);
    m.fighters[1].takeHit(cause: KoCause.punch);
    frame(m);
    expect(m.phase, MatchPhase.roundOver);
    run(m, 0.5);
    expect([for (final f in m.fighters) f.dancing], [true, false, false, false]);
  });

  test('no dance after a time-out', () {
    final m = fight();
    run(m, MatchController.roundTime + dt);
    expect(m.phase, MatchPhase.roundOver);
    run(m, 1.5);
    expect(m.fighters.any((f) => f.dancing), isFalse);
  });
}
