import 'dart:math';
import 'dart:ui';

import 'folded_arena_art.dart' show ArenaLook, parallax;
import 'folded_hazards_art.dart' show pusherAccent;
import 'folded_items_art.dart' show newPaint;

// Task 11.7: the country arenas' weather, a light animated layer between the backdrop (sky and landmark) and the play
// layer (ledges, fighters, items). Drawing only: it touches nothing in the game. Each effect uses one Paint (and one
// Path) made once; where everything is comes from the clock alone (the same time, the same picture), wrapping around
// the view, so nothing is made or kept per frame.

/// What an effect is.
enum WeatherKind { snow, rain, petals, leaves, birds, clouds, fog, fireflies, lanterns, sand, confetti, shootingStars }

/// Where an effect's colour comes from: the arena's [ArenaLook.light] or [ArenaLook.far2] tone, its accent
/// ([pusherAccent]), soft cream, or [mist] (halfway between the light and far2 tones: fog that stays soft).
enum WeatherTint { light, accent, far2, cream, mist }

/// Soft cream (as the skies' stars and windows).
const Color weatherCream = Color(0xFFE9DDBE);

/// The weather's parallax: halfway between the sky's and the play layer's (which moves with the camera).
const double weatherParallax = (parallax + 1) / 2;

/// The most small shapes one arena's weather draws at once.
const int weatherShapeCap = 40;

/// One effect with its settings.
class WeatherEffect {
  const WeatherEffect(this.kind,
      {this.amount = 12,
      this.tint = WeatherTint.cream,
      this.colour,
      this.alpha = 0.3,
      this.speed = 1,
      this.direction = 0,
      this.height = 0.5,
      this.size = 1,
      this.every = 12,
      this.swirl = false});

  final WeatherKind kind;

  /// How many: flakes, drops, leaves, specks, dots, lanterns; birds in a flock; cloud or fog bands.
  final int amount;

  /// The colour: from [tint], unless a muted [colour] of its own is given.
  final WeatherTint tint;
  final Color? colour;

  /// How see-through (0.15-0.4).
  final double alpha;

  /// Faster or slower than the effect's own speed.
  final double speed;

  /// Sideways: negative to the left, positive to the right (0: straight down; for rain, its slant).
  final double direction;

  /// Clouds and fog: how far down the view their bands sit (0 the top, 1 the bottom).
  final double height;

  /// Bigger or smaller than the effect's own size.
  final double size;

  /// Birds, sand gusts and shooting stars: seconds between one and the next.
  final double every;

  /// Birds: a quick swirl instead of a loose V.
  final bool swirl;

  /// The most shapes it draws at once (a lantern is two: its glow and itself).
  int get shapes => kind == WeatherKind.lanterns ? 2 * amount : (kind == WeatherKind.shootingStars ? 1 : amount);
}

