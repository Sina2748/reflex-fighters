part of 'folded_country_skies.dart';

// Task 13.7: Wadi Rum's sandstone mountains and rock arch, the Oval Forum at Jerash, the stilt village of Kampong
// Phluk, the seven-step pyramid of Koh Ker (far off), and Seongsan Ilchulbong's crater rising out of the sea.

/// Task 13.7's backdrop ids.
const backdrops13g = {'valleyofthemoon', 'ovalplaza', 'stiltvillage', 'sevensteps', 'sunrisecrater'};

bool _paintSky17(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'valleyofthemoon':
      _valleyOfTheMoon(c, look, size, crease);
    case 'ovalplaza':
      _ovalPlaza(c, look, size, crease);
    case 'stiltvillage':
      _stiltVillage(c, look, size, crease);
    case 'sevensteps':
      _sevenSteps(c, look, size, crease);
    case 'sunrisecrater':
      _sunriseCrater(c, look, size, crease);
    default:
      return _paintSky18(c, look, id, size, crease);
  }
  return true;
}

// --- Valley of the Moon: huge rounded sandstone mountains in flat sand, one big natural rock arch, many stars ---

/// The stars (that twinkle in small groups), for a sky of [size].
List<Offset> moonStars(Size size) => [for (var i = 0; i < 12; i++) Offset(size.width * ((i * 0.37 + 0.05) % 1), size.height * (0.06 + 0.2 * ((i * 0.53) % 1)))];

void _valleyOfTheMoon(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, sand = h * 0.78;
  final rock = _hued(look, const Color(0xFF8A6454), const Color(0xFF6A4E44), 0.3);
  for (final p in moonStars(size)) {
    c.drawCircle(p, 1.6, newPaint()..color = skyCream.withValues(alpha: 0.25));
  }
  // Huge rounded mountains standing in the flat sand.
  for (final (x, top, half, fade) in [(0.18, 0.36, 0.14, 0.3), (0.46, 0.3, 0.12, 0.2), (0.8, 0.4, 0.16, 0.3)]) {
    final cx = w * x, t = h * top, hw = w * half, l = _faded(rock, fade);
    _two(c, [Offset(cx - hw, sand), Offset(cx - hw * 0.9, t + 80), Offset(cx - hw * 0.5, t + 10), Offset(cx, t), Offset(cx, sand)], [Offset(cx, t), Offset(cx + hw * 0.5, t + 14), Offset(cx + hw * 0.92, t + 90), Offset(cx + hw, sand), Offset(cx, sand)], l);
    for (var k = 1; k < 4; k++) {
      c.drawLine(Offset(cx - hw * 0.8 + k * hw * 0.4, t + 30), Offset(cx - hw * 0.9 + k * hw * 0.45, sand), crease); // (the rock's runnels)
    }
  }
  // The natural rock arch in front.
  final ax = w * 0.62, at = h * 0.46;
  _two(c, [Offset(ax - 150, sand), Offset(ax - 130, at), Offset(ax, at - 20), Offset(ax, at + 40), Offset(ax - 70, at + 60), Offset(ax - 90, sand)],
      [Offset(ax, at - 20), Offset(ax + 140, at + 10), Offset(ax + 150, sand), Offset(ax + 90, sand), Offset(ax + 70, at + 60), Offset(ax, at + 40)], rock);
  c.drawRect(Rect.fromLTRB(0, sand, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF5A4038), 0.35)!);
}

// --- Oval Plaza: a wide curved row of slim columns joined by a stone beam round an empty square, a paved street ---

/// The columns' feet along the curve, for a sky of [size].
List<Offset> ovalColumns(Size size) {
  final w = size.width, h = size.height;
  return [for (var i = 0; i < 13; i++) Offset(w * 0.5 + cos(pi + pi * i / 12) * w * 0.38, h * 0.72 + sin(pi * i / 12) * h * 0.08)];
}

void _ovalPlaza(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFF9A8A70), const Color(0xFF7A6E5A), 0.24);
  // The paved street going away in the middle, and the empty square.
  _poly(c, [Offset(w * 0.46, h * 0.5), Offset(w * 0.54, h * 0.5), Offset(w * 0.62, h * 0.78), Offset(w * 0.38, h * 0.78)], Color.lerp(look.sky, stone.far2, 0.4)!);
  c.drawRect(Rect.fromLTRB(0, h * 0.78, w, h), newPaint()..color = Color.lerp(look.sky, stone.far2, 0.3)!);
  // The curved row of slim columns, the far ones (the back of the curve) shorter and fainter, and the beam over them.
  final feet = ovalColumns(size);
  for (final (i, f) in feet.indexed) {
    final k = sin(pi * i / 12), tall = h * (0.26 + 0.08 * k), l = _faded(stone, 0.3 * (1 - k));
    _box(c, Rect.fromLTRB(f.dx - 9, f.dy - tall, f.dx + 9, f.dy), l);
    c.drawRect(Rect.fromLTRB(f.dx - 13, f.dy - tall - 8, f.dx + 13, f.dy - tall), newPaint()..color = l.far); // (its top)
    if (i > 0) {
      final p = feet[i - 1], pk = sin(pi * (i - 1) / 12), ptall = h * (0.26 + 0.08 * pk);
      c.drawLine(Offset(p.dx, p.dy - ptall - 8), Offset(f.dx, f.dy - tall - 8), newPaint()..color = l.far2..strokeWidth = 8); // (the beam)
    }
  }
}

