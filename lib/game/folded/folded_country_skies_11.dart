part of 'folded_country_skies.dart';

// Task 13.1: five more landmarks: Mount Fuji mirrored in a lake, the stone pillars of Zhangjiajie, the Chand Baori
// stepwell, the Great Hypostyle Hall at Karnak, and Tower Bridge with its road raised.

/// Task 13.1's backdrop ids.
const backdrops13a = {'fujimirror', 'pillarforest', 'endlesssteps', 'forestofcolumns', 'drawbridge'};

bool _paintSky11(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'fujimirror':
      _fujiMirror(c, look, size, crease);
    case 'pillarforest':
      _pillarForest(c, look, size, crease);
    case 'endlesssteps':
      _endlessSteps(c, look, size, crease);
    case 'forestofcolumns':
      _forestOfColumns(c, look, size, crease);
    case 'drawbridge':
      _drawbridge(c, look, size, crease);
    default:
      return _paintSky12(c, look, id, size, crease); // (Task 13.2)
  }
  return true;
}

/// A look whose far colours lean towards [lit] and [shaded] (dull: [k] of the way from the far colours).
ArenaLook _hued(ArenaLook look, Color lit, Color shaded, double k) =>
    ArenaLook(sky: look.sky, far: _tint(look, lit, k), far2: _tint(look, shaded, k * 0.8), light: look.light, mid: look.mid, dark: look.dark);

// --- Fuji's Mirror: one even cone with a snowy cap, its upside-down twin in a still lake ---

/// The lake's shore line and the mountain's top, for a sky of [size].
double fujiShore(Size size) => size.height * 0.64;
double fujiPeak(Size size) => size.height * 0.30;

void _fujiMirror(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, shore = fujiShore(size), peak = fujiPeak(size), cx = w * 0.5;
  final half = w * 0.27, cap = (shore - peak) * 0.28;
  final snow = _pale(look, 0.34), snow2 = _pale(look, 0.24);
  // The cone: a long gentle slope both ways (a slight curve: three points a side), lit on the left.
  List<Offset> side(double dir, double y0, double y1) => [
        Offset(cx, y0),
        Offset(cx + dir * half * 0.3, y0 + (y1 - y0) * 0.42),
        Offset(cx + dir * half * 0.62, y0 + (y1 - y0) * 0.78),
        Offset(cx + dir * half, y1),
        Offset(cx, y1),
      ];
  _two(c, side(-1, peak, shore), side(1, peak, shore), look);
  // The snow cap, with jagged lower edges running down the gullies.
  _poly(c, [Offset(cx, peak), Offset(cx - half * 0.16, peak + cap * 0.92), Offset(cx - half * 0.1, peak + cap * 0.7), Offset(cx - half * 0.05, peak + cap * 1.1), Offset(cx, peak + cap * 0.8)], snow);
  _poly(c, [Offset(cx, peak), Offset(cx, peak + cap * 0.8), Offset(cx + half * 0.06, peak + cap * 1.05), Offset(cx + half * 0.11, peak + cap * 0.72), Offset(cx + half * 0.17, peak + cap * 0.95)], snow2);
  c.drawLine(Offset(cx, peak), Offset(cx, shore), crease);
  // The still lake, darker, and the mountain upside down in it, fainter.
  c.drawRect(Rect.fromLTRB(0, shore, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.22)!);
  final mirror = _faded(look, 0.45), depth = (shore - peak) * 0.86;
  _two(c, side(-1, shore + depth, shore), side(1, shore + depth, shore), mirror);
  _poly(c, [Offset(cx, shore + depth), Offset(cx - half * 0.14, shore + depth - cap * 0.8), Offset(cx, shore + depth - cap * 0.7), Offset(cx + half * 0.15, shore + depth - cap * 0.85)], Color.lerp(snow, look.sky, 0.5)!);
  // Low dark shores either side.
  _two(c, [Offset(0, shore + 6), Offset(0, shore - 40), Offset(w * 0.1, shore - 22), Offset(w * 0.2, shore + 6)], [Offset(w * 0.8, shore + 6), Offset(w * 0.9, shore - 30), Offset(w, shore - 46), Offset(w, shore + 6)], _faded(look, -0.1));
}

