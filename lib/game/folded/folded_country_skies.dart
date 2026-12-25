import 'dart:math';
import 'dart:ui';

import 'folded_arena_art.dart' show ArenaLook;
import 'folded_items_art.dart' show newPaint;

part 'folded_country_skies_2.dart';
part 'folded_country_skies_3.dart';
part 'folded_country_skies_4.dart';
part 'folded_country_skies_5.dart';
part 'folded_country_skies_6.dart';
part 'folded_country_skies_7.dart';
part 'folded_country_skies_8.dart';
part 'folded_country_skies_9.dart';
part 'folded_country_skies_10.dart';
part 'folded_country_skies_11.dart';
part 'folded_country_skies_12.dart';
part 'folded_country_skies_13.dart';
part 'folded_country_skies_14.dart';
part 'folded_country_skies_15.dart';
part 'folded_country_skies_16.dart';
part 'folded_country_skies_17.dart';
part 'folded_country_skies_18.dart';
part 'folded_country_skies_19.dart';
part 'folded_country_skies_20.dart';

// Task 11.0: the five country skies (Japan, Egypt, Brazil, the UK, Romania), each a famous landmark in flat folded
// facets (a lit half in the far colour, a shaded half in the darker far colour, a few creases), recorded once into
// the cached sky picture with the others (folded_arena_art.dart). The landmark is big (about 60-80% of the screen's
// height) and sits where it stays in view as the sky slides. Small lights (windows, the clock face, the moon) use a
// soft cream at 25-60%: never yellow (danger), blue or red-orange (the fighters).
//
// Each also has one small live effect, drawn over the cached sky every frame from the clock, with Paints and a Path
// made once (see [paintCountryLife]).

/// A soft cream for the small lights.
const Color skyCream = Color(0xFFE9DDBE);

/// The country themes these skies are for.
/// Task 12.0: every country backdrop: the themes' own, and the second landmarks (an arena's backdrop id).
const countryBackdrops = {...countryThemes, ...backdrops12a, ...backdrops12b, ...backdrops12c, ...backdrops12d, ...backdrops13a, ...backdrops13b, ...backdrops13c, ...backdrops13d, ...backdrops13e, ...backdrops13f, ...backdrops13g, ...backdrops13h, ...backdrops13i, ...backdrops13j};

const countryThemes = {'japan', 'egypt', 'brazil', 'uk', 'romania', 'china', 'india', 'france', 'italy', 'us', 'australia', 'greece', 'mexico', 'peru', 'russia', 'turkey', 'germany', 'spain', 'netherlands', 'jordan', 'cambodia', 'thailand', 'korea', 'iran', 'canada', 'chile', 'portugal', 'norway', 'morocco', 'southafrica'};

/// A shape in two facets: [lit] in the far colour, [shaded] in the darker far colour.
void _two(Canvas c, List<Offset> lit, List<Offset> shaded, ArenaLook look) {
  c.drawPath(Path()..addPolygon(lit, true), newPaint()..color = look.far);
  c.drawPath(Path()..addPolygon(shaded, true), newPaint()..color = look.far2);
}

/// A flat polygon in [colour].
void _poly(Canvas c, List<Offset> points, Color colour) => c.drawPath(Path()..addPolygon(points, true), newPaint()..color = colour);

/// A rectangle split down the middle: the left half lit, the right half shaded.
void _box(Canvas c, Rect r, ArenaLook look) => _two(c, [r.topLeft, Offset(r.center.dx, r.top), Offset(r.center.dx, r.bottom), r.bottomLeft],
    [Offset(r.center.dx, r.top), r.topRight, r.bottomRight, Offset(r.center.dx, r.bottom)], look);

/// A tone between the far colours and the surfaces' light tone ([k] of the way): pale walls, still dull.
Color _pale(ArenaLook look, double k) => Color.lerp(look.far2, look.light, k)!;

