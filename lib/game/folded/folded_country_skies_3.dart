part of 'folded_country_skies.dart';

// Task 11.3: five more country skies: Australia (Sydney Harbour Bridge), Greece (the Parthenon on its hill), Mexico
// (Chichén Itzá), Peru (Machu Picchu) and Russia (St Basil's Cathedral, far off: a church).

bool _paintSky3(Canvas c, ArenaLook look, String themeId, Size size, Paint crease) {
  switch (themeId) {
    case 'australia':
      _harbourBridge(c, look, size, crease);
    case 'greece':
      _parthenon(c, look, size, crease);
    case 'mexico':
      _chichenItza(c, look, size, crease);
    case 'peru':
      _machuPicchu(c, look, size, crease);
    case 'russia':
      _stBasil(c, look, size, crease);
    default:
      return _paintSky4(c, look, themeId, size, crease); // (Task 11.4)
  }
  return true;
}

/// A tone [k] of the way from the shaded far colour to [hue]: a dull hint of a colour, still dark.
Color _tint(ArenaLook look, Color hue, double k) => Color.lerp(look.far2, hue, k)!;

// --- Australia: Sydney Harbour Bridge (one huge steel arch, the road hanging under it) ---

void _harbourBridge(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final deck = h * 0.6, water = h * 0.7;
  final left = w * 0.14, right = w * 0.86, mid = (left + right) / 2;
  Offset arc(double u, double rise) => Offset(left + (right - left) * u, deck - rise * sin(pi * u));
  // The arch: an upper and a lower chord, the steel between them in two facets, trusses as creases.
  final upper = [for (var i = 0; i <= 24; i++) arc(i / 24, 470)];
  final lower = [for (var i = 24; i >= 0; i--) arc(i / 24, 380)];
  c.save();
  c.clipRect(Rect.fromLTRB(0, 0, mid, h));
  _poly(c, [...upper, ...lower], look.far);
  c.restore();
  c.save();
  c.clipRect(Rect.fromLTRB(mid, 0, w, h));
  _poly(c, [...upper, ...lower], look.far2);
  c.restore();
  for (var i = 0; i < 24; i++) {
    final a = arc(i / 24, i.isEven ? 470 : 380), b = arc((i + 1) / 24, i.isEven ? 380 : 470);
    c.drawLine(a, b, crease);
  }
  // The hangers and the flat road, right across.
  for (var i = 3; i < 22; i++) {
    final top = arc(i / 24, 380);
    if (top.dy > deck - 10) continue;
    c.drawLine(top, Offset(top.dx, deck), crease);
  }
  _box(c, Rect.fromLTRB(0, deck, w, deck + 22), look);
  // The two pairs of stone towers at the ends.
  for (final x in [left - 60, left + 20, right - 20, right + 60]) {
    final r = Rect.fromLTRB(x - 34, deck - 230, x + 34, water);
    _box(c, r, _faded(look, -0.15));
    c.drawLine(Offset(r.left, r.top + 40), Offset(r.right, r.top + 40), crease);
    c.drawRect(Rect.fromCenter(center: Offset(x, r.top + 100), width: 20, height: 46), newPaint()..color = look.sky);
  }
  // The dark teal harbour with two small ferries.
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  for (final (x, s) in [(w * 0.3, 1.0), (w * 0.72, 0.8)]) {
    _two(c, [Offset(x - 50 * s, water + 10), Offset(x - 40 * s, water + 24), Offset(x, water + 24), Offset(x, water + 10)],
        [Offset(x, water + 10), Offset(x, water + 24), Offset(x + 40 * s, water + 24), Offset(x + 50 * s, water + 10)], look);
    c.drawRect(Rect.fromLTWH(x - 20 * s, water - 4, 40 * s, 14), newPaint()..color = look.far2);
    c.drawRect(Rect.fromLTWH(x - 12 * s, water + 1, 5, 4), newPaint()..color = skyCream.withValues(alpha: 0.4));
  }
}

// --- Greece: the Parthenon on its steep rocky hill ---

