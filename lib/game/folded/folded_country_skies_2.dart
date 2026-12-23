part of 'folded_country_skies.dart';

// Task 11.2: five more country skies, made the same way as Task 11.0's: China (the Great Wall), India (the Taj Mahal,
// far off: a tomb), France (the Eiffel Tower, unlit), Italy (the Colosseum) and the USA (the Statue of Liberty).

bool _paintSky2(Canvas c, ArenaLook look, String themeId, Size size, Paint crease) {
  switch (themeId) {
    case 'china':
      _greatWall(c, look, size, crease);
    case 'india':
      _tajMahal(c, look, size, crease);
    case 'france':
      _eiffel(c, look, size, crease);
    case 'italy':
      _colosseum(c, look, size, crease);
    case 'us':
      _liberty(c, look, size, crease);
    default:
      return _paintSky3(c, look, themeId, size, crease); // (Task 11.3)
  }
  return true;
}

/// [look] faded [k] of the way towards its sky (further off, or a reflection).
ArenaLook _faded(ArenaLook look, double k) => ArenaLook(
    sky: look.sky,
    far: Color.lerp(look.far, look.sky, k)!,
    far2: Color.lerp(look.far2, look.sky, k)!,
    light: Color.lerp(look.light, look.sky, k)!,
    mid: look.mid,
    dark: look.dark);

// --- China: the Great Wall over sharp ridges ---

/// The near ridge's points (fractions of the sky), the wall running along its crest.
const _ridgeNear = [(0.0, 0.92), (0.1, 0.62), (0.2, 0.8), (0.36, 0.34), (0.5, 0.7), (0.62, 0.52), (0.76, 0.78), (0.88, 0.6), (1.0, 0.74)];
const _ridgeFar = [(0.0, 0.7), (0.14, 0.5), (0.3, 0.62), (0.46, 0.42), (0.6, 0.56), (0.74, 0.44), (0.9, 0.58), (1.0, 0.5)];

/// Where the moon sits (behind the highest tower) and its radius.
(Offset, double) greatWallMoon(Size size) => (Offset(size.width * 0.36, size.height * 0.17), 70);

void _ridge(Canvas c, ArenaLook look, Size size, List<(double, double)> ridge, Paint crease, double wall, double tower) {
  final w = size.width, h = size.height;
  final pts = [for (final (x, y) in ridge) Offset(w * x, h * y)];
  _poly(c, [Offset(0, h), ...pts, Offset(w, h)], look.far2);
  // Each slope facing left is lit: a triangle from a peak down to the next valley's foot.
  for (var i = 1; i < pts.length - 1; i++) {
    if (pts[i].dy < pts[i - 1].dy && pts[i].dy < pts[i + 1].dy) {
      _poly(c, [pts[i - 1], pts[i], Offset(pts[i].dx + 20, h), Offset(pts[i - 1].dx, h)], look.far);
      c.drawLine(pts[i], Offset(pts[i].dx + 20, h), crease);
    }
  }
  // The wall along the crest (a little below it), with its crenels, and a square tower on every peak.
  final stone = _pale(look, 0.18);
  final band = newPaint()
    ..color = stone
    ..style = PaintingStyle.stroke
    ..strokeWidth = wall
    ..strokeJoin = StrokeJoin.round;
  final crest = Path()..addPolygon([for (final p in pts) p + Offset(0, wall * 0.6)], false);
  c.drawPath(crest, band);
  for (var i = 0; i < pts.length - 1; i++) {
    final a = pts[i] + Offset(0, wall * 0.6), b = pts[i + 1] + Offset(0, wall * 0.6);
    final n = ((b - a).distance / (wall * 2.2)).floor();
    for (var k = 1; k < n; k++) {
      final p = Offset.lerp(a, b, k / n)!;
      c.drawRect(Rect.fromCenter(center: p - Offset(0, wall * 0.75), width: wall * 0.7, height: wall * 0.6), newPaint()..color = stone);
    }
  }
  for (var i = 1; i < pts.length - 1; i++) {
    if (pts[i].dy < pts[i - 1].dy && pts[i].dy < pts[i + 1].dy) {
      final r = Rect.fromCenter(center: pts[i] - Offset(0, tower * 0.35), width: tower, height: tower * 1.1);
      _box(c, r, look);
      c.drawRect(Rect.fromLTWH(r.left - 3, r.top - 6, r.width + 6, 8), newPaint()..color = stone);
      c.drawRect(Rect.fromCenter(center: r.center, width: tower * 0.22, height: tower * 0.3), newPaint()..color = look.sky);
    }
  }
}