// --- Pillar Forest: a crowd of very tall thin stone pillars with little trees on top, their feet lost in haze ---

/// The pillars: (middle x, top y, width, faded), for a sky of [size]; the near ones last.
List<(double, double, double, double)> forestPillars(Size size) {
  final w = size.width, h = size.height;
  return [
    (w * 0.12, h * 0.44, 46.0, 0.45), (w * 0.31, h * 0.38, 40.0, 0.5), (w * 0.47, h * 0.48, 50.0, 0.45), (w * 0.66, h * 0.36, 44.0, 0.5), (w * 0.86, h * 0.42, 48.0, 0.45), //
    (w * 0.24, h * 0.34, 70.0, 0.15), (w * 0.40, h * 0.40, 64.0, 0.1), (w * 0.57, h * 0.30, 76.0, 0.15), (w * 0.74, h * 0.38, 66.0, 0.1), (w * 0.84, h * 0.33, 72.0, 0.15),
  ];
}

void _pillarForest(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFF8A8070), const Color(0xFF6A6256), 0.24), green = _tint(look, const Color(0xFF4E6650), 0.34);
  for (final (x, top, pw, fade) in forestPillars(size)) {
    final l = _faded(stone, fade);
    // A slightly uneven pillar: wider in places, lit on the left, cracks across it.
    _two(c, [Offset(x - pw / 2, h), Offset(x - pw * 0.56, top + (h - top) * 0.5), Offset(x - pw * 0.42, top + 14), Offset(x, top), Offset(x, h)],
        [Offset(x, top), Offset(x + pw * 0.44, top + 10), Offset(x + pw * 0.54, top + (h - top) * 0.4), Offset(x + pw / 2, h), Offset(x, h)], l);
    for (var k = 1; k < 4; k++) {
      final y = top + (h - top) * k / 4.5;
      c.drawLine(Offset(x - pw * 0.5, y), Offset(x + pw * 0.4, y + 6), crease);
    }
    // Little trees on the top.
    final g = Color.lerp(green, look.sky, fade)!;
    for (var i = 0; i < 3; i++) {
      final tx = x + (i - 1) * pw * 0.32;
      _poly(c, [Offset(tx - 10, top + 2), Offset(tx, top - 22 - 6 * (i % 2)), Offset(tx + 10, top + 2)], g);
    }
  }
  // The haze the feet are lost in.
  c.drawRect(Rect.fromLTRB(0, h * 0.72, w, h), newPaint()..color = Color.lerp(look.sky, look.light, 0.1)!.withValues(alpha: 0.7));
}

/// Where the three swaying trees stand (on pillar tops), for a sky of [size].
List<Offset> swayingTrees(Size size) {
  final p = forestPillars(size);
  return [for (final i in [5, 7, 9]) Offset(p[i].$1, p[i].$2)];
}

// --- Endless Steps: the inside of a deep square stepwell, rows of little double staircases narrowing to the water ---

/// The well's rim, its bottom (the water line) and its half widths there, for a sky of [size].
(double, double, double, double) wellShape(Size size) => (size.height * 0.34, size.height * 0.80, size.width * 0.30, size.width * 0.12);