void _parthenon(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final top = h * 0.5, cx = w * 0.5;
  // The hill: steep sides, a flat top.
  _two(c, [Offset(w * 0.02, h), Offset(w * 0.12, h * 0.78), Offset(w * 0.22, h * 0.62), Offset(cx - 330, top + 10), Offset(cx, top), Offset(cx, h)],
      [Offset(cx, top), Offset(cx + 330, top + 6), Offset(w * 0.78, h * 0.6), Offset(w * 0.88, h * 0.76), Offset(w * 0.98, h), Offset(cx, h)], look);
  c.drawLine(Offset(w * 0.22, h * 0.62), Offset(w * 0.3, h), crease);
  c.drawLine(Offset(w * 0.78, h * 0.6), Offset(w * 0.7, h), crease);
  // The temple: three steps, a row of thick columns, the beam across, and the triangular roof with a piece broken off.
  final marble = _pale(look, 0.22), shade = _pale(look, 0.1);
  for (var i = 0; i < 3; i++) {
    c.drawRect(Rect.fromLTRB(cx - 300 + i * 10, top - 14 - i * 12, cx + 300 - i * 10, top - i * 12), newPaint()..color = i.isEven ? marble : shade);
  }
  final base = top - 36, colTop = base - 190;
  for (var i = 0; i < 9; i++) {
    final x = cx - 262 + i * 65.5;
    if (i == 6) continue; // (a column missing)
    final r = Rect.fromLTRB(x - 15, colTop, x + 15, base);
    c.drawRect(r, newPaint()..color = i < 4 ? marble : shade);
    c.drawLine(Offset(x, colTop), Offset(x, base), crease);
  }
  c.drawRect(Rect.fromLTRB(cx - 290, colTop - 40, cx + 290, colTop), newPaint()..color = shade);
  c.drawLine(Offset(cx - 290, colTop - 20), Offset(cx + 290, colTop - 20), crease);
  _two(c, [Offset(cx - 300, colTop - 40), Offset(cx - 60, colTop - 116), Offset(cx - 60, colTop - 40)], [Offset(cx + 60, colTop - 118), Offset(cx + 110, colTop - 100), Offset(cx + 150, colTop - 74), Offset(cx + 300, colTop - 40), Offset(cx + 60, colTop - 40)], look);
  // Dark olive trees on the slopes: round, lumpy crowns.
  for (final (x, y, r) in [(w * 0.1, h * 0.86, 46.0), (w * 0.17, h * 0.8, 34.0), (w * 0.86, h * 0.84, 44.0), (w * 0.93, h * 0.9, 38.0), (w * 0.26, h * 0.9, 40.0)]) {
    c.drawLine(Offset(x, y + r), Offset(x, y + r * 1.8), newPaint()
      ..color = look.far2
      ..strokeWidth = 6);
    _two(c, [for (var i = 0; i <= 6; i++) Offset(x - r * cos(pi * i / 12) * 1.2, y + r * 0.6 - r * sin(pi * i / 12) * (0.8 + (i % 2) * 0.2)), Offset(x, y + r * 0.6)],
        [for (var i = 6; i <= 12; i++) Offset(x - r * cos(pi * i / 12) * 1.2, y + r * 0.6 - r * sin(pi * i / 12) * (0.8 + (i % 2) * 0.2)), Offset(x, y + r * 0.6)], _faded(look, -0.1));
  }
}

/// Where the twinkling stars are (sky coordinates), for a sky of [size]: Greece's (and Iran's) wide starry sky.
List<Offset> _starSpots(Size size, int count, double maxY) {
  final r = Random(17);
  return [for (var i = 0; i < count; i++) Offset(size.width * (0.04 + 0.92 * r.nextDouble()), size.height * (0.03 + maxY * r.nextDouble()))];
}

// --- Mexico: Chichén Itzá (El Castillo), dark jungle round it ---

