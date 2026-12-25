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

/// A match whose arenas loop, as in the game: the playable ones ([arenas]: a list to use instead).
MatchController rotating({int seed = 1, List<Arena>? arenas}) {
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
    ..arenas = arenas ?? Arenas.playable
    ..useArenas();
}

/// A made-up list of 7 arenas (copies of The Desk with their own names), to
/// show the loops follow the list's length and not a fixed number.
final sevenArenas = [
  for (var i = 1; i <= 7; i++)
    Arena(
        id: 'fake$i',
        name: 'Fake $i',
        width: Arena.desk.width,
        height: Arena.desk.height,
        layout: Arena.desk.layout,
        p1StartX: Arena.desk.p1StartX,
        p2StartX: Arena.desk.p2StartX),
];

/// Play [rounds] rounds of 2 PLAYERS from the main start (a new match when one ends) and list each round's arena.
List<Arena?> twoPlayerRounds(MatchController m, int rounds) {
  final seen = <Arena?>[];
  m.start(GameMode.twoPlayer);
  while (seen.length < rounds) {
    seen.add(m.arena);
    nextRound(m);
    if (m.phase == MatchPhase.matchOver) m.restart();
  }
  return seen;
}

/// End the round in progress (P1 wins it) and wait for the next one to start (if the match goes on).
void nextRound(MatchController m) {
  final rounds = m.roundsStarted;
  m.labEndRound(1);
  for (var t = 0.0; t < 3 && m.roundsStarted == rounds && m.phase != MatchPhase.matchOver; t += dt) {
    m.update(dt);
  }
}

