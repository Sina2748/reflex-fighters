import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/gas.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

const dt = 1 / 60;

/// A match whose arenas rotate, as in the game.
MatchController rotating({int seed = 1}) {
  Fighter make(bool right) => Fighter(
      color: const Color(0xFF000000),
      input: PlayerInput(),
      facingRight: right,
      startPosition: Vector2(0, Arena.desk.floorY),
      arena: Arena.desk.layout);
  return MatchController(make(true), make(false),
      random: Random(seed),
      cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 1)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 2)))
    ..useArenas();
}

/// End the round in progress (P1 wins it) and wait for the next one to start (if the match goes on).
void nextRound(MatchController m) {
  final rounds = m.roundsStarted;
  m.labEndRound(1);
  for (var t = 0.0; t < 3 && m.roundsStarted == rounds && m.phase != MatchPhase.matchOver; t += dt) {
    m.update(dt);
  }
}

ScreenFlow flowFor(MatchController m) => ScreenFlow(m, isSoundOn: () => true, toggleSound: () {});

/// Press [keys] like a person would (waiting out the short guard after a screen appears).
void press(ScreenFlow flow, List<FlowKey> keys) {
  for (final key in keys) {
    for (var t = 0.0; flow.ignoringKeys && t < 1; t += dt) {
      flow.update(dt);
    }
    flow.handleKey(key);
  }
}

