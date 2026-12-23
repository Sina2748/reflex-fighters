part of 'folded_country_skies.dart';

// Task 12.2: five more second landmarks: Santorini's white caldera village, Cappadocia's cone rocks and balloons,
// Cologne Cathedral's twin spires (a cathedral: far off), the Aqueduct of Segovia and Amsterdam's canal houses.

/// Task 12.2's backdrop ids.
const backdrops12c = {'whitecaldera', 'balloonvalley', 'twinspires', 'aqueductrun', 'rooftopcanal'};

bool _paintSky9(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'whitecaldera':
      _whiteCaldera(c, look, size, crease);
    case 'balloonvalley':
      _balloonValley(c, look, size, crease);
    case 'twinspires':
      _twinSpires(c, look, size, crease);
    case 'aqueductrun':
      _aqueductRun(c, look, size, crease);
    case 'rooftopcanal':
      _rooftopCanal(c, look, size, crease);
    default:
      return _paintSky10(c, look, id, size, crease); // (Task 12.3)
  }
  return true;
}

// --- White Caldera: box houses and round domes stacked down a cliff, a bell arch, a round windmill, a dark bay ---

/// The bay's water line and the windmill's hub, for a sky of [size].
(double, Offset) calderaSpots(Size size) => (size.height * 0.82, Offset(size.width * 0.78, size.height * 0.3));

void _whiteCaldera(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (bay, hub) = calderaSpots(size);
  // The dark caldera cliff falling to the bay, the far rim across the water.
  _poly(c, [Offset(0, bay), Offset(0, bay - 40), Offset(w, bay - 70), Offset(w, bay)], _faded(look, 0.6).far2);
  _two(c, [Offset(0, bay), Offset(0, h * 0.2), Offset(w * 0.4, h * 0.24), Offset(w * 0.62, h * 0.5), Offset(w * 0.5, bay)],
      [Offset(w * 0.62, h * 0.5), Offset(w, h * 0.22), Offset(w, bay), Offset(w * 0.5, bay)], _faded(ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF5E4A44), 0.3), far2: _tint(look, const Color(0xFF4A3A36), 0.25), light: look.light, mid: look.mid, dark: look.dark), 0.1));
  c.drawRect(Rect.fromLTRB(0, bay, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!);
  // White box houses stacked down the cliff in rows, some with round slate-blue domes.
  final white = ArenaLook(sky: look.sky, far: _pale(look, 0.1), far2: _pale(look, 0.02), light: look.light, mid: look.mid, dark: look.dark);
  final dome = _tint(look, const Color(0xFF5E6E86), 0.35); // (slate grey-blue: never the fighters' bright blue)
  for (var row = 0; row < 6; row++) {
    final y = h * (0.3 + row * 0.08);
    var x = w * (0.02 + row * 0.035);
    for (var i = 0; x < w * (0.5 + row * 0.05); i++) {
      final bw = 70.0 + 24 * ((i + row) % 3), bh = h * 0.08 + 6 * ((i + row) % 2);
      final r = Rect.fromLTWH(x, y - bh, bw, bh);
      x += bw + 4 + 30 * ((i * 3 + row) % 4 == 0 ? 1 : 0); // (packed tight, a stair or alley now and then)
      _box(c, r, white);
      c.drawRect(Rect.fromLTWH(r.left + bw * 0.3, r.top + 18, 12, 18), newPaint()..color = Color.lerp(look.sky, white.far2, 0.3)!);
      c.drawLine(r.topLeft, r.topRight, crease);
      if ((i + row) % 3 == 0) {
        c.drawArc(Rect.fromCenter(center: Offset(r.center.dx, r.top), width: bw * 0.7, height: bw * 0.7), pi, pi, true, newPaint()..color = dome);
      }
    }
  }
  // The bell arch: a white wall with three open arches and a little cross-less top.
  final arch = Rect.fromLTWH(w * 0.56, h * 0.22, 90, 130);
  _box(c, arch, white);
  for (final (dx, dy) in [(16.0, 30.0), (52.0, 30.0), (34.0, 80.0)]) {
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(arch.left + dx, arch.top + dy, 22, 34), topLeft: const Radius.circular(11), topRight: const Radius.circular(11)), newPaint()..color = look.sky);
  }
  // The round windmill on the ridge (its sails turn: the live effect).
  _box(c, Rect.fromCenter(center: hub.translate(0, 70), width: 70, height: 140), white);
  _two(c, [Offset(hub.dx - 44, hub.dy + 4), Offset(hub.dx, hub.dy - 40), Offset(hub.dx, hub.dy + 4)], [Offset(hub.dx, hub.dy - 40), Offset(hub.dx + 44, hub.dy + 4), Offset(hub.dx, hub.dy + 4)], _faded(look, 0.1));
}