/// Paint the sky for a country theme [themeId] on a [size] canvas (the sky colour is already down). False if
/// [themeId] isn't one.
bool paintCountrySky(Canvas c, ArenaLook look, String themeId, Size size, Paint crease) {
  switch (themeId) {
    case 'japan':
      _himeji(c, look, size, crease);
    case 'egypt':
      _giza(c, look, size, crease);
    case 'brazil':
      _sugarloaf(c, look, size, crease);
    case 'uk':
      _bigBen(c, look, size, crease);
    case 'romania':
      _bran(c, look, size, crease);
    default:
      return _paintSky2(c, look, themeId, size, crease); // (Task 11.2: China, India, France, Italy, the USA)
  }
  return true;
}

// --- Japan: Himeji Castle ---

/// One castle tier: a pale wall, then an upturned roof over it with a triangular gable in the middle. [y] is the
/// roof's bottom edge; returns the top of the roof (where the next tier's wall stands).
double _tier(Canvas c, ArenaLook look, Paint crease, double cx, double y, double width, double wall, double roof, {bool gable = true}) {
  final half = width / 2;
  // The wall under the roof (pale plaster), with two little dark windows.
  final w = Rect.fromLTRB(cx - half * 0.78, y, cx + half * 0.78, y + wall);
  _poly(c, [w.topLeft, w.topRight, w.bottomRight, w.bottomLeft], _pale(look, 0.22));
  _poly(c, [Offset(w.center.dx, w.top), w.topRight, w.bottomRight, Offset(w.center.dx, w.bottom)], _pale(look, 0.14));
  // The roof: wide, swept up at both ends.
  final lift = roof * 0.55;
  _two(c, [Offset(cx - half - roof * 0.4, y - lift), Offset(cx - half * 0.55, y - roof), Offset(cx, y - roof), Offset(cx, y), Offset(cx - half * 0.9, y)],
      [Offset(cx, y - roof), Offset(cx + half * 0.55, y - roof), Offset(cx + half + roof * 0.4, y - lift), Offset(cx + half * 0.9, y), Offset(cx, y)], look);
  c.drawLine(Offset(cx, y - roof), Offset(cx, y), crease);
  if (gable) {
    // The triangular gable over the middle of the roof.
    final g = width * 0.16;
    _two(c, [Offset(cx - g, y - roof * 0.6), Offset(cx, y - roof - g * 0.9), Offset(cx, y - roof * 0.6)],
        [Offset(cx, y - roof - g * 0.9), Offset(cx + g, y - roof * 0.6), Offset(cx, y - roof * 0.6)], look);
  }
  return y - roof;
}

