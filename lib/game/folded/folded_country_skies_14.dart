part of 'folded_country_skies.dart';

// Task 13.4: the Puente Nuevo over Ronda's gorge, the Magere Brug in Amsterdam, the floating market at Damnoen Saduak,
// the wind towers of Yazd, and the hillside lifts of Valparaíso.

/// Task 13.4's backdrop ids.
const backdrops13d = {'deepgorge', 'skinnybridge', 'floatingmarket', 'windcatchers', 'paintedhill'};

bool _paintSky14(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'deepgorge':
      _deepGorge(c, look, size, crease);
    case 'skinnybridge':
      _skinnyBridge(c, look, size, crease);
    case 'floatingmarket':
      _floatingMarket(c, look, size, crease);
    case 'windcatchers':
      _windCatchers(c, look, size, crease);
    case 'paintedhill':
      _paintedHill(c, look, size, crease);
    default:
      return _paintSky15(c, look, id, size, crease);
  }
  return true;
}

// --- The Deep Gorge: a very tall stone bridge with one long narrow arch filling a gorge between two cliffs ---

/// The arch's opening (where the thin waterfall pours), for a sky of [size].
Rect gorgeArch(Size size) => Rect.fromLTRB(size.width * 0.46, size.height * 0.44, size.width * 0.54, size.height * 0.86);

void _deepGorge(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, arch = gorgeArch(size), deck = h * 0.3;
  final rock = _hued(look, const Color(0xFF7A6A58), const Color(0xFF5E5246), 0.26), stone = _hued(look, const Color(0xFF9A8C76), const Color(0xFF7A6E5E), 0.24);
  // The two cliffs, white houses along their edges.
  _two(c, [Offset(0, h), Offset(0, deck - 10), Offset(w * 0.34, deck), Offset(w * 0.4, h * 0.5), Offset(w * 0.42, h)], [Offset(w, h), Offset(w, deck - 20), Offset(w * 0.66, deck), Offset(w * 0.6, h * 0.5), Offset(w * 0.58, h)], rock);
  for (var i = 0; i < 6; i++) {
    for (final side in [-1.0, 1.0]) {
      final x = w * 0.5 + side * (w * 0.2 + i * w * 0.05), y = deck - 20 - 10 * (i % 2);
      _box(c, Rect.fromLTWH(x - 24, y - 30, 48, 34), ArenaLook(sky: look.sky, far: _pale(look, 0.26), far2: _pale(look, 0.18), light: look.light, mid: look.mid, dark: look.dark));
    }
  }
  // The bridge: a tall wall of stone filling the gorge, with the one long narrow arch and two small ones above.
  _two(c, [Offset(w * 0.38, deck), Offset(w * 0.5, deck), Offset(w * 0.5, h), Offset(w * 0.42, h)], [Offset(w * 0.5, deck), Offset(w * 0.62, deck), Offset(w * 0.58, h), Offset(w * 0.5, h)], stone);
  final dark = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!;
  c.drawRect(Rect.fromLTRB(arch.left, arch.top + arch.width / 2, arch.right, arch.bottom), newPaint()..color = dark);
  c.drawOval(Rect.fromLTRB(arch.left, arch.top, arch.right, arch.top + arch.width), newPaint()..color = dark);
  for (final x in [0.43, 0.57]) {
    c.drawRect(Rect.fromCenter(center: Offset(w * x, deck + 60), width: 22, height: 40), newPaint()..color = dark);
  }
  for (var k = 1; k < 6; k++) {
    c.drawLine(Offset(w * 0.4, deck + (h - deck) * k / 6), Offset(arch.left, deck + (h - deck) * k / 6), crease);
    c.drawLine(Offset(arch.right, deck + (h - deck) * k / 6), Offset(w * 0.6, deck + (h - deck) * k / 6), crease);
  }
}

// --- Skinny Bridge: a thin white wooden drawbridge with two tall frames and hanging beams over still water ---

/// The water line and the bridge's lamps, for a sky of [size].
double skinnyWater(Size size) => size.height * 0.72;
List<Offset> skinnyLamps(Size size) => [for (var i = 0; i < 6; i++) Offset(size.width * (0.36 + i * 0.056), skinnyWater(size) - 64)];

