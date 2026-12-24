part of 'folded_country_skies.dart';

// Task 13.10: the Lighthouse of Alexandria (the ancient wonder), the Giant's Causeway, Old Faithful in Yellowstone, the
// Arc de Triomphe, and Pompeii under Mount Vesuvius.

/// Task 13.10's backdrop ids.
const backdrops13j = {'lostlighthouse', 'giantsstairs', 'geyserfield', 'twelveroads', 'underthevolcano'};

bool _paintSky20(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'lostlighthouse':
      _lostLighthouse(c, look, size, crease);
    case 'giantsstairs':
      _giantsStairs(c, look, size, crease);
    case 'geyserfield':
      _geyserField(c, look, size, crease);
    case 'twelveroads':
      _twelveRoads(c, look, size, crease);
    case 'underthevolcano':
      _underTheVolcano(c, look, size, crease);
    default:
      return false;
  }
  return true;
}

// --- Lost Lighthouse: a giant three-part tower on a small island: a square bottom, an eight-sided middle, a round top ---

/// The light at the top, for a sky of [size].
Offset pharosLight(Size size) => Offset(size.width * 0.5, size.height * 0.2);

void _lostLighthouse(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, sea = h * 0.78, cx = w * 0.5, light = pharosLight(size);
  final stone = _hued(look, const Color(0xFF9A8E78), const Color(0xFF7A7060), 0.24);
  c.drawRect(Rect.fromLTRB(0, sea, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E1A22), 0.45)!);
  _box(c, Rect.fromLTRB(cx - w * 0.16, sea - 20, cx + w * 0.16, sea + 10), _faded(stone, 0.2)); // (the small island)
  _box(c, Rect.fromLTRB(cx - w * 0.08, h * 0.5, cx + w * 0.08, sea - 20), stone); // (the wide square bottom)
  _two(c, [Offset(cx - w * 0.05, h * 0.5), Offset(cx - w * 0.055, h * 0.34), Offset(cx, h * 0.33), Offset(cx, h * 0.5)], [Offset(cx, h * 0.33), Offset(cx + w * 0.055, h * 0.34), Offset(cx + w * 0.05, h * 0.5), Offset(cx, h * 0.5)], stone); // (the eight-sided middle)
  c.drawLine(Offset(cx - w * 0.025, h * 0.335), Offset(cx - w * 0.025, h * 0.5), crease);
  c.drawLine(Offset(cx + w * 0.025, h * 0.335), Offset(cx + w * 0.025, h * 0.5), crease);
  _box(c, Rect.fromLTRB(cx - w * 0.025, h * 0.23, cx + w * 0.025, h * 0.33), stone); // (the slim round top)
  for (var k = 0; k < 4; k++) {
    c.drawRect(Rect.fromLTWH(cx - 10, h * 0.55 + k * 50, 20, 26), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  }
  c.drawCircle(light, 14, newPaint()..color = skyCream.withValues(alpha: 0.45));
}

// --- Giant's Stairs: thousands of six-sided stone columns packed together like steps, going down into the sea ---

/// The sea's edge, for a sky of [size].
double causewaySea(Size size) => size.height * 0.78;

void _giantsStairs(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, sea = causewaySea(size);
  final stone = _hued(look, const Color(0xFF5A5A5E), const Color(0xFF46464A), 0.28);
  _poly(c, [Offset(0, h * 0.3), Offset(w * 0.45, h * 0.38), Offset(w * 0.6, sea), Offset(0, sea)], Color.lerp(look.sky, stone.far2, 0.5)!); // (the cliff behind)
  // The columns: six-sided tops at many heights, stepping down to the sea.
  for (var row = 0; row < 6; row++) {
    for (var i = 0; i < 14 - row; i++) {
      final x = w * (0.04 + i * 0.065 + row * 0.03), top = h * (0.5 + row * 0.05) + 18 * ((i * 7 + row * 3) % 4), r = 22.0;
      if (x > w * 0.95) continue;
      _box(c, Rect.fromLTRB(x - r, top, x + r, sea), _faded(stone, row * 0.04));
      c.drawPath(Path()..addPolygon([for (var k = 0; k < 6; k++) Offset(x + cos(k * pi / 3) * r, top + sin(k * pi / 3) * r * 0.4)], true), newPaint()..color = Color.lerp(stone.far, look.light, 0.08)!);
    }
  }
  c.drawRect(Rect.fromLTRB(0, sea, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E1820), 0.45)!);
}

