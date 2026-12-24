part of 'folded_country_skies.dart';

// Task 13.2: the Golden Gate Bridge (a dull rust-brown, never the fighters' red-orange), Carcassonne's double walls, the
// Rialto Bridge, the dunes and pools of Lençóis Maranhenses, and the Three Sisters in the Blue Mountains.

/// Task 13.2's backdrop ids.
const backdrops13b = {'foggate', 'doublewalls', 'rialtosteps', 'thousandpools', 'threesisters'};

bool _paintSky12(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'foggate':
      _fogGate(c, look, size, crease);
    case 'doublewalls':
      _doubleWalls(c, look, size, crease);
    case 'rialtosteps':
      _rialtoSteps(c, look, size, crease);
    case 'thousandpools':
      _thousandPools(c, look, size, crease);
    case 'threesisters':
      _threeSisters(c, look, size, crease);
    default:
      return _paintSky13(c, look, id, size, crease);
  }
  return true;
}

// --- Fog Gate: two tall stepped towers, the main cable swooping between them, thin hangers, a flat road, headlands ---

/// The road's height and the towers' middles, for a sky of [size].
double gateRoad(Size size) => size.height * 0.70;
(double, double) gateTowers(Size size) => (size.width * 0.33, size.width * 0.67);

void _fogGate(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (lx, rx) = gateTowers(size);
  final w = size.width, h = size.height, road = gateRoad(size), top = road - h * 0.40;
  final rust = _hued(look, const Color(0xFF7A5446), const Color(0xFF5E4238), 0.3); // (dull rust-brown)
  // Headlands either side, low and dark.
  _two(c, [Offset(0, h), Offset(0, road - 80), Offset(w * 0.12, road - 120), Offset(w * 0.22, road + 30), Offset(w * 0.22, h)],
      [Offset(w, h), Offset(w, road - 60), Offset(w * 0.86, road - 110), Offset(w * 0.78, road + 30), Offset(w * 0.78, h)], _faded(look, -0.15));
  // The main cable: down from each tower top to the road in the middle, and out to the anchors.
  final cable = newPaint()
    ..color = rust.far2
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5;
  c.drawPath(Path()..moveTo(lx, top + 10)..quadraticBezierTo((lx + rx) / 2, road + 60, rx, top + 10), cable);
  c.drawPath(Path()..moveTo(lx, top + 10)..quadraticBezierTo(lx - w * 0.12, road - 30, w * 0.12, road), cable);
  c.drawPath(Path()..moveTo(rx, top + 10)..quadraticBezierTo(rx + w * 0.12, road - 30, w * 0.88, road), cable);
  // Thin hangers down to the road.
  final hanger = newPaint()
    ..color = rust.far2.withValues(alpha: 0.6)
    ..strokeWidth = 1.5;
  for (var i = 1; i < 14; i++) {
    final t = i / 14, x = lx + (rx - lx) * t;
    final cy = (1 - t) * (1 - t) * (top + 10) + 2 * t * (1 - t) * (road + 60) + t * t * (top + 10); // (on the cable's curve)
    c.drawLine(Offset(x, cy), Offset(x, road), hanger);
  }
  // The flat road.
  c.drawRect(Rect.fromLTRB(w * 0.1, road, w * 0.9, road + 16), newPaint()..color = rust.far2);
  // The towers: two legs joined by stepped cross beams, getting narrower towards the top.
  for (final x in [lx, rx]) {
    for (final (y0, y1, half) in [(top, top + (h - top) * 0.25, 22.0), (top + (h - top) * 0.25, top + (h - top) * 0.55, 26.0), (top + (h - top) * 0.55, h, 30.0)]) {
      _box(c, Rect.fromLTRB(x - half - 14, y0, x - half + 14, y1), rust);
      _box(c, Rect.fromLTRB(x + half - 14, y0, x + half + 14, y1), rust);
      c.drawRect(Rect.fromLTRB(x - half, y0 + 6, x + half, y0 + 22), newPaint()..color = rust.far2);
    }
  }
  c.drawRect(Rect.fromLTRB(0, road + 70, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF101820), 0.35)!);
}

// --- Double Walls: a hilltop town inside two rings of walls, round towers with pointed cone roofs ---

/// The outer (lower, front) wall's top and the inner wall's top, for a sky of [size].
(double, double) wallTops(Size size) => (size.height * 0.70, size.height * 0.52);

/// The inner wall's towers' middles (some have torch windows), for a sky of [size].
List<double> innerTowers(Size size) => [for (var i = 0; i < 7; i++) size.width * (0.2 + i * 0.1)];