// --- Stilt Village: wooden houses on very tall thin legs, ladders and wash lines, long boats below, trees in water ---

/// The water line and the wash lines (left end, right end), for a sky of [size].
double stiltWater(Size size) => size.height * 0.80;
List<(Offset, Offset)> washLines(Size size) {
  final w = size.width, h = size.height;
  return [(Offset(w * 0.24, h * 0.44), Offset(w * 0.36, h * 0.46)), (Offset(w * 0.58, h * 0.42), Offset(w * 0.7, h * 0.44))];
}

void _stiltVillage(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, water = stiltWater(size);
  final wood = _hued(look, const Color(0xFF7A604A), const Color(0xFF5E4A3A), 0.28), leg = newPaint()
    ..color = Color.lerp(look.far2, const Color(0xFF000000), 0.2)!
    ..strokeWidth = 4;
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF14201C), 0.45)!);
  for (var i = 0; i < 6; i++) {
    final x = w * (0.08 + i * 0.16), floor = h * (0.46 + 0.03 * (i % 2)), r = Rect.fromLTRB(x, floor - 90, x + w * 0.11, floor);
    for (final lx in [r.left + 8, r.center.dx, r.right - 8]) {
      c.drawLine(Offset(lx, r.bottom), Offset(lx, water + 10), leg); // (the very tall thin legs)
    }
    _box(c, r, wood);
    _two(c, [Offset(r.left - 12, r.top), Offset(r.center.dx, r.top - 46), Offset(r.center.dx, r.top)], [Offset(r.center.dx, r.top - 46), Offset(r.right + 12, r.top), Offset(r.center.dx, r.top)], _faded(wood, -0.1));
    if (i.isEven) {
      for (var k = 0; k < 6; k++) {
        c.drawLine(Offset(r.right + 6, r.bottom + 30 + k * 26), Offset(r.right + 26, r.bottom + 30 + k * 26), crease); // (a ladder)
      }
    }
  }
  for (final (a, b) in washLines(size)) {
    c.drawLine(a, b, crease);
  }
  // Low trees in the water and long thin boats.
  for (final x in [0.04, 0.5, 0.95]) {
    c.drawOval(Rect.fromCenter(center: Offset(w * x, water - 20), width: 120, height: 60), newPaint()..color = _tint(look, const Color(0xFF3E5040), 0.3));
  }
  for (var i = 0; i < 3; i++) {
    final x = w * (0.2 + i * 0.3);
    _poly(c, [Offset(x - 70, water + 20), Offset(x + 70, water + 16), Offset(x + 54, water + 30), Offset(x - 54, water + 30)], wood.far2);
  }
}

// --- Seven Steps: the steep seven-step pyramid of Koh Ker with one long straight stair up the front, trees on it ---

/// The pyramid's top, for a sky of [size].
Offset kohKerTop(Size size) => Offset(size.width * 0.5, size.height * 0.3);

void _sevenSteps(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, top = kohKerTop(size), base = h * 0.8;
  final stone = _hued(look, const Color(0xFF8A7E68), const Color(0xFF6A6052), 0.24);
  for (var k = 0; k < 7; k++) {
    final y1 = base - (base - top.dy) * k / 7, y0 = base - (base - top.dy) * (k + 1) / 7, half = w * (0.3 - k * 0.035);
    _box(c, Rect.fromLTRB(w * 0.5 - half, y0, w * 0.5 + half, y1), _faded(stone, 0.03 * k));
    c.drawLine(Offset(w * 0.5 - half, y0), Offset(w * 0.5 + half, y0), crease);
  }
  // The long straight stair up the front.
  _poly(c, [Offset(w * 0.47, base), Offset(w * 0.53, base), Offset(w * 0.515, top.dy), Offset(w * 0.485, top.dy)], stone.far2);
  for (var k = 1; k < 20; k++) {
    final y = base - (base - top.dy) * k / 20;
    c.drawLine(Offset(w * 0.47 + k * 0.0015 * w, y), Offset(w * 0.53 - k * 0.0015 * w, y), crease);
  }
  // Trees growing on its edges.
  for (final (x, y) in [(0.22, 0.72), (0.27, 0.6), (0.76, 0.66), (0.71, 0.54)]) {
    c.drawCircle(Offset(w * x, h * y), 34, newPaint()..color = _tint(look, const Color(0xFF3E5040), 0.3));
  }
}