// --- Balloon Valley: cone rocks with little windows and pointed caps, hot-air balloons at different heights ---

/// The valley floor, for a sky of [size].
double balloonGround(Size size) => size.height * 0.8;

/// Balloon [i]'s colour (muted: no bright blue, red-orange or yellow).
Color _balloonColour(ArenaLook look, int i) =>
    _tint(look, const [Color(0xFF8A6A7A), Color(0xFF6A7A6A), Color(0xFF8A7A5E), Color(0xFF6E6A88), Color(0xFF7A5E5A)][i % 5], 0.42);

/// A hot-air balloon: an envelope (a rounded drop) and a small basket under it, at [p] (the envelope's middle), [r] wide,
/// drawn with [path] (reset first: the live effect passes its shared one, so nothing is made per frame).
void _balloon(Canvas c, Offset p, double r, Paint paint, Path path) {
  path
    ..reset()
    ..moveTo(p.dx, p.dy + r * 1.3)
    ..cubicTo(p.dx - r * 1.4, p.dy + r * 0.4, p.dx - r * 1.1, p.dy - r * 1.2, p.dx, p.dy - r * 1.1)
    ..cubicTo(p.dx + r * 1.1, p.dy - r * 1.2, p.dx + r * 1.4, p.dy + r * 0.4, p.dx, p.dy + r * 1.3)
    ..close();
  c.drawPath(path, paint);
  c.drawRect(Rect.fromCenter(center: p.translate(0, r * 1.6), width: r * 0.4, height: r * 0.3), paint);
}

