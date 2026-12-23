part of 'folded_country_skies.dart';

// Task 11.5: five more country skies: Cambodia (Angkor Wat, far off: a temple, no statues), Thailand (Wat Arun, far
// off: a temple, no statues), South Korea (Gyeongbokgung Palace), Iran (Persepolis) and Canada (the Peace Tower in
// Ottawa, not the CN Tower).

bool _paintSky5(Canvas c, ArenaLook look, String themeId, Size size, Paint crease) {
  switch (themeId) {
    case 'cambodia':
      _angkor(c, look, size, crease);
    case 'thailand':
      _watArun(c, look, size, crease);
    case 'korea':
      _gyeongbokgung(c, look, size, crease);
    case 'iran':
      _persepolis(c, look, size, crease);
    case 'canada':
      _peaceTower(c, look, size, crease);
    default:
      return _paintSky6(c, look, themeId, size, crease); // (Task 11.6)
  }
  return true;
}

/// A tower of stacked tiers narrowing to a rounded bud (a lotus-bud tower, or with [steep] a tall prang), [width]
/// wide at its foot on [base] at [cx], [height] tall, lit on the left, a crease under each tier.
void _budTower(Canvas c, ArenaLook look, Paint crease, double cx, double base, double width, double height, {int tiers = 6, double steep = 1}) {
  for (var i = 0; i < tiers; i++) {
    final u0 = i / tiers, u1 = (i + 1) / tiers;
    double half(double u) => width / 2 * (1 - pow(u, 1.0 / steep) * 0.82) * (1 + 0.3 * sin(u * pi)) * (1 + 0.06 * sin(u * pi * tiers).abs()); // (a bud: fuller in the middle, a lip on each tier)
    final y0 = base - height * 0.85 * u0, y1 = base - height * 0.85 * u1;
    final h0 = half(u0), h1 = half(u1);
    _two(c, [Offset(cx - h0, y0), Offset(cx - h1, y1), Offset(cx, y1), Offset(cx, y0)], [Offset(cx, y1), Offset(cx + h1, y1), Offset(cx + h0, y0), Offset(cx, y0)], look);
    c.drawLine(Offset(cx - h1, y1), Offset(cx + h1, y1), crease);
  }
  final top = base - height * 0.85, bud = width / 2 * 0.2;
  _two(c, [Offset(cx - bud, top), Offset(cx - bud * 0.6, top - height * 0.1), Offset(cx, top - height * 0.15), Offset(cx, top)],
      [Offset(cx, top - height * 0.15), Offset(cx + bud * 0.6, top - height * 0.1), Offset(cx + bud, top), Offset(cx, top)], look);
}

// --- Cambodia: Angkor Wat's five lotus-bud towers over long galleries, a still pond, tree roots at the sides ---

void _angkorTemple(Canvas c, ArenaLook look, Paint crease, Size size, double base) {
  final w = size.width, cx = w * 0.5;
  // The long galleries: a low wide wall with a row of small dark windows, and a higher inner one.
  final outer = Rect.fromLTRB(cx - 460, base - 80, cx + 460, base);
  _box(c, outer, look);
  for (var x = outer.left + 20; x < outer.right - 10; x += 34) {
    c.drawRect(Rect.fromLTWH(x, base - 56, 12, 22), newPaint()..color = Color.lerp(look.sky, look.far2, 0.35)!);
  }
  _box(c, Rect.fromLTRB(cx - 300, base - 150, cx + 300, base - 80), look);
  // Five towers: four smaller at the corners, the tallest in the middle.
  for (final (dx, tall, wide) in [(-230.0, 300.0, 110.0), (230.0, 300.0, 110.0), (-120.0, 340.0, 120.0), (120.0, 340.0, 120.0), (0.0, 400.0, 150.0)]) {
    _budTower(c, look, crease, cx + dx, base - 150, wide, tall);
  }
}

