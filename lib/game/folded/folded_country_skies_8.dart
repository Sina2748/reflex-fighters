part of 'folded_country_skies.dart';

// Task 12.1: five more second landmarks: the Leaning Tower of Pisa (a cathedral's bell tower: far off), Stonehenge,
// the Grand Canyon, Iguaçu Falls (the Devil's Throat) and the Twelve Apostles.

/// Task 12.1's backdrop ids.
const backdrops12b = {'offbalance', 'solsticestones', 'canyonedge', 'devilsthroat', 'twelvestacks'};

bool _paintSky8(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'offbalance':
      _offBalance(c, look, size, crease);
    case 'solsticestones':
      _solsticeStones(c, look, size, crease);
    case 'canyonedge':
      _canyonEdge(c, look, size, crease);
    case 'devilsthroat':
      _devilsThroat(c, look, size, crease);
    case 'twelvestacks':
      _twelveStacks(c, look, size, crease);
    default:
      return _paintSky9(c, look, id, size, crease); // (Task 12.2)
  }
  return true;
}

// --- Off Balance: the round tower with its rings of arches, leaning right, the cathedral roof low behind ---

/// The ground line and the cathedral roof's ridge ends (the pennants fly there), for a sky of [size].
(double, Offset, Offset) pisaSpots(Size size) {
  final ground = size.height * 0.8;
  return (ground, Offset(size.width * 0.2, ground - 250), Offset(size.width * 0.42, ground - 250));
}

void _offBalance(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (ground, ridgeA, ridgeB) = pisaSpots(size);
  final marble = ArenaLook(sky: look.sky, far: _pale(look, 0.16), far2: _pale(look, 0.04), light: look.light, mid: look.mid, dark: look.dark);
  // The green lawn and the cathedral: a long low nave with a pitched roof and a small dome, behind the tower.
  c.drawRect(Rect.fromLTRB(0, ground, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
  final nave = Rect.fromLTRB(ridgeA.dx - 120, ground - 190, ridgeB.dx + 120, ground);
  _box(c, nave, _faded(marble, 0.35));
  _two(c, [Offset(nave.left, nave.top), Offset(ridgeA.dx, ridgeA.dy), Offset(ridgeA.dx, nave.top)], [Offset(ridgeB.dx, ridgeB.dy), Offset(nave.right, nave.top), Offset(ridgeB.dx, nave.top)], _faded(marble, 0.35));
  _poly(c, [Offset(ridgeA.dx, ridgeA.dy), Offset(ridgeB.dx, ridgeB.dy), Offset(ridgeB.dx, nave.top), Offset(ridgeA.dx, nave.top)], _faded(marble, 0.35).far2);
  for (var i = 0; i < 9; i++) {
    final x = nave.left + 40 + i * (nave.width - 80) / 8;
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x - 9, nave.top + 50, 18, 46), topLeft: const Radius.circular(9), topRight: const Radius.circular(9)), newPaint()..color = look.sky);
  }
  // The tower: eight rings of small arches, a little bell storey on top, leaning clearly to the right.
  final cx = w * 0.64, r = 82.0, storey = 62.0;
  c.save();
  c.translate(cx, ground);
  c.rotate(0.09);
  for (var i = 0; i < 8; i++) {
    final y0 = -i * storey, y1 = y0 - storey, half = i == 7 ? r * 0.72 : r;
    _box(c, Rect.fromLTRB(-half, y1, half, y0), marble);
    c.drawLine(Offset(-half - 6, y1), Offset(half + 6, y1), crease);
    final n = i == 0 ? 5 : 7;
    for (var k = 0; k < n; k++) {
      final x = -half + (k + 0.5) * 2 * half / n;
      c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x - 7, y1 + 16, 14, storey - 24), topLeft: const Radius.circular(7), topRight: const Radius.circular(7)),
          newPaint()..color = Color.lerp(look.sky, marble.far2, 0.25)!);
    }
  }
  c.restore();
}

// --- Solstice Stones: a ring of standing stones, lintels on some, one fallen, a pale sun low between two ---

/// The grass line and the low sun (centre, radius), for a sky of [size].
(double, Offset, double) stonesSpots(Size size) => (size.height * 0.78, Offset(size.width * 0.5, size.height * 0.78 - 140), 70);

