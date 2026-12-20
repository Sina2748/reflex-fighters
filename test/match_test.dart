import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/scale.dart';

const dt = 1 / 60;

({Fighter p1, Fighter p2, MatchController m}) setup({double gap = 120 * fighterScale}) {
  final p1 = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 600));
  final p2 = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(600 + gap, 600));
  final m = MatchController(p1, p2)..start(); // skip the title screen
  return (p1: p1, p2: p2, m: m);
}

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    m.update(dt);
  }
}

void skipCountdown(MatchController m) {
  m.skipMatchPoint(); // (a match point round: its intro skipped, as a key press does)
  run(m, MatchController.countdownTime + dt);
}

/// Player 1 wins two rounds in a row, ending on the winner screen.
void winMatchForP1(MatchController m, Fighter p1) {
  for (var i = 0; i < 2; i++) {
    skipCountdown(m);
    p1.input.attackPressed = true;
    run(m, 0.3);
    run(m, MatchController.roundOverTime + dt);
  }
}

void main() {
  test('starts on the title screen, and start() begins the countdown', () {
    final p1 = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 600));
    final p2 = Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(720, 600));
    final m = MatchController(p1, p2);
    expect(m.phase, MatchPhase.title);
    expect(m.banner, '');

    // Nothing happens on the title screen, however long you wait.
    p1.input.right = true;
    run(m, 5);
    expect(m.phase, MatchPhase.title);
    expect(p1.position.x, 600);

    m.start();
    expect(m.phase, MatchPhase.countdown);
    expect(m.round, 1);
    expect(m.banner, 'ROUND 1');
  });

  test('starts with a countdown, then fighting', () {
    final s = setup();
    expect(s.m.phase, MatchPhase.countdown);
    skipCountdown(s.m);
    expect(s.m.phase, MatchPhase.fighting);
  });

  test('fighters cannot move during the countdown', () {
    final s = setup();
    s.p1.input.right = true;
    run(s.m, 1);
    expect(s.p1.position.x, 600);
  });

  test('an attack in range wins the round', () {
    final s = setup();
    skipCountdown(s.m);
    s.p1.input.attackPressed = true;
    run(s.m, 0.3);
    expect(s.p2.state, FighterState.defeated);
    expect(s.m.phase, MatchPhase.roundOver);
    expect(s.m.p1Wins, 1);
    expect(s.m.banner, 'PRISM WINS THE ROUND');
  });

  test('hit stop freezes the fight briefly but the round ends the same way', () {
    final s = setup();
    final hits = <Fighter>[];
    s.m.onHit = hits.add;
    skipCountdown(s.m);
    s.p1.input.attackPressed = true;
    while (s.m.phase == MatchPhase.fighting) {
      s.m.update(dt);
    }

    // The hit ends the round right away, exactly as without hit stop.
    expect(s.m.phase, MatchPhase.roundOver);
    expect(s.m.lastRoundWinner, 1);
    expect(s.m.p1Wins, 1);
    expect(s.p2.state, FighterState.defeated);
    expect(hits, [s.p2]);
    expect(s.m.hitStopLeft, MatchController.hitStopTime);

    // The "round over" pause is only delayed by the freeze...
    run(s.m, MatchController.roundOverTime);
    expect(s.m.phase, MatchPhase.roundOver);
    // ...and then round 2 starts with the score unchanged.
    run(s.m, MatchController.hitStopTime + 2 * dt);
    expect(s.m.phase, MatchPhase.countdown);
    expect(s.m.round, 2);
    expect(s.m.p1Wins, 1);
    expect(s.m.hitStopLeft, 0);
  });

  test('a blocked attack reports where it hit the shield, with no hit stop', () {
    final s = setup();
    final contacts = <Offset>[];
    s.m.onBlock = contacts.add;
    s.m.onHit = (_) => fail('a blocked attack is not a hit');
    skipCountdown(s.m);
    s.p2.input.block = true;
    s.p1.input.attackPressed = true;
    run(s.m, 0.2);
    expect(contacts.length, 1);
    expect(contacts.single.dx, 600 + 120 * fighterScale - Fighter.bodyWidth / 2); // p2's front edge
    expect(s.m.hitStopLeft, 0);
  });

  test('onFight fires once per round when FIGHT! appears, onMatchWon once at the end', () {
    final s = setup();
    var fights = 0, wins = 0;
    s.m.onFight = () => fights++;
    s.m.onMatchWon = () => wins++;

    run(s.m, MatchController.countdownTime / 2 - 0.1);
    expect(s.m.banner, 'ROUND 1');
    expect(fights, 0);
    run(s.m, 0.2);
    expect(s.m.banner, 'FIGHT!');
    expect(fights, 1);

    // Finish the countdown we're in, then win two rounds.
    run(s.m, MatchController.countdownTime / 2);
    s.m.p1.input.attackPressed = true;
    run(s.m, 0.3);
    run(s.m, MatchController.roundOverTime + MatchController.hitStopTime + dt);
    expect(wins, 0);
    skipCountdown(s.m);
    s.m.p1.input.attackPressed = true;
    run(s.m, 0.3);
    run(s.m, MatchController.roundOverTime + MatchController.hitStopTime + dt);
    expect(s.m.phase, MatchPhase.matchOver);
    expect(fights, 2);
    expect(wins, 1);
  });

  test('onDash fires when a dash starts, not during its cooldown', () {
    final s = setup(gap: 600);
    var dashes = 0;
    s.p1.onDash = () => dashes++;
    skipCountdown(s.m);
    s.p1.input.dashPressed = true;
    run(s.m, 0.2);
    s.p1.input.dashPressed = true; // still cooling down
    run(s.m, 0.2);
    expect(dashes, 1);
  });

  test('an attack out of range misses', () {
    final s = setup(gap: 400);
    skipCountdown(s.m);
    s.p1.input.attackPressed = true;
    run(s.m, 0.6);
    expect(s.p2.state, isNot(FighterState.defeated));
    expect(s.m.phase, MatchPhase.fighting);
  });

  test('blocking stops the hit and stuns the attacker', () {
    final s = setup();
    skipCountdown(s.m);
    s.p2.input.block = true;
    s.p1.input.attackPressed = true;
    run(s.m, 0.2);
    expect(s.p2.state, FighterState.blocking);
    expect(s.p1.state, FighterState.stunned);
    expect(s.m.phase, MatchPhase.fighting);
  });

  test('a blocked attacker slides back 30 px over 0.12 s, and is stunned exactly as long as before', () {
    final s = setup();
    skipCountdown(s.m);
    s.p2.input.block = true;
    s.p1.input.attackPressed = true;
    final start = s.p1.position.x;
    var stunnedFor = 0.0, slideTime = 0.0, biggestStep = 0.0;
    for (var t = 0.0; t < 1; t += dt) {
      final before = s.p1.position.x;
      s.m.update(dt);
      final step = (s.p1.position.x - before).abs();
      if (step > 0.001) slideTime += dt;
      if (step > biggestStep) biggestStep = step;
      if (s.p1.state == FighterState.stunned) stunnedFor += dt;
    }
    expect(start - s.p1.position.x, closeTo(Fighter.blockedKnockBack, 0.01)); // the whole knock-back...
    expect(slideTime, closeTo(Fighter.knockBackTime, 2 * dt)); // ...spread over about 0.12 s
    expect(biggestStep, lessThan(Fighter.blockedKnockBack / 4));
    expect(stunnedFor, closeTo(Fighter.blockedStunTime, 2 * dt));
  });

  test('dash moves quickly, then has a cooldown', () {
    final s = setup(gap: 600);
    skipCountdown(s.m);
    s.p1.input.dashPressed = true;
    run(s.m, 0.2);
    final afterDash = s.p1.position.x;
    expect(afterDash - 600, greaterThan(100));
    s.p1.input.dashPressed = true;
    run(s.m, 0.2);
    expect(s.p1.position.x, closeTo(afterDash, 1)); // still cooling down
  });

  test('fighters cannot walk through each other', () {
    final s = setup();
    skipCountdown(s.m);
    s.p1.input.right = true;
    run(s.m, 2);
    expect(s.p2.position.x - s.p1.position.x, greaterThanOrEqualTo(Fighter.bodyWidth - 0.01));
  });

  test('a round lasts 60 s; time running out is a draw and nobody scores', () {
    expect(MatchController.roundTime, 60);
    final s = setup(gap: 400);
    skipCountdown(s.m);
    run(s.m, 59.9);
    expect((s.m.phase, s.m.roundTimeLeft.ceil()), (MatchPhase.fighting, 1));
    run(s.m, 0.2);
    expect(s.m.phase, MatchPhase.roundOver);
    expect(s.m.lastRoundWinner, 0);
    expect(s.m.p1Wins + s.m.p2Wins, 0);
  });

  test('first to two round wins takes the match, and restart resets everything', () {
    final s = setup();
    winMatchForP1(s.m, s.p1);
    expect(s.m.phase, MatchPhase.matchOver);
    expect(s.m.matchWinner, 1);
    expect(s.m.banner, 'PRISM WINS!');

    expect(s.m.streak.message, 'PRISM STAYS ON! Next challenger, step up!');

    s.m.restart();
    expect(s.m.streak.count, 1); // play again keeps the streak going
    winMatchForP1(s.m, s.p1);
    expect(s.m.streak.message, 'PRISM: 2 WINS IN A ROW!');

    s.m.restart();
    expect(s.m.phase, MatchPhase.countdown);
    expect(s.m.p1Wins, 0);
    expect(s.p2.state, FighterState.idle);
    expect(s.p1.position.x, 600);
  });

  test('the winner screen goes back to the title after 8 seconds with no input', () {
    final s = setup();
    winMatchForP1(s.m, s.p1);
    expect(s.m.phase, MatchPhase.matchOver);
    expect(s.m.score, '2 - 0');

    // A key press restarts the wait, so the screen stays up a bit longer.
    run(s.m, 6);
    s.m.noteInput();
    run(s.m, 6);
    expect(s.m.phase, MatchPhase.matchOver);

    expect(s.m.streak.count, 1);
    run(s.m, MatchController.idleReturnTime);
    expect(s.m.phase, MatchPhase.title);
    expect(s.m.streak.count, 0); // streak ended, players have left
    expect(s.m.streak.bestText, 'Best streak: PRISM 1'); // best is kept
    expect(s.m.p1Wins, 0);
    expect(s.m.p2Wins, 0);
    expect(s.m.matchWinner, 0);
    expect(s.m.round, 1);
    expect(s.p2.state, FighterState.idle);
    expect(s.p1.position.x, 600);
  });
}
