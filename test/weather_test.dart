import 'dart:typed_data';
import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_themes.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/art_style.dart';
import 'package:reflex_fighters/game/camera_fx.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/folded/folded_arena_art.dart';
import 'package:reflex_fighters/game/folded/folded_country_skies.dart';
import 'package:reflex_fighters/game/folded/folded_items_art.dart';
import 'package:reflex_fighters/game/folded/weather.dart';
import 'package:reflex_fighters/game/screens.dart';

import 'folded_arena_test.dart' show countryArenas, dt, newGame, record, useArena;

// Task 11.7: the country arenas' weather layer (drawing only).

const view = Size(FighterGame.arenaWidth, FighterGame.arenaHeight);

/// [themeId]'s weather at [t] seconds, as pixels.
Future<Uint8List> pixels(String themeId, double t) async {
  final r = PictureRecorder();
  final c = Canvas(r)..scale(0.25); // (a quarter of the size: enough to compare)
  Weather.draw(c, lookForArena(themeId), themeId, view, Offset.zero, t);
  final image = await r.endRecording().toImage(view.width ~/ 4, view.height ~/ 4);
  final bytes = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  return bytes;
}

/// HSV saturation (0 grey .. 1 full colour).
double saturation(Color c) {
  final hi = [c.r, c.g, c.b].reduce((a, b) => a > b ? a : b), lo = [c.r, c.g, c.b].reduce((a, b) => a < b ? a : b);
  return hi == 0 ? 0 : (hi - lo) / hi;
}

/// Whether the weather was drawn in the last render (set to -1 before it).
bool drewWeather(FighterGame game) {
  Weather.drawn = -1;
  record(game.render);
  return Weather.drawn >= 0;
}