void _balloonValley(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, ground = balloonGround(size);
  final rock = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFFA08A70), 0.2), far2: _tint(look, const Color(0xFF7E6A56), 0.12), light: look.light, mid: look.mid, dark: look.dark);
  // Big balloons high up (cached), muted.
  for (final (i, (x, y, r)) in [(0.14, 0.16, 46.0), (0.4, 0.1, 54.0), (0.66, 0.2, 40.0), (0.9, 0.12, 50.0)].indexed) {
    _balloon(c, Offset(w * x, h * y), r, newPaint()..color = _balloonColour(look, i), Path());
    c.drawLine(Offset(w * x, h * y - r * 1.1), Offset(w * x, h * y + r * 1.3), crease); // (a gore seam)
  }
  // The valley: low ridges behind, then the cone rocks (chimneys) with pointed dark caps and little windows.
  _two(c, [Offset(0, ground), Offset(0, ground - 160), Offset(w * 0.3, ground - 220), Offset(w * 0.5, ground)], [Offset(w * 0.5, ground), Offset(w * 0.7, ground - 200), Offset(w, ground - 140), Offset(w, ground)], _faded(rock, 0.45));
  for (final (x, tall, wide) in [(0.1, 330.0, 120.0), (0.22, 420.0, 140.0), (0.34, 280.0, 110.0), (0.62, 380.0, 130.0), (0.74, 460.0, 150.0), (0.88, 300.0, 120.0), (0.48, 240.0, 100.0)]) {
    final cx = w * x, top = ground - tall;
    _two(c, [Offset(cx - wide / 2, ground), Offset(cx - wide * 0.18, top + 40), Offset(cx, top + 30), Offset(cx, ground)], [Offset(cx, top + 30), Offset(cx + wide * 0.18, top + 40), Offset(cx + wide / 2, ground), Offset(cx, ground)], rock);
    _poly(c, [Offset(cx - wide * 0.26, top + 44), Offset(cx, top - 20), Offset(cx + wide * 0.26, top + 44)], rock.far2); // the cap
    for (var k = 0; k < 3; k++) {
      c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(cx - 8 + (k - 1) * 18, ground - tall * (0.3 + k * 0.17), 12, 16), topLeft: const Radius.circular(6), topRight: const Radius.circular(6)),
          newPaint()..color = Color.lerp(look.sky, rock.far2, 0.2)!);
    }
  }
  c.drawRect(Rect.fromLTRB(0, ground, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
}

// --- Twin Spires: two matching, very tall lacework spires over a dark front, a pointed door, a round window ---

/// The two spires' x and their tops, and the front's top, for a sky of [size].
(double, double, double, double) spiresSpots(Size size) => (size.width * 0.42, size.width * 0.58, size.height * 0.06, size.height * 0.5);

void _twinSpires(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, ground = h * 0.84;
  final (xa, xb, tip, front) = spiresSpots(size);
  final stone = _faded(look, 0.05);
  // The dark west front between and under the towers.
  _box(c, Rect.fromLTRB(xa - 120, front, xb + 120, ground), stone);
  c.drawPath(Path()
    ..moveTo(w * 0.5 - 50, ground)
    ..lineTo(w * 0.5 - 50, ground - 150)
    ..lineTo(w * 0.5, ground - 230)
    ..lineTo(w * 0.5 + 50, ground - 150)
    ..lineTo(w * 0.5 + 50, ground)
    ..close(), newPaint()..color = look.sky); // the pointed door
  c.drawCircle(Offset(w * 0.5, front + 90), 46, newPaint()..color = Color.lerp(look.sky, look.far2, 0.4)!); // the round window
  c.drawCircle(Offset(w * 0.5, front + 90), 46, crease);
  // Each tower: a tall square base with tall pointed windows, then the open lacework spire.
  for (final x in [xa, xb]) {
    _box(c, Rect.fromLTRB(x - 90, front - 160, x + 90, ground), stone);
    for (var k = 0; k < 3; k++) {
      final y = front - 120 + k * 150;
      c.drawPath(Path()
        ..moveTo(x - 20, y + 110)
        ..lineTo(x - 20, y + 20)
        ..lineTo(x, y)
        ..lineTo(x + 20, y + 20)
        ..lineTo(x + 20, y + 110)
        ..close(), newPaint()..color = Color.lerp(look.sky, stone.far2, 0.3)!);
    }
    final base = front - 160;
    _two(c, [Offset(x - 90, base), Offset(x - 6, tip + 20), Offset(x, tip), Offset(x, base)], [Offset(x, tip), Offset(x + 6, tip + 20), Offset(x + 90, base), Offset(x, base)], stone);
    for (var k = 1; k < 7; k++) { // (the lacework: rings of open tracery up the spire)
      final y = base - (base - tip) * k / 7, half = 90 * (1 - k / 7);
      c.drawLine(Offset(x - half, y), Offset(x + half, y), crease);
      c.drawCircle(Offset(x, y + (base - tip) / 14), half * 0.25, newPaint()..color = Color.lerp(look.sky, stone.far2, 0.4)!);
    }
    for (var k = 0; k < 6; k++) { // (the pinnacles along its edges)
      final y = base - (base - tip) * (k + 0.5) / 7, half = 90 * (1 - (k + 0.5) / 7);
      _poly(c, [Offset(x - half - 8, y + 10), Offset(x - half - 2, y - 14), Offset(x - half + 4, y + 10)], stone.far);
      _poly(c, [Offset(x + half - 4, y + 10), Offset(x + half + 2, y - 14), Offset(x + half + 8, y + 10)], stone.far2);
    }
  }
  c.drawRect(Rect.fromLTRB(0, ground, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
}

// --- Aqueduct Run: a very tall, thin stone bridge of two rows of arches crossing the whole view, low town roofs ---

/// The town's roof line and the aqueduct's top, for a sky of [size].
(double, double) aqueductSpots(Size size) => (size.height * 0.72, size.height * 0.2);

/// The town's window lights (the live effect blinks them on one by one): window [i]'s spot.
Offset aqueductWindow(Size size, int i) {
  final (roofs, _) = aqueductSpots(size);
  return Offset(size.width * (0.05 + ((i * 0.618) % 1) * 0.9), roofs + 50 + (i % 3) * 36);
}

void _aqueductRun(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (roofs, top) = aqueductSpots(size);
  final stone = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF8E7E66), 0.2), far2: _tint(look, const Color(0xFF6E6250), 0.14), light: look.light, mid: look.mid, dark: look.dark);
  // The aqueduct: a channel on top, a row of small arches over a row of very tall ones, crossing the whole view.
  final mid = top + 140, span = 96.0;
  _box(c, Rect.fromLTRB(0, top, w, top + 26), stone);
  for (var x = -span / 2; x < w + span; x += span) {
    // upper row: small arches
    _two(c, [Offset(x, top + 26), Offset(x + 14, top + 26), Offset(x + 14, mid), Offset(x, mid)], [Offset(x + span - 14, top + 26), Offset(x + span, top + 26), Offset(x + span, mid), Offset(x + span - 14, mid)], stone);
    c.drawArc(Rect.fromLTWH(x + 14, top + 40, span - 28, 60), pi, pi, false, crease);
    // lower row: tall thin piers to the ground
    _two(c, [Offset(x - 4, mid), Offset(x + 22, mid), Offset(x + 18, h), Offset(x, h)], [Offset(x + span - 22, mid), Offset(x + span + 4, mid), Offset(x + span, h), Offset(x + span - 18, h)], stone);
  }
  _box(c, Rect.fromLTRB(0, mid, w, mid + 18), stone); // (the ledge between the rows)
  // Low town roofs in front.
  final town = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF7A5A4A), 0.3), far2: _tint(look, const Color(0xFF5E4A3E), 0.24), light: look.light, mid: look.mid, dark: look.dark);
  for (var i = 0; i < 12; i++) {
    final x = w * i / 11 - 40, bw = 150.0, peak = roofs - 30 - 20 * ((i * 7) % 3);
    _box(c, Rect.fromLTRB(x, roofs, x + bw, h), _faded(town, 0.1));
    _two(c, [Offset(x - 8, roofs), Offset(x + bw / 2, peak), Offset(x + bw / 2, roofs)], [Offset(x + bw / 2, peak), Offset(x + bw + 8, roofs), Offset(x + bw / 2, roofs)], town);
  }
  for (var i = 0; i < 18; i++) {
    c.drawRect(Rect.fromCenter(center: aqueductWindow(size, i), width: 12, height: 16), newPaint()..color = Color.lerp(look.sky, town.far2, 0.2)!);
  }
}