void _skinnyBridge(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, water = skinnyWater(size), deck = water - 60;
  final white = ArenaLook(sky: look.sky, far: _pale(look, 0.3), far2: _pale(look, 0.2), light: look.light, mid: look.mid, dark: look.dark), house = _hued(look, const Color(0xFF6A5448), const Color(0xFF54443A), 0.24);
  // Narrow houses behind.
  for (var i = 0; i < 12; i++) {
    final x = w * (0.04 + i * 0.085), tall = h * (0.24 + 0.05 * (i % 3));
    _box(c, Rect.fromLTRB(x, deck - tall, x + w * 0.07, deck), _faded(house, 0.3));
    _poly(c, [Offset(x, deck - tall), Offset(x + w * 0.035, deck - tall - 40), Offset(x + w * 0.07, deck - tall)], _faded(house, 0.3).far2); // (the gables)
  }
  // The low arches either side, the deck, the two tall frames and their hanging beams.
  for (final x in [0.18, 0.26, 0.74, 0.82]) {
    c.drawArc(Rect.fromCenter(center: Offset(w * x, water), width: w * 0.07, height: 70), pi, pi, false, newPaint()..color = white.far2..style = PaintingStyle.stroke..strokeWidth = 8);
  }
  c.drawRect(Rect.fromLTRB(w * 0.14, deck, w * 0.86, deck + 12), newPaint()..color = white.far);
  for (final x in [0.42, 0.58]) {
    _box(c, Rect.fromLTRB(w * x - 40, deck - 220, w * x - 30, deck), white);
    _box(c, Rect.fromLTRB(w * x + 30, deck - 220, w * x + 40, deck), white);
    c.drawRect(Rect.fromLTRB(w * x - 50, deck - 230, w * x + 50, deck - 218), newPaint()..color = white.far);
    final beam = newPaint()
      ..color = white.far2
      ..strokeWidth = 6;
    c.drawLine(Offset(w * x - 100, deck - 200), Offset(w * x + 100, deck - 240), beam); // (the hanging beam, tilted)
    c.drawLine(Offset(w * x + 100, deck - 240), Offset(w * x + 100, deck - 10), crease);
  }
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF101A24), 0.4)!);
}

// --- Floating Market: a canal full of narrow long boats with round hats and fruit, shop houses on posts, palm trees ---

/// The canal's surface, for a sky of [size].
double marketCanal(Size size) => size.height * 0.74;

void _floatingMarket(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, canal = marketCanal(size);
  final wood = _hued(look, const Color(0xFF7A5E48), const Color(0xFF5E483A), 0.26), palm = _tint(look, const Color(0xFF3E5A40), 0.3);
  // Palm trees behind.
  for (final x in [0.06, 0.3, 0.52, 0.78, 0.95]) {
    final base = Offset(w * x, canal - 120), top = Offset(w * x + 20, canal - 380);
    c.drawLine(base, top, newPaint()..color = wood.far2..strokeWidth = 8);
    for (var k = 0; k < 6; k++) {
      final a = -pi + k * pi / 5;
      _poly(c, [top, top + Offset(cos(a) * 90, sin(a) * 30 + 30), top + Offset(cos(a) * 60, sin(a) * 20 + 10)], palm);
    }
  }
  // Wooden shop houses on posts along both banks.
  for (var i = 0; i < 4; i++) {
    for (final side in [0.0, 1.0]) {
      final x = side == 0 ? w * (0.02 + i * 0.1) : w * (0.62 + i * 0.1), r = Rect.fromLTRB(x, canal - 210, x + w * 0.09, canal - 60);
      _box(c, r, wood);
      _two(c, [Offset(r.left - 10, r.top), Offset(r.center.dx, r.top - 50), Offset(r.center.dx, r.top)], [Offset(r.center.dx, r.top - 50), Offset(r.right + 10, r.top), Offset(r.center.dx, r.top)], _faded(wood, -0.1));
      for (final px in [r.left + 6, r.right - 10]) {
        c.drawRect(Rect.fromLTRB(px, r.bottom, px + 5, canal + 20), newPaint()..color = wood.far2); // (the posts)
      }
    }
  }
  c.drawRect(Rect.fromLTRB(0, canal, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF1A2A20), 0.4)!);
  // Moored boats with round hats and fruit piles.
  for (var i = 0; i < 5; i++) {
    final x = w * (0.42 + i * 0.04), y = canal + 30 + 20 * (i % 2);
    _poly(c, [Offset(x - 60, y - 8), Offset(x + 60, y - 10), Offset(x + 44, y + 6), Offset(x - 44, y + 6)], wood.far2);
    c.drawOval(Rect.fromCenter(center: Offset(x - 10, y - 18), width: 34, height: 10), newPaint()..color = _pale(look, 0.2));
    c.drawCircle(Offset(x + 22, y - 14), 8, newPaint()..color = _tint(look, const Color(0xFF7A6A40), 0.3));
  }
}