void _solsticeStones(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (grass, sun, sr) = stonesSpots(size);
  c.drawCircle(sun, sr, newPaint()..color = skyCream.withValues(alpha: 0.3));
  // Grey-green grass rolling away.
  _two(c, [Offset(0, h), Offset(0, grass - 30), Offset(w * 0.5, grass - 10), Offset(w * 0.5, h)], [Offset(w * 0.5, grass - 10), Offset(w, grass - 40), Offset(w, h), Offset(w * 0.5, h)],
      ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF5E6B58), 0.3), far2: _tint(look, const Color(0xFF4B5648), 0.25), light: look.light, mid: look.mid, dark: look.dark));
  final stone = ArenaLook(sky: look.sky, far: _pale(look, 0.05), far2: look.far2, light: look.light, mid: look.mid, dark: look.dark);
  final back = _faded(stone, 0.4);
  // The back half of the ring, smaller and fainter; the front stones big, in pairs under lintels.
  for (var i = 0; i < 9; i++) {
    final x = w * (0.18 + i * 0.08), top = grass - 150 - 20 * sin(i * 1.7);
    _box(c, Rect.fromLTRB(x - 20, top, x + 20, grass - 18), back);
  }
  void standing(double x, double tall, double wide, {double lean = 0}) {
    _two(c, [Offset(x - wide, grass), Offset(x - wide + 4 + lean, grass - tall), Offset(x + lean, grass - tall - 6), Offset(x, grass)],
        [Offset(x + lean, grass - tall - 6), Offset(x + wide - 4 + lean, grass - tall), Offset(x + wide, grass), Offset(x, grass)], stone);
  }

  for (final (x, tall, lintel) in [(0.2, 300.0, true), (0.36, 330.0, true), (0.64, 330.0, true), (0.8, 290.0, false)]) {
    final a = w * x - 56, b = w * x + 56;
    standing(a, tall, 34);
    standing(b, tall - 8, 34, lean: lintel ? 0 : 14);
    if (lintel) {
      _box(c, Rect.fromLTRB(a - 40, grass - tall - 40, b + 40, grass - tall), stone);
      c.drawLine(Offset(a - 40, grass - tall), Offset(b + 40, grass - tall), crease);
    }
  }
  // The great pair either side of the sun, and one fallen stone on the grass.
  standing(sun.dx - 120, 380, 38);
  standing(sun.dx + 120, 360, 38);
  _poly(c, [Offset(w * 0.5 - 160, grass + 30), Offset(w * 0.5 + 120, grass + 14), Offset(w * 0.5 + 130, grass + 60), Offset(w * 0.5 - 150, grass + 70)], stone.far2);
}

// --- Canyon Edge: layered canyon walls stepping down both sides to a thin river far below ---

/// The river (its centre and level) and the canyon's floor line, for a sky of [size].
(double, double) canyonRiver(Size size) => (size.width * 0.5, size.height * 0.82);

void _canyonEdge(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (rx, river) = canyonRiver(size);
  // Five layers each side, each a step lower and closer to the river, each a slightly different dull rust or rose.
  const hues = [Color(0xFF8A5A48), Color(0xFF94665A), Color(0xFF7E5244), Color(0xFF8E6052), Color(0xFF7A5A50)];
  for (var i = 0; i < 5; i++) {
    final top = h * (0.2 + i * 0.12), inner = w * (0.08 + i * 0.075);
    final layer = ArenaLook(sky: look.sky, far: _tint(look, hues[i], 0.16 + i * 0.02), far2: _tint(look, hues[i], 0.08 + i * 0.02), light: look.light, mid: look.mid, dark: look.dark);
    _two(c, [Offset(0, river), Offset(0, top), Offset(inner, top + 6), Offset(inner + 30, top + 40), Offset(inner + 30, river)],
        [Offset(w, river), Offset(w, top - 10), Offset(w - inner + 10, top), Offset(w - inner - 30, top + 40), Offset(w - inner - 30, river)], layer);
    c.drawLine(Offset(inner, top + 6), Offset(inner + 30, top + 40), crease);
    c.drawLine(Offset(w - inner + 10, top), Offset(w - inner - 30, top + 40), crease);
  }
  // The canyon floor and the thin river.
  c.drawRect(Rect.fromLTRB(0, river, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.2)!);
  _poly(c, [Offset(rx - 60, river), Offset(rx + 60, river), Offset(rx + 34, river + 30), Offset(rx + 90, h), Offset(rx - 20, h), Offset(rx - 40, river + 30)], Color.lerp(look.sky, look.light, 0.12)!);
}

// --- Devil's Throat: a horseshoe of tall falls dropping in three steps, mist at the foot, jungle on top ---