void _doubleWalls(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (outer, inner) = wallTops(size);
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFF8A8070), const Color(0xFF6C6458), 0.24), roof = _hued(look, const Color(0xFF5C5260), const Color(0xFF463E4A), 0.28);
  // The hill and the town's roofs above the inner wall.
  _two(c, [Offset(w * 0.08, h), Offset(w * 0.3, inner - 60), Offset(w * 0.5, inner - 90), Offset(w * 0.5, h)], [Offset(w * 0.5, inner - 90), Offset(w * 0.72, inner - 60), Offset(w * 0.92, h), Offset(w * 0.5, h)], _faded(look, 0.2));
  for (var i = 0; i < 9; i++) {
    final x = w * (0.26 + i * 0.06), y = inner - 70 - 16 * (i % 3);
    _two(c, [Offset(x - 26, y + 20), Offset(x, y), Offset(x, y + 20)], [Offset(x, y), Offset(x + 26, y + 20), Offset(x, y + 20)], _faded(roof, 0.15));
  }
  // The inner wall: a long top with round towers and their cone roofs.
  _box(c, Rect.fromLTRB(w * 0.16, inner, w * 0.84, outer), stone);
  for (final x in innerTowers(size)) {
    _box(c, Rect.fromLTRB(x - 26, inner - 50, x + 26, outer), stone);
    _two(c, [Offset(x - 32, inner - 50), Offset(x, inner - 130), Offset(x, inner - 50)], [Offset(x, inner - 130), Offset(x + 32, inner - 50), Offset(x, inner - 50)], roof);
    c.drawRect(Rect.fromLTWH(x - 5, inner - 30, 10, 18), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  }
  // The lower outer wall in front, its battlements cut along the top, with stubbier towers.
  _box(c, Rect.fromLTRB(w * 0.08, outer, w * 0.92, h), _faded(stone, -0.1));
  for (var i = 0; i < 24; i++) {
    c.drawRect(Rect.fromLTWH(w * 0.08 + i * w * 0.035, outer - 14, w * 0.018, 14), newPaint()..color = _faded(stone, -0.1).far2);
  }
  for (final x in [w * 0.12, w * 0.38, w * 0.62, w * 0.88]) {
    _box(c, Rect.fromLTRB(x - 30, outer - 40, x + 30, h), _faded(stone, -0.1));
    _two(c, [Offset(x - 36, outer - 40), Offset(x, outer - 100), Offset(x, outer - 40)], [Offset(x, outer - 100), Offset(x + 36, outer - 40), Offset(x, outer - 40)], _faded(roof, -0.1));
  }
}

// --- Rialto Steps: one wide stone arch bridge with a covered arcade rising to a taller middle arch, tall canal houses ---

/// The canal's surface and the bridge's middle top, for a sky of [size].
double rialtoCanal(Size size) => size.height * 0.76;