// --- Wind Catchers: a brown desert town of flat roofs and small domes with many square wind towers ---

/// The town's roofline and the wind towers (x, top y), for a sky of [size].
double townRoof(Size size) => size.height * 0.64;
List<Offset> windTowers(Size size) => [for (var i = 0; i < 7; i++) Offset(size.width * (0.14 + i * 0.12), size.height * (0.30 + 0.06 * ((i * 2) % 3)))];

void _windCatchers(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, roof = townRoof(size);
  final mud = _hued(look, const Color(0xFF8C6E52), const Color(0xFF6C5442), 0.28), dark = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!;
  // Flat-roofed houses of different heights, with small domes.
  for (var i = 0; i < 14; i++) {
    final x = w * (0.02 + i * 0.07), top = roof + 20 * (i % 3) - 10;
    _box(c, Rect.fromLTRB(x, top, x + w * 0.072, h), _faded(mud, 0.1 * (i % 2)));
    if (i % 3 == 1) c.drawArc(Rect.fromCenter(center: Offset(x + w * 0.036, top), width: w * 0.05, height: 60), pi, pi, true, newPaint()..color = mud.far2);
  }
  // The square wind towers with tall thin slots at the top.
  for (final t in windTowers(size)) {
    final r = Rect.fromLTRB(t.dx - 26, t.dy, t.dx + 26, roof + 30);
    _box(c, r, mud);
    for (var k = 0; k < 3; k++) {
      c.drawRect(Rect.fromLTWH(r.left + 8 + k * 14, t.dy + 14, 6, 60), newPaint()..color = dark);
    }
    c.drawRect(Rect.fromLTRB(r.left - 4, t.dy - 8, r.right + 4, t.dy), newPaint()..color = mud.far2);
  }
}

// --- Painted Hill: steep hills of small box houses stacked up (dull, dusty colours), two slanted rail tracks, a harbour ---

/// The two rail tracks: (bottom, top), for a sky of [size].
List<(Offset, Offset)> hillTracks(Size size) {
  final w = size.width, h = size.height;
  return [(Offset(w * 0.3, h * 0.78), Offset(w * 0.4, h * 0.38)), (Offset(w * 0.66, h * 0.78), Offset(w * 0.58, h * 0.42))];
}

void _paintedHill(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  // The two steep hills.
  _two(c, [Offset(0, h * 0.8), Offset(w * 0.2, h * 0.4), Offset(w * 0.46, h * 0.32), Offset(w * 0.48, h * 0.8)], [Offset(w * 0.52, h * 0.8), Offset(w * 0.56, h * 0.36), Offset(w * 0.82, h * 0.42), Offset(w, h * 0.8)], _faded(look, 0.2));
  // Small box houses stacked up the slopes, in dull dusty colours.
  const dusty = [Color(0xFF8A6A60), Color(0xFF6A7A70), Color(0xFF8A7E5A), Color(0xFF6A6480)];
  var n = 0;
  for (var row = 0; row < 7; row++) {
    final y = h * (0.76 - row * 0.055);
    for (var i = 0; i < 9 - row; i++) {
      for (final side in [0, 1]) {
        final x = side == 0 ? w * (0.04 + row * 0.03 + i * 0.045) : w * (0.55 + i * 0.045);
        if (side == 1 && x > w * (0.98 - row * 0.03)) continue;
        final colour = _tint(look, dusty[n++ % dusty.length], 0.22);
        c.drawRect(Rect.fromLTWH(x, y - 34, w * 0.038, 34), newPaint()..color = colour);
        c.drawRect(Rect.fromLTWH(x + 8, y - 26, 8, 10), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
      }
    }
  }
  // The rail tracks.
  for (final (a, b) in hillTracks(size)) {
    c.drawLine(a, b, newPaint()..color = look.far2..strokeWidth = 6);
  }
  // The harbour below.
  c.drawRect(Rect.fromLTRB(0, h * 0.8, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF101C26), 0.4)!);
}

