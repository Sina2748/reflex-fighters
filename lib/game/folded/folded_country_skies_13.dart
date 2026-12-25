part of 'folded_country_skies.dart';

// Task 13.3: the rock pillars of Meteora (the monasteries far off, roofs kept dull), the palace of Knossos, the white
// terraces of Pamukkale, the Library of Celsus at Ephesus, and Neuschwanstein Castle.

/// Task 13.3's backdrop ids.
const backdrops13c = {'pillarsofthesky', 'labyrinth', 'cottonterraces', 'lostlibrary', 'fairytalecrag'};

bool _paintSky13(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'pillarsofthesky':
      _pillarsOfTheSky(c, look, size, crease);
    case 'labyrinth':
      _labyrinth(c, look, size, crease);
    case 'cottonterraces':
      _cottonTerraces(c, look, size, crease);
    case 'lostlibrary':
      _lostLibrary(c, look, size, crease);
    case 'fairytalecrag':
      _fairytaleCrag(c, look, size, crease);
    default:
      return _paintSky14(c, look, id, size, crease);
  }
  return true;
}

// --- Pillars of the Sky: tall smooth rounded rock pillars, small buildings with dull roofs right on top ---

/// The rock pillars: (middle x, top y, half width), for a sky of [size].
List<(double, double, double)> meteoraRocks(Size size) {
  final w = size.width, h = size.height;
  return [(w * 0.30, h * 0.36, w * 0.05), (w * 0.44, h * 0.28, w * 0.06), (w * 0.60, h * 0.40, w * 0.055), (w * 0.72, h * 0.32, w * 0.045)];
}

void _pillarsOfTheSky(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final rock = _hued(look, const Color(0xFF8A7E6C), const Color(0xFF6A6052), 0.26), roof = _tint(look, const Color(0xFF7A5A50), 0.24), wall = _pale(look, 0.2);
  for (final (x, top, half) in meteoraRocks(size)) {
    // A smooth, rounded pillar: wide at the bottom, a rounded cap.
    _two(c, [Offset(x - half * 1.3, h), Offset(x - half * 1.05, top + (h - top) * 0.45), Offset(x - half * 0.8, top + 24), Offset(x, top), Offset(x, h)],
        [Offset(x, top), Offset(x + half * 0.8, top + 20), Offset(x + half * 1.0, top + (h - top) * 0.4), Offset(x + half * 1.25, h), Offset(x, h)], rock);
    for (var k = 1; k < 4; k++) {
      c.drawLine(Offset(x - half * 0.9, top + (h - top) * k / 4), Offset(x + half * 0.2, top + (h - top) * k / 4 + 30), crease); // (the long weather streaks)
    }
    // A small building with a dull red roof on top.
    final b = Rect.fromLTRB(x - half * 0.55, top - 30, x + half * 0.45, top + 6);
    _poly(c, [b.topLeft, b.topRight, b.bottomRight, b.bottomLeft], wall);
    _poly(c, [Offset(b.left - 6, b.top), Offset(b.center.dx, b.top - 18), Offset(b.right + 6, b.top)], roof);
  }
  c.drawRect(Rect.fromLTRB(0, h * 0.84, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.2)!);
}

// --- The Labyrinth: the broken palace of Knossos: stacked rooms on many levels, dark columns thicker at the top, horns ---

/// The palace's top floor and its back wall (where the bull's shadow slides), for a sky of [size].
double palaceTop(Size size) => size.height * 0.40;

