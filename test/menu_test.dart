import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';

const dt = 1 / 60;
const passive = CpuLevel(reactionTime: 1, blockChance: 0, attackRange: 130, aggression: 0);

MatchController newMatch() => MatchController(
      Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 600)),
      Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(720, 600)),
      // A CPU that never attacks or blocks, so player 1 always wins.
      cpu: CpuBrain(passive, random: Random(1)),
      levelFor: (_) => passive,
    );

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    m.update(dt);
  }
}

void main() {
  test('the highlight starts on 2 PLAYERS and wraps both ways', () {
    final menu = ModeMenu();
    expect(menu.selected, GameMode.twoPlayer);
    menu.move(1);
    expect(menu.selected, GameMode.survival);
    menu.move(1);
    expect(menu.selected, GameMode.twoPlayer); // wrapped past the bottom
    menu.move(-1);
    expect(menu.selected, GameMode.survival); // wrapped past the top
  });

  test('start() uses the given mode, or the highlighted one', () {
    final a = newMatch()..start(GameMode.survival);
    expect(a.mode, GameMode.survival);
    expect(a.phase, MatchPhase.countdown);

    final b = newMatch();
    b.menu.move(1);
    b.start();
    expect(b.mode, GameMode.survival);
  });

  test('the idle return to the title highlights 2 PLAYERS again', () {
    final m = newMatch();
    m.menu.move(1);
    m.start();
    expect(m.mode, GameMode.survival);
    // Stand still until the round timer runs out: the run is over.
    run(m, MatchController.countdownTime + MatchController.roundTime + MatchController.roundOverTime + 0.1);
    expect(m.phase, MatchPhase.matchOver);
    expect(m.menu.selected, GameMode.survival);

    run(m, MatchController.idleReturnTime + dt);
    expect(m.phase, MatchPhase.title);
    expect(m.menu.selected, GameMode.twoPlayer);
  });
}