// --- The live effects ---

void _paintLife14(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width;
  switch (id) {
    case 'deepgorge': // a thin waterfall pours down under the arch
      final arch = gorgeArch(size);
      for (var i = 0; i < 6; i++) {
        final x = arch.center.dx - 12 + i * 5, fall = (t * 120 + i * 37) % (arch.height * 0.5);
        _life
          ..color = Color.lerp(look.sky, look.light, 0.25)!.withValues(alpha: 0.5)
          ..strokeWidth = 2;
        c.drawLine(Offset(x, arch.top + arch.width / 2 + fall), Offset(x, arch.top + arch.width / 2 + fall + 40), _life);
      }
    case 'skinnybridge': // the lamp dots along the bridge glow softly in turn, mirrored in the water
      final water = skinnyWater(size);
      for (final (i, lamp) in skinnyLamps(size).indexed) {
        final on = 0.5 + 0.5 * sin(t * 1.5 - i * 0.8);
        _life.color = skyCream.withValues(alpha: 0.25 + 0.3 * on);
        c.drawCircle(lamp, 4, _life);
        _life.color = skyCream.withValues(alpha: 0.1 + 0.15 * on);
        c.drawOval(Rect.fromCenter(center: Offset(lamp.dx, 2 * water - lamp.dy + 10), width: 6, height: 14), _life);
      }
    case 'floatingmarket': // two boats drift slowly past each other
      final canal = marketCanal(size);
      for (var i = 0; i < 2; i++) {
        final x = i == 0 ? ((t * 14) % (w + 200)) - 100 : w + 100 - ((t * 11 + 300) % (w + 200)), y = canal + 70 + i * 26;
        _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.45)!;
        _shape
          ..reset()
          ..moveTo(x - 70, y - 8)
          ..lineTo(x + 70, y - 10)
          ..lineTo(x + 52, y + 6)
          ..lineTo(x - 52, y + 6)
          ..close();
        c.drawPath(_shape, _life);
        _life.color = Color.lerp(look.sky, look.light, 0.2)!;
        c.drawOval(Rect.fromCenter(center: Offset(x, y - 18), width: 36, height: 10), _life); // (the round hat)
      }
    case 'windcatchers': // a few strips of cloth on the rooftops flutter
      final roof = townRoof(size);
      _life
        ..color = _tint(look, const Color(0xFF8A7A6A), 0.3)
        ..strokeWidth = 3;
      for (var i = 0; i < 5; i++) {
        final x = w * (0.1 + i * 0.19), y = roof - 6;
        c.drawLine(Offset(x, y), Offset(x + 30, y + sin(t * 4 + i * 1.7) * 8), _life);
        c.drawLine(Offset(x + 30, y + sin(t * 4 + i * 1.7) * 8), Offset(x + 56, y + sin(t * 4 + i * 1.7 + 1) * 10), _life);
      }
    case 'paintedhill': // one small cabin climbs a track while the other comes down
      for (final (i, (a, b)) in hillTracks(size).indexed) {
        final k = 0.5 + 0.5 * sin(t * 0.3 + i * pi), p = Offset.lerp(a, b, k)!;
        _life.color = Color.lerp(look.sky, look.light, 0.24)!;
        c.drawRect(Rect.fromCenter(center: p, width: 30, height: 20), _life);
      }
    default:
      _paintLife15(c, look, id, size, t);
  }
}