void _endlessSteps(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, cx = w * 0.5;
  final (rim, bottom, topHalf, bottomHalf) = wellShape(size);
  final sand = _hued(look, const Color(0xFF9A8466), const Color(0xFF7A6852), 0.26);
  // The arcade on the far side, over the rim: a row of small arches.
  final arcade = Rect.fromLTRB(cx - topHalf * 0.7, rim - 110, cx + topHalf * 0.7, rim);
  _box(c, arcade, _faded(sand, 0.2));
  for (var i = 0; i < 9; i++) {
    final ax = arcade.left + arcade.width * (i + 0.5) / 9;
    c.drawRect(Rect.fromLTWH(ax - 14, rim - 70, 28, 70), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
    c.drawCircle(Offset(ax, rim - 70), 14, newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  }
  // The walls going down, narrowing: rows of little upside-down V staircases (lit and shaded halves).
  const rows = 7;
  for (var r = 0; r < rows; r++) {
    final y0 = rim + (bottom - rim) * r / rows, y1 = rim + (bottom - rim) * (r + 1) / rows;
    final half = topHalf + (bottomHalf - topHalf) * (r + 0.5) / rows, steps = 9 - r ~/ 2;
    for (var i = 0; i < steps; i++) {
      final x0 = cx - half + 2 * half * i / steps, x1 = cx - half + 2 * half * (i + 1) / steps, mid = (x0 + x1) / 2;
      _two(c, [Offset(x0, y1), Offset(mid, y0), Offset(mid, y1)], [Offset(mid, y0), Offset(x1, y1), Offset(mid, y1)], r.isEven ? sand : _faded(sand, 0.12));
      c.drawLine(Offset(x0 + (mid - x0) * 0.5, (y0 + y1) / 2), Offset(mid + (x1 - mid) * 0.5, (y0 + y1) / 2), crease);
    }
  }
  // The dark water at the bottom, and the dark sides beyond the well's edges.
  c.drawRect(Rect.fromLTRB(cx - bottomHalf, bottom, cx + bottomHalf, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0A1A1E), 0.5)!);
  _poly(c, [Offset(0, rim), Offset(cx - topHalf, rim), Offset(cx - bottomHalf, bottom), Offset(cx - bottomHalf, h), Offset(0, h)], Color.lerp(sand.far2, const Color(0xFF000000), 0.35)!);
  _poly(c, [Offset(w, rim), Offset(cx + topHalf, rim), Offset(cx + bottomHalf, bottom), Offset(cx + bottomHalf, h), Offset(w, h)], Color.lerp(sand.far2, const Color(0xFF000000), 0.45)!);
}

// --- Forest of Columns: rows of giant thick columns with wide flower tops, darker into the distance ---

/// The columns: (middle x, bottom y, width, height, how dark), the far rows first, for a sky of [size].
List<(double, double, double, double, double)> hallColumns(Size size) {
  final w = size.width, h = size.height;
  return [
    for (var i = 0; i < 7; i++) (w * (0.08 + i * 0.14), h * 0.70, 64.0, h * 0.30, 0.35), // the far row, darkest
    for (final x in [0.16, 0.28, 0.40]) (w * x, h * 0.84, 110.0, h * 0.46, 0.12), // the near rows: a strip of sky between
    for (final x in [0.60, 0.72, 0.84]) (w * x, h * 0.84, 110.0, h * 0.46, 0.12),
  ];
}

void _forestOfColumns(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFF8C7A62), const Color(0xFF6C5E4C), 0.28);
  for (final (x, bottom, cw, tall, dark) in hallColumns(size)) {
    final l = ArenaLook(sky: look.sky, far: Color.lerp(stone.far, const Color(0xFF000000), dark)!, far2: Color.lerp(stone.far2, const Color(0xFF000000), dark)!, light: look.light, mid: look.mid, dark: look.dark);
    final top = bottom - tall, capital = cw * 0.55;
    _box(c, Rect.fromLTRB(x - cw / 2, top + capital, x + cw / 2, bottom), l);
    // The flower-shaped top: wider than the shaft, flaring out, with a square block above it.
    _two(c, [Offset(x - cw / 2, top + capital), Offset(x - cw * 0.85, top + capital * 0.25), Offset(x, top + capital * 0.15), Offset(x, top + capital)],
        [Offset(x, top + capital * 0.15), Offset(x + cw * 0.85, top + capital * 0.25), Offset(x + cw / 2, top + capital), Offset(x, top + capital)], l);
    _box(c, Rect.fromLTRB(x - cw * 0.6, top, x + cw * 0.6, top + capital * 0.18), l);
    for (var k = 1; k < 5; k++) {
      c.drawLine(Offset(x - cw / 2, top + capital + (tall - capital) * k / 5), Offset(x + cw / 2, top + capital + (tall - capital) * k / 5), crease); // (the drums)
    }
  }
  // The roof beams over the near rows (the middle strip open to the sky).
  final beam = Color.lerp(stone.far2, const Color(0xFF000000), 0.2)!;
  c.drawRect(Rect.fromLTRB(w * 0.1, h * 0.34, w * 0.46, h * 0.38), newPaint()..color = beam);
  c.drawRect(Rect.fromLTRB(w * 0.54, h * 0.34, w * 0.9, h * 0.38), newPaint()..color = beam);
  c.drawRect(Rect.fromLTRB(0, h * 0.84, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
}

// --- Drawbridge: Tower Bridge: two square stone towers with turrets, a high double walkway, the road halves raised ---

/// The river's surface and the towers' middles, for a sky of [size].
double bridgeRiver(Size size) => size.height * 0.80;
(double, double) bridgeTowers(Size size) => (size.width * 0.36, size.width * 0.64);

void _drawbridge(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (lx, rx) = bridgeTowers(size);
  final w = size.width, h = size.height, river = bridgeRiver(size);
  final stone = _hued(look, const Color(0xFF8A8478), const Color(0xFF6A6660), 0.24), iron = Color.lerp(look.far2, const Color(0xFF3A4048), 0.3)!;
  final top = river - h * 0.42, tw = 110.0, deck = river - 60;
  // The curved side spans down to the banks, hung from the towers.
  final chain = newPaint()
    ..color = iron
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5;
  c.drawPath(Path()..moveTo(lx - tw / 2, top + 150)..quadraticBezierTo(lx - w * 0.2, deck - 10, w * 0.02, deck - 60), chain);
  c.drawPath(Path()..moveTo(rx + tw / 2, top + 150)..quadraticBezierTo(rx + w * 0.2, deck - 10, w * 0.98, deck - 60), chain);
  c.drawRect(Rect.fromLTRB(0, deck, lx - tw / 2, deck + 14), newPaint()..color = iron);
  c.drawRect(Rect.fromLTRB(rx + tw / 2, deck, w, deck + 14), newPaint()..color = iron);
  // The two towers: square bodies with tall windows, a steep roof and four pointed corner turrets.
  for (final x in [lx, rx]) {
    _box(c, Rect.fromLTRB(x - tw / 2, top, x + tw / 2, river), stone);
    for (var k = 0; k < 3; k++) {
      c.drawRect(Rect.fromLTWH(x - 14, top + 50 + k * 90, 28, 50), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
    }
    _two(c, [Offset(x - tw / 2, top), Offset(x, top - 90), Offset(x, top)], [Offset(x, top - 90), Offset(x + tw / 2, top), Offset(x, top)], stone);
    for (final tx in [x - tw / 2, x + tw / 2]) {
      _box(c, Rect.fromLTRB(tx - 12, top - 30, tx + 12, top + 20), stone);
      _two(c, [Offset(tx - 14, top - 30), Offset(tx, top - 80), Offset(tx, top - 30)], [Offset(tx, top - 80), Offset(tx + 14, top - 30), Offset(tx, top - 30)], stone);
    }
  }
  // The high double walkway between the tower tops.
  for (final y in [top + 30.0, top + 66.0]) {
    c.drawRect(Rect.fromLTRB(lx + tw / 2, y, rx - tw / 2, y + 22), newPaint()..color = iron);
  }
  // The two road halves, tilted up towards each other.
  final gap = (rx - lx - tw) / 2;
  _poly(c, [Offset(lx + tw / 2, deck), Offset(lx + tw / 2 + gap * 0.8, deck - gap * 0.75), Offset(lx + tw / 2 + gap * 0.8 + 8, deck - gap * 0.75 + 16), Offset(lx + tw / 2, deck + 16)], stone.far);
  _poly(c, [Offset(rx - tw / 2, deck), Offset(rx - tw / 2 - gap * 0.8, deck - gap * 0.75), Offset(rx - tw / 2 - gap * 0.8 - 8, deck - gap * 0.75 + 16), Offset(rx - tw / 2, deck + 16)], stone.far2);
  c.drawRect(Rect.fromLTRB(0, river, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF101820), 0.4)!);
}

// --- The live effects ---

void _paintLife11(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width;
  switch (id) {
    case 'fujimirror': // the upside-down mountain wobbles: a few thin lines shifting across the reflection
      final shore = fujiShore(size), depth = (shore - fujiPeak(size)) * 0.86;
      _life
        ..color = Color.lerp(look.sky, look.light, 0.12)!.withValues(alpha: 0.5)
        ..strokeWidth = 2;
      for (var k = 0; k < 10; k++) {
        final y = shore + 12 + depth * k / 10, spread = w * 0.3 * (1 - k / 12), x = w * 0.5 + sin(t * 1.1 + k * 0.9) * 26;
        c.drawLine(Offset(x - spread * (0.3 + 0.2 * (k % 3)), y), Offset(x + spread * (0.2 + 0.15 * (k % 2)), y), _life);
      }
    case 'pillarforest': // three little trees on the pillar tops sway
      _life.color = _tint(look, const Color(0xFF4E6650), 0.4);
      for (final (i, top) in swayingTrees(size).indexed) {
        final lean = sin(t * 1.6 + i * 1.7) * 6;
        _shape
          ..reset()
          ..moveTo(top.dx - 12, top.dy + 2)
          ..lineTo(top.dx + lean, top.dy - 30)
          ..lineTo(top.dx + 12, top.dy + 2)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'endlesssteps': // light spots from the water drift over the lowest steps
      final (_, bottom, _, bottomHalf) = wellShape(size);
      for (var i = 0; i < 7; i++) {
        final x = w * 0.5 + sin(t * 0.5 + i * 2.1) * bottomHalf * 1.4, y = bottom - 20 - 60 * (0.5 + 0.5 * sin(t * 0.7 + i * 1.3));
        _life.color = skyCream.withValues(alpha: 0.18 + 0.12 * (0.5 + 0.5 * sin(t * 1.9 + i)));
        c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 30, height: 10), _life);
      }
    case 'forestofcolumns': // a slanted shaft of light slowly crosses the columns
      final h = size.height, x = ((t * 14) % (w + 600)) - 300;
      _life.color = skyCream.withValues(alpha: 0.1);
      _shape
        ..reset()
        ..moveTo(x, h * 0.2)
        ..lineTo(x + 90, h * 0.2)
        ..lineTo(x + 330, h * 0.86)
        ..lineTo(x + 180, h * 0.86)
        ..close();
      c.drawPath(_shape, _life);
    case 'drawbridge': // a small boat's lights glide under the bridge
      final river = bridgeRiver(size), x = ((t * 26) % (w + 200)) - 100;
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.45)!;
      c.drawRect(Rect.fromLTWH(x - 40, river + 10, 80, 12), _life);
      for (var i = 0; i < 3; i++) {
        _life.color = skyCream.withValues(alpha: 0.35 + 0.2 * (0.5 + 0.5 * sin(t * 3 + i * 2)));
        c.drawCircle(Offset(x - 26 + i * 26, river + 8), 4, _life);
      }
    default:
      _paintLife12(c, look, id, size, t); // (Task 13.2)
  }
}
