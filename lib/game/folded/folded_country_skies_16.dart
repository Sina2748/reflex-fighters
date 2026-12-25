part of 'folded_country_skies.dart';

// Task 13.6: the buried church of San Juan Parangaricutiro under Paricutín (far off), the Nazca Lines, the Uros reed
// islands on Lake Titicaca, the wooden church of Kizhi (far off), and the Grand Cascade at Peterhof.

/// Task 13.6's backdrop ids.
const backdrops13f = {'buriedbelfry', 'desertdrawings', 'reedislands', 'woodendomes', 'grandcascade'};

bool _paintSky16(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'buriedbelfry':
      _buriedBelfry(c, look, size, crease);
    case 'desertdrawings':
      _desertDrawings(c, look, size, crease);
    case 'reedislands':
      _reedIslands(c, look, size, crease);
    case 'woodendomes':
      _woodenDomes(c, look, size, crease);
    case 'grandcascade':
      _grandCascade(c, look, size, crease);
    default:
      return _paintSky17(c, look, id, size, crease);
  }
  return true;
}

// --- Buried Belfry: a single church tower sticking out of a field of black lava rock, a flat-topped volcano behind ---

/// The volcano's crater (where the smoke rises), for a sky of [size].
Offset belfryCrater(Size size) => Offset(size.width * 0.66, size.height * 0.30);

void _buriedBelfry(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, crater = belfryCrater(size);
  final stone = _hued(look, const Color(0xFF8A8070), const Color(0xFF6A6256), 0.22), lava = Color.lerp(look.sky, const Color(0xFF14120F), 0.55)!;
  // The volcano: a cone with a flat top.
  _two(c, [Offset(w * 0.42, h * 0.74), Offset(crater.dx - 60, crater.dy), Offset(crater.dx, crater.dy), Offset(crater.dx, h * 0.74)], [Offset(crater.dx, crater.dy), Offset(crater.dx + 60, crater.dy), Offset(w * 0.92, h * 0.74), Offset(crater.dx, h * 0.74)], _faded(look, 0.25));
  // The church tower and a broken front, far off on the left.
  final tower = Rect.fromLTRB(w * 0.3, h * 0.36, w * 0.36, h * 0.74);
  _box(c, tower, stone);
  _two(c, [Offset(tower.left, tower.top), Offset(tower.center.dx, tower.top - 50), Offset(tower.center.dx, tower.top)], [Offset(tower.center.dx, tower.top - 50), Offset(tower.right, tower.top), Offset(tower.center.dx, tower.top)], stone);
  c.drawRect(Rect.fromLTWH(tower.center.dx - 10, tower.top + 30, 20, 34), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  _poly(c, [Offset(w * 0.36, h * 0.74), Offset(w * 0.36, h * 0.52), Offset(w * 0.4, h * 0.56), Offset(w * 0.42, h * 0.62), Offset(w * 0.44, h * 0.74)], stone.far2);
  // The field of rough black lava rock.
  c.drawRect(Rect.fromLTRB(0, h * 0.74, w, h), newPaint()..color = lava);
  for (var i = 0; i < 16; i++) {
    final x = w * i / 15, y = h * 0.74;
    _poly(c, [Offset(x - 60, y + 10), Offset(x - 20, y - 30 - 14.0 * (i % 3)), Offset(x + 30, y - 16), Offset(x + 60, y + 10)], lava);
  }
}

// --- Desert Drawings: a wide dark desert plain rising like a hillside, with a giant hummingbird drawn in pale lines ---

/// The hummingbird's outline, for a sky of [size].
List<Offset> hummingbird(Size size) {
  final w = size.width, h = size.height, cx = w * 0.5, cy = h * 0.58;
  Offset p(double x, double y) => Offset(cx + x * w * 0.16, cy + y * h * 0.14);
  return [p(-1.6, -0.9), p(-0.6, -0.3), p(-0.2, -0.6), p(0.1, -0.2), p(0.9, -0.9), p(0.4, 0.0), p(0.8, 0.5), p(0.1, 0.3), p(-0.1, 0.9), p(-0.3, 0.3), p(-0.9, 0.5), p(-0.5, 0.0)];
}

void _desertDrawings(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final sand = Color.lerp(look.sky, const Color(0xFF5A4A3A), 0.4)!;
  // The plain, rising away like a hillside.
  _poly(c, [Offset(0, h), Offset(0, h * 0.4), Offset(w * 0.5, h * 0.34), Offset(w, h * 0.42), Offset(w, h)], sand);
  _poly(c, [Offset(w * 0.5, h * 0.34), Offset(w, h * 0.42), Offset(w, h), Offset(w * 0.5, h)], Color.lerp(sand, const Color(0xFF000000), 0.1)!);
  final line = newPaint()
    ..color = Color.lerp(sand, look.light, 0.3)!
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;
  // A few long straight lines across the plain, and the hummingbird's outline.
  c.drawLine(Offset(w * 0.05, h * 0.9), Offset(w * 0.45, h * 0.42), line);
  c.drawLine(Offset(w * 0.7, h * 0.95), Offset(w * 0.98, h * 0.5), line);
  c.drawLine(Offset(w * 0.1, h * 0.5), Offset(w * 0.95, h * 0.72), line);
  c.drawPath(Path()..addPolygon(hummingbird(size), true), line);
}

// --- Reed Islands: flat reed islands on a dark lake, small pointed reed huts, a reed boat with a curled front ---

/// The lake's surface, for a sky of [size].
double reedLake(Size size) => size.height * 0.68;

void _reedIslands(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, lake = reedLake(size);
  final reed = _hued(look, const Color(0xFF8A7A50), const Color(0xFF6A5E40), 0.28);
  c.drawRect(Rect.fromLTRB(0, lake, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E1A22), 0.45)!);
  _two(c, [Offset(0, lake), Offset(w * 0.2, lake - 160), Offset(w * 0.4, lake - 100), Offset(w * 0.4, lake)], [Offset(w * 0.6, lake), Offset(w * 0.8, lake - 140), Offset(w, lake - 80), Offset(w, lake)], _faded(look, 0.45)); // (far hills)
  for (final (x0, x1) in [(0.08, 0.36), (0.44, 0.62), (0.7, 0.94)]) {
    _box(c, Rect.fromLTRB(w * x0, lake - 10, w * x1, lake + 18), reed);
    // Pointed reed huts on each island.
    for (var k = 0; k < 3; k++) {
      final hx = w * (x0 + (x1 - x0) * (k + 0.5) / 3), hw = 34.0;
      _two(c, [Offset(hx - hw, lake - 10), Offset(hx, lake - 90), Offset(hx, lake - 10)], [Offset(hx, lake - 90), Offset(hx + hw, lake - 10), Offset(hx, lake - 10)], _faded(reed, 0.1 * k));
    }
  }
  // The lookout tower on the middle island.
  final tx = w * 0.53;
  for (final dx in [-30.0, 30.0]) {
    c.drawLine(Offset(tx + dx, lake - 10), Offset(tx + dx * 0.5, lake - 200), newPaint()..color = reed.far2..strokeWidth = 5);
  }
  _poly(c, [Offset(tx - 30, lake - 200), Offset(tx, lake - 250), Offset(tx + 30, lake - 200)], reed.far);
}

