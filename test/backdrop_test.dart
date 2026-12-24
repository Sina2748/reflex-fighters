import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_builder.dart';
import 'package:reflex_fighters/game/arena_data.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/folded/folded_arena_art.dart';
import 'package:reflex_fighters/game/folded/folded_country_skies.dart';
import 'package:reflex_fighters/game/folded/weather.dart';

// Task 12.0: an arena's own backdrop (a second landmark in a country): its sky picture, cached by the backdrop; its
// colours, song and weather stay its theme's.

const screen = Size(1280, 720);

Future<Uint8List> sky(String backdrop, String theme) async {
  final r = PictureRecorder();
  FoldedSky.draw(Canvas(r)..scale(0.25), lookForArena(theme), backdrop, screen, Offset.zero);
  final image = await r.endRecording().toImage(320, 180);
  final bytes = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  return bytes;
}

/// The second landmarks so far: arena id, backdrop id, theme id.
const secondLandmarks = [
  ('floatinggate', 'floatinggate', 'japan'),
  ('clayarmy', 'clayarmy', 'china'),
  ('palaceofwinds', 'palaceofwinds', 'india'),
  ('colossuscourt', 'colossuscourt', 'egypt'),
  ('abbeyisland', 'abbeyisland', 'france'),
  ('offbalance', 'offbalance', 'italy'),
  ('solsticestones', 'solsticestones', 'uk'),
  ('canyonedge', 'canyonedge', 'us'),
  ('devilsthroat', 'devilsthroat', 'brazil'),
  ('twelvestacks', 'twelvestacks', 'australia'),
  ('whitecaldera', 'whitecaldera', 'greece'),
  ('balloonvalley', 'balloonvalley', 'turkey'),
  ('twinspires', 'twinspires', 'germany'),
  ('aqueductrun', 'aqueductrun', 'spain'),
  ('rooftopcanal', 'rooftopcanal', 'netherlands'),
  ('needlerock', 'needlerock', 'thailand'),
  ('thirtythreearches', 'thirtythreearches', 'iran'),
  ('howlingtowers', 'howlingtowers', 'chile'),
  ('trollstongue', 'trollstongue', 'norway'),
  ('nightmarket', 'nightmarket', 'morocco'),
  ('fujimirror', 'fujimirror', 'japan'),
  ('pillarforest', 'pillarforest', 'china'),
  ('endlesssteps', 'endlesssteps', 'india'),
  ('forestofcolumns', 'forestofcolumns', 'egypt'),
  ('drawbridge', 'drawbridge', 'uk'),
  ('foggate', 'foggate', 'us'),
  ('doublewalls', 'doublewalls', 'france'),
  ('rialtosteps', 'rialtosteps', 'italy'),
  ('thousandpools', 'thousandpools', 'brazil'),
  ('threesisters', 'threesisters', 'australia'),
  ('pillarsofthesky', 'pillarsofthesky', 'greece'),
  ('labyrinth', 'labyrinth', 'greece'),
  ('cottonterraces', 'cottonterraces', 'turkey'),
  ('lostlibrary', 'lostlibrary', 'turkey'),
  ('fairytalecrag', 'fairytalecrag', 'germany'),
  ('deepgorge', 'deepgorge', 'spain'),
  ('skinnybridge', 'skinnybridge', 'netherlands'),
  ('floatingmarket', 'floatingmarket', 'thailand'),
  ('windcatchers', 'windcatchers', 'iran'),
  ('paintedhill', 'paintedhill', 'chile'),
  ('crookedwharf', 'crookedwharf', 'norway'),
  ('dyevats', 'dyevats', 'morocco'),
  ('ravensbridge', 'ravensbridge', 'romania'),
  ('saltcathedral', 'saltcathedral', 'romania'),
  ('sinkhole', 'sinkhole', 'mexico'),
  ('buriedbelfry', 'buriedbelfry', 'mexico'),
  ('desertdrawings', 'desertdrawings', 'peru'),
  ('reedislands', 'reedislands', 'peru'),
  ('woodendomes', 'woodendomes', 'russia'),
  ('grandcascade', 'grandcascade', 'russia'),
  ('valleyofthemoon', 'valleyofthemoon', 'jordan'),
  ('ovalplaza', 'ovalplaza', 'jordan'),
  ('stiltvillage', 'stiltvillage', 'cambodia'),
  ('sevensteps', 'sevensteps', 'cambodia'),
  ('sunrisecrater', 'sunrisecrater', 'korea'),
  ('moonlitrampart', 'moonlitrampart', 'korea'),
  ('copperroofs', 'copperroofs', 'canada'),
  ('thunderfalls', 'thunderfalls', 'canada'),
  ('doubledeck', 'doubledeck', 'portugal'),
  ('caveoflight', 'caveoflight', 'portugal'),
  ('capeofstorms', 'capeofstorms', 'southafrica'),
  ('roundhouses', 'roundhouses', 'southafrica'),
  ('thatchedvalley', 'thatchedvalley', 'japan'),
  ('forbiddencourt', 'forbiddencourt', 'china'),
  ('harbourgate', 'harbourgate', 'india'),
  ('lostlighthouse', 'lostlighthouse', 'egypt'),
  ('giantsstairs', 'giantsstairs', 'uk'),
  ('geyserfield', 'geyserfield', 'us'),
  ('twelveroads', 'twelveroads', 'france'),
  ('underthevolcano', 'underthevolcano', 'italy'),
];