void main() {
  tearDown(() => ArtStyle.folded = ArtStyle.defaultFor('qa'));

  test('every country theme has its weather (one main effect, at most two), the older themes none', () {
    expect(countryWeather.keys.toSet(), countryThemes);
    for (final t in ArenaThemes.all) {
      final effects = Weather.of(t.id);
      if (countryThemes.contains(t.id)) {
        expect(effects.length, inInclusiveRange(1, 2), reason: t.id);
      } else {
        expect(effects, isEmpty, reason: t.id);
      }
    }
    // A few from the table: the snow, the birds, the rain.
    expect(Weather.of('russia').map((e) => e.kind), [WeatherKind.snow]);
    expect(Weather.of('us').map((e) => e.kind), [WeatherKind.birds, WeatherKind.fog]);
    expect(Weather.of('uk').map((e) => e.kind), [WeatherKind.rain]);
    expect(Weather.of('spain').single.swirl, isTrue);
  });

  test('each arena\'s weather stays under the shape cap, at any time', () {
    for (final theme in countryThemes) {
      expect(Weather.of(theme).fold(0, (n, e) => n + e.shapes), lessThanOrEqualTo(weatherShapeCap), reason: theme);
      var most = 0;
      for (var t = 0.0; t < 40; t += 0.37) {
        record((c) => Weather.draw(c, lookForArena(theme), theme, view, Offset(t * 13, -t * 3), t));
        if (Weather.drawn > most) most = Weather.drawn;
      }
      expect(most, inInclusiveRange(1, weatherShapeCap), reason: theme);
    }
  });

  test('readable first: see-through, muted (never bright yellow, blue or red-orange), and darker than the top strips in greyscale', () {
    for (final theme in countryThemes) {
      final look = lookForArena(theme);
      for (final e in Weather.of(theme)) {
        expect(e.alpha, inInclusiveRange(0.15, 0.40), reason: '$theme ${e.kind.name}');
        for (final c in Weather.coloursOf(e, look, theme)) {
          final solid = c.withValues(alpha: 1);
          expect(saturation(solid), lessThanOrEqualTo(0.45), reason: '$theme ${e.kind.name}: $solid is too bright a colour');
          final over = Color.lerp(look.sky, solid, c.a)!; // (as it looks over the sky)
          expect(over.computeLuminance(), lessThan(look.edge.computeLuminance() - 0.15), reason: '$theme ${e.kind.name}: too close to the top strips in greyscale');
        }
      }
    }
  });

  test('where everything is comes from the clock: the same time, the same picture; a moment later, another', () async {
    for (final theme in countryThemes) {
      var t = 0.0; // (a moment with something on screen: birds, gusts and shooting stars come now and then)
      while ((await pixels(theme, t)).every((v) => v == 0)) {
        t += 0.25;
        expect(t, lessThan(20), reason: '$theme: nothing drawn in 20 s');
      }
      final a = await pixels(theme, t), b = await pixels(theme, t), c = await pixels(theme, t + 0.1);
      expect(a, b, reason: '$theme: the same time drew another picture');
      expect(a, isNot(c), reason: '$theme: nothing moved');
    }
  });

  testWithGame<FighterGame>('in the game: no new Paints or Paths per frame with the weather on, and it stops with the game\'s clock when paused', newGame, (game) async {
    await game.ready();
    ArtStyle.folded = true;
    for (final id in countryArenas) {
      useArena(game, Arenas.byId(id));
      for (var i = 0; i < 5; i++) {
        game.update(dt);
        record(game.render);
      }
      final paints = paintsMade, paths = Weather.pathsMade;
      for (var i = 0; i < 120; i++) {
        game.update(dt);
        expect(drewWeather(game), isTrue, reason: id);
        expect(Weather.drawn, lessThanOrEqualTo(weatherShapeCap), reason: id);
      }
      expect(paintsMade, paints, reason: '$id: new Paints per frame (the weather)');
      expect(Weather.pathsMade, paths, reason: '$id: new Paths per frame (the weather)');
    }
    // Paused: the clock the weather is drawn at stands still.
    useArena(game, Arenas.byId('candydomes'));
    game.update(dt);
    game.flow.labPause();
    game.update(dt);
    final paused = game.backdropClock;
    for (var i = 0; i < 30; i++) {
      game.update(dt);
    }
    expect(game.backdropClock, paused);
  });

  testWithGame<FighterGame>('off in the classic look, in How to Play, on the older arenas, with the Test Lab switch OFF and with SCREEN SHAKE OFF; slower in slow motion; still with the Test Lab open', newGame, (game) async {
    await game.ready();
    ArtStyle.folded = true;
    useArena(game, Arenas.byId('liberty'));
    expect(drewWeather(game), isTrue);
    expect(Weather.drawn, greaterThanOrEqualTo(0));
    // The Test Lab switch.
    expect(game.lab.lines.where((l) => l.title == 'Weather layer'), hasLength(1));
    game.lab.weatherOn = false;
    expect(drewWeather(game), isFalse);
    game.lab.weatherOn = true;
    // SCREEN SHAKE OFF (and back).
    game.shakeLevel = ShakeLevel.off;
    expect(drewWeather(game), isFalse);
    game.shakeLevel = ShakeLevel.low;
    expect(drewWeather(game), isTrue);
    game.shakeLevel = ShakeLevel.full;
    // The classic look.
    ArtStyle.folded = false;
    expect(drewWeather(game), isFalse);
    ArtStyle.folded = true;
    // An older arena: nothing drawn (none for its theme).
    useArena(game, Arenas.byId('desk'));
    record(game.render);
    expect(Weather.drawn, 0);
    // How to Play (the menus' own look, no arena behind its cards).
    useArena(game, Arenas.byId('candydomes'));
    game.match.labGoToTitle();
    game.update(dt);
    game.flow.screen = Screen.howToPlay;
    game.update(dt);
    expect(game.flow.screen, Screen.howToPlay);
    expect(drewWeather(game), isFalse);
    // Slow motion: the clock goes slower; the Test Lab open: it stands still.
    useArena(game, Arenas.byId('candydomes'));
    var before = game.backdropClock;
    game.update(dt);
    final normal = game.backdropClock - before;
    game.lab.slowMotion = true;
    before = game.backdropClock;
    game.update(dt);
    expect(game.backdropClock - before, lessThan(normal * 0.9));
    game.lab.slowMotion = false;
    game.lab.open = true;
    before = game.backdropClock;
    game.update(dt);
    expect(game.backdropClock, before);
    game.lab.open = false;
  });
}