/// The three steps' lips (heights), the foot of the falls and the horseshoe's centre, for a sky of [size].
(List<double>, double, double) fallsSpots(Size size) => ([size.height * 0.2, size.height * 0.42, size.height * 0.6], size.height * 0.8, size.width * 0.5);

/// The falls' x spans, step by step (each step's water: a few separate sheets).
const _sheets = [(0.18, 0.3), (0.36, 0.46), (0.54, 0.64), (0.7, 0.82)];

void _devilsThroat(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (lips, foot, _) = fallsSpots(size);
  final rock = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF5A5040), 0.14), far2: _tint(look, const Color(0xFF473E33), 0.08), light: look.light, mid: look.mid, dark: look.dark);
  final water = Color.lerp(look.far2, look.light, 0.08)!;
  // Three cliff steps curving round, each lower one nearer.
  for (var i = 0; i < 3; i++) {
    final top = lips[i], bottom = i < 2 ? lips[i + 1] : foot, bow = 40.0 + i * 20;
    final step = Path()
      ..moveTo(0, top + bow)
      ..quadraticBezierTo(w * 0.5, top - bow, w, top + bow)
      ..lineTo(w, bottom + bow)
      ..quadraticBezierTo(w * 0.5, bottom - bow, 0, bottom + bow)
      ..close();
    c.drawPath(step, newPaint()..color = i.isEven ? rock.far : rock.far2);
    // The water sheets pouring over this step.
    for (final (a, b) in _sheets) {
      final x0 = w * (a + i * 0.01), x1 = w * (b - i * 0.01);
      _poly(c, [Offset(x0, top + bow * 0.3), Offset(x1, top + bow * 0.3), Offset(x1 + 6, bottom + bow * 0.4), Offset(x0 - 6, bottom + bow * 0.4)], water);
      for (var k = 1; k < 4; k++) {
        final x = x0 + (x1 - x0) * k / 4;
        c.drawLine(Offset(x, top + bow * 0.3 + 10), Offset(x + 3, bottom + bow * 0.4 - 6), crease); // (the flow)
      }
      c.drawLine(Offset(x0, top + bow * 0.3), Offset(x1, top + bow * 0.3), crease); // (the lip)
    }
  }
  // The jungle along the top edge, and the misty pool at the foot.
  for (var i = 0; i < 22; i++) {
    final x = w * ((i * 0.618) % 1), r = 34 + 30 * ((i * 0.37) % 1);
    c.drawCircle(Offset(x, lips[0] + 30 - r * 0.8), r, newPaint()..color = _tint(look, const Color(0xFF3E5A3E), i.isEven ? 0.18 : 0.12));
  }
  c.drawRect(Rect.fromLTRB(0, foot + 30, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
}

// --- Twelve Stacks: tall crooked limestone pillars in the sea beside a long cliff, smaller into the distance ---

/// The sea line and the pillars (x, width, height), near to far, for a sky of [size].
(double, List<(double, double, double)>) stacksSpots(Size size) {
  final w = size.width, sea = size.height * 0.76;
  return (sea, [(w * 0.3, 110.0, 420.0), (w * 0.45, 90.0, 340.0), (w * 0.57, 74.0, 280.0), (w * 0.67, 60.0, 220.0), (w * 0.75, 48.0, 170.0), (w * 0.81, 38.0, 130.0)]);
}

void _twelveStacks(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (sea, pillars) = stacksSpots(size);
  final lime = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFFA08A66), 0.28), far2: _tint(look, const Color(0xFF7E6A50), 0.2), light: look.light, mid: look.mid, dark: look.dark);
  // The long cliff on the left, running away into the distance.
  _two(c, [Offset(0, sea), Offset(0, sea - 470), Offset(w * 0.12, sea - 440), Offset(w * 0.18, sea)], [Offset(w * 0.12, sea - 440), Offset(w * 0.6, sea - 150), Offset(w * 0.9, sea - 60), Offset(w * 0.9, sea), Offset(w * 0.18, sea)], _faded(lime, 0.25));
  c.drawRect(Rect.fromLTRB(0, sea, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  // The pillars: crooked, narrower at the top, banded; the near ones big.
  for (final (i, (x, pw, ph)) in pillars.indexed) {
    final l = _faded(lime, i * 0.08), lean = (i.isEven ? 1 : -1) * pw * 0.12;
    _two(c, [Offset(x - pw / 2, sea), Offset(x - pw * 0.42 + lean, sea - ph * 0.6), Offset(x - pw * 0.3 + lean * 1.5, sea - ph), Offset(x + lean, sea - ph - 8), Offset(x, sea)],
        [Offset(x + lean, sea - ph - 8), Offset(x + pw * 0.34 + lean * 1.5, sea - ph * 0.96), Offset(x + pw * 0.44 + lean, sea - ph * 0.5), Offset(x + pw / 2, sea), Offset(x, sea)], l);
    for (var k = 1; k < 4; k++) {
      final y = sea - ph * k / 4;
      c.drawLine(Offset(x - pw * 0.45 + lean * k / 4, y), Offset(x + pw * 0.45 + lean * k / 4, y), crease);
    }
  }
}

// --- The live effects ---

void _paintLife8(Canvas c, ArenaLook look, String id, Size size, double t) {
  switch (id) {
    case 'offbalance': // two small pennants fluttering on the cathedral roof
      final (_, a, b) = pisaSpots(size);
      _life
        ..color = Color.lerp(look.far2, look.light, 0.35)!
        ..strokeWidth = 2;
      for (final (i, p) in [a, b].indexed) {
        c.drawLine(p, p.translate(0, -50), _life);
        final flap = sin(t * 5 + i * 1.7) * 6, tip = sin(t * 7 + i) * 8;
        _shape
          ..reset()
          ..moveTo(p.dx, p.dy - 50)
          ..lineTo(p.dx + 34, p.dy - 44 + flap + tip)
          ..lineTo(p.dx, p.dy - 36)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'solsticestones': // the low sun's light shifting slowly between the stones: a soft cream band
      final (grass, sun, sr) = stonesSpots(size);
      final x = sun.dx + sin(t * 0.18) * 90;
      _life.color = skyCream.withValues(alpha: 0.08);
      _shape
        ..reset()
        ..moveTo(x - sr * 0.6, sun.dy)
        ..lineTo(x + sr * 0.6, sun.dy)
        ..lineTo(x + 80, grass + 60)
        ..lineTo(x - 80, grass + 60)
        ..close();
      c.drawPath(_shape, _life);
    case 'canyonedge': // thin heat-shimmer lines rising slowly from the canyon floor
      final (rx, river) = canyonRiver(size);
      _life
        ..color = skyCream.withValues(alpha: 0.1)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < 8; i++) {
        final x = rx + (i - 3.5) * 120, rise = (t * 14 + i * 37) % 260, y = river - rise;
        _shape
          ..reset()
          ..moveTo(x + sin(t * 2 + i) * 6, y)
          ..quadraticBezierTo(x + 12 + sin(t * 2.4 + i) * 6, y - 20, x + sin(t * 2.8 + i) * 6, y - 40);
        c.drawPath(_shape, _life);
      }
      _life.style = PaintingStyle.fill;
    case 'devilsthroat': // the falling water streaks slide down the falls; the mist at the foot breathes
      final (lips, foot, _) = fallsSpots(size);
      final w = size.width;
      _life
        ..color = skyCream.withValues(alpha: 0.18)
        ..strokeWidth = 2;
      for (var i = 0; i < 10; i++) {
        final (a, b) = _sheets[i % _sheets.length];
        final x = w * (a + (b - a) * ((i * 0.37) % 1)), span = foot - lips[0];
        final y = lips[0] + 40 + (t * (60 + (i % 3) * 15) + i * 71) % span;
        c.drawLine(Offset(x, y), Offset(x, y + 34), _life);
      }
      for (var i = 0; i < 2; i++) {
        _life.color = skyCream.withValues(alpha: 0.08 + 0.05 * sin(t * 0.6 + i * 2));
        c.drawOval(Rect.fromCenter(center: Offset(w * (0.36 + i * 0.3), foot + 20), width: 520 + 60 * sin(t * 0.5 + i), height: 90), _life);
      }
    case 'twelvestacks': // waves breaking white-cream at the pillars' feet now and then
      final (sea, pillars) = stacksSpots(size);
      for (final (i, (x, pw, _)) in pillars.indexed) {
        final phase = (t * 0.4 + i * 0.37) % 1, burst = phase < 0.3 ? sin(pi * phase / 0.3) : 0.0;
        if (burst <= 0) continue;
        _life.color = skyCream.withValues(alpha: 0.35 * burst);
        c.drawOval(Rect.fromCenter(center: Offset(x, sea - 6 * burst), width: pw * (1.1 + 0.5 * burst), height: 10 + 16 * burst), _life);
      }
    default:
      _paintLife9(c, look, id, size, t); // (Task 12.2)
  }
}
