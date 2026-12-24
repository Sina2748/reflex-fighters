part of 'folded_country_skies.dart';

// Task 13.9: Cape Point and its lighthouse, the Three Rondavels in the Blyde River Canyon, the farmhouses of
// Shirakawa-go, the Forbidden City's great hall, and the Gateway of India.

/// Task 13.9's backdrop ids.
const backdrops13i = {'capeofstorms', 'roundhouses', 'thatchedvalley', 'forbiddencourt', 'harbourgate'};

bool _paintSky19(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'capeofstorms':
      _capeOfStorms(c, look, size, crease);
    case 'roundhouses':
      _roundHouses(c, look, size, crease);
    case 'thatchedvalley':
      _thatchedValley(c, look, size, crease);
    case 'forbiddencourt':
      _forbiddenCourt(c, look, size, crease);
    case 'harbourgate':
      _harbourGate(c, look, size, crease);
    default:
      return _paintSky20(c, look, id, size, crease);
  }
  return true;
}

// --- Cape of Storms: a long sharp rocky headland dropping into a rough sea, a small lighthouse on the highest point ---

/// The sea's surface and the rocks' foot (where the waves break), for a sky of [size].
double capeSea(Size size) => size.height * 0.74;

void _capeOfStorms(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, sea = capeSea(size);
  final rock = _hued(look, const Color(0xFF6A6458), const Color(0xFF524C44), 0.28);
  // The long headland, rising to a sharp point on the right and dropping into the sea.
  _two(c, [Offset(w * 0.08, sea), Offset(w * 0.3, sea - 90), Offset(w * 0.5, sea - 160), Offset(w * 0.64, h * 0.34), Offset(w * 0.64, sea)],
      [Offset(w * 0.64, h * 0.34), Offset(w * 0.7, h * 0.4), Offset(w * 0.76, sea - 60), Offset(w * 0.8, sea), Offset(w * 0.64, sea)], rock);
  for (var k = 1; k < 5; k++) {
    c.drawLine(Offset(w * (0.3 + k * 0.08), sea - 40 - k * 30), Offset(w * (0.34 + k * 0.08), sea), crease);
  }
  // The small lighthouse on the highest point.
  final lx = w * 0.64, ly = h * 0.34;
  _box(c, Rect.fromLTRB(lx - 10, ly - 60, lx + 10, ly), ArenaLook(sky: look.sky, far: _pale(look, 0.28), far2: _pale(look, 0.18), light: look.light, mid: look.mid, dark: look.dark));
  c.drawCircle(Offset(lx, ly - 66), 7, newPaint()..color = skyCream.withValues(alpha: 0.4));
  c.drawRect(Rect.fromLTRB(0, sea, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E1A22), 0.45)!);
}

// --- Round Houses: three giant round rock towers like huts with pointed grassy roofs in a deep green canyon ---

/// The canyon's floor (where the river bends) and the eagle's circle, for a sky of [size].
double canyonFloor(Size size) => size.height * 0.80;

void _roundHouses(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, floor = canyonFloor(size);
  final rock = _hued(look, const Color(0xFF8A6A52), const Color(0xFF6A5242), 0.28), grass = _tint(look, const Color(0xFF4E6A44), 0.32);
  // The canyon walls behind, green and deep.
  _poly(c, [Offset(0, floor), Offset(0, h * 0.4), Offset(w * 0.2, h * 0.46), Offset(w * 0.3, floor)], Color.lerp(look.sky, grass, 0.5)!);
  _poly(c, [Offset(w, floor), Offset(w, h * 0.42), Offset(w * 0.82, h * 0.48), Offset(w * 0.72, floor)], Color.lerp(look.sky, grass, 0.45)!);
  // The three rondavels: round rock drums with pointed grassy tops.
  for (final (x, top, half) in [(0.4, 0.34, 0.06), (0.52, 0.3, 0.065), (0.64, 0.36, 0.055)]) {
    final cx = w * x, t = h * top, hw = w * half;
    _two(c, [Offset(cx - hw, floor), Offset(cx - hw, t + 80), Offset(cx, t + 70), Offset(cx, floor)], [Offset(cx, t + 70), Offset(cx + hw, t + 80), Offset(cx + hw, floor), Offset(cx, floor)], rock);
    _two(c, [Offset(cx - hw - 6, t + 80), Offset(cx, t), Offset(cx, t + 70)], [Offset(cx, t), Offset(cx + hw + 6, t + 80), Offset(cx, t + 70)], ArenaLook(sky: look.sky, far: grass, far2: Color.lerp(grass, const Color(0xFF000000), 0.2)!, light: look.light, mid: look.mid, dark: look.dark));
    for (var k = 1; k < 4; k++) {
      c.drawLine(Offset(cx - hw, t + 80 + (floor - t) * k / 5), Offset(cx + hw, t + 80 + (floor - t) * k / 5), crease); // (the rock's bands)
    }
  }
  // The river bend below.
  c.drawPath(Path()..moveTo(0, floor + 40)..quadraticBezierTo(w * 0.5, floor - 10, w, floor + 50)..lineTo(w, h)..lineTo(0, h)..close(), newPaint()..color = Color.lerp(look.sky, const Color(0xFF1A2A28), 0.45)!);
}

