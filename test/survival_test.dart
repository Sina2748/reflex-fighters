import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/scale.dart';
import 'package:reflex_fighters/game/survival.dart';

const dt = 1 / 60;

/// A CPU that never attacks or blocks.
const passive = CpuLevel(reactionTime: 1, blockChance: 0, attackRange: 130, aggression: 0);

MatchController newMatch({CpuLevel Function(int)? levelFor}) => MatchController(
      Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 600)),
      Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(600 + 120 * fighterScale, 600)),
      cpu: CpuBrain(passive, random: Random(1)),
      levelFor: levelFor ?? (_) => passive,
    );

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    m.update(dt);
  }
}

void skipCountdown(MatchController m) => run(m, MatchController.countdownTime + dt);

/// Player 1 lands a hit at the start of the round, then the round-over pause runs out.
void winRound(MatchController m) {
  skipCountdown(m);
  m.p1.input.attackPressed = true;
  run(m, 0.3);
  run(m, MatchController.roundOverTime + MatchController.hitStopTime + dt);
}

/// Stand still until the round timer runs out, then the round-over pause.
void timeOut(MatchController m) {
  skipCountdown(m);
  run(m, MatchController.roundTime + MatchController.roundOverTime + dt);
}

void main() {
  group('SurvivalRun', () {
    test('the best run only goes up', () {
      final r = SurvivalRun()..start();
      r
        ..recordWin()
        ..recordWin()
        ..recordWin()
        ..end();
      expect(r.best, 3);
      r
        ..start()
        ..recordWin()
        ..end();
      expect(r.beaten, 1);
      expect(r.best, 3); // a shorter run doesn't lower it
      expect(r.bestText, 'Best survival run: 3');
    });

    test('isNewBest only when the run beat the old best', () {
      final r = SurvivalRun()..start()..end();
      expect(r.isNewBest, isFalse); // beating nobody is not a best
      expect(r.bestText, '');
      expect(r.bestLine, ''); // no "Best run: 0" 

      r
        ..start()
        ..recordWin()
        ..recordWin()
        ..end();
      expect(r.isNewBest, isTrue);
      expect(r.bestLine, 'NEW BEST!');

      r
        ..start()
        ..recordWin()
        ..recordWin()
        ..end();
      expect(r.isNewBest, isFalse); // a tie is not a new best
      expect(r.bestLine, 'Best run: 2');
      expect(r.resultText, 'YOU BEAT 2 OPPONENTS');

      r
        ..start()
        ..recordWin()
        ..end();
      expect(r.resultText, 'YOU BEAT 1 OPPONENT');
      expect(r.isNewBest, isFalse);
    });
  });

  group('Survival match', () {
    test('the win jingle plays only for a new best (always in 2 PLAYERS)', () {
      final m = newMatch()..start(GameMode.survival);
      winRound(m);
      timeOut(m);
      expect(m.run.isNewBest, isTrue);
      expect(m.celebrates, isTrue);

      m.restart();
      timeOut(m); // beat nobody: not a new best
      expect(m.phase, MatchPhase.matchOver);
      expect(m.celebrates, isFalse);

      m.mode = GameMode.twoPlayer;
      expect(m.celebrates, isTrue);
    });

    test('beating opponent 1 brings on opponent 2 with a harder level', () {
      final m = MatchController(
        Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 600)),
        Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(600 + 120 * fighterScale, 600)),
        cpu: CpuBrain(CpuLevel.easy, random: _HighRolls()), // never chooses to block, so the punch lands
      )..start(GameMode.survival);
      expect(m.banner, 'OPPONENT 1');
      expect(m.cpu.level.blockChance, CpuLevel.forOpponent(1).blockChance);

      skipCountdown(m);
      m.p1.input.attackPressed = true;
      run(m, 0.3);
      expect(m.phase, MatchPhase.roundOver);
      expect(m.banner, 'KO! NEXT OPPONENT');
      run(m, MatchController.roundOverTime + dt);

      expect(m.run.beaten, 1);
      expect(m.phase, MatchPhase.countdown);
      expect(m.banner, 'OPPONENT 2');
      expect(m.cpu.level.blockChance, CpuLevel.forOpponent(2).blockChance);
      expect(m.cpu.level.aggression, greaterThan(CpuLevel.forOpponent(1).aggression));
    });

    test('losing a round ends the run', () {
      final keen = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 130, aggression: 1);
      final m = newMatch(levelFor: (n) => n == 1 ? passive : keen)..start(GameMode.survival);
      winRound(m); // beat opponent 1
      skipCountdown(m);
      for (var t = 0.0; t < 2 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt); // opponent 2 hits the idle player
      }
      expect(m.banner, 'EMBER WINS THE ROUND'); // the run ends: the normal banner
      run(m, MatchController.roundOverTime + MatchController.hitStopTime + dt);
      expect(m.phase, MatchPhase.matchOver);
      expect(m.banner, 'RUN OVER');
      expect(m.run.beaten, 1);
      expect(m.run.best, 1);
      expect(m.run.isNewBest, isTrue);
    });

    test('a time-out draw ends the run too', () {
      final m = newMatch()..start(GameMode.survival);
      winRound(m);
      winRound(m);
      skipCountdown(m);
      run(m, MatchController.roundTime + dt);
      expect(m.banner, 'TIME! DRAW');
      run(m, MatchController.roundOverTime);
      expect(m.lastRoundWinner, 0);
      expect(m.phase, MatchPhase.matchOver);
      expect(m.run.beaten, 2);
    });

    test('play again starts a fresh run at opponent 1', () {
      final levels = <int>[];
      final m = newMatch(levelFor: (n) {
        levels.add(n);
        return passive;
      })
        ..start(GameMode.survival);
      winRound(m);
      timeOut(m);
      expect(m.phase, MatchPhase.matchOver);

      m.restart();
      expect(m.mode, GameMode.survival);
      expect(m.run.beaten, 0);
      expect(m.run.best, 1); // the best stays
      expect(m.banner, 'OPPONENT 1');
      expect(levels, [1, 2, 1]);
    });

    test('2 PLAYERS is still best of 3 with streaks, after a Survival run', () {
      final m = newMatch()..start(GameMode.survival);
      winRound(m);
      timeOut(m);
      run(m, MatchController.idleReturnTime + dt); // back to the title
      expect(m.phase, MatchPhase.title);

      m.start(); // 2 PLAYERS is highlighted again
      expect(m.mode, GameMode.twoPlayer);
      expect(m.banner, 'ROUND 1');
      winRound(m);
      expect(m.phase, MatchPhase.countdown); // one round is not enough
      expect(m.banner, 'MATCH POINT'); // (one round from the match: the intro first, Task 9.1)
      m.skipMatchPoint();
      expect(m.banner, 'ROUND 2');
      winRound(m);
      expect(m.phase, MatchPhase.matchOver);
      expect(m.score, '2 - 0');
      expect(m.streak.count, 1);
      expect(m.run.best, 1); // Survival's best is kept separately
    });
  });
}

/// Dice that always roll 0.99: a CPU using them never decides to block or attack.
class _HighRolls implements Random {
  @override
  double nextDouble() => 0.99;
  @override
  int nextInt(int max) => max - 1;
  @override
  bool nextBool() => true;
}