/// Each country theme's weather (one main effect, a second where it helps). The older themes have none.
const Map<String, List<WeatherEffect>> countryWeather = {
  'japan': [WeatherEffect(WeatherKind.petals, amount: 14, tint: WeatherTint.accent, alpha: 0.35, direction: 0.6)],
  'egypt': [WeatherEffect(WeatherKind.sand, amount: 24, tint: WeatherTint.light, alpha: 0.3, every: 7)],
  'brazil': [
    WeatherEffect(WeatherKind.confetti, amount: 14, alpha: 0.32),
    WeatherEffect(WeatherKind.birds, amount: 5, alpha: 0.3, every: 13),
  ],
  'uk': [WeatherEffect(WeatherKind.rain, amount: 30, tint: WeatherTint.light, alpha: 0.22, direction: 0.25)],
  'romania': [
    WeatherEffect(WeatherKind.fog, amount: 3, tint: WeatherTint.mist, alpha: 0.15, height: 0.7),
    WeatherEffect(WeatherKind.leaves, amount: 6, colour: Color(0xFF8A7458), alpha: 0.35, direction: 0.4),
  ],
  'china': [
    WeatherEffect(WeatherKind.fog, amount: 3, tint: WeatherTint.mist, alpha: 0.15, height: 0.65),
    WeatherEffect(WeatherKind.birds, amount: 7, alpha: 0.3, every: 14, speed: 0.6, size: 1.4), // (cranes: big, slow)
  ],
  'india': [WeatherEffect(WeatherKind.lanterns, amount: 8, alpha: 0.32)],
  'france': [WeatherEffect(WeatherKind.rain, amount: 18, tint: WeatherTint.light, alpha: 0.18, direction: 0.2)],
  'italy': [
    WeatherEffect(WeatherKind.sand, amount: 20, tint: WeatherTint.light, alpha: 0.22, every: 9),
    WeatherEffect(WeatherKind.birds, amount: 6, tint: WeatherTint.light, alpha: 0.3, every: 12), // (pigeons)
  ],
  'us': [
    WeatherEffect(WeatherKind.birds, amount: 7, alpha: 0.32, every: 10), // (seagulls)
    WeatherEffect(WeatherKind.fog, amount: 3, tint: WeatherTint.mist, alpha: 0.15, height: 0.72),
  ],
  'australia': [WeatherEffect(WeatherKind.clouds, amount: 3, tint: WeatherTint.light, alpha: 0.16, height: 0.3)],
  'greece': [
    WeatherEffect(WeatherKind.shootingStars, alpha: 0.4, every: 8),
    WeatherEffect(WeatherKind.leaves, amount: 6, colour: Color(0xFF8E9A6A), alpha: 0.35, direction: 0.3), // (olive)
  ],
  'mexico': [WeatherEffect(WeatherKind.fireflies, amount: 14, alpha: 0.4)],
  'peru': [WeatherEffect(WeatherKind.clouds, amount: 4, tint: WeatherTint.light, alpha: 0.16, height: 0.55)],
  'russia': [WeatherEffect(WeatherKind.snow, amount: 34, alpha: 0.35, speed: 1.2, direction: 0.2)],
  'turkey': [WeatherEffect(WeatherKind.birds, amount: 8, alpha: 0.32, every: 10)], // (seagulls)
  'germany': [WeatherEffect(WeatherKind.rain, amount: 18, tint: WeatherTint.light, alpha: 0.18, direction: 0.3)],
  'spain': [WeatherEffect(WeatherKind.birds, amount: 6, alpha: 0.32, every: 9, speed: 1.4, swirl: true)], // (swallows)
  'netherlands': [WeatherEffect(WeatherKind.leaves, amount: 12, colour: Color(0xFF9A8E62), alpha: 0.33, direction: 1.5, speed: 1.2)],
  'jordan': [WeatherEffect(WeatherKind.sand, amount: 24, tint: WeatherTint.light, alpha: 0.3, every: 7)],
  'cambodia': [WeatherEffect(WeatherKind.leaves, amount: 12, colour: Color(0xFF7F9468), alpha: 0.33, direction: 0.3)],
  'thailand': [WeatherEffect(WeatherKind.lanterns, amount: 8, alpha: 0.32)],
  'korea': [WeatherEffect(WeatherKind.leaves, amount: 12, colour: Color(0xFFA07866), alpha: 0.35, direction: 0.4)], // (muted red-brown)
  'iran': [
    WeatherEffect(WeatherKind.shootingStars, alpha: 0.4, every: 9),
    WeatherEffect(WeatherKind.sand, amount: 12, tint: WeatherTint.light, alpha: 0.22, every: 8),
  ],
  'canada': [WeatherEffect(WeatherKind.snow, amount: 26, alpha: 0.33)],
  'chile': [
    WeatherEffect(WeatherKind.clouds, amount: 3, tint: WeatherTint.light, alpha: 0.15, height: 0.35),
    WeatherEffect(WeatherKind.birds, amount: 5, alpha: 0.3, every: 14),
  ],
  'portugal': [WeatherEffect(WeatherKind.birds, amount: 7, alpha: 0.32, every: 11)], // (seagulls)
  'norway': [WeatherEffect(WeatherKind.snow, amount: 26, alpha: 0.33, direction: -0.2)],
  'morocco': [WeatherEffect(WeatherKind.sand, amount: 24, tint: WeatherTint.light, alpha: 0.3, every: 7, direction: -1)],
  'southafrica': [WeatherEffect(WeatherKind.clouds, amount: 3, tint: WeatherTint.light, alpha: 0.16, height: 0.32, speed: 4)], // (windy)
};