// --- Geyser Field: a flat pale plain with one tall column of steam and water, small steam clouds, dark pines ---

/// The geyser's foot, for a sky of [size].
Offset geyserFoot(Size size) => Offset(size.width * 0.5, size.height * 0.76);

void _geyserField(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, foot = geyserFoot(size);
  // Dark pine trees behind.
  for (var i = 0; i < 18; i++) {
    final x = w * i / 17, top = h * (0.44 + 0.04 * (i % 3));
    _poly(c, [Offset(x - 26, foot.dy), Offset(x, top), Offset(x + 26, foot.dy)], Color.lerp(look.sky, const Color(0xFF14201A), 0.5)!);
  }
  // The flat pale plain, a mound round the geyser, small steam clouds.
  c.drawRect(Rect.fromLTRB(0, foot.dy, w, h), newPaint()..color = Color.lerp(look.sky, look.light, 0.12)!);
  c.drawOval(Rect.fromCenter(center: foot, width: 260, height: 40), newPaint()..color = _pale(look, 0.18));
  for (final x in [0.2, 0.34, 0.68, 0.84]) {
    c.drawOval(Rect.fromCenter(center: Offset(w * x, foot.dy - 14), width: 90, height: 30), newPaint()..color = Color.lerp(look.sky, look.light, 0.16)!.withValues(alpha: 0.6));
  }
}

// --- Twelve Roads: one massive square arch with a tall opening and a heavy flat top, wide tree-lined avenues ---

/// The road round the arch (where the car lights circle), for a sky of [size].
double archRoad(Size size) => size.height * 0.8;

void _twelveRoads(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, road = archRoad(size), cx = w * 0.5;
  final stone = _hued(look, const Color(0xFF9A8E7A), const Color(0xFF7A7062), 0.24), tree = Color.lerp(look.sky, const Color(0xFF1E2A20), 0.45)!;
  // The avenues of trees going away on both sides.
  for (var i = 0; i < 8; i++) {
    for (final side in [-1.0, 1.0]) {
      final x = cx + side * w * (0.24 + i * 0.035), r = 40.0 - i * 3;
      c.drawCircle(Offset(x, road - 40 - i * 6), r, newPaint()..color = tree);
    }
  }
  // The arch: a massive block with a tall opening and a heavy flat top.
  final body = Rect.fromLTRB(cx - w * 0.14, h * 0.3, cx + w * 0.14, road);
  _box(c, body, stone);
  _box(c, Rect.fromLTRB(body.left - 14, body.top - 40, body.right + 14, body.top + 10), stone);
  final dark = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!;
  c.drawRect(Rect.fromLTRB(cx - w * 0.05, h * 0.48, cx + w * 0.05, road), newPaint()..color = dark);
  c.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.48), width: w * 0.1, height: w * 0.1), newPaint()..color = dark);
  c.drawLine(Offset(body.left, h * 0.42), Offset(body.right, h * 0.42), crease);
  c.drawRect(Rect.fromLTRB(0, road, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.22)!);
}

// --- Under the Volcano: broken columns and low house walls of Pompeii, a wide two-topped volcano behind, smoke ---

/// The volcano's tops (the smoke rises from the higher one), for a sky of [size].
Offset vesuviusTop(Size size) => Offset(size.width * 0.46, size.height * 0.26);

void _underTheVolcano(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, top = vesuviusTop(size), ground = h * 0.78;
  final stone = _hued(look, const Color(0xFF8A7E6A), const Color(0xFF6A6050), 0.24);
  // The wide two-topped volcano filling the sky behind.
  _two(c, [Offset(w * 0.04, ground), Offset(w * 0.3, h * 0.36), Offset(top.dx, top.dy), Offset(top.dx, ground)], [Offset(top.dx, top.dy), Offset(w * 0.58, h * 0.34), Offset(w * 0.66, h * 0.3), Offset(w * 0.96, ground), Offset(top.dx, ground)], _faded(look, 0.25));
  // Broken columns and low house walls in front.
  for (var i = 0; i < 9; i++) {
    final x = w * (0.08 + i * 0.1), tall = 60.0 + 50 * ((i * 5) % 3);
    _box(c, Rect.fromLTRB(x - 12, ground - tall, x + 12, ground), stone);
    if (i.isEven) _box(c, Rect.fromLTRB(x + 20, ground - 50, x + w * 0.06, ground), _faded(stone, 0.15));
  }
  c.drawRect(Rect.fromLTRB(0, ground, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.24)!);
}