void _labyrinth(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, top = palaceTop(size);
  final stone = _hued(look, const Color(0xFF9A8A70), const Color(0xFF7A6C58), 0.24), column = Color.lerp(look.far2, const Color(0xFF3A2A28), 0.35)!;
  // Three stacked levels of rooms, each set back a little, broken at the right end.
  for (final (k, left, right) in [(0, 0.2, 0.84), (1, 0.26, 0.74), (2, 0.34, 0.62)]) {
    final y1 = h * 0.82 - k * (h * 0.82 - top) / 3, y0 = y1 - (h * 0.82 - top) / 3;
    _box(c, Rect.fromLTRB(w * left, y0, w * right, y1), _faded(stone, 0.08 * k));
    // Short dark columns, thicker at the top, in the open rooms.
    for (var i = 0; i < 5; i++) {
      final x = w * left + (w * (right - left)) * (i + 0.5) / 5, ct = y0 + 18, cb = y1 - 6;
      _poly(c, [Offset(x - 12, ct), Offset(x + 12, ct), Offset(x + 8, cb), Offset(x - 8, cb)], column);
      c.drawRect(Rect.fromLTRB(x - 16, ct - 6, x + 16, ct), newPaint()..color = column); // (the round top block)
    }
  }
  // Wide steps up the front, and the stone bull's horns on the roof.
  for (var i = 0; i < 5; i++) {
    c.drawRect(Rect.fromLTRB(w * (0.08 + i * 0.02), h * 0.82 - i * 14, w * 0.22, h * 0.82 - i * 14 + 14), newPaint()..color = i.isEven ? stone.far : stone.far2);
  }
  final hx = w * 0.48, hy = top;
  _two(c, [Offset(hx - 70, hy), Offset(hx - 80, hy - 60), Offset(hx - 50, hy - 20), Offset(hx - 20, hy)], [Offset(hx + 20, hy), Offset(hx + 50, hy - 20), Offset(hx + 80, hy - 60), Offset(hx + 70, hy)], stone);
  c.drawRect(Rect.fromLTRB(hx - 70, hy - 4, hx + 70, hy + 8), newPaint()..color = stone.far2);
  c.drawRect(Rect.fromLTRB(0, h * 0.82, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.22)!);
}

// --- Cotton Terraces: a white hillside of half-moon pools like stacked shells, water spilling down, stone drips ---

/// The pools' rims: (middle x, rim y, half width), for a sky of [size].
List<(double, double, double)> poolRims(Size size) {
  final w = size.width, h = size.height;
  return [
    for (var row = 0; row < 5; row++)
      for (var i = 0; i < 5 - row ~/ 2; i++) (w * (0.22 + row * 0.03 + i * (0.56 - row * 0.06) / (4 - row ~/ 2).clamp(1, 4)), h * (0.42 + row * 0.08), w * 0.05),
  ];
}

void _cottonTerraces(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final white = ArenaLook(sky: look.sky, far: _pale(look, 0.22), far2: _pale(look, 0.14), light: look.light, mid: look.mid, dark: look.dark);
  final water = Color.lerp(look.sky, const Color(0xFF3E6A72), 0.35)!;
  // The white hillside.
  _two(c, [Offset(w * 0.08, h), Offset(w * 0.3, h * 0.36), Offset(w * 0.5, h * 0.32), Offset(w * 0.5, h)], [Offset(w * 0.5, h * 0.32), Offset(w * 0.72, h * 0.37), Offset(w * 0.92, h), Offset(w * 0.5, h)], _faded(white, 0.4));
  // The half-moon pools: a rim (lit shell), a strip of still water, short drips under the rim.
  for (final (x, y, half) in poolRims(size)) {
    _two(c, [Offset(x - half, y), Offset(x, y + 30), Offset(x, y + 40), Offset(x - half * 1.05, y + 6)], [Offset(x, y + 30), Offset(x + half, y), Offset(x + half * 1.05, y + 6), Offset(x, y + 40)], white);
    c.drawPath(Path()..moveTo(x - half * 0.9, y)..quadraticBezierTo(x, y + 26, x + half * 0.9, y)..close(), newPaint()..color = water);
    for (var d = 0; d < 5; d++) {
      final dx = x - half * 0.7 + d * half * 0.35;
      c.drawLine(Offset(dx, y + 34 - (d - 2).abs() * 6), Offset(dx, y + 50 - (d - 2).abs() * 6), crease);
    }
  }
}

// --- Lost Library: the two-storey front of the Library of Celsus, pairs of columns, zigzag roofs, three tall doors ---

/// The front: its left, top and right, and the ground, for a sky of [size].
(double, double, double, double) libraryFront(Size size) => (size.width * 0.30, size.height * 0.30, size.width * 0.70, size.height * 0.80);