// --- Rooftop Canal: narrow tall canal houses with stepped and bell gables, each a different height, a canal ---

/// The canal's water line, for a sky of [size].
double canalWater(Size size) => size.height * 0.74;

/// House [i]'s left edge, width and roof height (fractions of the sky), left to right.
const _canalHouses = [(0.04, 0.08, 0.44), (0.12, 0.07, 0.36), (0.19, 0.09, 0.5), (0.28, 0.07, 0.4), (0.35, 0.08, 0.46), (0.57, 0.08, 0.42), (0.65, 0.07, 0.52), (0.72, 0.09, 0.38), (0.81, 0.07, 0.48), (0.88, 0.08, 0.42)];

void _rooftopCanal(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, water = canalWater(size);
  final brick = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF7A5446), 0.2), far2: _tint(look, const Color(0xFF5E4238), 0.14), light: look.light, mid: look.mid, dark: look.dark);
  final light = skyCream.withValues(alpha: 0.3);
  for (final (i, (x0, bw, tall)) in _canalHouses.indexed) {
    final l = w * x0, r = l + w * bw, top = water - h * tall, cx = (l + r) / 2;
    _box(c, Rect.fromLTRB(l, top, r, water), i.isEven ? brick : _faded(brick, -0.1));
    if (i % 3 == 0) {
      // A stepped gable.
      for (var k = 0; k < 3; k++) {
        final inset = (r - l) * (0.12 + k * 0.14);
        c.drawRect(Rect.fromLTRB(l + inset, top - 24 * (k + 1), r - inset, top - 24 * k), newPaint()..color = k.isEven ? brick.far : brick.far2);
      }
    } else {
      // A bell gable: rounded shoulders up to a small peak.
      _poly(c, [Offset(l + 6, top), Offset(l + (r - l) * 0.2, top - 30), Offset(cx - 12, top - 40), Offset(cx, top - 70), Offset(cx + 12, top - 40), Offset(r - (r - l) * 0.2, top - 30), Offset(r - 6, top)], i.isOdd ? brick.far2 : brick.far);
    }
    for (var row = 0; row < 4; row++) {
      for (var k = 0; k < 2; k++) {
        final win = Rect.fromLTWH(l + (r - l) * (0.2 + k * 0.4), top + 30 + row * 70, (r - l) * 0.22, 40);
        if (win.bottom > water - 20) continue;
        c.drawRect(win, newPaint()..color = (row + k + i) % 4 == 0 ? light : Color.lerp(look.sky, brick.far2, 0.3)!);
      }
    }
  }
  // The canal and the small arched bridge in the gap between the houses.
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  final bl = w * 0.43, br = w * 0.57;
  c.drawRect(Rect.fromLTRB(bl - 20, water - 30, br + 20, water + 30), newPaint()..color = brick.far2);
  c.drawArc(Rect.fromCenter(center: Offset(w * 0.5, water + 30), width: (br - bl) * 0.8, height: 90), pi, pi, true,
      newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!); // (the arch over the water)
  c.drawLine(Offset(bl - 20, water - 30), Offset(br + 20, water - 30), crease);
}