void _rialtoSteps(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, canal = rialtoCanal(size), cx = w * 0.5;
  final stone = _hued(look, const Color(0xFF9A8E7A), const Color(0xFF7A705E), 0.26), house = _hued(look, const Color(0xFF8A6C5A), const Color(0xFF6C5446), 0.22);
  // Tall narrow houses along the canal on both sides.
  for (var i = 0; i < 6; i++) {
    for (final side in [-1.0, 1.0]) {
      final x = cx + side * (w * 0.3 + i * w * 0.045), tall = h * (0.34 + 0.06 * ((i * 3) % 4));
      final r = Rect.fromLTRB(x - w * 0.022, canal - tall, x + w * 0.022, canal);
      _box(c, r, _faded(house, 0.1 * (i % 2)));
      for (var k = 0; k < 3; k++) {
        c.drawRect(Rect.fromLTWH(r.center.dx - 6, r.top + 30 + k * 60, 12, 22), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
      }
    }
  }
  // The bridge: a wide flat arch over the canal, steps rising to the middle, a covered arcade with a taller middle arch.
  final span = w * 0.44, deckLow = canal - 110, deckHigh = canal - 190;
  _two(c, [Offset(cx - span / 2, canal), Offset(cx - span / 2, deckLow), Offset(cx, deckHigh), Offset(cx, canal)],
      [Offset(cx, deckHigh), Offset(cx + span / 2, deckLow), Offset(cx + span / 2, canal), Offset(cx, canal)], stone);
  // The one wide arch under it (the water shows through), with a crease round its edge.
  final arch = Rect.fromLTRB(cx - span * 0.36, canal - 120, cx + span * 0.36, canal + 120);
  c.drawArc(arch, pi, pi, true, newPaint()..color = Color.lerp(look.sky, const Color(0xFF102028), 0.25)!);
  c.drawArc(arch, pi, pi, false, crease);
  for (final side in [-1.0, 1.0]) {
    final arcade = Rect.fromLTRB(cx + side * span * 0.08 - (side < 0 ? span * 0.34 : 0), deckLow - 110, cx + side * span * 0.08 + (side > 0 ? span * 0.34 : 0), deckLow - 20);
    _box(c, arcade, stone);
    for (var k = 0; k < 3; k++) {
      final ax = arcade.left + arcade.width * (k + 0.5) / 3;
      c.drawRect(Rect.fromLTWH(ax - 14, arcade.top + 30, 28, 60), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
    }
  }
  _box(c, Rect.fromLTRB(cx - span * 0.08, deckHigh - 150, cx + span * 0.08, deckHigh), stone);
  _two(c, [Offset(cx - span * 0.1, deckHigh - 150), Offset(cx, deckHigh - 200), Offset(cx, deckHigh - 150)], [Offset(cx, deckHigh - 200), Offset(cx + span * 0.1, deckHigh - 150), Offset(cx, deckHigh - 150)], stone);
  c.drawRect(Rect.fromLTWH(cx - 24, deckHigh - 120, 48, 100), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
  // The water, and striped mooring poles.
  c.drawRect(Rect.fromLTRB(0, canal, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF102028), 0.4)!);
  for (final x in [0.2, 0.26, 0.74, 0.8]) {
    for (var k = 0; k < 4; k++) {
      c.drawRect(Rect.fromLTWH(w * x - 4, canal - 90 + k * 22, 8, 11), newPaint()..color = k.isEven ? _pale(look, 0.2) : stone.far2);
    }
  }
}

// --- Thousand Pools: endless pale dunes in long curved waves, a dark still pool in every dip ---

/// The dune crests (x, y), for a sky of [size].
List<Offset> duneCrests(Size size) => [
      for (var i = 0; i < 6; i++) Offset(size.width * (0.05 + i * 0.19), size.height * (0.46 + 0.05 * ((i * 2) % 3))),
    ];

void _thousandPools(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final sand = _hued(look, const Color(0xFFB0A68C), const Color(0xFF8C846E), 0.26);
  // Three rows of dunes, the far ones fainter, each crest lit on one side, a dark pool in each dip.
  for (final (row, fade) in [(0.0, 0.45), (0.12, 0.25), (0.24, 0.05)]) {
    final l = _faded(sand, fade);
    final crests = [for (final p in duneCrests(size)) Offset(p.dx + row * w * 0.6, p.dy + row * h)];
    for (var i = 0; i < crests.length; i++) {
      final p = crests[i], left = p.dx - w * 0.12, right = p.dx + w * 0.11;
      _two(c, [Offset(left, h), Offset(left + w * 0.04, p.dy + 50), p, Offset(p.dx, h)], [p, Offset(right - w * 0.03, p.dy + 60), Offset(right, h), Offset(p.dx, h)], l);
      c.drawLine(p, Offset(p.dx, p.dy + 40), crease);
      c.drawOval(Rect.fromCenter(center: Offset(right, p.dy + 120), width: w * 0.07, height: 18), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E2026), 0.5 - fade * 0.4)!);
    }
  }
}

// --- Three Sisters: three rock towers side by side on a cliff edge, each a different height, a forest valley below ---

/// The cliff's top and the towers' tops (x, y), for a sky of [size].
double sistersCliff(Size size) => size.height * 0.62;
List<Offset> sistersTops(Size size) => [Offset(size.width * 0.38, size.height * 0.26), Offset(size.width * 0.48, size.height * 0.33), Offset(size.width * 0.57, size.height * 0.40)];