void _himeji(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  // A smaller side tower first (behind), left of the keep.
  {
    final cx = w * 0.38;
    var y = h * 0.66;
    final base = Rect.fromLTRB(cx - 110, y, cx + 110, h);
    _two(c, [Offset(base.left - 30, h), Offset(base.left, y), Offset(cx, y), Offset(cx, h)], [Offset(cx, y), Offset(base.right, y), Offset(base.right + 30, h), Offset(cx, h)], look);
    for (final (width, wall, roof) in [(240.0, 34.0, 30.0), (190.0, 30.0, 28.0), (140.0, 26.0, 26.0)]) {
      y = _tier(c, look, crease, cx, y - wall, width, wall, roof, gable: width > 150);
    }
  }
  // The main keep: a steep stone base, wider at the bottom, then 5 stacked roofs, each smaller than the one below.
  final cx = w * 0.6;
  final baseTop = h * 0.58;
  _two(c, [Offset(cx - 300, h), Offset(cx - 210, baseTop), Offset(cx, baseTop), Offset(cx, h)], [Offset(cx, baseTop), Offset(cx + 210, baseTop), Offset(cx + 300, h), Offset(cx, h)], look);
  for (var i = 1; i < 4; i++) {
    final y = baseTop + (h - baseTop) * i / 4; // (the base's stone courses)
    final spread = 210 + 90 * i / 4;
    c.drawLine(Offset(cx - spread, y), Offset(cx + spread, y), crease);
  }
  var y = baseTop;
  for (final (width, wall, roof) in [(470.0, 46.0, 40.0), (400.0, 42.0, 38.0), (330.0, 38.0, 36.0), (260.0, 34.0, 34.0), (190.0, 30.0, 32.0)]) {
    y = _tier(c, look, crease, cx, y - wall, width, wall, roof);
  }
  // The ridge ornaments on the top roof.
  _two(c, [Offset(cx - 70, y + 4), Offset(cx - 60, y - 16), Offset(cx - 52, y + 4)], [Offset(cx + 52, y + 4), Offset(cx + 60, y - 16), Offset(cx + 70, y + 4)], look);
  // Cherry branches reaching in from the top corners, with a few blossoms.
  final branch = newPaint()
    ..color = look.far2
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final blossom = newPaint()..color = Color.lerp(look.far2, const Color(0xFFD89AAE), 0.45)!;
  for (final (from, dir) in [(const Offset(0, 0), 1.0), (Offset(w, 0), -1.0)]) {
    var at = from + Offset(dir * 10, h * 0.16);
    for (final (dx, dy, thick) in [(150.0, 40.0, 14.0), (130.0, 50.0, 10.0), (110.0, 30.0, 7.0), (80.0, 40.0, 4.0)]) {
      final next = at + Offset(dir * dx, dy);
      c.drawLine(at, next, branch..strokeWidth = thick);
      for (final k in [0.3, 0.7]) {
        final p = Offset.lerp(at, next, k)!;
        c.drawCircle(p + Offset(0, -10), 9, blossom);
        c.drawCircle(p + Offset(dir * 8, 8), 7, blossom);
      }
      at = next;
    }
  }
}

// --- Egypt: the pyramids of Giza and the Sphinx ---

void _pyramid(Canvas c, ArenaLook look, Paint crease, double cx, double base, double half, double height) {
  final apex = Offset(cx - half * 0.08, base - height);
  _two(c, [Offset(cx - half, base), apex, Offset(cx + half * 0.12, base)], [apex, Offset(cx + half, base), Offset(cx + half * 0.12, base)], look);
  c.drawLine(apex, Offset(cx + half * 0.12, base), crease);
}

void _giza(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final base = h * 0.9;
  // Three pyramids of different sizes, overlapping: the big one in the middle, then the others in front of it.
  _pyramid(c, look, crease, w * 0.56, base, 330, 560);
  _pyramid(c, look, crease, w * 0.33, base, 230, 380);
  _pyramid(c, look, crease, w * 0.79, base + 10, 150, 240);
  // Low dunes along the bottom.
  for (final (x0, x1, top) in [(-0.05, 0.45, 0.86), (0.35, 0.8, 0.88), (0.65, 1.05, 0.85)]) {
    final mid = (x0 + x1) / 2;
    _two(c, [Offset(w * x0, h), Offset(w * (x0 + mid) / 2, h * (top + 0.02)), Offset(w * mid, h * top), Offset(w * mid, h)],
        [Offset(w * mid, h * top), Offset(w * (mid + x1) / 2, h * (top + 0.03)), Offset(w * x1, h), Offset(w * mid, h)], look);
  }
  // The Sphinx, lying in front: a long body, front paws, and a head in the striped headdress, facing left.
  final sx = w * 0.3, sy = h * 0.93;
  final body = _pale(look, 0.08);
  _poly(c, [Offset(sx + 260, sy), Offset(sx + 250, sy - 60), Offset(sx + 60, sy - 82), Offset(sx + 20, sy - 70), Offset(sx, sy)], body); // back and haunch
  _poly(c, [Offset(sx - 120, sy), Offset(sx - 120, sy - 16), Offset(sx + 20, sy - 22), Offset(sx + 20, sy)], look.far2); // the paws
  // The head: the headdress (a wide trapezoid) with stripes, and the face.
  final hx = sx + 30, hy = sy - 80;
  _two(c, [Offset(hx - 50, hy + 50), Offset(hx - 30, hy - 40), Offset(hx, hy - 50), Offset(hx, hy + 50)],
      [Offset(hx, hy - 50), Offset(hx + 30, hy - 40), Offset(hx + 50, hy + 50), Offset(hx, hy + 50)], look);
  for (var i = 0; i < 4; i++) {
    final y = hy - 30 + i * 18;
    c.drawLine(Offset(hx - 44 + i * 2, y + 6), Offset(hx + 44 - i * 2, y + 6), crease);
  }
  _poly(c, [Offset(hx - 18, hy - 20), Offset(hx + 18, hy - 20), Offset(hx + 14, hy + 26), Offset(hx - 14, hy + 26)], _pale(look, 0.12)); // the face
}