void _angkor(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, pond = h * 0.72;
  _angkorTemple(c, look, crease, size, pond);
  // The still pond with the temple mirrored in it.
  c.drawRect(Rect.fromLTRB(0, pond, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
  c.save();
  c.clipRect(Rect.fromLTRB(0, pond, w, h));
  c.translate(0, pond * 2);
  c.scale(1, -1);
  _angkorTemple(c, _faded(look, 0.65), newPaint()..color = const Color(0x00000000), size, pond);
  c.restore();
  // Giant tree roots framing both sides, snaking down from the top corners.
  final roots = newPaint()
    ..color = Color.lerp(look.sky, look.far2, 0.7)!
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (final s in [1.0, -1.0]) {
    final x0 = s > 0 ? w * 0.12 : w * 0.88; // (inside the part of the sky that is seen)
    for (var i = 0; i < 4; i++) {
      final p = Path()
        ..moveTo(x0, h * (0.05 + i * 0.08))
        ..cubicTo(x0 + s * (120 + i * 30), h * (0.2 + i * 0.1), x0 + s * (40 + i * 50), h * (0.5 + i * 0.05), x0 + s * (90 + i * 40), h * 0.9);
      c.drawPath(p, roots..strokeWidth = 26 - i * 5.0);
    }
  }
}

// --- Thailand: Wat Arun's tall steep prang with four smaller ones, by a wide river ---

/// The river's top edge (the long-tail boat drifts along it), for a sky of [size].
double watArunRiver(Size size) => size.height * 0.76;

void _watArun(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, river = watArunRiver(size), cx = w * 0.55;
  // A low terrace, the four smaller spires, then the tall central one, its surface all small shell-like folds.
  _box(c, Rect.fromLTRB(cx - 330, river - 40, cx + 330, river), look);
  for (final (dx, tall) in [(-250.0, 280.0), (250.0, 280.0), (-140.0, 340.0), (140.0, 340.0)]) {
    _budTower(c, look, crease, cx + dx, river - 40, 90, tall, tiers: 7, steep: 0.7);
  }
  _budTower(c, look, crease, cx, river - 40, 220, 540, tiers: 9, steep: 0.6);
  final shell = newPaint()
    ..color = Color.lerp(look.far2, look.light, 0.06)!
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  for (var i = 0; i < 34; i++) {
    final y = river - 70 - i * 13.0;
    final half = 110 * (1 - (i * 13 / 540) * 0.82) * 0.85;
    for (var x = -half; x < half - 8; x += 16) {
      c.drawArc(Rect.fromLTWH(cx + x, y, 14, 10), 0, pi, false, shell);
    }
  }
  // The wide river.
  c.drawRect(Rect.fromLTRB(0, river, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.28)!);
  c.drawLine(Offset(0, river + 30), Offset(w, river + 30), crease);
}

// --- South Korea: Gyeongbokgung's two-level hall, sweeping roofs, a rocky mountain behind ---

/// Where the paper lanterns hang (the live effect sways them), for a sky of [size].
List<Offset> lanternHooks(Size size) {
  final w = size.width, h = size.height;
  return [for (var i = 0; i < 6; i++) Offset(w * (0.3 + i * 0.08), h * 0.48)];
}

/// A sweeping roof: a wide band whose two ends curve up, [width] wide at [cx], its eaves at [y].
void _sweepRoof(Canvas c, ArenaLook look, Paint crease, double cx, double y, double width, double rise) {
  final half = width / 2;
  final lit = [Offset(cx - half - 30, y - 34), Offset(cx - half + 40, y), Offset(cx, y), Offset(cx, y - rise), Offset(cx - half + 60, y - rise * 0.7)];
  final shaded = [Offset(cx, y - rise), Offset(cx, y), Offset(cx + half - 40, y), Offset(cx + half + 30, y - 34), Offset(cx + half - 60, y - rise * 0.7)];
  _two(c, lit, shaded, look);
  c.drawLine(Offset(cx - half + 50, y - rise * 0.68), Offset(cx + half - 50, y - rise * 0.68), crease);
}

void _gyeongbokgung(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, base = h * 0.8, cx = w * 0.5;
  // The rocky mountain behind (faint, jagged).
  final far = _faded(look, 0.45);
  _two(c, [Offset(w * 0.1, base), Offset(w * 0.25, h * 0.36), Offset(w * 0.36, h * 0.3), Offset(w * 0.44, h * 0.16), Offset(w * 0.5, h * 0.22), Offset(w * 0.5, base)],
      [Offset(w * 0.5, h * 0.22), Offset(w * 0.6, h * 0.14), Offset(w * 0.7, h * 0.28), Offset(w * 0.86, h * 0.34), Offset(w * 0.95, base), Offset(w * 0.5, base)], far);
  // The stone steps, the lower hall, its roof, the upper hall, its roof.
  for (var i = 0; i < 3; i++) {
    c.drawRect(Rect.fromLTRB(cx - 420 + i * 30, base - 14 - i * 14, cx + 420 - i * 30, base - i * 14), newPaint()..color = _pale(look, 0.08 + i * 0.03));
  }
  final wood = _tint(look, const Color(0xFF8A5A60), 0.25);
  final lower = Rect.fromLTRB(cx - 300, base - 160, cx + 300, base - 42);
  c.drawRect(lower, newPaint()..color = wood);
  for (var x = lower.left + 30; x < lower.right; x += 60) {
    c.drawRect(Rect.fromLTWH(x, lower.top, 10, lower.height), newPaint()..color = look.far2);
  }
  _sweepRoof(c, look, crease, cx, lower.top, 700, 70);
  final upper = Rect.fromLTRB(cx - 200, lower.top - 150, cx + 200, lower.top - 70);
  c.drawRect(upper, newPaint()..color = wood);
  for (var x = upper.left + 30; x < upper.right; x += 60) {
    c.drawRect(Rect.fromLTWH(x, upper.top, 10, upper.height), newPaint()..color = look.far2);
  }
  _sweepRoof(c, look, crease, cx, upper.top, 520, 90);
}

// --- Iran: Persepolis: tall broken columns with animal-headed tops, the gate of winged bulls, big stars ---

void _persepolis(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, base = h * 0.78;
  // Purple mountains behind.
  final far = _faded(look, 0.4);
  _two(c, [Offset(0, base), Offset(w * 0.18, h * 0.42), Offset(w * 0.35, base)], [Offset(w * 0.18, h * 0.42), Offset(w * 0.5, base), Offset(w * 0.35, base)], far);
  _two(c, [Offset(w * 0.4, base), Offset(w * 0.7, h * 0.36), Offset(w * 0.7, base)], [Offset(w * 0.7, h * 0.36), Offset(w * 1.05, base), Offset(w * 0.7, base)], far);
  // The wide terrace and its steps.
  final stone = _pale(look, 0.1);
  for (var i = 0; i < 4; i++) {
    c.drawRect(Rect.fromLTRB(w * 0.05 + i * 24, base - 12 - i * 12, w * 0.95 - i * 24, base - i * 12), newPaint()..color = i.isEven ? stone : _pale(look, 0.04));
  }
  final top = base - 48;
  // Tall thin columns of different heights, some broken, some with a double animal-headed top.
  for (final (x, tall, head) in [(0.12, 380.0, true), (0.2, 250.0, false), (0.28, 420.0, true), (0.66, 300.0, false), (0.74, 440.0, true), (0.82, 200.0, false), (0.9, 360.0, true)]) {
    final r = Rect.fromLTRB(w * x - 12, top - tall, w * x + 12, top);
    _box(c, r, look);
    for (var y = r.top + 50; y < r.bottom; y += 60) {
      c.drawLine(Offset(r.left, y), Offset(r.right, y), crease);
    }
    if (head) {
      // Two bull foreparts back to back: a block with a bump (a head) at each end.
      final y = r.top;
      _poly(c, [Offset(r.center.dx - 44, y), Offset(r.center.dx - 44, y - 18), Offset(r.center.dx - 34, y - 30), Offset(r.center.dx - 22, y - 22), Offset(r.center.dx + 22, y - 22), Offset(r.center.dx + 34, y - 30), Offset(r.center.dx + 44, y - 18), Offset(r.center.dx + 44, y)], look.far2);
    } else {
      _poly(c, [r.topLeft, Offset(r.right, r.top + 8), Offset(r.center.dx + 4, r.top - 10)], look.far2); // (a broken top)
    }
  }
  // The gate: two big piers, each with a winged bull carved on it, the doorway between.
  final cx = w * 0.47;
  for (final s in [-1.0, 1.0]) {
    final pier = Rect.fromLTRB(cx + s * 120 - 60, top - 330, cx + s * 120 + 60, top);
    _box(c, pier, look);
    final bx = pier.center.dx, by = top - 90;
    _poly(c, [Offset(bx - 44 * s, by), Offset(bx - 40 * s, by - 80), Offset(bx + 20 * s, by - 90), Offset(bx + 46 * s, by - 120), Offset(bx + 40 * s, by - 60), Offset(bx + 40 * s, by)], _pale(look, 0.06));
    for (var k = 0; k < 4; k++) {
      c.drawLine(Offset(bx - 30 * s, by - 100 - k * 14), Offset(bx + 30 * s, by - 160 - k * 10), crease); // (the wing's feathers)
    }
  }
  c.drawRect(Rect.fromLTRB(cx - 40, top - 260, cx + 40, top), newPaint()..color = look.sky);
}

// --- Canada: the Peace Tower in Ottawa, a frozen canal with tiny skaters, snowy pines, the northern lights ---

void _peaceTower(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, base = h * 0.74, cx = w * 0.52;
  // The long stone wings either side, with small steep green roofs.
  final copper = _tint(look, const Color(0xFF72A090), 0.3);
  for (final s in [-1.0, 1.0]) {
    final wing = Rect.fromLTRB(s < 0 ? cx - 470 : cx + 60, base - 170, s < 0 ? cx - 60 : cx + 470, base);
    _box(c, wing, look);
    for (var x = wing.left + 30; x < wing.right - 20; x += 46) {
      c.drawRect(Rect.fromLTWH(x, base - 120, 12, 26), newPaint()..color = Color.lerp(look.sky, look.far2, 0.35)!);
    }
    for (final f in [0.2, 0.55, 0.85]) {
      final x = wing.left + wing.width * f;
      _poly(c, [Offset(x - 30, wing.top), Offset(x, wing.top - 60), Offset(x + 30, wing.top)], copper);
    }
  }
  // The tower: a tall square shaft, the clock, the belfry, the steep green copper roof with its spire.
  final shaft = Rect.fromLTRB(cx - 55, base - 420, cx + 55, base);
  _box(c, shaft, look);
  for (var y = shaft.top + 60; y < shaft.bottom - 40; y += 80) {
    c.drawRect(Rect.fromLTWH(cx - 30, y, 14, 34), newPaint()..color = Color.lerp(look.sky, look.far2, 0.35)!);
    c.drawRect(Rect.fromLTWH(cx + 16, y, 14, 34), newPaint()..color = Color.lerp(look.sky, look.far2, 0.35)!);
  }
  final clock = Offset(cx, shaft.top + 40);
  c.drawCircle(clock, 26, newPaint()..color = skyCream.withValues(alpha: 0.4));
  c.drawLine(clock, clock + const Offset(0, -16), newPaint()
    ..color = look.far2
    ..strokeWidth = 3);
  _poly(c, [Offset(cx - 62, shaft.top), Offset(cx - 30, shaft.top - 190), Offset(cx, shaft.top - 210), Offset(cx, shaft.top)], copper);
  _poly(c, [Offset(cx, shaft.top - 210), Offset(cx + 30, shaft.top - 190), Offset(cx + 62, shaft.top), Offset(cx, shaft.top)], _tint(look, const Color(0xFF72A090), 0.2));
  c.drawLine(Offset(cx, shaft.top - 210), Offset(cx, shaft.top - 260), crease..strokeWidth = 3);
  crease.strokeWidth = 1.5;
  // Snowy pines at the edges.
  for (final (x, tall) in [(0.06, 260.0), (0.12, 200.0), (0.9, 240.0), (0.96, 190.0)]) {
    final foot = Offset(w * x, base + 20);
    for (var k = 0; k < 4; k++) {
      final y = foot.dy - k * tall / 4, half = 60 - k * 12.0;
      _two(c, [Offset(foot.dx - half, y), Offset(foot.dx, y - tall / 3), Offset(foot.dx, y)], [Offset(foot.dx, y - tall / 3), Offset(foot.dx + half, y), Offset(foot.dx, y)], _faded(look, -0.15));
      c.drawLine(Offset(foot.dx - half * 0.6, y - 6), Offset(foot.dx + half * 0.6, y - 6), newPaint()
        ..color = skyCream.withValues(alpha: 0.25)
        ..strokeWidth = 3);
    }
  }
  // The frozen canal in front, with tiny skaters.
  c.drawRect(Rect.fromLTRB(0, base, w, h), newPaint()..color = _pale(look, 0.05));
  c.drawLine(Offset(0, base + 4), Offset(w, base + 4), crease);
  for (final (x, lean) in [(0.3, 0.2), (0.38, -0.15), (0.7, 0.25), (0.78, -0.2)]) {
    final foot = Offset(w * x, base + 30);
    c.drawLine(foot, foot + Offset(lean * 30, -24), newPaint()
      ..color = look.far2
      ..strokeWidth = 4);
    c.drawCircle(foot + Offset(lean * 34, -28), 4, newPaint()..color = look.far2);
  }
}

// --- The live effects ---

void _paintLife5(Canvas c, ArenaLook look, String themeId, Size size, double t) {
  final w = size.width, h = size.height;
  switch (themeId) {
    case 'cambodia': // fireflies floating (soft cream dots)
      for (var i = 0; i < 12; i++) {
        final x = w * ((i * 0.173 + 0.07) % 1) + sin(t * 0.5 + i * 1.7) * 50;
        final y = h * (0.35 + (i % 5) * 0.08) + cos(t * 0.7 + i * 1.1) * 30;
        _life.color = skyCream.withValues(alpha: 0.18 + 0.32 * (0.5 + 0.5 * sin(t * 2.2 + i * 2.9)));
        c.drawCircle(Offset(x, y), 2.5, _life);
      }
    case 'thailand': // the long-tail boat drifting along the river
      final river = watArunRiver(size);
      final x = ((t * 24) % (w + 300)) - 150, y = river + 18 + sin(t * 1.5) * 2;
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.45)!;
      _shape
        ..reset()
        ..moveTo(x - 70, y - 10)
        ..lineTo(x + 60, y - 2)
        ..lineTo(x + 76, y - 14)
        ..lineTo(x + 66, y + 6)
        ..lineTo(x - 58, y + 6)
        ..close();
      c.drawPath(_shape, _life);
      _life.color = skyCream.withValues(alpha: 0.35);
      c.drawCircle(Offset(x - 50, y - 12), 3, _life); // (a lamp at the stern)
    case 'korea': // the paper lanterns sway gently
      final hooks = lanternHooks(size);
      for (var i = 0; i < hooks.length; i++) {
        final a = sin(t * 1.4 + i * 0.9) * 0.18;
        final bottom = hooks[i] + Offset(sin(a) * 40, cos(a) * 40);
        _life
          ..color = Color.lerp(look.far2, look.sky, 0.2)!
          ..strokeWidth = 1.5;
        c.drawLine(hooks[i], bottom, _life);
        _life.color = skyCream.withValues(alpha: 0.38);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: bottom + const Offset(0, 12), width: 18, height: 24), const Radius.circular(8)), _life);
      }
    case 'iran': // the big stars twinkle gently
      final stars = _starSpots(size, 10, 0.3);
      for (var i = 0; i < stars.length; i++) {
        _life.color = skyCream.withValues(alpha: 0.25 + 0.3 * (0.5 + 0.5 * sin(t * (0.9 + i * 0.21) + i * 1.7)));
        final p = stars[i], r = 4.0 + (i % 3) * 1.5;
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
    case 'canada': // faint green northern lights waving slowly
      for (var i = 0; i < 3; i++) {
        _life.color = Color.lerp(look.sky, const Color(0xFF72C099), 0.5)!.withValues(alpha: 0.05 + i * 0.01);
        final y0 = h * (0.12 + i * 0.07);
        _shape
          ..reset()
          ..moveTo(0, y0);
        for (var k = 1; k <= 12; k++) {
          final x = w * k / 12;
          _shape.lineTo(x, y0 + sin(t * 0.4 + k * 0.7 + i * 1.3) * 30);
        }
        for (var k = 12; k >= 0; k--) {
          final x = w * k / 12;
          _shape.lineTo(x, y0 + 70 + sin(t * 0.35 + k * 0.6 + i) * 40);
        }
        _shape.close();
        c.drawPath(_shape, _life);
      }
    default:
      _paintLife6(c, look, themeId, size, t);
  }
}