void _chichenItza(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final base = h * 0.8, cx = w * 0.5;
  // Nine terraces, each a little narrower, lit on the left; the wide staircase up the middle.
  for (var i = 0; i < 9; i++) {
    final half = 380 - i * 34.0, y = base - i * 46;
    final r = Rect.fromLTRB(cx - half, y - 46, cx + half, y);
    _two(c, [Offset(r.left, r.bottom), Offset(r.left + 10, r.top), Offset(cx, r.top), Offset(cx, r.bottom)], [Offset(cx, r.top), Offset(r.right - 10, r.top), Offset(r.right, r.bottom), Offset(cx, r.bottom)], look);
    c.drawLine(Offset(r.left + 10, r.top), Offset(r.right - 10, r.top), crease);
  }
  final stairTop = base - 9 * 46;
  _poly(c, [Offset(cx - 70, base), Offset(cx - 50, stairTop), Offset(cx + 50, stairTop), Offset(cx + 70, base)], _pale(look, 0.12));
  for (var y = stairTop + 14; y < base; y += 14) {
    final half = 50 + (y - stairTop) / (base - stairTop) * 20;
    c.drawLine(Offset(cx - half, y), Offset(cx + half, y), crease);
  }
  // The temple on top with its doorway.
  final t = Rect.fromLTRB(cx - 80, stairTop - 90, cx + 80, stairTop);
  _box(c, t, look);
  c.drawRect(Rect.fromLTRB(cx - 90, t.top - 14, cx + 90, t.top), newPaint()..color = look.far2);
  c.drawRect(Rect.fromLTRB(cx - 22, t.top + 26, cx + 22, t.bottom), newPaint()..color = look.sky);
  // The stone snake heads at the foot of the stairs.
  for (final s in [-1.0, 1.0]) {
    final x = cx + s * 86;
    _poly(c, [Offset(x - 22, base), Offset(x - 18, base - 30), Offset(x + 18, base - 34), Offset(x + 28 * s, base - 10), Offset(x + 22, base)], _pale(look, 0.08));
    c.drawCircle(Offset(x + 6 * s, base - 22), 3, newPaint()..color = look.sky);
  }
  // Dark jungle canopy along the bottom, in front of everything.
  final jungle = Color.lerp(look.sky, look.far2, 0.55)!;
  final path = Path()..moveTo(0, h);
  for (var x = 0.0; x <= w + 60; x += 60) {
    final y = base - 20 + sin(x * 0.03) * 16 + ((x / 60) % 3) * 10;
    path.quadraticBezierTo(x - 30, y - 40, x, y);
  }
  path
    ..lineTo(w, h)
    ..close();
  c.drawPath(path, newPaint()..color = jungle);
}

// --- Peru: Machu Picchu's terraces and roofless houses on a green ridge, the steep peak behind ---

void _machuPicchu(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  // The steep pointed peak (Huayna Picchu) right behind.
  final peak = Offset(w * 0.64, h * 0.18);
  _two(c, [Offset(w * 0.46, h * 0.8), Offset(w * 0.55, h * 0.46), Offset(w * 0.6, h * 0.27), peak, Offset(peak.dx, h * 0.8)],
      [peak, Offset(w * 0.68, h * 0.25), Offset(w * 0.74, h * 0.44), Offset(w * 0.86, h * 0.8), Offset(peak.dx, h * 0.8)], look);
  c.drawLine(peak, Offset(w * 0.62, h * 0.6), crease);
  // The ridge the town sits on: a long saddle across the front.
  final ridge = [Offset(0, h * 0.62), Offset(w * 0.18, h * 0.54), Offset(w * 0.42, h * 0.56), Offset(w * 0.6, h * 0.62), Offset(w, h * 0.66)];
  _poly(c, [Offset(0, h), ...ridge, Offset(w, h)], _faded(look, -0.12).far2);
  // Terraces stepping down the ridge's slopes: stacked bands with lit lips.
  final lip = _pale(look, 0.12);
  for (var i = 0; i < 7; i++) {
    final y = h * 0.6 + i * 22;
    final x0 = w * 0.04 + i * 26, x1 = w * 0.42 - i * 8;
    c.drawRect(Rect.fromLTRB(x0, y, x1, y + 5), newPaint()..color = lip);
    c.drawLine(Offset(x0, y + 5), Offset(x1, y + 5), crease);
  }
  // Roofless stone houses on the saddle: walls with pointed gable ends, no roofs.
  for (var i = 0; i < 6; i++) {
    final x = w * 0.18 + i * 58, y = h * 0.55 - (i % 2) * 6;
    // (A house seen end-on: the stone wall with its steep pointed gable, the roof long gone so the sky shows through
    // the top; a dark doorway.)
    final r = Rect.fromLTWH(x, y - 34, 46, 34);
    _poly(c, [Offset(r.left, r.bottom), Offset(r.left, r.top), Offset(r.center.dx, r.top - 26), Offset(r.right, r.top), Offset(r.right, r.bottom)], _pale(look, 0.1));
    _poly(c, [Offset(r.center.dx - 7, r.top - 4), Offset(r.center.dx, r.top - 14), Offset(r.center.dx + 7, r.top - 4)], look.sky);
    c.drawRect(Rect.fromLTWH(r.center.dx - 6, r.top + 12, 12, 22), newPaint()..color = look.sky);
  }
  // The cloud layer far below: soft pale bands.
  for (var i = 0; i < 3; i++) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * (0.05 + i * 0.3), h * (0.76 + i * 0.03), w * 0.4, 22), const Radius.circular(11)),
        newPaint()..color = skyCream.withValues(alpha: 0.07));
  }
}