// --- The live effects ---

void _paintLife9(Canvas c, ArenaLook look, String id, Size size, double t) {
  switch (id) {
    case 'whitecaldera': // the windmill's sails turning slowly
      final (_, hub) = calderaSpots(size);
      _life
        ..color = Color.lerp(look.far2, look.light, 0.3)!
        ..strokeWidth = 3;
      for (var k = 0; k < 6; k++) {
        final a = t * 0.5 + k * pi / 3, tip = hub + Offset(cos(a), sin(a)) * 90;
        c.drawLine(hub, tip, _life);
        _shape
          ..reset()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(hub.dx + cos(a + 0.18) * 60, hub.dy + sin(a + 0.18) * 60)
          ..lineTo(hub.dx + cos(a + 0.1) * 20, hub.dy + sin(a + 0.1) * 20)
          ..close();
        if (k.isEven) c.drawPath(_shape, _life); // (cloth on every other spar)
      }
    case 'balloonvalley': // far-away balloons rising and sinking slowly
      for (var i = 0; i < 5; i++) {
        final x = size.width * (0.08 + i * 0.2 + 0.05 * sin(i * 2.3)), y = size.height * (0.32 + 0.1 * (i % 2)) + sin(t * 0.25 + i * 1.7) * 40;
        _life.color = Color.lerp(_balloonColour(look, i + 2), look.sky, 0.35)!;
        _balloon(c, Offset(x, y), 20, _life, _shape);
      }
    case 'twinspires': // a few crows flapping between the spires
      final (xa, xb, tip, front) = spiresSpots(size);
      _life
        ..color = Color.lerp(look.sky, const Color(0xFF000000), 0.45)!
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < 5; i++) {
        final u = (t * (0.05 + i * 0.008) + i * 0.21) % 1, along = 0.5 - 0.5 * cos(2 * pi * u);
        final x = xa + (xb - xa) * along + sin(t * 0.7 + i) * 30, y = tip + (front - tip) * (0.3 + 0.12 * i) + sin(t * 1.3 + i * 2) * 20;
        final flap = sin(t * 9 + i * 1.7) * 8;
        _shape
          ..reset()
          ..moveTo(x - 14, y - flap)
          ..lineTo(x, y + 4)
          ..lineTo(x + 14, y - flap);
        c.drawPath(_shape, _life);
      }
      _life.style = PaintingStyle.fill;
    case 'aqueductrun': // small cream window lights blinking on in the town, one by one
      const n = 12, step = 1.6;
      final lit = (t / step).floor();
      for (var k = 0; k < 6; k++) {
        final i = (lit - k) % n, age = t - (lit - k) * step;
        _life.color = skyCream.withValues(alpha: (0.5 * min(1.0, age / 0.8) * (1 - k / 6)).clamp(0.0, 0.5));
        c.drawRect(Rect.fromCenter(center: aqueductWindow(size, i), width: 12, height: 16), _life);
      }
    case 'rooftopcanal': // the window lights' reflections rippling in the canal
      final water = canalWater(size);
      _life
        ..color = skyCream.withValues(alpha: 0.2)
        ..strokeWidth = 3;
      for (var i = 0; i < 10; i++) {
        final (x0, bw, _) = _canalHouses[i];
        final x = size.width * (x0 + bw * 0.4) + sin(t * 1.4 + i * 2.1) * 6, y = water + 20 + (i % 3) * 18;
        final half = 10 + 6 * sin(t * 1.9 + i);
        c.drawLine(Offset(x - half, y), Offset(x + half, y), _life);
      }
    default:
      _paintLife10(c, look, id, size, t); // (Task 12.3)
  }
}