void _lostLibrary(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (left, top, right, ground) = libraryFront(size);
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFFA09078), const Color(0xFF807260), 0.24), dark = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!;
  final mid = (top + ground) / 2;
  _box(c, Rect.fromLTRB(left, top, right, ground), _faded(stone, 0.2)); // (the back wall)
  // Three tall doors in the lower storey, windows in the upper.
  for (var i = 0; i < 3; i++) {
    final x = left + (right - left) * (0.25 + i * 0.25), dw = i == 1 ? 46.0 : 36.0;
    c.drawRect(Rect.fromLTRB(x - dw / 2, mid + 40, x + dw / 2, ground), newPaint()..color = dark);
    c.drawRect(Rect.fromLTRB(x - 16, top + 50, x + 16, mid - 30), newPaint()..color = dark);
  }
  // Pairs of columns on both storeys, with small roofs over each pair, zigzagging in and out.
  for (final (y0, y1) in [(mid, ground), (top + 10, mid)]) {
    for (var p = 0; p < 4; p++) {
      final px = left + (right - left) * (0.125 + p * 0.25), forward = p.isEven;
      for (final dx in [-18.0, 18.0]) {
        _box(c, Rect.fromLTRB(px + dx - 9, y0 + 18, px + dx + 9, y1), forward ? stone : _faded(stone, 0.1));
      }
      final roofTop = y0 - (forward ? 14 : 4);
      if (p == 1 || p == 2) {
        _two(c, [Offset(px - 34, y0 + 18), Offset(px, roofTop - 16), Offset(px, y0 + 18)], [Offset(px, roofTop - 16), Offset(px + 34, y0 + 18), Offset(px, y0 + 18)], stone); // (pointed little roofs)
      } else {
        _box(c, Rect.fromLTRB(px - 34, roofTop, px + 34, y0 + 18), stone);
      }
    }
  }
  // Broken stones around the front, and the paved ground.
  for (var i = 0; i < 6; i++) {
    final x = w * (0.18 + i * 0.13), y = ground - 18 + 6 * (i % 2);
    _box(c, Rect.fromLTWH(x, y, 46 + 10.0 * (i % 3), 18), _faded(stone, 0.1));
  }
  c.drawRect(Rect.fromLTRB(0, ground, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.2)!);
}

// --- Fairytale Crag: a tall slim castle on a steep rock, a high round tower, thin turrets, a bridge over a gorge ---

/// The castle's windows (that light up and go dark), for a sky of [size].
List<Offset> castleWindows(Size size) {
  final w = size.width, h = size.height;
  return [Offset(w * 0.47, h * 0.42), Offset(w * 0.52, h * 0.48), Offset(w * 0.56, h * 0.44), Offset(w * 0.50, h * 0.56)];
}

void _fairytaleCrag(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFFA8A090), const Color(0xFF888070), 0.24), roof = _hued(look, const Color(0xFF4A5662), const Color(0xFF3A444E), 0.3), forest = Color.lerp(look.sky, const Color(0xFF223028), 0.5)!;
  // Dark mountains and forest behind.
  _two(c, [Offset(0, h * 0.7), Offset(w * 0.2, h * 0.36), Offset(w * 0.34, h * 0.5), Offset(w * 0.34, h * 0.7)], [Offset(w * 0.66, h * 0.7), Offset(w * 0.8, h * 0.34), Offset(w, h * 0.5), Offset(w, h * 0.7)], _faded(look, 0.3));
  c.drawRect(Rect.fromLTRB(0, h * 0.7, w, h), newPaint()..color = forest);
  // The steep rock.
  _two(c, [Offset(w * 0.36, h), Offset(w * 0.42, h * 0.64), Offset(w * 0.5, h * 0.60), Offset(w * 0.5, h)], [Offset(w * 0.5, h * 0.60), Offset(w * 0.6, h * 0.66), Offset(w * 0.64, h), Offset(w * 0.5, h)], _faded(stone, 0.2));
  // The castle: a long body, a tall round tower, thin turrets with sharp roofs.
  _box(c, Rect.fromLTRB(w * 0.44, h * 0.46, w * 0.6, h * 0.62), stone);
  _two(c, [Offset(w * 0.44, h * 0.46), Offset(w * 0.52, h * 0.38), Offset(w * 0.52, h * 0.46)], [Offset(w * 0.52, h * 0.38), Offset(w * 0.6, h * 0.46), Offset(w * 0.52, h * 0.46)], roof);
  final tower = Rect.fromLTRB(w * 0.545, h * 0.28, w * 0.575, h * 0.62);
  _box(c, tower, stone);
  _two(c, [Offset(tower.left - 6, tower.top), Offset(tower.center.dx, tower.top - 70), Offset(tower.center.dx, tower.top)], [Offset(tower.center.dx, tower.top - 70), Offset(tower.right + 6, tower.top), Offset(tower.center.dx, tower.top)], roof);
  for (final (x, y) in [(0.445, 0.41), (0.475, 0.36), (0.6, 0.40), (0.505, 0.34)]) {
    _box(c, Rect.fromLTRB(w * x - 7, h * y, w * x + 7, h * 0.48), stone);
    _poly(c, [Offset(w * x - 9, h * y), Offset(w * x, h * y - 40), Offset(w * x + 9, h * y)], roof.far);
  }
  for (final p in castleWindows(size)) {
    c.drawRect(Rect.fromCenter(center: p, width: 8, height: 14), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  }
  // A thin bridge over the gorge at the side.
  c.drawRect(Rect.fromLTRB(w * 0.66, h * 0.5, w * 0.8, h * 0.512), newPaint()..color = stone.far2);
  for (final x in [0.7, 0.76]) {
    c.drawLine(Offset(w * x, h * 0.512), Offset(w * x, h * 0.62), crease);
  }
}