void _greatWall(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (moon, r) = greatWallMoon(size);
  c.drawCircle(moon, r, newPaint()..color = skyCream.withValues(alpha: 0.3));
  _ridge(c, _faded(look, 0.45), size, _ridgeFar, crease, 7, 26); // (the far ridge, smaller and fainter: the wall dwindling away)
  _ridge(c, look, size, _ridgeNear, crease, 15, 60);
}

// --- India: the Taj Mahal, far off across its long pool ---

/// The pool's top edge (the reflection starts here), for a sky of [size].
double tajPool(Size size) => size.height * 0.74;

/// The Taj Mahal standing on [base] at [cx]: the platform, four slim towers, the square hall with its tall arch,
/// four small domes and the big onion dome.
void _taj(Canvas c, ArenaLook look, Paint crease, double cx, double base) {
  final marble = _pale(look, 0.2);
  final plinth = Rect.fromLTRB(cx - 330, base - 40, cx + 330, base);
  _box(c, plinth, look);
  // The towers at the platform's corners: thin, with a little cap.
  for (final dx in [-300.0, -230.0, 230.0, 300.0]) {
    final t = Rect.fromLTRB(cx + dx - 9, base - (dx.abs() > 260 ? 430 : 400), cx + dx + 9, base - 40);
    _box(c, t, look);
    for (var y = t.top + 70; y < t.bottom - 20; y += 110) {
      c.drawRect(Rect.fromCenter(center: Offset(t.center.dx, y), width: 30, height: 6), newPaint()..color = marble);
    }
    _two(c, [Offset(t.left - 6, t.top), Offset(t.center.dx, t.top - 34), Offset(t.center.dx, t.top)], [Offset(t.center.dx, t.top - 34), Offset(t.right + 6, t.top), Offset(t.center.dx, t.top)], look);
  }
  // The hall: a wide square block with chamfered corners and a tall pointed arch in the middle.
  final hall = Rect.fromLTRB(cx - 170, base - 260, cx + 170, base - 40);
  _box(c, hall, look);
  final arch = Path()
    ..moveTo(cx - 46, base - 40)
    ..lineTo(cx - 46, base - 160)
    ..quadraticBezierTo(cx - 46, base - 210, cx, base - 232)
    ..quadraticBezierTo(cx + 46, base - 210, cx + 46, base - 160)
    ..lineTo(cx + 46, base - 40)
    ..close();
  c.drawPath(arch, newPaint()..color = Color.lerp(look.sky, look.far2, 0.4)!);
  for (final dx in [-120.0, 120.0]) {
    c.drawRect(Rect.fromCenter(center: Offset(cx + dx, base - 150), width: 34, height: 70), newPaint()..color = Color.lerp(look.sky, look.far2, 0.5)!);
  }
  // The four small domes on little drums at the hall's corners.
  for (final dx in [-130.0, 130.0]) {
    final d = Rect.fromLTRB(cx + dx - 30, base - 300, cx + dx + 30, base - 260);
    _box(c, d, look);
    _two(c, _onion(cx + dx, d.top, 70, 60, left: true), _onion(cx + dx, d.top, 70, 60, left: false), look);
  }
  // The drum and the great onion dome with its spike.
  final drum = Rect.fromLTRB(cx - 90, base - 320, cx + 90, base - 260);
  _box(c, drum, look);
  _two(c, _onion(cx, drum.top, 230, 240, left: true), _onion(cx, drum.top, 230, 240, left: false), look);
  c.drawLine(Offset(cx, drum.top - 240), Offset(cx, drum.top - 290), crease..strokeWidth = 3);
  crease.strokeWidth = 1.5;
  c.drawLine(Offset(cx, drum.top), Offset(cx, drum.top - 240), crease);
}

/// Half an onion dome (the [left] or right half) [width] wide and [height] tall, sitting on [base] at [cx].
List<Offset> _onion(double cx, double base, double width, double height, {required bool left}) {
  final s = left ? -1.0 : 1.0, half = width / 2;
  final pts = <Offset>[Offset(cx, base)];
  for (var i = 0; i <= 10; i++) {
    final u = i / 10; // 0 at the base, 1 at the tip
    final bulge = u < 0.55 ? sin(u / 0.55 * pi / 2) * 1.08 : 1.08 * pow(1 - (u - 0.55) / 0.45, 1.4);
    pts.add(Offset(cx + s * half * (u < 0.1 ? 0.8 + u * 2 : bulge.toDouble()), base - u * height));
  }
  return pts;
}