// --- Russia: St Basil's Cathedral, a cluster of patterned onion domes (far off: a church) ---

void _stBasil(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, base = h * 0.8, cx = w * 0.55;
  const plum = Color(0xFF9A6A86), moss = Color(0xFF7C9A6A), mustard = Color(0xFFA89660); // (dull: mixed well into the dark)
  // The long low base wall with arches.
  final wall = Rect.fromLTRB(cx - 360, base - 120, cx + 360, base);
  _box(c, wall, look);
  for (var x = wall.left + 30; x < wall.right - 20; x += 60) {
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x, base - 80, 26, 50), topLeft: const Radius.circular(13), topRight: const Radius.circular(13)),
        newPaint()..color = Color.lerp(look.sky, look.far2, 0.4)!);
  }
  // The central tent spire: a tall drum, a tall cone, a small dome on top.
  final drum = Rect.fromLTRB(cx - 50, base - 330, cx + 50, base - 120);
  _box(c, drum, look);
  _two(c, [Offset(cx - 56, drum.top), Offset(cx, drum.top - 260), Offset(cx, drum.top)], [Offset(cx, drum.top - 260), Offset(cx + 56, drum.top), Offset(cx, drum.top)], look);
  for (var i = 1; i < 6; i++) {
    final y = drum.top - i * 44, half = 56 * (1 - i * 44 / 260);
    c.drawLine(Offset(cx - half, y), Offset(cx + half, y), crease);
  }
  _two(c, _onion(cx, drum.top - 250, 40, 50, left: true), _onion(cx, drum.top - 250, 40, 50, left: false), look);
  // The patterned onion domes around it, at different heights.
  for (final (dx, towerTop, width, hue, pattern) in [
    (-250.0, base - 250, 110.0, moss, 0),
    (-130.0, base - 330, 130.0, plum, 1),
    (130.0, base - 320, 126.0, mustard, 2),
    (250.0, base - 240, 104.0, plum, 1),
    (-30.0, base - 200, 80.0, moss, 2),
  ]) {
    final x = cx + dx;
    final tower = Rect.fromLTRB(x - width * 0.32, towerTop, x + width * 0.32, base - 110);
    _box(c, tower, look);
    final domeL = _onion(x, towerTop, width, width * 1.05, left: true), domeR = _onion(x, towerTop, width, width * 1.05, left: false);
    final colour = _tint(look, hue, 0.38), shaded = _tint(look, hue, 0.24);
    _poly(c, domeL, colour);
    _poly(c, domeR, shaded);
    // The pattern: twisting stripes (0, 1) or zigzags (2) across the dome, as creases.
    final clip = Path()..addPolygon([...domeL, ...domeR.reversed], true);
    c.save();
    c.clipPath(clip);
    final stripe = newPaint()
      ..color = look.far2
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    for (var k = -4; k <= 4; k++) {
      if (pattern == 2) {
        final y = towerTop - width * 0.15 - (k + 4) * width * 0.12;
        final zig = Path()..moveTo(x - width, y);
        for (var j = 0; j < 8; j++) {
          zig.lineTo(x - width + (j + 0.5) * width / 4, y + (j.isEven ? -8 : 8));
        }
        c.drawPath(zig, stripe);
      } else {
        final s = pattern == 0 ? 1.0 : -1.0;
        c.drawLine(Offset(x + k * width * 0.2 - s * width * 0.5, towerTop), Offset(x + k * width * 0.2 + s * width * 0.5, towerTop - width * 1.1), stripe);
      }
    }
    c.restore();
    c.drawLine(Offset(x, towerTop - width * 1.05), Offset(x, towerTop - width * 1.05 - 26), crease);
  }
  // Snow on the ground in front.
  c.drawRect(Rect.fromLTRB(0, base, w, h), newPaint()..color = _pale(look, 0.06));
}

// --- The live effects ---