// --- Brazil: Sugarloaf Mountain ---

/// A rounded rock: a steep dome [width] wide and [height] tall standing on [base] at [cx], lit on the left.
List<Offset> _dome(double cx, double base, double width, double height, double steep) {
  final pts = <Offset>[];
  for (var i = 0; i <= 16; i++) {
    final a = pi * i / 16; // 0: right foot, pi: left foot
    final x = cos(a), y = sin(a);
    pts.add(Offset(cx + x * width / 2, base - pow(y, 1 / steep).toDouble() * height));
  }
  return pts;
}

/// The two tops of Sugarloaf's rocks (the cable runs between them), for a sky of [size].
(Offset, Offset) sugarloafTops(Size size) => (Offset(size.width * 0.33, size.height * 0.88 - 270), Offset(size.width * 0.6, size.height * 0.88 - 540));

void _sugarloaf(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, bay = h * 0.88;
  void rock(double cx, double width, double height, double steep) {
    final pts = _dome(cx, bay, width, height, steep);
    final right = pts.sublist(0, 9), left = pts.sublist(8);
    _poly(c, [...left, Offset(cx, bay)], look.far);
    _poly(c, [Offset(cx, bay), ...right], look.far2);
    c.drawLine(pts[8], Offset(cx + width * 0.06, bay), crease);
  }

  rock(w * 0.33, 420, 270, 1.4); // the lower round hill (Morro da Urca), left
  rock(w * 0.6, 300, 540, 2.6); // Sugarloaf: tall, rounded and steep
  // The dark bay they rise from, with tiny warm windows along the shore.
  c.drawRect(Rect.fromLTRB(0, bay, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!);
  final window = newPaint()..color = skyCream.withValues(alpha: 0.4);
  final r = Random(11);
  for (var i = 0; i < 26; i++) {
    final x = w * (0.05 + 0.9 * r.nextDouble());
    if ((x - w * 0.6).abs() < 150 || (x - w * 0.33).abs() < 200) continue; // (not on the rocks' feet)
    c.drawRect(Rect.fromLTWH(x, bay - 6 - r.nextDouble() * 10, 4, 3), window);
  }
  // The cable between the two tops.
  final (a, b) = sugarloafTops(size);
  c.drawLine(a, b, newPaint()
    ..color = skyCream.withValues(alpha: 0.28)
    ..strokeWidth = 1.5);
  // Palm trees at the edges: a leaning trunk and a crown of folded fronds.
  for (final (x, dir) in [(w * 0.06, 1.0), (w * 0.94, -1.0), (w * 0.12, 1.0)]) {
    final foot = Offset(x, bay), top = Offset(x + dir * 50, bay - 260);
    c.drawLine(foot, top, newPaint()
      ..color = look.far2
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round);
    for (var i = 0; i < 6; i++) {
      final a = -pi / 2 + (i - 2.5) * 0.55;
      final tip = top + Offset(cos(a) * 110, sin(a) * 50 + 40);
      _two(c, [top, tip, top + Offset(cos(a) * 55, sin(a) * 25 + 30)], [top, top + Offset(cos(a) * 55, sin(a) * 25 + 30), tip + const Offset(0, 6)], look);
    }
  }
}

// --- The UK: Big Ben and the Houses of Parliament ---

/// Where Big Ben's clock face is, and its radius, for a sky of [size].
(Offset, double) bigBenClock(Size size) => (Offset(size.width * 0.64, size.height * 0.36), 34);

void _bigBen(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final ground = h * 0.86;
  // The long, low, spiky parliament roofline beside the tower.
  final hall = Rect.fromLTRB(w * 0.12, ground - 150, w * 0.6, ground);
  _box(c, hall, look);
  for (var x = hall.left + 20; x < hall.right - 10; x += 46) {
    final spike = 30 + ((x ~/ 46) % 3 == 0 ? 26 : 0);
    _two(c, [Offset(x - 9, hall.top), Offset(x, hall.top - spike), Offset(x, hall.top)], [Offset(x, hall.top - spike), Offset(x + 9, hall.top), Offset(x, hall.top)], look);
  }
  final towerB = Rect.fromLTRB(w * 0.2, ground - 260, w * 0.2 + 70, ground);
  _box(c, towerB, look); // (Victoria Tower, square and squat, at the far end)
  for (final dx in [0.0, 70.0]) {
    _two(c, [Offset(towerB.left + dx - 8, towerB.top), Offset(towerB.left + dx, towerB.top - 40), Offset(towerB.left + dx, towerB.top)],
        [Offset(towerB.left + dx, towerB.top - 40), Offset(towerB.left + dx + 8, towerB.top), Offset(towerB.left + dx, towerB.top)], look);
  }
  // Big Ben: the square shaft, the clock stage (a little wider), the belfry, and the pointed roof with its spire.
  final (clock, radius) = bigBenClock(size);
  final cx = clock.dx;
  final shaft = Rect.fromLTRB(cx - 46, clock.dy + 60, cx + 46, ground);
  _box(c, shaft, look);
  for (var y = shaft.top + 40; y < shaft.bottom; y += 52) {
    c.drawLine(Offset(shaft.left, y), Offset(shaft.right, y), crease);
  }
  final stage = Rect.fromLTRB(cx - 58, clock.dy - 60, cx + 58, clock.dy + 60);
  _box(c, stage, look);
  c.drawCircle(clock, radius + 6, newPaint()..color = look.far2);
  c.drawCircle(clock, radius, newPaint()..color = skyCream.withValues(alpha: 0.45)); // the clock face, softly lit
  final hands = newPaint()
    ..color = look.far2
    ..strokeWidth = 3;
  c.drawLine(clock, clock + const Offset(0, -24), hands);
  c.drawLine(clock, clock + const Offset(16, 6), hands);
  final belfry = Rect.fromLTRB(cx - 50, stage.top - 70, cx + 50, stage.top);
  _box(c, belfry, look);
  for (final dx in [-30.0, -10.0, 10.0, 30.0]) {
    c.drawRect(Rect.fromCenter(center: Offset(cx + dx, belfry.center.dy), width: 9, height: 38), newPaint()..color = look.sky);
  }
  _two(c, [Offset(cx - 56, belfry.top), Offset(cx, belfry.top - 150), Offset(cx, belfry.top)], [Offset(cx, belfry.top - 150), Offset(cx + 56, belfry.top), Offset(cx, belfry.top)], look);
  c.drawLine(Offset(cx, belfry.top - 150), Offset(cx, belfry.top - 200), crease..strokeWidth = 3);
  crease.strokeWidth = 1.5;
  // A bridge with arches along the bottom (Westminster Bridge).
  final deck = Rect.fromLTRB(0, ground + 10, w, ground + 40);
  _box(c, deck, look);
  for (var x = 60.0; x < w; x += 170) {
    c.drawArc(Rect.fromCenter(center: Offset(x, ground + 70), width: 130, height: 90), pi, pi, true, newPaint()..color = look.sky);
  }
}

// --- Romania: Bran Castle on its rock, in front of a big pale moon ---

/// Where the moon is, and how big, for a sky of [size].
(Offset, double) branMoon(Size size) => (Offset(size.width * 0.63, size.height * 0.3), 175);

void _bran(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (moon, moonR) = branMoon(size);
  c.drawCircle(moon, moonR, newPaint()..color = skyCream.withValues(alpha: 0.26));
  c.drawCircle(moon + const Offset(-40, 30), 26, newPaint()..color = skyCream.withValues(alpha: 0.08)); // (a faint mark)
  // The tall, crooked rock.
  final cx = w * 0.55, rockTop = h * 0.6;
  _two(c, [Offset(cx - 260, h), Offset(cx - 200, h * 0.8), Offset(cx - 170, rockTop + 30), Offset(cx - 60, rockTop), Offset(cx - 10, rockTop + 10), Offset(cx - 30, h)],
      [Offset(cx - 10, rockTop + 10), Offset(cx + 110, rockTop - 6), Offset(cx + 160, rockTop + 60), Offset(cx + 200, h * 0.82), Offset(cx + 250, h), Offset(cx - 30, h)], look);
  c.drawLine(Offset(cx - 10, rockTop + 10), Offset(cx - 30, h), crease);
  c.drawLine(Offset(cx - 170, rockTop + 30), Offset(cx - 120, h * 0.78), crease);
  // The castle: uneven towers with steep pointed roofs, walls between them, a few dim windows.
  final window = newPaint()..color = skyCream.withValues(alpha: 0.32);
  for (final (x, width, top, roof) in [
    (cx - 150, 70.0, rockTop - 150, 110.0),
    (cx - 70, 120.0, rockTop - 110, 80.0),
    (cx + 30, 64.0, rockTop - 230, 150.0),
    (cx + 100, 90.0, rockTop - 130, 100.0),
  ]) {
    final r = Rect.fromLTWH(x, top, width, rockTop + 20 - top);
    _box(c, r, look);
    _two(c, [Offset(r.left - 8, r.top), Offset(r.center.dx, r.top - roof), Offset(r.center.dx, r.top)], [Offset(r.center.dx, r.top - roof), Offset(r.right + 8, r.top), Offset(r.center.dx, r.top)], look);
    c.drawRect(Rect.fromCenter(center: Offset(r.center.dx - width * 0.2, r.top + 40), width: 8, height: 12), window);
  }
  // Bare, twisted trees at the edges.
  final bark = newPaint()
    ..color = look.far2
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  void branch(Offset at, double angle, double length, double width, int depth) {
    final end = at + Offset(cos(angle), sin(angle)) * length;
    c.drawLine(at, end, bark..strokeWidth = width);
    if (depth == 0) return;
    branch(end, angle - 0.5, length * 0.7, width * 0.6, depth - 1);
    branch(end, angle + 0.35, length * 0.6, width * 0.6, depth - 1);
  }

  branch(Offset(w * 0.08, h), -pi / 2 + 0.15, 200, 14, 4);
  branch(Offset(w * 0.93, h), -pi / 2 - 0.2, 220, 14, 4);
}

// --- The live effects (drawn every frame over the cached sky; Paints and the Path made once) ---

final Paint _life = newPaint();
final Path _shape = Path();

/// Draw [themeId]'s small live effect on a sky of [size] (sky coordinates, as the picture) at [t] seconds of game
/// time: Japan's falling cherry petals, Egypt's twinkling stars, Brazil's cable car, the UK's drifting fog, Romania's
/// bats across the moon. At most 12 small shapes. Nothing for other themes.
void paintCountryLife(Canvas c, ArenaLook look, String themeId, Size size, double t) {
  final w = size.width, h = size.height;
  switch (themeId) {
    case 'japan':
      _life.color = Color.lerp(look.far2, const Color(0xFFD89AAE), 0.6)!;
      for (var i = 0; i < 10; i++) {
        final fall = (t * (22 + i * 3) + i * h / 10) % (h * 0.9);
        final x = w * (0.08 + 0.84 * ((i * 0.618) % 1)) + sin(t * 0.7 + i) * 30;
        c.save();
        c.translate(x, fall);
        c.rotate(t * 0.9 + i);
        c.drawOval(const Rect.fromLTWH(-5, -3, 10, 6), _life);
        c.restore();
      }
    case 'egypt':
      for (var i = 0; i < 9; i++) {
        final x = w * (0.06 + 0.88 * ((i * 0.381 + 0.13) % 1)), y = h * (0.06 + 0.3 * ((i * 0.737) % 1));
        final s = 5.0 + (i % 3) * 2;
        _life.color = skyCream.withValues(alpha: 0.25 + 0.2 * (0.5 + 0.5 * sin(t * 1.3 + i * 1.7)));
        _shape
          ..reset()
          ..moveTo(x, y - s * 1.6)
          ..lineTo(x + s * 0.35, y - s * 0.35)
          ..lineTo(x + s * 1.6, y)
          ..lineTo(x + s * 0.35, y + s * 0.35)
          ..lineTo(x, y + s * 1.6)
          ..lineTo(x - s * 0.35, y + s * 0.35)
          ..lineTo(x - s * 1.6, y)
          ..lineTo(x - s * 0.35, y - s * 0.35)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'brazil':
      final (a, b) = sugarloafTops(size);
      final k = 0.5 - 0.5 * cos(t * 0.25); // (back and forth, easing at each end)
      final at = Offset.lerp(a, b, 0.08 + 0.84 * k)!;
      _life.color = look.far2;
      c.drawLine(at, at + const Offset(0, 12), _life..strokeWidth = 2);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at + const Offset(0, 22), width: 26, height: 18), const Radius.circular(3)), _life);
      _life.color = skyCream.withValues(alpha: 0.4);
      c.drawRect(Rect.fromCenter(center: at + const Offset(0, 21), width: 16, height: 6), _life);
    case 'uk':
      // Wisps, not bars: thin, uneven and pointed at both ends, and faint (a flat pale band read as a ledge).
      _life.color = Color.lerp(look.far2, look.light, 0.3)!.withValues(alpha: 0.09);
      for (var i = 0; i < 3; i++) {
        final y = h * (0.62 + i * 0.09), length = w * (0.55 + i * 0.1), thick = 16.0 + i * 5;
        final x = ((t * (8 + i * 4) + i * w * 0.37) % (w + length)) - length;
        _shape
          ..reset()
          ..moveTo(x, y);
        for (var k = 1; k <= 12; k++) { // (the top: puffs that rise and fall along it)
          final u = k / 12;
          _shape.lineTo(x + u * length, y - thick * sin(pi * u) * (0.6 + 0.4 * sin(u * 11 + i * 2)));
        }
        for (var k = 11; k >= 1; k--) { // (the bottom: a shallow curve back)
          final u = k / 12;
          _shape.lineTo(x + u * length, y + thick * 0.35 * sin(pi * u));
        }
        _shape.close();
        c.drawPath(_shape, _life);
      }
    case 'romania':
      final (moon, r) = branMoon(size);
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!;
      for (var i = 0; i < 5; i++) {
        final span = r * 4;
        final x = moon.dx - span / 2 + ((t * (36 + i * 7) + i * span / 5) % span);
        final y = moon.dy - r * 0.6 + (i * 0.37 % 1) * r * 1.2 + sin(t * 2 + i) * 18;
        final flap = sin(t * 9 + i * 2) * 8, s = 1.0 + (i % 2) * 0.3;
        _shape
          ..reset()
          ..moveTo(x, y)
          ..lineTo(x - 7 * s, y - 4 * s - flap)
          ..lineTo(x - 16 * s, y - 1 * s - flap * 1.3)
          ..lineTo(x - 9 * s, y + 3 * s)
          ..lineTo(x, y + 5 * s)
          ..lineTo(x + 9 * s, y + 3 * s)
          ..lineTo(x + 16 * s, y - 1 * s - flap * 1.3)
          ..lineTo(x + 7 * s, y - 4 * s - flap)
          ..close();
        c.drawPath(_shape, _life);
      }
    default:
      _paintLife2(c, look, themeId, size, t);
  }
}