// --- Wooden Domes: Kizhi's wooden church, a pile of small onion domes stepping up to one at the top, on a flat island ---

/// The lake's surface and the church's middle, for a sky of [size].
double kizhiLake(Size size) => size.height * 0.74;

void _woodenDomes(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, lake = kizhiLake(size), cx = w * 0.62;
  final wood = _hued(look, const Color(0xFF6A5A4A), const Color(0xFF524638), 0.26), dome = _hued(look, const Color(0xFF8A8A88), const Color(0xFF6A6A6A), 0.22);
  c.drawRect(Rect.fromLTRB(0, lake, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E1820), 0.45)!);
  _box(c, Rect.fromLTRB(w * 0.38, lake - 18, w * 0.86, lake + 6), _faded(look, 0.3)); // (the flat island)
  // The church body, stepping up in tiers, each tier ringed with small onion domes.
  for (final (k, half, y) in [(0, 0.12, 0.62), (1, 0.09, 0.52), (2, 0.06, 0.43), (3, 0.035, 0.35)]) {
    final r = Rect.fromLTRB(cx - w * half, h * y, cx + w * half, lake - 18);
    _box(c, r, _faded(wood, 0.05 * k));
    final n = 6 - k;
    for (var i = 0; i < n; i++) {
      final dx = r.left + r.width * (i + 0.5) / n, dy = r.top;
      c.drawOval(Rect.fromCenter(center: Offset(dx, dy - 12), width: 24, height: 26), newPaint()..color = i < n / 2 ? dome.far : dome.far2);
      _poly(c, [Offset(dx - 4, dy - 24), Offset(dx, dy - 40), Offset(dx + 4, dy - 24)], dome.far2);
    }
  }
  c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.3), width: 34, height: 38), newPaint()..color = dome.far); // (the top dome)
  _poly(c, [Offset(cx - 5, h * 0.28), Offset(cx, h * 0.25), Offset(cx + 5, h * 0.28)], dome.far2);
}

// --- Grand Cascade: a long palace on a ridge, two wide staircases of water down in front, a channel, fountain jets ---

/// The cascade's foot and the fountain jets' bases, for a sky of [size].
double cascadeFoot(Size size) => size.height * 0.80;
List<Offset> cascadeJets(Size size) => [for (var i = 0; i < 8; i++) Offset(size.width * (0.2 + i * 0.086), cascadeFoot(size) - 6)];

