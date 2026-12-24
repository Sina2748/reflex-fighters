import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arena_themes.dart';
import 'package:reflex_fighters/game/arenas.dart';

import 'legacy_arenas_v016.dart';

// Task 6.0: arenas as JSON (arena_data.dart), built from pieces (arena_pieces.dart), with themes.

/// Everything about a layout, as plain values in order (to compare two layouts exactly).
List<Object> describe(ArenaLayout l) => [
      'width', l.width, 'edge', l.edgeMargin, 'ceiling', l.ceiling, 'wind', l.windScale,
      for (final b in l.barriers) ['barrier', b.centreX, b.width, b.height],
      for (final w in l.walls) ['wall', w.centreX, w.width, w.height, w.material.name],
      for (final s in l.springs) ['spring', s.centreX, s.width],
      for (final f in l.fans) ['fan', f.x, f.blows.name, f.height, f.alwaysOn, f.length, f.blowsRight],
      for (final p in l.pits) ['pit', p.centreX, p.width],
      for (final s in l.sea) ['sea', s.fromX, s.toX, s.lava],
      for (final m in l.platforms) ['platform', m.fromX, m.fromHeight, m.toX, m.toHeight, m.width, m.speed],
      for (final e in l.ledges) ['ledge', e.centreX, e.width, e.height],
    ].expand((x) => x is List ? x.cast<Object>() : [x]).toList();