// --- Sunrise Crater: a wide round green volcano crater rising straight out of the sea, a crown of rock points, the sun ---

/// The sea's surface and the sun, for a sky of [size].
double craterSea(Size size) => size.height * 0.74;
Offset craterSun(Size size) => Offset(size.width * 0.74, size.height * 0.36);

void _sunriseCrater(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, sea = craterSea(size), sun = craterSun(size);
  final green = _hued(look, const Color(0xFF4E6A50), const Color(0xFF3E5440), 0.3);
  // The big pale cream sun, half up behind it.
  c.drawCircle(sun, 110, newPaint()..color = skyCream.withValues(alpha: 0.22));
  // The crater: a wide flat-topped dome, its edge a crown of rock points.
  final left = w * 0.22, right = w * 0.68, rim = h * 0.4;
  final mid = (left + right) / 2;
  _two(c, [Offset(left, sea), Offset(left + 50, rim + 150), Offset(left + 140, rim + 40), Offset(mid, rim), Offset(mid, sea)],
      [Offset(mid, rim), Offset(right - 140, rim + 36), Offset(right - 50, rim + 140), Offset(right, sea), Offset(mid, sea)], _faded(green, 0.2));
  for (var i = 0; i < 12; i++) {
    final x = left + 130 + (right - left - 260) * i / 11;
    _poly(c, [Offset(x - 18, rim + 12), Offset(x - 4, rim - 30 - 12.0 * (i % 3)), Offset(x + 18, rim + 12)], Color.lerp(green.far2, const Color(0xFF000000), 0.1)!);
  }
  c.drawRect(Rect.fromLTRB(0, sea, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF101C26), 0.45)!);
}

// --- The live effects ---

void _paintLife17(Canvas c, ArenaLook look, String id, Size size, double t) {
  switch (id) {
    case 'valleyofthemoon': // the stars twinkle in small groups
      for (final (i, p) in moonStars(size).indexed) {
        final on = 0.5 + 0.5 * sin(t * 1.7 + (i ~/ 3) * 2.1);
        _life.color = skyCream.withValues(alpha: 0.15 + 0.4 * on);
        c.drawCircle(p, 2 + on, _life);
      }
    case 'ovalplaza': // the columns' long shadows turn slowly
      _life
        ..color = const Color(0xFF000000).withValues(alpha: 0.14)
        ..strokeWidth = 5;
      final a = 0.4 + 0.3 * sin(t * 0.08);
      for (final f in ovalColumns(size).take(12)) {
        c.drawLine(f, f + Offset(cos(a) * 120, sin(a) * 20), _life);
      }
    case 'stiltvillage': // washing on the lines moves in the wind
      _life.color = Color.lerp(look.sky, look.light, 0.24)!;
      for (final (a, b) in washLines(size)) {
        for (var k = 0; k < 4; k++) {
          final p = Offset.lerp(a, b, (k + 0.5) / 4)!, flap = sin(t * 3 + k * 1.3) * 5;
          _shape
            ..reset()
            ..moveTo(p.dx - 8, p.dy)
            ..lineTo(p.dx + 8, p.dy)
            ..lineTo(p.dx + 8 + flap, p.dy + 22)
            ..lineTo(p.dx - 8 + flap, p.dy + 22)
            ..close();
          c.drawPath(_shape, _life);
        }
      }
    case 'sevensteps': // a few parrots fly around the top
      final top = kohKerTop(size);
      _life.color = _tint(look, const Color(0xFF5A7A5A), 0.4);
      for (var i = 0; i < 4; i++) {
        final a = t * 0.6 + i * pi / 2, p = top + Offset(cos(a) * 160, sin(a) * 50 - 60), flap = sin(t * 8 + i) * 5;
        _shape
          ..reset()
          ..moveTo(p.dx - 10, p.dy - flap)
          ..lineTo(p.dx, p.dy)
          ..lineTo(p.dx + 10, p.dy - flap)
          ..lineTo(p.dx, p.dy + 4)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'sunrisecrater': // the sun's path on the sea shimmers
      final sea = craterSea(size), sun = craterSun(size);
      _life
        ..color = skyCream.withValues(alpha: 0.2)
        ..strokeWidth = 3;
      for (var k = 0; k < 9; k++) {
        final y = sea + 10 + k * 16, half = 50 - k * 4 + sin(t * 2 + k * 1.3) * 10;
        c.drawLine(Offset(sun.dx - half, y), Offset(sun.dx + half, y), _life);
      }
    default:
      _paintLife18(c, look, id, size, t);
  }
}