// --- Thatched Valley: farmhouses with very steep, thick straw roofs like hands pressed together, dark forest hills ---

/// The farmhouses: (middle x, roof peak y, half width), for a sky of [size].
List<(double, double, double)> farmhouses(Size size) {
  final w = size.width, h = size.height;
  return [(w * 0.24, h * 0.42, w * 0.07), (w * 0.44, h * 0.36, w * 0.08), (w * 0.66, h * 0.44, w * 0.065), (w * 0.84, h * 0.4, w * 0.06)];
}

void _thatchedValley(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, ground = h * 0.78;
  final straw = _hued(look, const Color(0xFF7A6A4A), const Color(0xFF5E523A), 0.28), wall = _hued(look, const Color(0xFF5A4E44), const Color(0xFF443C34), 0.24);
  _poly(c, [Offset(0, ground), Offset(0, h * 0.36), Offset(w * 0.3, h * 0.28), Offset(w * 0.6, h * 0.34), Offset(w, h * 0.26), Offset(w, ground)], Color.lerp(look.sky, const Color(0xFF16201A), 0.5)!); // (dark forest hills)
  for (final (x, peak, half) in farmhouses(size)) {
    final eave = ground - 60;
    _box(c, Rect.fromLTRB(x - half * 0.8, eave, x + half * 0.8, ground), wall);
    _two(c, [Offset(x - half, eave), Offset(x, peak), Offset(x, eave)], [Offset(x, peak), Offset(x + half, eave), Offset(x, eave)], straw);
    c.drawLine(Offset(x, peak), Offset(x, eave), crease);
    for (var k = 0; k < 3; k++) {
      c.drawRect(Rect.fromLTWH(x - half * 0.6 + k * half * 0.45, eave + 20, 16, 20), newPaint()..color = skyCream.withValues(alpha: 0.28)); // (the warm windows)
    }
  }
  c.drawRect(Rect.fromLTRB(0, ground, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
}

// --- Forbidden Court: a very wide palace hall with a double curved roof on three white stone terraces ---

/// The hall's eaves (where the paper lamps hang), for a sky of [size].
(double, double, double) hallEaves(Size size) => (size.width * 0.3, size.width * 0.7, size.height * 0.46);

void _forbiddenCourt(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (l, r, eave) = hallEaves(size);
  final w = size.width, h = size.height;
  final white = _faded(ArenaLook(sky: look.sky, far: _pale(look, 0.2), far2: _pale(look, 0.13), light: look.light, mid: look.mid, dark: look.dark), 0.35);
  final wood = _hued(look, const Color(0xFF6A4A44), const Color(0xFF523A36), 0.26), roof = _hued(look, const Color(0xFF6A5E44), const Color(0xFF524834), 0.3);
  // The three white stone terraces.
  for (var k = 0; k < 3; k++) {
    _box(c, Rect.fromLTRB(w * (0.18 + k * 0.04), h * (0.72 - k * 0.05), w * (0.82 - k * 0.04), h * (0.77 - k * 0.05)), white);
  }
  // The hall and its double curved roof.
  _box(c, Rect.fromLTRB(l, eave, r, h * 0.62), wood);
  for (final (k, half, y) in [(0, (r - l) / 2 + 40, eave), (1, (r - l) / 2 - 30, eave - 70)]) {
    final cx = w * 0.5;
    _two(c, [Offset(cx - half - 20, y - 10), Offset(cx - half + 40, y - 44), Offset(cx, y - 50), Offset(cx, y + 4)], [Offset(cx, y - 50), Offset(cx + half - 40, y - 44), Offset(cx + half + 20, y - 10), Offset(cx, y + 4)], _faded(roof, k * 0.05));
    if (k == 0) _box(c, Rect.fromLTRB(cx - half + 60, eave - 70, cx + half - 60, eave - 40), wood);
  }
  // The long low side halls and the huge empty courtyard.
  _box(c, Rect.fromLTRB(0, h * 0.6, w * 0.16, h * 0.77), _faded(wood, 0.2));
  _box(c, Rect.fromLTRB(w * 0.84, h * 0.6, w, h * 0.77), _faded(wood, 0.2));
  c.drawRect(Rect.fromLTRB(0, h * 0.77, w, h), newPaint()..color = Color.lerp(look.sky, white.far2, 0.3)!);
}

// --- Harbour Gate: one massive square stone arch with four small towers on top, at the edge of the sea ---

/// The sea's surface, for a sky of [size].
double gateSea(Size size) => size.height * 0.76;

void _harbourGate(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, sea = gateSea(size), cx = w * 0.5;
  final stone = _hued(look, const Color(0xFF9A8A70), const Color(0xFF7A6E5A), 0.24);
  // The massive square gate with its tall arch and four small towers on top.
  final body = Rect.fromLTRB(cx - w * 0.15, h * 0.36, cx + w * 0.15, sea);
  _box(c, body, stone);
  c.drawRect(Rect.fromLTRB(cx - 60, h * 0.5 + 60, cx + 60, sea), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.5 + 60), width: 120, height: 120), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  for (final dx in [-0.13, -0.05, 0.05, 0.13]) {
    final tx = cx + w * dx;
    _box(c, Rect.fromLTRB(tx - 22, h * 0.3, tx + 22, h * 0.36), stone);
    c.drawArc(Rect.fromCenter(center: Offset(tx, h * 0.3), width: 44, height: 40), pi, pi, true, newPaint()..color = stone.far2);
  }
  c.drawRect(Rect.fromLTRB(0, sea, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E1A22), 0.45)!);
}