void main() {
  test('the six arenas from arena_data.dart are exactly the ones in v0.16.0: every piece, the starts, sizes and item weights', () {
    expect([for (final a in Arenas.all.take(legacyArenas.length)) a.id], [for (final l in legacyArenas) l.id]);
    expect([for (final a in Arenas.all) a.id],
        ['desk', 'dungeon', 'temple', 'ship', 'volcano', 'volcano2', 'test001', 'treehouse', 'mall', 'harbour', 'jadesteps', 'keep', 'heronkeep', 'sphinx', 'carnival', 'chimes', 'dracula', 'dragonwall', 'marblemoon', 'ironlace', 'gladiator', 'liberty', 'coathanger', 'heroeshill', 'serpentsteps', 'cloudcity', 'candydomes', 'bosphorus', 'thundergate', 'echoes', 'windmills', 'rosecanyon', 'rootsofstone', 'riverofdawn', 'lanternpalace', 'hallofkings', 'frozentower', 'stonegiants', 'explorer', 'longship', 'sandcastle', 'tabletop', 'floatinggate', 'clayarmy', 'palaceofwinds', 'colossuscourt', 'abbeyisland', 'offbalance', 'solsticestones', 'canyonedge', 'devilsthroat', 'twelvestacks', 'whitecaldera', 'balloonvalley', 'twinspires', 'aqueductrun', 'rooftopcanal', 'needlerock', 'thirtythreearches', 'howlingtowers', 'trollstongue', 'nightmarket', 'fujimirror', 'pillarforest', 'endlesssteps', 'forestofcolumns', 'drawbridge', 'foggate', 'doublewalls', 'rialtosteps', 'thousandpools', 'threesisters', 'pillarsofthesky', 'labyrinth', 'cottonterraces', 'lostlibrary', 'fairytalecrag', 'deepgorge', 'skinnybridge', 'floatingmarket', 'windcatchers', 'paintedhill', 'crookedwharf', 'dyevats', 'ravensbridge', 'saltcathedral', 'sinkhole', 'buriedbelfry', 'desertdrawings', 'reedislands', 'woodendomes', 'grandcascade', 'valleyofthemoon', 'ovalplaza', 'stiltvillage', 'sevensteps', 'sunrisecrater', 'moonlitrampart', 'copperroofs', 'thunderfalls', 'doubledeck', 'caveoflight', 'capeofstorms', 'roundhouses', 'thatchedvalley', 'forbiddencourt', 'harbourgate', 'lostlighthouse', 'giantsstairs', 'geyserfield', 'twelveroads', 'underthevolcano']);
    for (var i = 0; i < legacyArenas.length; i++) {
      final a = Arenas.all[i], old = legacyArenas[i];
      expect((a.name, a.width, a.height, a.p1StartX, a.p2StartX, a.p1StartHeight, a.p2StartHeight),
          (old.name, old.width, old.height, old.p1StartX, old.p2StartX, 0, 0),
          reason: a.id);
      expect(a.itemWeights, old.itemWeights, reason: a.id);
      expect(describe(a.layout), describe(old.layout), reason: a.id);
    }
  });

  test('each arena keeps its old colours through its theme; both Volcanoes use the Volcano theme', () {
    expect([for (final a in Arenas.all) a.themeId],
        ['desk', 'dungeon', 'temple', 'ship', 'volcano', 'volcano', 'desk', 'desk', 'desk', 'ship', 'temple', 'dungeon', 'japan', 'egypt', 'brazil', 'uk', 'romania', 'china', 'india', 'france', 'italy', 'us', 'australia', 'greece', 'mexico', 'peru', 'russia', 'turkey', 'germany', 'spain', 'netherlands', 'jordan', 'cambodia', 'thailand', 'korea', 'iran', 'canada', 'chile', 'portugal', 'norway', 'morocco', 'southafrica', 'japan', 'china', 'india', 'egypt', 'france', 'italy', 'uk', 'us', 'brazil', 'australia', 'greece', 'turkey', 'germany', 'spain', 'netherlands', 'thailand', 'iran', 'chile', 'norway', 'morocco', 'japan', 'china', 'india', 'egypt', 'uk', 'us', 'france', 'italy', 'brazil', 'australia', 'greece', 'greece', 'turkey', 'turkey', 'germany', 'spain', 'netherlands', 'thailand', 'iran', 'chile', 'norway', 'morocco', 'romania', 'romania', 'mexico', 'mexico', 'peru', 'peru', 'russia', 'russia', 'jordan', 'jordan', 'cambodia', 'cambodia', 'korea', 'korea', 'canada', 'canada', 'portugal', 'portugal', 'southafrica', 'southafrica', 'japan', 'china', 'india', 'egypt', 'uk', 'us', 'france', 'italy']);
    const old = {
      'desk': (0xFF0E1A2B, 0xFF1F3A5F),
      'dungeon': (0xFF211B2D, 0xFF4A405C),
      'temple': (0xFF0E2C28, 0xFF2F6B5D),
      'ship': (0xFF0A2540, 0xFF2B5B79),
      'volcano': (0xFF2A0E0E, 0xFF6B2415),
      'volcano2': (0xFF2A0E0E, 0xFF6B2415),
    };
    for (final a in Arenas.checked.take(6)) { // (the six old ones; test 001, Tree House and Mall of Origmi use The Desk's theme; Task 8.7's three their own)
      expect((a.backgroundColour.toARGB32(), a.floorColour.toARGB32()), old[a.id], reason: a.id);
    }
  });

  test('JSON round trip: toJson -> fromJson gives the same arena, for every arena in the game', () {
    for (final a in Arenas.all) {
      final back = Arena.parse(a.toJsonText());
      expect(back.toJsonText(), a.toJsonText(), reason: a.id);
      expect(describe(back.layout), describe(a.layout), reason: a.id);
      expect((back.id, back.name, back.themeId), (a.id, a.name, a.themeId), reason: a.id);
      expect(back.itemWeights, a.itemWeights, reason: a.id);
    }
  });

  test('a start can be up on a ledge (its height), and the round starts it there', () {
    final a = Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
      Piece(Pieces.ledge, {'x': 600.0, 'height': 150.0, 'width': 240.0}),
      Piece(Pieces.p1, {'x': 600.0, 'height': 150.0}),
      Piece(Pieces.p2, {'x': 1600.0, 'height': 0.0}),
    ]);
    expect((a.p1StartHeight, a.p2StartHeight), (150, 0));
    final back = Arena.parse(a.toJsonText());
    expect(back.p1StartHeight, 150);
  });

  test('broken JSON gives a FormatException that says what is wrong, never a crash', () {
    for (final (text, says) in [
      ('not json at all', 'not valid JSON'),
      ('[1, 2]', 'not an arena'),
      ('{"id": "x", "name": "X", "width": 2400, "height": 1350, "p1": {"x": 800}, "p2": {"x": 1600}}', '"pieces"'),
      ('{"id": "x", "name": "X", "width": 2400, "height": 1350, "p1": {"x": 800}, "p2": {"x": 1600}, "pieces": [{"kind": "rocket"}]}', 'unknown piece kind'),
      ('{"id": "x", "name": "X", "width": 2400, "height": 1350, "p1": {"x": 800}, "p2": {"x": 1600}, "pieces": [{"kind": "ledge", "x": "a"}]}', 'ledge'),
      ('{"id": "x", "name": "X", "width": 2400, "height": 1350, "p2": {"x": 1600}, "pieces": []}', '"p1"'),
    ]) {
      expect(() => Arena.parse(text), throwsA(isA<FormatException>().having((e) => e.message, 'message', contains(says))), reason: text);
    }
  });

  test('every theme in ArenaThemes.all loads, and an arena in any of them builds and draws its colours', () {
    expect([for (final t in ArenaThemes.all) t.id], ['desk', 'dungeon', 'temple', 'ship', 'volcano', 'japan', 'egypt', 'brazil', 'uk', 'romania', 'china', 'india', 'france', 'italy', 'us', 'australia', 'greece', 'mexico', 'peru', 'russia', 'turkey', 'germany', 'spain', 'netherlands', 'jordan', 'cambodia', 'thailand', 'korea', 'iran', 'canada', 'chile', 'portugal', 'norway', 'morocco', 'southafrica']);
    // (Task 11.0: the country themes' classic look: their sky as the background, their dark tone as the floor.)
    expect([for (final t in ArenaThemes.all.skip(5)) (t.backgroundColour.toARGB32(), t.floorColour.toARGB32())],
        [(0xFF1C1424, 0xFF5E5248), (0xFF1D150E, 0xFF6A5232), (0xFF0B1F1A, 0xFF4D5A3C), (0xFF141A1A, 0xFF4C4A42), (0xFF1A0E14, 0xFF453836), (0xFF14241F, 0xFF5D574B), (0xFF1C1424, 0xFF584960), (0xFF1A1721, 0xFF625446), (0xFF241B14, 0xFF615447), (0xFF142423, 0xFF4B5D57), (0xFF122626, 0xFF505659), (0xFF151723, 0xFF505458), (0xFF201523, 0xFF605649), (0xFF152317, 0xFF545B4D), (0xFF23151E, 0xFF625446), (0xFF161A22, 0xFF605449), (0xFF1D1B1B, 0xFF615647), (0xFF231519, 0xFF624D46), (0xFF182018, 0xFF605849), (0xFF221816, 0xFF644C44), (0xFF172315, 0xFF5A584F), (0xFF221622, 0xFF625446), (0xFF15231C, 0xFF5D4B4E), (0xFF1C1523, 0xFF625646), (0xFF142422, 0xFF595450), (0xFF161C22, 0xFF565B4D), (0xFF15231E, 0xFF5D574B), (0xFF171E21, 0xFF605249), (0xFF231A15, 0xFF645144), (0xFF1A1622, 0xFF5D544B)]);
    for (final t in ArenaThemes.all) {
      final a = Arena.parse(Arena.desk.toJsonText().replaceFirst('"theme": "desk"', '"theme": "${t.id}"'));
      expect((a.themeId, a.backgroundColour, a.floorColour), (t.id, t.backgroundColour, t.floorColour));
    }
    expect(ArenaThemes.byId('nope'), ArenaTheme.desk);
    expect(ArenaTheme.volcano.seaIsLava, isTrue);
  });

  test('the piece list: every kind has a palette name, an icon, defaults for its fields, and builds into a layout', () {
    expect([for (final k in Pieces.all) k.id],
        ['ledge', 'barrier', 'wall', 'floor', 'tree', 'spikes', 'missile', 'quadcopter', 'airstrike', 'spring', 'fan', 'pit', 'sea', 'lava', 'liftV', 'liftH', 'p1', 'p2', 'p3', 'p4']); // (P3 and P4: optional, Task 10.0)
    for (final k in Pieces.all) {
      expect(k.label, isNotEmpty);
      for (final f in k.fields) {
        expect(k.defaults.containsKey(f.key), isTrue, reason: '${k.id}.${f.key}');
      }
      final parts = Pieces.parts([Piece(k, k.defaults)]);
      final made = (k == Pieces.tree ? 0 : parts.ledges.length) + parts.trees.length + parts.spikeWalls.length + parts.barriers.length + parts.walls.length + parts.springs.length + parts.fans.length +
          parts.pits.length + parts.sea.length + parts.platforms.length + parts.stations.length + (parts.p1x != null ? 1 : 0) + (parts.p2x != null ? 1 : 0) +
          (parts.p3x != null ? 1 : 0) + (parts.p4x != null ? 1 : 0);
      expect(made, 1, reason: k.id);
    }
    expect((Pieces.ledgeShort, Pieces.ledgeMedium, Pieces.ledgeLong), (180, 240, 320));
  });

  test('nothing in the game\'s code mentions the old arena generator or seeds any more', () {
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final text = f.readAsStringSync().toLowerCase();
      for (final word in ['arenagenerator', 'arena_gen', 'arena_browser', 'arenabrowser', 'seed', 'generator']) {
        if (text.contains(word)) hits.add('${f.path}: $word');
      }
    }
    expect(hits, isEmpty);
  });
}