// --- The live effects ---

void _paintLife13(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width, h = size.height;
  switch (id) {
    case 'pillarsofthesky': // a small rope basket goes slowly up and down one pillar
      final (x, top, half) = meteoraRocks(size)[1];
      final y = top + 40 + (h * 0.8 - top - 40) * (0.5 + 0.5 * sin(t * 0.25));
      _life
        ..color = Color.lerp(look.sky, look.light, 0.18)!
        ..strokeWidth = 1;
      c.drawLine(Offset(x + half * 1.1, top + 10), Offset(x + half * 1.1, y), _life);
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.4)!;
      c.drawRect(Rect.fromLTWH(x + half * 1.1 - 9, y, 18, 14), _life);
    case 'labyrinth': // a long bull-shaped shadow slides slowly over the back wall
      final top = palaceTop(size), x = ((t * 12) % (w * 0.2)) + w * 0.38, y = top + 50;
      _life.color = const Color(0xFF000000).withValues(alpha: 0.16);
      _shape
        ..reset()
        ..moveTo(x - 90, y + 30)
        ..lineTo(x - 70, y)
        ..lineTo(x + 40, y - 6)
        ..lineTo(x + 60, y - 30) // (a horn)
        ..lineTo(x + 66, y - 6)
        ..lineTo(x + 90, y + 4)
        ..lineTo(x + 80, y + 30)
        ..close();
      c.drawPath(_shape, _life);
    case 'cottonterraces': // thin streams of water slide down from pool to pool
      final rims = poolRims(size);
      _life
        ..color = Color.lerp(look.sky, const Color(0xFF6A9AA2), 0.4)!.withValues(alpha: 0.6)
        ..strokeWidth = 2;
      for (var i = 0; i < 10; i++) {
        final (x, y, half) = rims[(i * 3) % rims.length];
        final fall = (t * 30 + i * 13) % 60;
        c.drawLine(Offset(x - half * 0.4 + i % 3 * half * 0.4, y + 36 + fall * 0.5), Offset(x - half * 0.4 + i % 3 * half * 0.4, y + 48 + fall), _life);
      }
    case 'lostlibrary': // a few loose paper sheets drift down past the front
      final (left, top, right, ground) = libraryFront(size);
      for (var i = 0; i < 5; i++) {
        final fall = (t * (16 + i * 3) + i * 90) % (ground - top), x = left + (right - left) * (0.1 + i * 0.2) + sin(t * 0.9 + i * 2) * 30, y = top + fall, a = sin(t * 1.3 + i) * 0.6;
        _life.color = Color.lerp(look.sky, look.light, 0.3)!.withValues(alpha: 0.6);
        _shape
          ..reset()
          ..moveTo(x + cos(a) * 10, y + sin(a) * 10)
          ..lineTo(x - sin(a) * 6, y + cos(a) * 6)
          ..lineTo(x - cos(a) * 10, y - sin(a) * 10)
          ..lineTo(x + sin(a) * 6, y - cos(a) * 6)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'fairytalecrag': // three or four windows light up and go dark again
      for (final (i, p) in castleWindows(size).indexed) {
        final on = 0.5 + 0.5 * sin(t * (0.4 + i * 0.13) + i * 1.9);
        if (on < 0.45) continue;
        _life.color = skyCream.withValues(alpha: 0.25 + 0.3 * on);
        c.drawRect(Rect.fromCenter(center: p, width: 8, height: 14), _life);
      }
    default:
      _paintLife14(c, look, id, size, t);
  }
}