void _threeSisters(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, cliff = sistersCliff(size);
  final rock = _hued(look, const Color(0xFF8C7462), const Color(0xFF6C5A4C), 0.26), forest = Color.lerp(look.sky, _tint(look, const Color(0xFF3E5A48), 0.3), 0.55)!;
  // Straight cliffs behind, far and faint.
  _two(c, [Offset(0, cliff), Offset(0, cliff - 140), Offset(w * 0.3, cliff - 150), Offset(w * 0.3, cliff)], [Offset(w * 0.7, cliff), Offset(w * 0.7, cliff - 120), Offset(w, cliff - 130), Offset(w, cliff)], _faded(rock, 0.4));
  // The three rock towers, rounded at the top, stepped with ledges.
  for (final (i, top) in sistersTops(size).indexed) {
    final half = w * (0.04 - i * 0.004);
    _two(c, [Offset(top.dx - half, cliff + 40), Offset(top.dx - half * 1.1, top.dy + (cliff - top.dy) * 0.5), Offset(top.dx - half * 0.7, top.dy + 30), Offset(top.dx, top.dy), Offset(top.dx, cliff + 40)],
        [Offset(top.dx, top.dy), Offset(top.dx + half * 0.7, top.dy + 26), Offset(top.dx + half * 1.05, top.dy + (cliff - top.dy) * 0.55), Offset(top.dx + half, cliff + 40), Offset(top.dx, cliff + 40)], rock);
    for (var k = 1; k < 5; k++) {
      final y = top.dy + (cliff - top.dy) * k / 5;
      c.drawLine(Offset(top.dx - half, y), Offset(top.dx + half, y + 4), crease);
    }
  }
  // The cliff edge they stand on, and the wide forest valley below.
  _poly(c, [Offset(w * 0.3, cliff), Offset(w * 0.66, cliff), Offset(w * 0.7, cliff + 60), Offset(w * 0.28, cliff + 60)], rock.far2);
  c.drawRect(Rect.fromLTRB(0, cliff + 60, w, h), newPaint()..color = forest);
  for (var i = 0; i < 14; i++) {
    final x = w * i / 13, y = cliff + 80 + 20 * (i % 3);
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: w * 0.09, height: 40), newPaint()..color = Color.lerp(forest, look.sky, 0.2)!);
  }
}

// --- The live effects ---

void _paintLife12(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width;
  switch (id) {
    case 'foggate': // tiny car lights crawl along the road
      final road = gateRoad(size);
      for (var i = 0; i < 8; i++) {
        final going = i.isEven, x = going ? w * 0.1 + ((t * 40 + i * 140) % (w * 0.8)) : w * 0.9 - ((t * 34 + i * 150) % (w * 0.8));
        _life.color = skyCream.withValues(alpha: going ? 0.5 : 0.3);
        c.drawCircle(Offset(x, road + (going ? 5 : 11)), 2.5, _life);
      }
    case 'doublewalls': // torch-lights glow and fade in a few tower windows
      final (_, inner) = wallTops(size);
      for (final (i, x) in innerTowers(size).indexed) {
        if (i.isOdd) continue;
        _life.color = skyCream.withValues(alpha: 0.2 + 0.3 * (0.5 + 0.5 * sin(t * (1.1 + i * 0.3) + i)));
        c.drawRect(Rect.fromLTWH(x - 5, inner - 30, 10, 18), _life);
      }
    case 'rialtosteps': // a gondola slides slowly under the arch
      final canal = rialtoCanal(size), x = ((t * 16) % (w * 0.9)) + w * 0.05, y = canal + 26;
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.5)!;
      _shape
        ..reset()
        ..moveTo(x - 70, y - 10)
        ..quadraticBezierTo(x, y + 8, x + 70, y - 14)
        ..lineTo(x + 60, y - 4)
        ..lineTo(x - 60, y - 2)
        ..close();
      c.drawPath(_shape, _life);
      _life
        ..strokeWidth = 2
        ..color = Color.lerp(look.sky, look.light, 0.15)!;
      c.drawLine(Offset(x + 40, y - 8), Offset(x + 52, y - 50), _life); // (the gondolier's oar)
    case 'thousandpools': // thin lines of sand blow off the dune tops
      _life
        ..color = Color.lerp(look.sky, look.light, 0.22)!.withValues(alpha: 0.4)
        ..strokeWidth = 1.5;
      for (final (i, p) in duneCrests(size).indexed) {
        final drift = (t * 30 + i * 17) % 60;
        c.drawLine(Offset(p.dx + drift, p.dy - 2 - drift * 0.1), Offset(p.dx + drift + 26, p.dy - 4 - drift * 0.15), _life);
        c.drawLine(Offset(p.dx + drift * 0.6, p.dy + 4), Offset(p.dx + drift * 0.6 + 16, p.dy + 2), _life);
      }
    case 'threesisters': // a few cockatoo shapes glide across the valley
      final cliff = sistersCliff(size);
      _life.color = Color.lerp(look.sky, look.light, 0.3)!;
      for (var i = 0; i < 4; i++) {
        final x = ((t * (30 + i * 6) + i * 400) % (w + 200)) - 100, y = cliff + 40 + i * 30 + sin(t * 1.2 + i) * 10, flap = sin(t * 5 + i) * 6;
        _shape
          ..reset()
          ..moveTo(x - 14, y - flap)
          ..lineTo(x, y)
          ..lineTo(x + 14, y - flap)
          ..lineTo(x, y + 3)
          ..close();
        c.drawPath(_shape, _life);
      }
    default:
      _paintLife13(c, look, id, size, t);
  }
}
