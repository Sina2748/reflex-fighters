import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/art_style.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/folded/folded_arena_art.dart';
import 'package:reflex_fighters/game/folded/folded_hazards_art.dart';
import 'package:reflex_fighters/game/folded/folded_items_art.dart';
import 'package:reflex_fighters/game/folded/folded_parts.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/sounds.dart';

// Task 7.4: the arenas in the folded style (drawing only).

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void record(void Function(Canvas) draw) {
  final r = PictureRecorder();
  draw(Canvas(r));
  r.endRecording().dispose();
}

/// The 6 built-in arenas, plus one made in the arena builder (its own id and name, the Temple's theme).
List<Arena> arenas() => [
      Arena.desk, Arena.dungeon, Arena.temple, Arena.ship, Arena.volcano, Arena.volcano2, //
      Arena.fromJson({...Arena.temple.toJson(), 'id': 'built-test', 'name': 'Built In The Builder'}),
    ];

/// Every collision shape, position and size in [a] (what the rules use).
List<Object> shapes(Arena a) {
  final l = a.layout, floor = a.floorY;
  return [
    a.width, a.height, floor, a.p1StartX, a.p2StartX,
    for (final x in l.ledges) (x.left, x.width, x.height),
    for (final x in l.barriers) x.rect(floor),
    for (final x in l.walls) x.rect(floor),
    for (final x in l.blocks) x.rect(floor),
    for (final x in l.spikeWalls) x.rect(floor),
    for (final x in l.pits) (x.left, x.width),
    for (final x in l.sea) (x.left, x.right, x.lava),
    for (final x in l.springs) (x.left, x.width, x.baseHeight),
    for (final x in l.fans) x.zone(floor),
    for (final x in l.trees) x.trunk.rect(floor),
    for (final x in l.platforms) (x.fromX, x.toX, x.fromHeight, x.toHeight),
    for (final x in l.stations) x.rect(floor),
  ];
}

/// Fight on [a] (the Test Lab's way: pin it, then start a 2 PLAYERS match there).
void useArena(FighterGame game, Arena a) {
  game.lab.pickArena(a);
  game.match.labStartMatch(GameMode.twoPlayer);
  game.update(dt);
  expect(game.arena.id, a.id);
}

void main() {
  tearDown(() => ArtStyle.folded = ArtStyle.defaultFor('qa'));

  testWithGame<FighterGame>('every arena (the 6 built-in and one made in the builder) renders in both styles, fighting and on the title', newGame, (game) async {
    await game.ready();
    for (final folded in [true, false]) {
      ArtStyle.folded = folded;
      for (final a in arenas()) {
        useArena(game, a);
        game.match.labSetCpuVsCpu(true);
        for (var i = 0; i < 90; i++) {
          game.update(dt);
          if (i % 30 == 0) expect(() => record(game.render), returnsNormally, reason: '${a.id} ${folded ? 'folded' : 'classic'}');
        }
        game.match.labGoToTitle(); // (the title: the menus' own look)
        game.update(dt);
        expect(() => record(game.render), returnsNormally);
      }
    }
  });

  testWithGame<FighterGame>('collision shapes, positions and sizes of every arena piece are the same in both styles', newGame, (game) async {
    await game.ready();
    final seen = <bool, List<List<Object>>>{};
    for (final folded in [true, false]) {
      ArtStyle.folded = folded;
      seen[folded] = [];
      for (final a in arenas()) {
        useArena(game, a);
        for (var i = 0; i < 20; i++) {
          game.update(dt);
        }
        record(game.render);
        seen[folded]!.add(shapes(game.arena));
      }
    }
    expect(seen[true], seen[false]);
    for (final a in arenas()) {
      expect(shapes(a), shapes(Arena.fromJson(a.toJson())), reason: '${a.id}: drawing changed nothing in its data');
    }
  });

  testWithGame<FighterGame>('the sky and play pictures are only made again when the arena changes, never per frame', newGame, (game) async {
    await game.ready();
    ArtStyle.folded = true;
    FoldedPlay.clear();
    FoldedSky.clear();
    useArena(game, Arena.desk);
    for (var i = 0; i < 5; i++) {
      game.update(dt);
      record(game.render);
    }
    final sky = FoldedSky.rebuilds, play = FoldedPlay.rebuilds;
    final paints = paintsMade, facets = Facet.made;
    for (var i = 0; i < 120; i++) {
      game.update(dt);
      record(game.render);
    }
    expect(FoldedSky.rebuilds, sky, reason: 'the sky was made again without the arena changing');
    expect(FoldedPlay.rebuilds, play, reason: 'the play layer was made again without the arena changing');
    expect(paintsMade, paints, reason: 'new Paints per frame');
    expect(Facet.made, facets, reason: 'new gradients per frame');
    // Another arena: its pictures are made (once).
    useArena(game, Arena.volcano2);
    for (var i = 0; i < 60; i++) {
      game.update(dt);
      record(game.render);
    }
    expect(FoldedSky.rebuilds, greaterThan(sky));
    expect(FoldedPlay.rebuilds, greaterThan(play));
    final sky2 = FoldedSky.rebuilds, play2 = FoldedPlay.rebuilds;
    for (var i = 0; i < 60; i++) {
      game.update(dt);
      record(game.render);
    }
    expect((FoldedSky.rebuilds, FoldedPlay.rebuilds), (sky2, play2));
    // The menus' look is The Desk's sky, darker, whatever the last arena was.
    game.match.labGoToTitle();
    game.update(dt);
    expect(game.showsMenuLook, isTrue);
    expect(menuLook.sky.computeLuminance(), lessThan(lookForArena('desk').sky.computeLuminance()));
  });

  test('the sky and far shapes are darker and duller than the surfaces, for every theme', () {
    for (final a in arenas()) {
      final look = lookForArena(a.themeId, arenaId: a.id);
      for (final back in [look.sky, look.far, look.far2]) {
        expect(back.computeLuminance(), lessThan(look.dark.computeLuminance() + 0.02), reason: a.id);
        expect(back.computeLuminance(), lessThan(look.light.computeLuminance() / 2), reason: a.id);
      }
    }
  });

  test('the top strip (where you stand) is at least a tone step lighter than the floor face in greyscale, for every theme', () {
    for (final a in arenas()) {
      final look = lookForArena(a.themeId, arenaId: a.id);
      expect(look.edge.computeLuminance() - look.mid.computeLuminance(), greaterThanOrEqualTo(0.15), reason: a.id);
    }
  });

  test('floor blocks and steps draw in their arena\'s colours, every material and damage stage, for every theme', () {
    ArtStyle.folded = true;
    for (final a in arenas()) {
      final look = lookForArena(a.themeId, arenaId: a.id);
      for (final m in WallMaterial.values) {
        for (var hits = 0; hits < 3; hits++) {
          expect(() => record((c) => foldedBlock(c, const Rect.fromLTWH(0, 0, 120, 40), m, hits, look)), returnsNormally);
        }
      }
      expect(() => record((c) => foldedPlatform(c, const Rect.fromLTWH(0, 0, 100, 19), lift: true, look: look)), returnsNormally);
    }
  });
}
