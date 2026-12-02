import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';

const dt = 1 / 60;

({Fighter p1, Fighter p2, MatchController m}) setup({double gap = 120}) {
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

void skipCountdown(MatchController m) => run(m, MatchController.countdownTime + dt);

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
    expect(s.p2.position.x - s.p1.position.x, greaterThanOrEqualTo(80 - 0.01));
  });

  test('time running out is a draw and nobody scores', () {
    final s = setup(gap: 400);
    skipCountdown(s.m);
    run(s.m, MatchController.roundTime + 0.1);
    expect(s.m.phase, MatchPhase.roundOver);
    expect(s.m.lastRoundWinner, 0);
    expect(s.m.p1Wins + s.m.p2Wins, 0);
  });

  test('first to two round wins takes the match, and restart resets everything', () {
    final s = setup();
    winMatchForP1(s.m, s.p1);
    expect(s.m.phase, MatchPhase.matchOver);
    expect(s.m.matchWinner, 1);
    expect(s.m.banner, 'PLAYER 1 WINS!');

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

    run(s.m, MatchController.idleReturnTime);
    expect(s.m.phase, MatchPhase.title);
    expect(s.m.p1Wins, 0);
    expect(s.m.p2Wins, 0);
    expect(s.m.matchWinner, 0);
    expect(s.m.round, 1);
    expect(s.p2.state, FighterState.idle);
    expect(s.p1.position.x, 600);
  });
}