/// Task 12.0: an arena's own weather by its backdrop id, where its theme's doesn't fit (looked up first).
const Map<String, List<WeatherEffect>> backdropWeather = {
  'clayarmy': [], // (indoors: no cranes or mist; its own live effect is the dust in the light shafts)
  'saltcathedral': [], // (Task 13.5: indoors, in the salt mine: no weather; its hanging lamps swing instead)
  'caveoflight': [], // (Task 13.8: inside a sea cave, but for the hole in its roof: no weather; its light beam moves instead)
  'howlingtowers': [WeatherEffect(WeatherKind.birds, amount: 5, alpha: 0.3, every: 14)], // (Task 12.3: Chile's birds; its own torn clouds stream past the towers instead of the drifting ones)
};

/// How far past the view's edges things wrap (so nothing pops in at the edge).
const double _margin = 80;

/// How far up or down the things that don't wrap slide with the camera.
const double _rise = 40;

double _frac(double v) => v - v.floorToDouble();

/// A fixed number in 0..1 for thing [i]'s property [k] (the same every frame).
double _r(int i, int k) => _frac(sin(i * 12.9898 + k * 78.233) * 43758.5453);

/// [v] wrapped into -[_margin]..[span] - [_margin] (span: the view plus both margins).
double _wrap(double v, double span) => v - span * (v / span).floorToDouble() - _margin;

abstract final class Weather {
  /// How many Paths the weather has made (the tests: only once, never per frame).
  static int pathsMade = 0;

  /// How many shapes the last [draw] drew (the tests: under [weatherShapeCap]).
  static int drawn = 0;

  static Path _newPath() {
    pathsMade++;
    return Path();
  }

  static final Map<WeatherKind, Paint> _paints = {
    for (final k in WeatherKind.values)
      k: newPaint()
        ..style = const {WeatherKind.rain, WeatherKind.birds, WeatherKind.shootingStars}.contains(k) ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = k == WeatherKind.birds ? 2 : (k == WeatherKind.rain ? 1.2 : 1.6)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
  };
  static final Map<WeatherKind, Path> _paths = {for (final k in WeatherKind.values) k: _newPath()};
  static final Path _glow = _newPath(); // (the lanterns' glows)

  /// [themeId]'s weather (none for the older themes), or [backdropId]'s own where it has one ([backdropWeather]).
  static List<WeatherEffect> of(String themeId, {String? backdropId}) => backdropWeather[backdropId] ?? countryWeather[themeId] ?? const [];

  /// [e]'s colour in [look] (for [themeId]), as see-through as it is drawn.
  static Color colourOf(WeatherEffect e, ArenaLook look, String themeId) => _base(e, look, themeId).withValues(alpha: e.alpha);

  static Color _base(WeatherEffect e, ArenaLook look, String themeId) =>
      e.colour ??
      switch (e.tint) {
        WeatherTint.light => look.light,
        WeatherTint.accent => pusherAccent(themeId),
        WeatherTint.far2 => look.far2,
        WeatherTint.cream => weatherCream,
        WeatherTint.mist => Color.lerp(look.far2, look.light, 0.5)!,
      };

  /// The colours [e] draws in: one, or confetti's four (all muted).
  static List<Color> coloursOf(WeatherEffect e, ArenaLook look, String themeId) => e.kind != WeatherKind.confetti
      ? [colourOf(e, look, themeId)]
      : [
          for (final c in [look.light, weatherCream, Color.lerp(pusherAccent(themeId), look.light, 0.35)!, Color.lerp(pusherAccent(themeId), weatherCream, 0.6)!])
            c.withValues(alpha: e.alpha),
        ];