void main() {
  test('an arena without "backdrop" in its JSON has its theme\'s backdrop, and saves without one (as before)', () {
    for (final a in Arenas.all.where((a) => !secondLandmarks.any((s) => s.$1 == a.id))) {
      expect(a.backdropId, a.themeId, reason: a.id);
      expect(a.toJson().containsKey('backdrop'), isFalse, reason: a.id);
    }
    final old = jsonDecode(arenaData.first) as Map<String, Object?>;
    expect(old.containsKey('backdrop'), isFalse);
    expect(Arena.fromJson(old).backdropId, old['theme']);
  });

  test('the second landmarks: their own backdrop, their country\'s theme (colours, song); saved and loaded, and kept by the arena builder (open, undo, save)', () {
    for (final (id, backdrop, theme) in secondLandmarks) {
      final a = Arenas.byId(id);
      expect((a.themeId, a.backdropId), (theme, backdrop));
      expect(countryBackdrops, contains(backdrop));
      expect(a.toJson()['backdrop'], backdrop);
      expect(Arena.fromJson(jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>).backdropId, backdrop);
      final b = ArenaBuilder()..open(a);
      expect(b.toArena().backdropId, backdrop);
      b.setName('Changed');
      b.undo();
      expect(b.toArena().backdropId, backdrop, reason: '$id: undo keeps it');
      final copy = ArenaBuilder()..open(a, asCopy: true);
      expect(copy.toArena().backdropId, backdrop);
    }
    final fresh = ArenaBuilder()..newArena();
    expect(fresh.toArena().backdropId, fresh.toArena().themeId);
  });

  test('two arenas of one country with different backdrops draw different skies, and two pictures are cached', () async {
    for (final (_, backdrop, theme) in secondLandmarks) {
      FoldedSky.clear();
      FoldedSky.rebuilds = 0;
      final own = await sky(theme, theme), second = await sky(backdrop, theme);
      expect(FoldedSky.rebuilds, 2, reason: backdrop);
      expect(own, isNot(second), reason: '$backdrop draws its own landmark');
      expect(await sky(backdrop, theme), second);
      expect(FoldedSky.rebuilds, 2, reason: '$backdrop: made once');
    }
  });

  test('the weather stays the theme\'s, but Clay Army (indoors) has none and Howling Towers only Chile\'s birds (its own torn clouds)', () {
    expect(Weather.of('china', backdropId: 'clayarmy'), isEmpty);
    expect(Weather.of('china', backdropId: 'china'), Weather.of('china'));
    expect(Weather.of('china'), isNotEmpty);
    expect(Weather.of('chile', backdropId: 'howlingtowers').map((e) => e.kind), [WeatherKind.birds]);
    expect(Weather.of('chile').map((e) => e.kind), contains(WeatherKind.clouds));
    for (final (_, backdrop, theme) in secondLandmarks.where((s) => !backdropWeather.containsKey(s.$1))) {
      expect(Weather.of(theme, backdropId: backdrop), Weather.of(theme), reason: backdrop);
    }
  });
}