void _paintLife3(Canvas c, ArenaLook look, String themeId, Size size, double t) {
  final w = size.width, h = size.height;
  switch (themeId) {
    case 'australia': // folded fruit bats flapping across the sky
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!;
      for (var i = 0; i < 4; i++) {
        final x = ((t * (40 + i * 9) + i * w / 4) % (w + 80)) - 40;
        final y = h * (0.12 + i * 0.07) + sin(t * 1.3 + i * 2) * 20;
        final flap = sin(t * 7 + i * 1.7) * 9, s = 1.2 + (i % 2) * 0.3;
        _shape
          ..reset()
          ..moveTo(x, y)
          ..lineTo(x - 8 * s, y - 5 * s - flap)
          ..lineTo(x - 18 * s, y - flap * 1.2)
          ..lineTo(x - 10 * s, y + 3 * s)
          ..lineTo(x, y + 6 * s)
          ..lineTo(x + 10 * s, y + 3 * s)
          ..lineTo(x + 18 * s, y - flap * 1.2)
          ..lineTo(x + 8 * s, y - 5 * s - flap)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'greece': // the stars twinkle gently
      final stars = _starSpots(size, 11, 0.34);
      for (var i = 0; i < stars.length; i++) {
        final glow = 0.25 + 0.25 * (0.5 + 0.5 * sin(t * (1.1 + i * 0.23) + i * 2.1));
        _life.color = skyCream.withValues(alpha: glow);
        final p = stars[i], r = 3.0 + (i % 3) * 1.5;
        _shape
          ..reset()
          ..moveTo(p.dx, p.dy - r * 2)
          ..lineTo(p.dx + r * 0.5, p.dy - r * 0.5)
          ..lineTo(p.dx + r * 2, p.dy)
          ..lineTo(p.dx + r * 0.5, p.dy + r * 0.5)
          ..lineTo(p.dx, p.dy + r * 2)
          ..lineTo(p.dx - r * 0.5, p.dy + r * 0.5)
          ..lineTo(p.dx - r * 2, p.dy)
          ..lineTo(p.dx - r * 0.5, p.dy - r * 0.5)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'mexico': // fireflies drifting at the jungle's edge
      for (var i = 0; i < 10; i++) {
        final x = w * ((i * 0.137 + 0.05) % 1) + sin(t * 0.6 + i * 1.9) * 40;
        final y = h * 0.74 + cos(t * 0.8 + i * 1.3) * 26 + (i % 3) * 12;
        _life.color = skyCream.withValues(alpha: 0.2 + 0.35 * (0.5 + 0.5 * sin(t * 2.5 + i * 3)));
        c.drawCircle(Offset(x, y), 2.5, _life);
      }
    case 'peru': // a folded condor gliding slowly across, and the cloud layer drifting
      _life.color = skyCream.withValues(alpha: 0.07);
      for (var i = 0; i < 2; i++) {
        final x = ((t * (10 + i * 5) + i * w * 0.5) % (w + 600)) - 600;
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, h * (0.72 + i * 0.05), 560, 20), const Radius.circular(10)), _life);
      }
      final cx = ((t * 22) % (w + 300)) - 150, cy = h * 0.2 + sin(t * 0.4) * 30;
      final tilt = sin(t * 0.5) * 6;
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.4)!;
      _shape
        ..reset()
        ..moveTo(cx - 60, cy - 4 + tilt)
        ..lineTo(cx - 24, cy - 8)
        ..lineTo(cx, cy - 3)
        ..lineTo(cx + 24, cy - 8)
        ..lineTo(cx + 60, cy - 4 - tilt)
        ..lineTo(cx + 22, cy + 2)
        ..lineTo(cx + 8, cy + 8)
        ..lineTo(cx - 8, cy + 8)
        ..lineTo(cx - 22, cy + 2)
        ..close();
      c.drawPath(_shape, _life);
    case 'russia': // slow falling snow (12 flakes)
      _life.color = skyCream.withValues(alpha: 0.4);
      for (var i = 0; i < 12; i++) {
        final y = (t * (18 + (i % 4) * 5) + i * h / 12) % (h * 0.85);
        final x = w * ((i * 0.618 + 0.03) % 1) + sin(t * 0.9 + i) * 24;
        c.drawCircle(Offset(x, y), 2 + (i % 3) * 0.8, _life);
      }
    default:
      _paintLife4(c, look, themeId, size, t);
  }
}