  /// Draw [themeId]'s weather on a [view] (screen space) at [t] seconds of game time, slid by [shift] (the
  /// [weatherParallax] share of the camera's movement).
  static void draw(Canvas c, ArenaLook look, String themeId, Size view, Offset shift, double t, {String? backdropId}) {
    drawn = 0;
    for (final e in of(themeId, backdropId: backdropId)) {
      final paint = _paints[e.kind]!, path = _paths[e.kind]!..reset();
      final colour = colourOf(e, look, themeId);
      paint.color = colour;
      final w = view.width, h = view.height, sx = w + 2 * _margin, sy = h + 2 * _margin;
      final dy = shift.dy.clamp(-_rise, _rise); // (what doesn't wrap, birds, bands, gusts, stars, slides up and down only a little)
      switch (e.kind) {
        case WeatherKind.snow:
          for (var i = 0; i < e.amount; i++) {
            final r = (3 + 3 * _r(i, 1)) * e.size, sides = 4 + i % 3;
            final y = _wrap(sy * _r(i, 4) + (28 + 30 * _r(i, 2)) * e.speed * t + shift.dy, sy);
            final x = _wrap(sx * _r(i, 3) + e.direction * 30 * t + sin(t * 0.9 + i * 1.7) * 16 + shift.dx, sx);
            final a = t * (0.6 + _r(i, 5)) + i;
            for (var k = 0; k < sides; k++) {
              final p = Offset(x + cos(a + 2 * pi * k / sides) * r, y + sin(a + 2 * pi * k / sides) * r);
              k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
            }
            path.close();
            drawn++;
          }
          c.drawPath(path, paint);
        case WeatherKind.rain:
          final slant = 0.12 + e.direction, length = 22 * e.size;
          for (var i = 0; i < e.amount; i++) {
            final s = sy * _r(i, 4) + 640 * e.speed * (0.85 + 0.3 * _r(i, 5)) * t;
            final y = _wrap(s + shift.dy, sy), x = _wrap(sx * _r(i, 3) - slant * s + shift.dx, sx);
            path
              ..moveTo(x, y)
              ..lineTo(x + slant * length, y - length);
            drawn++;
          }
          c.drawPath(path, paint);
        case WeatherKind.petals || WeatherKind.leaves:
          final petal = e.kind == WeatherKind.petals;
          final long = (petal ? 6.0 : 8.0) * e.size, wide = (petal ? 4.0 : 3.5) * e.size;
          for (var i = 0; i < e.amount; i++) {
            final y = _wrap(sy * _r(i, 4) + (34 + 24 * _r(i, 2)) * e.speed * t + shift.dy, sy);
            final x = _wrap(sx * _r(i, 3) + e.direction * 90 * e.speed * t + sin(t * 1.1 + i * 2) * 26 + shift.dx, sx);
            final a = t * (1 + _r(i, 5)) + i, flip = cos(t * 2.3 * (0.6 + _r(i, 6)) + i);
            final ca = cos(a), sa = sin(a), across = wide * (flip.abs() < 0.25 ? 0.25 : flip.abs()); // (tumbling: it turns edge-on)
            Offset at(double u, double v) => Offset(x + u * ca - v * sa, y + u * sa + v * ca);
            final tip = at(long, 0), left = at(petal ? 0 : -long * 0.2, across), tail = at(-long, 0), right = at(petal ? 0 : -long * 0.2, -across);
            path
              ..moveTo(tip.dx, tip.dy)
              ..lineTo(left.dx, left.dy)
              ..lineTo(tail.dx, tail.dy)
              ..lineTo(right.dx, right.dy)
              ..close();
            drawn++;
          }
          c.drawPath(path, paint);
        case WeatherKind.birds:
          final n = (t / e.every).floor(), phase = t - n * e.every, crossing = e.every * 0.7;
          if (phase > crossing) break; // (between two flocks: an empty sky)
          final way = n.isEven ? 1.0 : -1.0, along = phase / crossing * (sx + 300);
          final cx = (way > 0 ? -_margin - 150 + along : w + _margin + 150 - along) + shift.dx;
          final cy = h * (0.14 + 0.22 * _r(n, 7)) + sin(phase * 0.8) * 12 + dy;
          final span = 9 * e.size;
          for (var j = 0; j < e.amount; j++) {
            double bx, by;
            if (e.swirl) {
              final a = phase * 3 * e.speed + j * 2 * pi / e.amount, ring = 50 + 20 * sin(phase * 2 + j);
              bx = cx + cos(a) * ring * 1.4;
              by = cy + sin(a) * ring * 0.6;
            } else {
              final rank = j == 0 ? 0 : ((j + 1) ~/ 2) * (j.isOdd ? 1 : -1); // (a loose V: the leader, then both sides)
              bx = cx - way * rank.abs() * 30 * e.size + sin(t * 1.3 + j) * 5;
              by = cy + rank * 16 * e.size + cos(t * 1.1 + j * 2) * 4;
            }
            final flap = sin(t * 8 * e.speed + j * 1.3), wing = -span * 0.55 * flap;
            path
              ..moveTo(bx - span, by + wing)
              ..lineTo(bx, by + span * 0.25)
              ..lineTo(bx + span, by + wing);
            drawn++;
          }
          c.drawPath(path, paint);
        case WeatherKind.clouds || WeatherKind.fog:
          final fog = e.kind == WeatherKind.fog;
          for (var j = 0; j < e.amount; j++) {
            final bw = w * (fog ? 0.6 + 0.2 * _r(j, 1) : 0.2 + 0.1 * _r(j, 1)) * e.size, bh = (fog ? 30 + 14 * _r(j, 2) : 40 + 18 * _r(j, 2)) * e.size;
            final y = h * (e.height + (j - (e.amount - 1) / 2) * (fog ? 0.07 : 0.09)) + dy;
            final go = (fog ? 8 + 6 * _r(j, 3) : 14 + 10 * _r(j, 3)) * e.speed * (j.isEven ? 1 : 0.8);
            final span = w + bw + 2 * _margin, x = (sx * _r(j, 4) + go * t + shift.dx) % span - bw - _margin;
            if (fog) {
              path
                ..moveTo(x, y + bh / 2)
                ..lineTo(x + bw * 0.08, y - bh / 2)
                ..lineTo(x + bw * 0.55, y - bh * 0.3)
                ..lineTo(x + bw * 0.92, y - bh / 2)
                ..lineTo(x + bw, y + bh / 2)
                ..lineTo(x + bw * 0.5, y + bh * 0.25)
                ..close();
            } else {
              path
                ..moveTo(x, y)
                ..lineTo(x + bw * 0.12, y - bh * 0.5)
                ..lineTo(x + bw * 0.3, y - bh * 0.85)
                ..lineTo(x + bw * 0.45, y - bh * 0.7)
                ..lineTo(x + bw * 0.62, y - bh)
                ..lineTo(x + bw * 0.78, y - bh * 0.65)
                ..lineTo(x + bw * 0.93, y - bh * 0.42)
                ..lineTo(x + bw, y)
                ..close();
            }
            drawn++;
          }
          c.drawPath(path, paint);
        case WeatherKind.fireflies:
          for (var i = 0; i < e.amount; i++) {
            final x = _wrap(sx * _r(i, 3) + sin(t * 0.4 * (1 + _r(i, 1)) + i) * 40 + shift.dx, sx);
            final y = _wrap(sy * (0.35 + 0.55 * _r(i, 4)) + sin(t * 0.53 + i * 2) * 25 + shift.dy, sy);
            final glow = 0.5 + 0.5 * sin(t * (1.2 + _r(i, 2)) + i * 2.1);
            paint.color = colour.withValues(alpha: e.alpha * glow);
            c.drawCircle(Offset(x, y), 2.6 * e.size, paint);
            drawn++;
          }
        case WeatherKind.lanterns:
          final glows = _glow..reset();
          for (var i = 0; i < e.amount; i++) {
            final y = _wrap(sy * _r(i, 4) - (16 + 10 * _r(i, 2)) * e.speed * t + shift.dy, sy);
            final x = _wrap(sx * _r(i, 3) + sin(t * 0.6 + i * 1.9) * 14 + shift.dx, sx), k = e.size * (0.8 + 0.4 * _r(i, 5));
            glows.addOval(Rect.fromCircle(center: Offset(x, y), radius: 16 * k));
            path
              ..moveTo(x - 5 * k, y - 7 * k)
              ..lineTo(x + 5 * k, y - 7 * k)
              ..lineTo(x + 7 * k, y)
              ..lineTo(x + 5 * k, y + 7 * k)
              ..lineTo(x - 5 * k, y + 7 * k)
              ..lineTo(x - 7 * k, y)
              ..close();
            drawn += 2;
          }
          paint.color = colour.withValues(alpha: e.alpha * 0.35);
          c.drawPath(glows, paint);
          paint.color = colour;
          c.drawPath(path, paint);
        case WeatherKind.sand:
          final n = (t / e.every).floor(), phase = t - n * e.every;
          const gust = 2.6;
          if (phase > gust) break; // (between two gusts: still air)
          final way = e.direction < 0 ? -1.0 : 1.0;
          paint.color = colour.withValues(alpha: e.alpha * sin(pi * phase / gust));
          for (var i = 0; i < e.amount; i++) {
            final x = _wrap(sx * _r(i, 3) + way * (520 + 260 * _r(i, 2)) * e.speed * phase + shift.dx, sx);
            final y = h * (0.5 + 0.42 * _r(i + n, 4)) + sin(phase * 3 + i) * 6 + dy;
            path.addRect(i % 3 == 0 ? Rect.fromLTWH(x - (way > 0 ? 18 : 0), y, 18, 1.2) : Rect.fromLTWH(x, y, 2.4, 2.4)); // (streaks and specks)
            drawn++;
          }
          c.drawPath(path, paint);
        case WeatherKind.confetti:
          final colours = coloursOf(e, look, themeId);
          for (var i = 0; i < e.amount; i++) {
            final y = _wrap(sy * _r(i, 4) + (40 + 25 * _r(i, 2)) * e.speed * t + shift.dy, sy);
            final x = _wrap(sx * _r(i, 3) + sin(t * 1.5 + i) * 22 + shift.dx, sx);
            final a = t * (1.4 + _r(i, 5)) + i, flip = cos(t * 3 * (0.7 + _r(i, 6)) + i), s = 2.6 * e.size;
            final ca = cos(a), sa = sin(a), across = s * (flip.abs() < 0.2 ? 0.2 : flip.abs());
            Offset at(double u, double v) => Offset(x + u * ca - v * sa, y + u * sa + v * ca);
            final p0 = at(-s, -across), p1 = at(s, -across), p2 = at(s, across), p3 = at(-s, across);
            path
              ..reset()
              ..moveTo(p0.dx, p0.dy)
              ..lineTo(p1.dx, p1.dy)
              ..lineTo(p2.dx, p2.dy)
              ..lineTo(p3.dx, p3.dy)
              ..close();
            paint.color = colours[i % colours.length];
            c.drawPath(path, paint);
            drawn++;
          }
        case WeatherKind.shootingStars:
          final n = (t / e.every).floor(), phase = t - n * e.every;
          const flight = 0.9;
          if (phase > flight) break;
          final q = phase / flight, way = _r(n, 3) < 0.5 ? 1.0 : -1.0;
          final head = Offset(w * (0.15 + 0.6 * _r(n, 1)) + way * 420 * q + shift.dx, h * (0.06 + 0.16 * _r(n, 2)) + 120 * q + dy);
          paint.color = colour.withValues(alpha: e.alpha * sin(pi * q));
          c.drawLine(head, head - Offset(way * 110, 32), paint);
          drawn++;
      }
    }
  }
}