// --- The live effects ---

void _paintLife19(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width;
  switch (id) {
    case 'capeofstorms': // waves break against the foot of the rocks
      final sea = capeSea(size);
      for (var i = 0; i < 6; i++) {
        final k = (t * 0.5 + i / 6) % 1, x = w * (0.1 + i * 0.13);
        _life.color = Color.lerp(look.sky, look.light, 0.3)!.withValues(alpha: 0.5 * (1 - k));
        c.drawOval(Rect.fromCenter(center: Offset(x, sea - 6 - k * 20), width: 60 + k * 40, height: 10 + k * 14), _life);
      }
    case 'roundhouses': // one eagle circles slowly
      final a = t * 0.3;
      final p = Offset(w * 0.52 + cos(a) * w * 0.12, size.height * 0.2 + sin(a) * 40), flap = sin(t * 2) * 3;
      _life.color = const Color(0xFF000000).withValues(alpha: 0.45);
      _shape
        ..reset()
        ..moveTo(p.dx - 22, p.dy - flap)
        ..lineTo(p.dx, p.dy)
        ..lineTo(p.dx + 22, p.dy - flap)
        ..lineTo(p.dx, p.dy + 5)
        ..close();
      c.drawPath(_shape, _life);
    case 'thatchedvalley': // thin smoke rises from two roofs and the windows glow
      final houses = farmhouses(size);
      for (final hi in [1, 3]) {
        final (x, peak, _) = houses[hi];
        for (var k = 0; k < 4; k++) {
          final rise = (t * 12 + k * 30 + hi * 13) % 120;
          _life.color = Color.lerp(look.sky, look.light, 0.2)!.withValues(alpha: 0.3 * (1 - rise / 120));
          c.drawCircle(Offset(x + sin(t * 0.6 + k) * 8, peak - 10 - rise), 6 + rise * 0.08, _life);
        }
      }
    case 'forbiddencourt': // a row of small paper lamps under the roof swings
      final (l, r, eave) = hallEaves(size);
      for (var i = 0; i < 8; i++) {
        final hook = Offset(l + (r - l) * (i + 0.5) / 8, eave + 4), a = sin(t * 1.1 + i * 0.6) * 0.2;
        final lamp = hook + Offset(sin(a) * 30, cos(a) * 30);
        _life
          ..color = Color.lerp(look.sky, look.light, 0.16)!
          ..strokeWidth = 1;
        c.drawLine(hook, lamp, _life);
        _life.color = skyCream.withValues(alpha: 0.35);
        c.drawOval(Rect.fromCenter(center: lamp, width: 14, height: 18), _life);
      }
    case 'harbourgate': // three small boats bob up and down
      final sea = gateSea(size);
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.45)!;
      for (var i = 0; i < 3; i++) {
        final x = w * (0.22 + i * 0.28), y = sea + 30 + sin(t * 1.5 + i * 1.9) * 5;
        _shape
          ..reset()
          ..moveTo(x - 46, y - 8)
          ..lineTo(x + 46, y - 8)
          ..lineTo(x + 34, y + 6)
          ..lineTo(x - 34, y + 6)
          ..close();
        c.drawPath(_shape, _life);
      }
    default:
      _paintLife20(c, look, id, size, t);
  }
}