ScreenFlow flowFor(MatchController m) => ScreenFlow(m, soundLabel: () => 'HIGH', changeSound: (_) {});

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
  test('the main menu has no ARENA line: 2 PLAYERS, SURVIVAL, HOW TO PLAY, LEADERBOARD, SOUND, MUSIC, SCREEN SHAKE, and Left/Right do nothing (except on the settings lines)', () {
    final m = rotating(), flow = flowFor(m);
    press(flow, [FlowKey.choose]); // the main menu
    expect(MenuItem.values, [MenuItem.twoPlayer, MenuItem.party, MenuItem.survival, MenuItem.howToPlay, MenuItem.leaderboard, MenuItem.sound, MenuItem.music, MenuItem.shake]);
    expect([for (final item in MenuItem.values) flow.menuLabel(item)], ['2 PLAYERS', '4 PLAYERS', 'SURVIVAL', 'HOW TO PLAY', 'LEADERBOARD', 'SOUND: HIGH', 'MUSIC: OFF', 'SCREEN SHAKE: FULL']);
    press(flow, [FlowKey.left, FlowKey.right, FlowKey.right]);
    expect((flow.screen, flow.menuChoice, m.pinnedArena), (Screen.mainMenu, MenuItem.twoPlayer, null));
  });

  group('2 PLAYERS', () {
    test('the first round after loading is in a random arena (each one can come first)', () {
      final firsts = {for (var seed = 0; seed < 1500; seed++) (rotating(seed: seed)..start(GameMode.twoPlayer)).arena};
      expect(firsts, Arenas.playable.toSet());
    });

    test('then every round is in the next arena, in order, wrapping round at the end', () {
      for (final seed in [1, 2, 3]) {
        final m = rotating(seed: seed);
        final rounds = twoPlayerRounds(m, 2 * Arenas.playable.length + 1);
        final first = Arenas.playable.indexOf(rounds.first!);
        expect(rounds, [for (var i = 0; i < rounds.length; i++) Arenas.playable[(first + i) % Arenas.playable.length]], reason: 'seed $seed');
      }
    });

    test('the loop carries on into the next match (back-to-back matches keep showing new arenas)', () {
      final m = rotating()..start(GameMode.twoPlayer);
      final first = Arenas.playable.indexOf(m.arena!);
      Arena after(int rounds) => Arenas.playable[(first + rounds) % Arenas.playable.length];
      nextRound(m);
      expect(m.arena, after(1));
      nextRound(m); // 2 - 0: the match is over
      expect(m.phase, MatchPhase.matchOver);
      m.restart(); // PLAY AGAIN
      expect(m.arena, after(2));
      m.labGoToTitle(); // and through the title and the main menu
      m.start(GameMode.twoPlayer);
      expect(m.arena, after(3));
    });

    test('it follows the list\'s length: with 7 arenas it goes through all 7 and wraps', () {
      final m = rotating(arenas: sevenArenas);
      final rounds = twoPlayerRounds(m, 15);
      final first = sevenArenas.indexOf(rounds.first!);
      expect(rounds, [for (var i = 0; i < 15; i++) sevenArenas[(first + i) % 7]]);
    });

    test('the arena\'s name shows through the countdown and the first 2 s of the fight, fading out by 2.5 s, at the start of each round', () {
      final m = rotating()..start(GameMode.twoPlayer);
      final name = m.arena!.name;
      expect(m.arenaLine, name);
      for (var t = 0.0; t < MatchController.countdownTime + MatchController.arenaNameTime - 0.05; t += dt) {
        m.update(dt);
        expect(m.arenaLine, name);
      }
      expect(m.phase, MatchPhase.fighting);
      for (var t = 0.0; t < MatchController.arenaNameFadeTime + 0.1; t += dt) {
        m.update(dt);
      }
      expect(m.arenaLine, '');
      nextRound(m);
      expect(m.arenaLine, m.arena!.name); // (round 2, a match point, starts like any round: its name shows)
      expect(m.arenaLine, isNot(name));
    });

    test('Test Lab: a pinned arena is played every round; Normal goes back to the loop', () {
      final m = rotating()..setArena(Arena.ship);
      expect(twoPlayerRounds(m, 4), [Arena.ship, Arena.ship, Arena.ship, Arena.ship]);
      m
        ..labGoToTitle()
        ..unpinArena();
      final after = twoPlayerRounds(m, 3);
      expect(after.toSet(), hasLength(3)); // the loop again: a new arena each round
      final first = Arenas.playable.indexOf(after.first!);
      expect(after, [for (var i = 0; i < 3; i++) Arenas.playable[(first + i) % Arenas.playable.length]]);
    });
  });

  group('Survival', () {
    /// Start a Survival run, beat [count] - 1 opponents, and list each opponent's arena and its arena line.
    List<(Arena?, String)> runArenas(MatchController m, int count) {
      m.start(GameMode.survival);
      final seen = <(Arena?, String)>[(m.arena, m.arenaLine)];
      while (seen.length < count) {
        nextRound(m); // this opponent beaten
        seen.add((m.arena, m.arenaLine));
      }
      return seen;
    }

    test('the first run after loading starts in a random arena (each one can come first)', () {
      final firsts = {for (var seed = 0; seed < 1500; seed++) (rotating(seed: seed)..start(GameMode.survival)).arena};
      expect(firsts, Arenas.playable.toSet());
    });

    /// Lose the current Survival opponent and wait for the run-over screen.
    void lose(MatchController m) {
      m.p1.takeHit();
      for (var t = 0.0; t < 10 && m.phase != MatchPhase.matchOver; t += dt) {
        m.update(dt);
      }
      expect(m.phase, MatchPhase.matchOver);
    }

    Arena after(Arena a) => Arenas.playable[(Arenas.playable.indexOf(a) + 1) % Arenas.playable.length];

    test('losing to opponent 1 and playing again: the next run is in the next arena, never the same one', () {
      final m = rotating()..start(GameMode.survival);
      for (var i = 0; i < 2 * Arenas.playable.length; i++) {
        final lostIn = m.arena!;
        lose(m);
        m.restart(); // PLAY AGAIN
        expect(m.arena, after(lostIn), reason: 'run ${i + 2}');
      }
    });

    test('a later run starts after the arena the last one ended in, also via the main menu and after 2 PLAYERS matches', () {
      final m = rotating()..start(GameMode.survival);
      for (var i = 0; i < 2; i++) {
        nextRound(m); // two opponents beaten
      }
      final lostIn = m.arena!;
      lose(m);
      m
        ..labGoToTitle()
        ..start(GameMode.twoPlayer); // a 2 PLAYERS match in between
      nextRound(m);
      m
        ..labGoToTitle()
        ..start(GameMode.survival);
      expect(m.arena, after(lostIn));
      expect(m.arenaLine, 'Arena 1: ${after(lostIn).name}');
    });

    test('then each opponent is in the next arena, through every arena and round again; the start of each says its place in the run', () {
      final n = Arenas.playable.length;
      for (final seed in [1, 2, 3]) {
        final seen = runArenas(rotating(seed: seed), 2 * n + 2);
        final first = Arenas.playable.indexOf(seen.first.$1!);
        for (var i = 0; i < seen.length; i++) {
          final arena = Arenas.playable[(first + i) % n];
          expect(seen[i], (arena, 'Arena ${i % n + 1}: ${arena.name}'), reason: 'seed $seed, opponent ${i + 1}');
        }
      }
      expect(Arenas.all.map((a) => a.name), ['The Desk', 'Paper Dungeon', 'Paper Temple', 'Paper Ship', 'Paper Volcano', 'Paper Volcano II', 'test 001', 'Tree House', 'Mall of Origmi', 'Paper Harbour', 'Jade Steps', 'Paper Keep',
        'White Heron Keep', "Sphinx's Shadow", 'Carnival Peak', 'Midnight Chimes', "Dracula's Doorstep", 'Dragon Wall', 'Marble Moon', 'Iron Lace', "Gladiator's Ring", 'Liberty Harbour', 'Coathanger Bay', 'Hilltop of Heroes', 'Serpent Steps', 'Cloud City', 'Candy Domes', 'Bosphorus Watch', 'Thunder Gate', 'Palace of Echoes', 'Windmill Row', 'Rose Canyon', 'Roots of Stone', 'River of Dawn', 'Lantern Palace', 'Hall of Kings', 'Frozen Tower', 'Stone Giants', "Explorer's Tower", 'Longship Hall', 'Sandcastle Citadel', 'Tabletop Storm', 'Floating Gate', 'Clay Army', 'Palace of Winds', 'Colossus Court', 'Abbey Island', 'Off Balance', 'Solstice Stones', 'Canyon Edge', "Devil's Throat", 'Twelve Stacks', 'White Caldera', 'Balloon Valley', 'Twin Spires', 'Aqueduct Run', 'Rooftop Canal', 'Needle Rock', 'Thirty-Three Arches', 'Howling Towers', "Troll's Tongue", 'Night Market', "Fuji's Mirror", 'Pillar Forest', 'Endless Steps', 'Forest of Columns', 'Drawbridge', 'Fog Gate', 'Double Walls', 'Rialto Steps', 'Thousand Pools', 'Three Sisters', 'Pillars of the Sky', 'The Labyrinth', 'Cotton Terraces', 'Lost Library', 'Fairytale Crag', 'The Deep Gorge', 'Skinny Bridge', 'Floating Market', 'Wind Catchers', 'Painted Hill', 'Crooked Wharf', 'Dye Vats', "Raven's Bridge", 'Salt Cathedral', 'The Sinkhole', 'Buried Belfry', 'Desert Drawings', 'Reed Islands', 'Wooden Domes', 'Grand Cascade', 'Valley of the Moon', 'Oval Plaza', 'Stilt Village', 'Seven Steps', 'Sunrise Crater', 'Moonlit Rampart', 'Copper Roofs', 'Thunder Falls', 'Double Deck', 'Cave of Light', 'Cape of Storms', 'Round Houses', 'Thatched Valley', 'Forbidden Court', 'Harbour Gate', 'Lost Lighthouse', "Giant's Stairs", 'Geyser Field', 'Twelve Roads', 'Under the Volcano']);
    });

    test('with 7 arenas a run goes through all 7 from its random start, then round again', () {
      final seen = runArenas(rotating(arenas: sevenArenas), 15);
      final first = sevenArenas.indexOf(seen.first.$1!);
      expect([for (final (a, _) in seen) a], [for (var i = 0; i < 15; i++) sevenArenas[(first + i) % 7]]);
      expect(seen[7].$2, startsWith('Arena 1: ')); // back to where it started
    });

    test('the run-over line says how many were beaten (no arena name)', () {
      final m = rotating();
      final seen = runArenas(m, 4); // opponents 1-3 beaten, now opponent 4
      m.p1.takeHit(); // knocked out by opponent 4
      for (var t = 0.0; t < 3 && m.phase != MatchPhase.matchOver; t += dt) {
        m.update(dt);
      }
      expect(seen, hasLength(4));
      expect(m.runOverText, 'Beaten 3');
    });
  });

  /// The demo's arena at the start of each of its rounds, for [rounds] rounds (across its matches).
  List<Arena?> demoRounds(MatchController m, int rounds) {
    m.startDemo();
    final seen = <Arena?>[m.arena];
    var started = m.roundsStarted;
    for (var t = 0.0; seen.length < rounds; t += dt) {
      expect(t, lessThan(rounds * 120.0), reason: 'the demo should keep going');
      m.update(dt);
      if (m.roundsStarted != started) {
        started = m.roundsStarted;
        seen.add(m.arena);
      }
    }
    return seen;
  }

  /// [seen] goes through [list] in order from wherever it started, wrapping round.
  void inOrder(List<Arena?> seen, List<Arena> list) {
    final first = list.indexOf(seen.first!);
    expect(seen, [for (var i = 0; i < seen.length; i++) list[(first + i) % list.length]]);
  }

  test('the first demo round after loading is in a random arena (each one can come first)', () {
    final firsts = {for (var seed = 0; seed < 1500; seed++) (rotating(seed: seed)..startDemo()).arena};
    expect(firsts, Arenas.playable.toSet());
  });

  test('then every demo round is in the next arena (like 2 PLAYERS), through all of Arenas.playable (never a retired one) and round again', () {
    for (final seed in [1, 2]) {
      final seen = demoRounds(rotating(seed: seed), Arenas.playable.length + 2);
      inOrder(seen, Arenas.playable);
      expect(seen.where((a) => Arenas.retired.contains(a!.id)), isEmpty);
    }
  });

  test('with 7 arenas the demo goes through all 7 and round again', () {
    final seen = demoRounds(rotating(arenas: sevenArenas), 9);
    inOrder(seen, sevenArenas);
  });

  test('a new arena between rounds starts clean: nothing is left over from the last one', () {
    final m = rotating()..start(GameMode.twoPlayer);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    final first = m.arena!;
    // Make a mess in the first arena.
    m.stick.place(m.p1.position.x + 300);
    m.bomb = Bomb.thrownBy(m.p2);
    m.mines.add(Mine.placedBy(m.p1));
    m.trails.add(GasTrail.pouredBy(m.p2));
    m.p1.pickUpDarts();
    if (first.layout.walls.isNotEmpty) m.hazards.hitWall(first.layout.walls.first);
    nextRound(m);
    final next = m.arena!;
    expect(next, isNot(first));
    expect((m.p1.arena, m.p2.arena, m.hazards.arena), (next.layout, next.layout, next.layout));
    expect((m.p1.position.x, m.p2.position.x, m.p1.floorY), (next.p1StartX, next.p2StartX, next.floorY));
    expect((m.bomb, m.mines.length, m.trails.length, m.darts.length), (null, 0, 0, 0));
    expect(m.items.any((i) => i.onFloor), isFalse);
    expect(m.p1.holdsItem, isFalse);
    expect(m.p1.ownMines, isEmpty);
    for (final w in next.layout.walls) {
      expect(m.hazards.hitsOf(w), 0);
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
      game.flow.handleKey(FlowKey.down); // (past 4 PLAYERS)
      game.flow.handleKey(FlowKey.choose); // SURVIVAL: opponent 1 in a random arena
      game.update(dt);
      final first = game.arena;
      expect(first, game.match.arena);
      game.match.labEndRound(1); // opponent 1 beaten: opponent 2 in the next arena
      for (var t = 0.0; t < 3 && game.match.round < 2; t += dt) {
        game.update(dt);
      }
      game.update(dt);
      final next = Arenas.playable[(Arenas.playable.indexOf(first) + 1) % Arenas.playable.length];
      expect(game.arena, next);
      expect((game.followCamera.worldWidth, game.followCamera.worldHeight), (next.width, next.height));
      expect(game.floorY, next.floorY);
      expect(game.followCamera.visible.right, lessThanOrEqualTo(next.width + 1e-6)); // never shows past the new world
    },
  );
}