// --- The live effects ---

void _paintLife20(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width;
  switch (id) {
    case 'lostlighthouse': // a wide, faint cream light beam sweeps slowly round
      final light = pharosLight(size), a = t * 0.4, reach = w * 0.45 * cos(a);
      _life.color = skyCream.withValues(alpha: 0.08 * (0.5 + 0.5 * cos(a).abs()));
      _shape
        ..reset()
        ..moveTo(light.dx, light.dy - 6)
        ..lineTo(light.dx + reach, light.dy - 40)
        ..lineTo(light.dx + reach, light.dy + 40)
        ..lineTo(light.dx, light.dy + 6)
        ..close();
      c.drawPath(_shape, _life);
    case 'giantsstairs': // foam slides in and out between the lowest stones
      final sea = causewaySea(size);
      for (var i = 0; i < 8; i++) {
        final k = 0.5 + 0.5 * sin(t * 0.9 + i * 0.8), x = w * (0.5 + i * 0.06);
        _life.color = Color.lerp(look.sky, look.light, 0.3)!.withValues(alpha: 0.35 * k);
        c.drawOval(Rect.fromCenter(center: Offset(x, sea - 4 - 10 * k), width: 50, height: 8), _life);
      }
    case 'geyserfield': // the geyser shoots up, sinks and rests
      final foot = geyserFoot(size), cycle = t % 14, up = cycle < 3 ? cycle / 3 : (cycle < 6 ? 1 - (cycle - 3) / 3 : 0.0);
      if (up > 0.01) {
        final tall = 320 * up;
        _life.color = Color.lerp(look.sky, look.light, 0.24)!.withValues(alpha: 0.5);
        _shape
          ..reset()
          ..moveTo(foot.dx - 12, foot.dy)
          ..lineTo(foot.dx - 30, foot.dy - tall)
          ..lineTo(foot.dx + 30, foot.dy - tall)
          ..lineTo(foot.dx + 12, foot.dy)
          ..close();
        c.drawPath(_shape, _life);
        c.drawOval(Rect.fromCenter(center: Offset(foot.dx, foot.dy - tall), width: 120 * up + 40, height: 60 * up + 20), _life);
      }
    case 'twelveroads': // small car lights circle around the arch
      final road = archRoad(size);
      for (var i = 0; i < 8; i++) {
        final a = t * 0.5 + i * pi / 4, x = w * 0.5 + cos(a) * w * 0.2, y = road + 10 + sin(a) * 12;
        _life.color = skyCream.withValues(alpha: sin(a) > 0 ? 0.45 : 0.2);
        c.drawCircle(Offset(x, y), 3, _life);
      }
    case 'underthevolcano': // the smoke bends and dull ash flakes drift down
      final top = vesuviusTop(size);
      for (var i = 0; i < 6; i++) {
        final rise = (t * 12 + i * 40) % 220;
        _life.color = Color.lerp(look.sky, look.light, 0.18)!.withValues(alpha: 0.3 * (1 - rise / 220));
        c.drawOval(Rect.fromCenter(center: Offset(top.dx + rise * 0.8, top.dy - 10 - rise * 0.6), width: 40 + rise * 0.3, height: 16 + rise * 0.1), _life);
      }
      _life.color = Color.lerp(look.sky, look.light, 0.14)!;
      for (var i = 0; i < 6; i++) {
        final fall = (t * 20 + i * 130) % (size.height * 0.6);
        c.drawRect(Rect.fromCenter(center: Offset(w * (0.15 + i * 0.14) + sin(t + i) * 10, size.height * 0.1 + fall), width: 4, height: 3), _life);
      }
  }
}