void main() {
  group('the ARENA line on the main menu', () {
    test('it shows only while 2 PLAYERS is highlighted; Left/Right go through Random and every arena, wrapping round', () {
      final m = rotating(), flow = flowFor(m);
      press(flow, [FlowKey.choose]); // the main menu
      expect((flow.showsArenaLine, flow.arenaLabel), (true, 'ARENA:  < Random >'));
      final seen = <String>[];
      for (var i = 0; i <= Arenas.all.length; i++) {
        press(flow, [FlowKey.right]);
        seen.add(flow.arenaLabel);
      }
      expect(seen, [for (final a in Arenas.all) 'ARENA:  < ${a.name} >', 'ARENA:  < Random >']); // and back round
      press(flow, [FlowKey.left]);
      expect(flow.arenaLabel, 'ARENA:  < ${Arenas.all.last.name} >'); // the other way round too
      expect(m.arenaChoice, Arenas.all.last);
      press(flow, [FlowKey.down]); // SURVIVAL highlighted: no ARENA line, and Left/Right do nothing
      expect(flow.showsArenaLine, isFalse);
      press(flow, [FlowKey.right]);
      expect(m.arenaChoice, Arenas.all.last);
    });

    test('the choice is remembered, also after going back to the title', () {
      final m = rotating(), flow = flowFor(m);
      press(flow, [FlowKey.choose, FlowKey.right, FlowKey.right, FlowKey.back]);
      expect(flow.screen, Screen.title);
      press(flow, [FlowKey.choose]);
      expect((flow.arenaLabel, m.arenaChoice), ('ARENA:  < ${Arenas.all[1].name} >', Arenas.all[1]));
    });
  });

  group('2 PLAYERS', () {
    test('Random: a new arena each round, never the same one twice in a row (and every one comes up)', () {
      final m = rotating(seed: 3)..start(GameMode.twoPlayer);
      final arenas = [m.arena];
      for (var i = 0; i < 60; i++) {
        nextRound(m);
        if (m.phase == MatchPhase.matchOver) m.restart();
        arenas.add(m.arena);
      }
      for (var i = 1; i < arenas.length; i++) {
        expect(arenas[i], isNot(arenas[i - 1]), reason: 'round $i');
      }
      expect(arenas.toSet(), Arenas.all.toSet());
    });

    test('a fixed choice keeps that arena all match', () {
      final m = rotating()
        ..arenaChoice = Arena.ship
        ..start(GameMode.twoPlayer);
      expect(m.arena, Arena.ship);
      nextRound(m);
      nextRound(m); // 2 - 0: the match is over
      expect(m.phase, MatchPhase.matchOver);
      m.restart();
      expect(m.arena, Arena.ship);
    });

    test('the arena\'s name shows for 1.5 s at the start of each round', () {
      final m = rotating()
        ..arenaChoice = Arena.temple
        ..start(GameMode.twoPlayer);
      expect(m.arenaLine, 'Paper Temple');
      for (var t = 0.0; t < MatchController.arenaNameTime - 0.05; t += dt) {
        m.update(dt);
      }
      expect(m.arenaLine, 'Paper Temple');
      for (var t = 0.0; t < 0.1; t += dt) {
        m.update(dt);
      }
      expect(m.arenaLine, '');
    });
  });

  group('Survival', () {
    test('opponent N fights in arena ((N - 1) mod 5) + 1, and the start of each opponent says which', () {
      for (var n = 1; n <= 12; n++) {
        final m = rotating()..labStartMatch(GameMode.survival, opponent: n);
        final arena = Arenas.all[(n - 1) % Arenas.all.length];
        expect(m.arena, arena, reason: 'opponent $n');
        expect(m.arenaLine, 'Arena ${(n - 1) % Arenas.all.length + 1}: ${arena.name}');
      }
      expect(Arenas.all.map((a) => a.name), ['The Desk', 'Paper Dungeon', 'Paper Temple', 'Paper Ship', 'Paper Volcano']);
    });

    test('beating an opponent takes the run to the next arena; the run-over line says how far it got', () {
      final m = rotating()..start(GameMode.survival);
      expect(m.arena, Arena.desk);
      nextRound(m); // opponent 1 beaten
      expect((m.run.beaten, m.arena), (1, Arena.dungeon));
      for (var i = 0; i < 2; i++) {
        nextRound(m);
      }
      expect((m.run.beaten, m.arena), (3, Arena.ship));
      m.p1.takeHit(); // knocked out by opponent 4, in the Paper Ship
      for (var t = 0.0; t < 3 && m.phase != MatchPhase.matchOver; t += dt) {
        m.update(dt);
      }
      expect(m.runOverText, 'Beaten 3 · reached Paper Ship');
    });
  });

  test('the demo plays each match in the next arena (all the rounds of a match in the same one)', () {
    final m = rotating()..startDemo();
    final perMatch = <Arena?>[];
    while (perMatch.length < 7) {
      perMatch.add(m.arena);
      final matches = m.demoMatchesPlayed;
      for (var t = 0.0; t < 600 && m.demoMatchesPlayed == matches; t += dt) {
        final before = m.arena;
        final wasMatch = m.demoMatchesPlayed;
        m.update(dt);
        if (m.demoMatchesPlayed == wasMatch && m.round > 1) expect(m.arena, before); // same arena within a match
      }
      for (var t = 0.0; t < 5 && m.phase != MatchPhase.countdown; t += dt) {
        m.update(dt); // the winner banner, then the next match
      }
    }
    expect(perMatch, [...Arenas.all, Arenas.all[0], Arenas.all[1]]);
  });

  test('a new arena between rounds starts clean: nothing is left over from the last one', () {
    final m = rotating()
      ..arenaChoice = null
      ..start(GameMode.twoPlayer);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    final first = m.arena!;
    // Make a mess in the first arena.
    m.stick.place(m.p1.position.x + 300);
    m.bomb = Bomb.thrownBy(m.p2);
    m.mines.add(Mine.placedBy(m.p1));
    m.p1.hasMineDown = true;
    m.trails.add(GasTrail.pouredBy(m.p2));
    m.p1.pickUpDarts();
    if (first.layout.walls.isNotEmpty) m.hazards.damageWall(first.layout.walls.first, 2);
    nextRound(m);
    final next = m.arena!;
    expect(next, isNot(first));
    expect((m.p1.arena, m.p2.arena, m.hazards.arena), (next.layout, next.layout, next.layout));
    expect((m.p1.position.x, m.p2.position.x, m.p1.floorY), (next.p1StartX, next.p2StartX, next.floorY));
    expect((m.bomb, m.mines.length, m.trails.length, m.darts.length), (null, 0, 0, 0));
    expect(m.items.any((i) => i.onFloor), isFalse);
    expect((m.p1.holdsItem, m.p1.hasMineDown), (false, false));
    for (final w in next.layout.walls) {
      expect(m.hazards.damageOf(w), 0);
    }
    for (final item in m.items) {
      expect(item.dropWeight, next.itemWeight(item.kind));
    }
  });

  testWithGame<FighterGame>(
    'in the game: the camera, the floor and the background move to each new arena',
    () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})),
    (game) async {
      await game.ready();
      game.update(dt);
      expect(game.match.arenasRotate, isTrue);
      game.flow.handleKey(FlowKey.choose); // the main menu
      for (var i = 0; i < 30; i++) {
        game.update(dt);
      }
      game.flow.handleKey(FlowKey.down);
      game.flow.handleKey(FlowKey.choose); // SURVIVAL: opponent 1 in The Desk
      game.update(dt);
      expect(game.arena, Arena.desk);
      game.match.labEndRound(1); // opponent 1 beaten: opponent 2 in the Paper Dungeon
      for (var t = 0.0; t < 3 && game.match.round < 2; t += dt) {
        game.update(dt);
      }
      game.update(dt);
      expect(game.arena, Arena.dungeon);
      expect((game.followCamera.worldWidth, game.followCamera.worldHeight), (Arena.dungeon.width, Arena.dungeon.height));
      expect(game.floorY, Arena.dungeon.floorY);
      expect(game.followCamera.visible.right, lessThanOrEqualTo(Arena.dungeon.width + 1e-6)); // never shows past the new world
    },
  );
}