void _tajMahal(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, pool = tajPool(size);
  final cx = w * 0.52;
  // Dark garden lines either side (cypress rows), then the tomb itself.
  for (var i = 0; i < 9; i++) {
    for (final side in [-1.0, 1.0]) {
      final x = cx + side * (380 + i * 60);
      _two(c, [Offset(x - 12, pool), Offset(x, pool - 70 - (i % 2) * 20), Offset(x, pool)], [Offset(x, pool - 70 - (i % 2) * 20), Offset(x + 12, pool), Offset(x, pool)], _faded(look, 0.2));
    }
  }
  _taj(c, look, crease, cx, pool);
  // The long pool with the tomb mirrored in it, faint.
  c.drawRect(Rect.fromLTRB(0, pool, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
  c.save();
  c.clipRect(Rect.fromLTRB(cx - 360, pool, cx + 360, h));
  c.translate(0, pool * 2);
  c.scale(1, -1);
  _taj(c, _faded(look, 0.65), newPaint()..color = const Color(0x00000000), cx, pool);
  c.restore();
}

// --- France: the Eiffel Tower at dusk (unlit), Paris rooftops in front ---

/// The tower's tip, for a sky of [size] (the birds circle under it).
Offset eiffelTop(Size size) => Offset(size.width * 0.56, size.height * 0.08);

void _eiffel(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, base = h * 0.8;
  final top = eiffelTop(size), cx = top.dx;
  final tall = base - top.dy;
  final p1 = base - tall * 0.3, p2 = base - tall * 0.58; // the first and second platforms
  // Half the outline (s: -1 left, 1 right): the thin top, the waist above the second platform, the flaring legs that
  // curve out to the ground, and the inside of the leg back up to the first platform.
  List<Offset> half(double s) {
    final pts = <Offset>[Offset(cx, top.dy), Offset(cx + s * 8, top.dy + tall * 0.1), Offset(cx + s * 22, p2 - 6), Offset(cx + s * 50, p2 + 6)];
    for (var i = 0; i <= 8; i++) {
      final u = i / 8; // from the second platform down to the ground: an outward curve
      pts.add(Offset(cx + s * (50 + 60 * u + 200 * u * u * u), p2 + 6 + (base - p2 - 6) * u));
    }
    pts.addAll([Offset(cx + s * 220, base), Offset(cx + s * 150, p1 + 40), Offset(cx + s * 90, p1 + 18), Offset(cx, p1 + 14)]);
    return pts;
  }

  _poly(c, half(-1), look.far);
  _poly(c, half(1), look.far2);
  // The big arch between the legs: sky through it.
  final arch = Path()
    ..moveTo(cx - 215, base)
    ..cubicTo(cx - 180, p1 + 80, cx - 90, p1 + 20, cx, p1 + 20)
    ..cubicTo(cx + 90, p1 + 20, cx + 180, p1 + 80, cx + 215, base)
    ..close();
  c.drawPath(arch, newPaint()..color = look.sky);
  // The two platforms: bands across, a little wider than the tower there.
  final band = newPaint()..color = Color.lerp(look.far2, look.sky, 0.25)!;
  c.drawRect(Rect.fromLTRB(cx - 150, p1 - 4, cx + 150, p1 + 16), band);
  c.drawRect(Rect.fromLTRB(cx - 64, p2 - 6, cx + 64, p2 + 8), band);
  // Crossed girders as creases: an X in each stretch, all the way up.
  double edge(double y) {
    if (y < p2) return 8 + (y - top.dy) / (p2 - top.dy) * 14;
    final u = (y - p2) / (base - p2);
    return 50 + 60 * u + 200 * u * u * u;
  }

  for (final s in [-1.0, 1.0]) {
    for (var y = top.dy + tall * 0.12; y < base - 30; y += tall * 0.07) {
      final y1 = y + tall * 0.07;
      final inner0 = y > p1 ? edge(y) * 0.72 : 0.0, inner1 = y1 > p1 ? edge(y1) * 0.72 : 0.0;
      c.drawLine(Offset(cx + s * inner0, y), Offset(cx + s * edge(y1), y1), crease);
      c.drawLine(Offset(cx + s * edge(y), y), Offset(cx + s * inner1, y1), crease);
    }
  }
  // Low Paris rooftops in front: slate mansard roofs with chimneys, the odd dim window.
  final roofs = Color.lerp(look.far2, look.sky, 0.15)!;
  final window = newPaint()..color = skyCream.withValues(alpha: 0.3);
  var x = -20.0;
  var k = 0;
  while (x < w) {
    final width = 120.0 + (k * 37) % 70, height = 60.0 + (k * 53) % 70;
    final r = Rect.fromLTRB(x, base + 40 - height, x + width, h);
    _poly(c, [Offset(r.left, r.bottom), Offset(r.left, r.top + 24), Offset(r.left + 16, r.top), Offset(r.right - 16, r.top), Offset(r.right, r.top + 24), Offset(r.right, r.bottom)], roofs);
    for (var j = 0; j < 2; j++) {
      c.drawRect(Rect.fromLTWH(r.left + 24 + j * (width - 60), r.top - 22, 12, 24), newPaint()..color = roofs);
    }
    if (k % 3 == 1) c.drawRect(Rect.fromLTWH(r.left + width * 0.4, r.top + 36, 8, 10), window);
    x += width - 6;
    k++;
  }
}

// --- Italy: the Colosseum, one side broken lower, umbrella pines ---

/// The arches with a dim light inside (the live effect flickers them), for a sky of [size].
List<Rect> colosseumLitArches(Size size) {
  final g = _colosseumGrid(size);
  return [for (final (col, row) in [(3, 1), (6, 2), (9, 1), (12, 3)]) g(col, row)];
}

/// The arch at column [col] (from the left), row [row] (from the bottom).
Rect Function(int, int) _colosseumGrid(Size size) {
  final w = size.width, h = size.height;
  final left = w * 0.18, base = h * 0.9, colW = (w * 0.66) / 15;
  return (col, row) => Rect.fromLTWH(left + col * colW + colW * 0.22, base - (row + 1) * 120 + 26, colW * 0.56, 76);
}

void _colosseum(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, base = h * 0.9;
  final left = w * 0.18, right = w * 0.84;
  // The far inner wall seen over the broken side.
  _poly(c, [Offset(left + 80, base), Offset(left + 80, base - 470), Offset(right - 40, base - 380), Offset(right - 40, base)], Color.lerp(look.far2, look.sky, 0.35)!);
  // The near wall: four tiers on the left, stepping down to two on the broken right.
  double topAt(double x) {
    final u = (x - left) / (right - left);
    return u < 0.55 ? base - 500 : u < 0.7 ? base - 500 + (u - 0.55) / 0.15 * 140 : u < 0.85 ? base - 360 + (u - 0.7) / 0.15 * 60 : base - 300;
  }

  final outline = <Offset>[Offset(left, base)];
  for (var x = left; x <= right + 1; x += (right - left) / 30) {
    final jag = x > left + (right - left) * 0.55 ? ((x ~/ 23) % 3 - 1) * 14.0 : 0.0;
    outline.add(Offset(x, topAt(x) + jag));
  }
  outline.add(Offset(right, base));
  final mid = (left + right) / 2;
  c.save();
  c.clipRect(Rect.fromLTRB(0, 0, mid, h));
  _poly(c, outline, look.far);
  c.restore();
  c.save();
  c.clipRect(Rect.fromLTRB(mid, 0, w, h));
  _poly(c, outline, look.far2);
  c.restore();
  // The rows of arches (dark), where the wall still stands that high; cornice creases between the tiers.
  final g = _colosseumGrid(size);
  final dark = newPaint()..color = Color.lerp(look.sky, look.far2, 0.25)!;
  for (var row = 0; row < 4; row++) {
    for (var col = 0; col < 15; col++) {
      final r = g(col, row);
      if (r.top < topAt(r.center.dx) + 20) continue;
      c.drawRRect(RRect.fromRectAndCorners(r, topLeft: Radius.circular(r.width / 2), topRight: Radius.circular(r.width / 2)), dark);
    }
    final y = base - (row + 1) * 120 + 14;
    c.drawLine(Offset(left, y), Offset(right, y), crease);
  }
  // Umbrella pines at the sides: a thin leaning trunk and a flat, wide crown.
  for (final (x, lean, size) in [(w * 0.07, 30.0, 1.0), (w * 0.93, -40.0, 1.1), (w * 0.13, 10.0, 0.75)]) {
    final top = Offset(x + lean, base - 330 * size);
    c.drawLine(Offset(x, h), top, newPaint()
      ..color = look.far2
      ..strokeWidth = 8 * size
      ..strokeCap = StrokeCap.round);
    _two(c, [top + Offset(-130 * size, 30 * size), top + Offset(-80 * size, -20 * size), top + Offset(0, -34 * size), top + Offset(0, 24 * size)],
        [top + Offset(0, -34 * size), top + Offset(90 * size, -16 * size), top + Offset(140 * size, 34 * size), top + Offset(0, 24 * size)], look);
  }
}

// --- The USA: the Statue of Liberty in the harbour, towers far behind ---

/// The harbour's water line, for a sky of [size] (the ferries glide along it).
double libertyWater(Size size) => size.height * 0.83;

void _liberty(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, water = libertyWater(size);
  // The city far behind: blocky towers, faint, with a few dim windows.
  final city = Color.lerp(look.sky, look.far, 0.45)!;
  final window = newPaint()..color = skyCream.withValues(alpha: 0.25);
  final rnd = Random(5);
  for (var x = 0.0; x < w; x += 46 + rnd.nextDouble() * 30) {
    if ((x - w * 0.62).abs() < 160) continue; // (behind the statue: left clear)
    final tall = 90 + rnd.nextDouble() * 220;
    c.drawRect(Rect.fromLTRB(x, water - tall, x + 36 + rnd.nextDouble() * 18, water), newPaint()..color = city);
    if (rnd.nextDouble() < 0.5) c.drawRect(Rect.fromLTWH(x + 10, water - tall + 20, 4, 6), window);
  }
  // The star-shaped fort (its points seen side-on: a low jagged base), the tapering pedestal, then the statue.
  final cx = w * 0.62;
  _poly(c, [Offset(cx - 200, water), ...[for (var i = 0; i < 11; i++) Offset(cx - 190 + i * 38, water - (i.isEven ? 44 : 30))], Offset(cx + 200, water)], look.far2);
  final ped = [Offset(cx - 70, water - 40), Offset(cx - 52, water - 190), Offset(cx + 52, water - 190), Offset(cx + 70, water - 40)];
  _two(c, [ped[0], ped[1], Offset(cx, ped[1].dy), Offset(cx, ped[0].dy)], [Offset(cx, ped[1].dy), ped[2], ped[3], Offset(cx, ped[0].dy)], look);
  c.drawLine(Offset(cx - 60, water - 120), Offset(cx + 60, water - 120), crease);
  // The robed figure: a long, slightly flaring robe, the left arm holding the tablet, the right arm raised with the torch.
  final foot = water - 190, head = foot - 300;
  _two(c, [Offset(cx - 58, foot), Offset(cx - 40, foot - 200), Offset(cx - 30, head + 40), Offset(cx, head + 30), Offset(cx, foot)],
      [Offset(cx, head + 30), Offset(cx + 34, head + 46), Offset(cx + 44, foot - 180), Offset(cx + 60, foot), Offset(cx, foot)], look);
  for (var i = 0; i < 4; i++) {
    c.drawLine(Offset(cx - 30 + i * 18, head + 80), Offset(cx - 44 + i * 26, foot), crease); // (the robe's folds)
  }
  _poly(c, [Offset(cx - 52, head + 120), Offset(cx - 22, head + 112), Offset(cx - 18, head + 190), Offset(cx - 50, head + 196)], look.far2); // the tablet
  _poly(c, [Offset(cx + 18, head + 50), Offset(cx + 34, head + 44), Offset(cx + 38, head - 130), Offset(cx + 24, head - 128)], look.far); // the raised arm
  final torch = Offset(cx + 31, head - 150);
  _poly(c, [torch + const Offset(-14, 0), torch + const Offset(14, 0), torch + const Offset(6, 22), torch + const Offset(-6, 22)], look.far2);
  c.drawCircle(torch - const Offset(0, 10), 16, newPaint()..color = skyCream.withValues(alpha: 0.35)); // (a soft cream glow, no flame)
  // The head and the crown's seven spikes.
  c.drawCircle(Offset(cx, head + 10), 24, newPaint()..color = look.far);
  for (var i = 0; i < 7; i++) {
    final a = -pi + pi * (i + 0.5) / 7;
    final at = Offset(cx, head + 6) + Offset(cos(a), sin(a)) * 22;
    final tip = Offset(cx, head + 6) + Offset(cos(a), sin(a)) * 50;
    _poly(c, [at + Offset(-sin(a) * 5, cos(a) * 5), tip, at - Offset(-sin(a) * 5, cos(a) * 5)], look.far);
  }
  // The dark harbour water.
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
}

// --- The live effects ---

void _paintLife2(Canvas c, ArenaLook look, String themeId, Size size, double t) {
  final w = size.width, h = size.height;
  switch (themeId) {
    case 'china': // mist drifting between the ridges
      _life.color = Color.lerp(look.far2, look.light, 0.3)!.withValues(alpha: 0.1);
      for (var i = 0; i < 3; i++) {
        final y = h * (0.5 + i * 0.12), length = w * (0.5 + i * 0.12), thick = 18.0 + i * 6;
        final x = ((t * (7 + i * 3) + i * w * 0.41) % (w + length)) - length;
        _shape
          ..reset()
          ..moveTo(x, y);
        for (var k = 1; k <= 12; k++) {
          final u = k / 12;
          _shape.lineTo(x + u * length, y - thick * sin(pi * u) * (0.6 + 0.4 * sin(u * 9 + i * 3)));
        }
        for (var k = 11; k >= 1; k--) {
          final u = k / 12;
          _shape.lineTo(x + u * length, y + thick * 0.35 * sin(pi * u));
        }
        _shape.close();
        c.drawPath(_shape, _life);
      }
    case 'india': // the reflection ripples: thin lines shifting across the pool
      final pool = tajPool(size);
      _life
        ..color = skyCream.withValues(alpha: 0.12)
        ..strokeWidth = 1.5;
      for (var i = 0; i < 8; i++) {
        final y = pool + 18 + i * 20.0;
        final x = w * 0.52 + sin(t * 0.8 + i * 1.7) * 160;
        final half = 60.0 + (i % 3) * 40;
        c.drawLine(Offset(x - half, y), Offset(x + half, y), _life);
      }
    case 'france': // a few folded birds circling the top
      final top = eiffelTop(size);
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!;
      for (var i = 0; i < 5; i++) {
        final a = t * (0.5 + i * 0.07) + i * 1.3;
        final r = 70.0 + i * 22;
        final p = top + Offset(cos(a) * r, 110 + sin(a) * r * 0.35);
        final flap = sin(t * 8 + i) * 5;
        _shape
          ..reset()
          ..moveTo(p.dx - 10, p.dy - 3 - flap)
          ..lineTo(p.dx, p.dy + 2)
          ..lineTo(p.dx + 10, p.dy - 3 - flap)
          ..lineTo(p.dx, p.dy - 1)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'italy': // a dim light flickering in a few arches
      final arches = colosseumLitArches(size);
      for (var i = 0; i < arches.length; i++) {
        final flicker = 0.18 + 0.14 * (0.5 + 0.5 * sin(t * (5.3 + i * 1.9) + i * 2)) * (0.6 + 0.4 * sin(t * 13.7 + i));
        _life.color = skyCream.withValues(alpha: flicker);
        final r = arches[i];
        c.drawRRect(RRect.fromRectAndCorners(r.deflate(4), topLeft: Radius.circular(r.width / 2), topRight: Radius.circular(r.width / 2)), _life);
      }
    case 'us': // ferry lights gliding along the water line
      final water = libertyWater(size);
      for (var i = 0; i < 4; i++) {
        final speed = 18.0 + i * 7;
        final x = (i.isEven ? 1 : -1) * t * speed + i * w * 0.27;
        final px = ((x % (w + 120)) + w + 120) % (w + 120) - 60;
        _life.color = skyCream.withValues(alpha: 0.45);
        c.drawRect(Rect.fromLTWH(px, water + 8 + i * 9, 5, 3), _life);
        _life.color = skyCream.withValues(alpha: 0.25);
        c.drawRect(Rect.fromLTWH(px + 9, water + 8 + i * 9, 3, 3), _life);
      }
    default:
      _paintLife3(c, look, themeId, size, t);
  }
}