void _grandCascade(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, foot = cascadeFoot(size), ridge = h * 0.42;
  final stone = _hued(look, const Color(0xFF9A8E76), const Color(0xFF7A7060), 0.24), water = Color.lerp(look.sky, const Color(0xFF3E5A6A), 0.3)!;
  // The long palace on the ridge, with a small dome in the middle.
  _box(c, Rect.fromLTRB(w * 0.18, ridge - 90, w * 0.82, ridge), stone);
  for (var i = 0; i < 16; i++) {
    c.drawRect(Rect.fromLTWH(w * 0.2 + i * w * 0.038, ridge - 70, 12, 30), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  }
  c.drawArc(Rect.fromCenter(center: Offset(w * 0.5, ridge - 90), width: 90, height: 80), pi, pi, true, newPaint()..color = stone.far2);
  // The two water staircases down to the foot, and the straight channel between them.
  for (final side in [-1.0, 1.0]) {
    for (var k = 0; k < 7; k++) {
      final y0 = ridge + (foot - ridge) * k / 7, y1 = ridge + (foot - ridge) * (k + 1) / 7;
      final inner = w * 0.5 + side * w * 0.04, outer = w * 0.5 + side * w * (0.16 + k * 0.012);
      _poly(c, [Offset(inner, y0), Offset(outer, y0), Offset(outer, y1), Offset(inner, y1)], k.isEven ? stone.far : stone.far2);
      c.drawRect(Rect.fromLTRB(min(inner, outer), y1 - 8, max(inner, outer), y1), newPaint()..color = water);
    }
  }
  c.drawRect(Rect.fromLTRB(w * 0.47, ridge, w * 0.53, h), newPaint()..color = water);
  c.drawRect(Rect.fromLTRB(0, foot, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.2)!);
}

// --- The live effects ---

void _paintLife16(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width;
  switch (id) {
    case 'buriedbelfry': // thin smoke rises from the volcano
      final crater = belfryCrater(size);
      for (var i = 0; i < 6; i++) {
        final rise = (t * 14 + i * 40) % 240, x = crater.dx + sin(t * 0.5 + rise * 0.02 + i) * 20 + rise * 0.3;
        _life.color = Color.lerp(look.sky, look.light, 0.2)!.withValues(alpha: 0.3 * (1 - rise / 240));
        c.drawOval(Rect.fromCenter(center: Offset(x, crater.dy - 20 - rise), width: 40 + rise * 0.3, height: 18 + rise * 0.1), _life);
      }
    case 'desertdrawings': // a pale glow runs slowly along the bird's outline
      final bird = hummingbird(size), n = bird.length, k = (t * 0.6) % n, i = k.floor();
      final p = Offset.lerp(bird[i], bird[(i + 1) % n], k - i)!;
      _life.color = skyCream.withValues(alpha: 0.4);
      c.drawCircle(p, 6, _life);
      _life.color = skyCream.withValues(alpha: 0.15);
      c.drawCircle(p, 14, _life);
    case 'reedislands': // the reed boat rocks and drifts
      final lake = reedLake(size), x = w * 0.4 + sin(t * 0.12) * w * 0.25, y = lake + 40, rock = sin(t * 1.4) * 0.06;
      _life.color = _tint(look, const Color(0xFF8A7A50), 0.32);
      _shape
        ..reset()
        ..moveTo(x - 80, y - 6 - rock * 100)
        ..quadraticBezierTo(x, y + 14, x + 80, y - 6 + rock * 100)
        ..lineTo(x + 90, y - 40 + rock * 100) // (the curled front)
        ..lineTo(x + 70, y - 10 + rock * 100)
        ..lineTo(x - 70, y - 12 - rock * 100)
        ..close();
      c.drawPath(_shape, _life);
    case 'woodendomes': // ripples cross the lake in front
      final lake = kizhiLake(size);
      _life
        ..color = Color.lerp(look.sky, look.light, 0.14)!.withValues(alpha: 0.5)
        ..strokeWidth = 2;
      for (var i = 0; i < 8; i++) {
        final x = ((t * 20 + i * 230) % (w + 200)) - 100, y = lake + 20 + (i % 4) * 26;
        c.drawLine(Offset(x, y), Offset(x + 60 + (i % 3) * 20, y), _life);
      }
    case 'grandcascade': // the fountain jets rise and fall in turn
      _life
        ..color = Color.lerp(look.sky, const Color(0xFF8AA8B8), 0.35)!.withValues(alpha: 0.6)
        ..strokeWidth = 3;
      for (final (i, base) in cascadeJets(size).indexed) {
        final up = 30 + 80 * (0.5 + 0.5 * sin(t * 1.3 - i * 0.7));
        c.drawLine(base, base - Offset(0, up), _life);
      }
    default:
      _paintLife17(c, look, id, size, t);
  }
}
