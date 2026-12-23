part of 'folded_country_skies.dart';

// Task 11.4: five more country skies: Turkey (Galata Tower over the rooftops), Germany (the Brandenburg Gate, club
// light beams), Spain (the Alhambra on its hill), the Netherlands (Kinderdijk's windmills along a canal) and Jordan
// (Petra's Treasury between two rock walls).

bool _paintSky4(Canvas c, ArenaLook look, String themeId, Size size, Paint crease) {
  switch (themeId) {
    case 'turkey':
      _galata(c, look, size, crease);
    case 'germany':
      _brandenburg(c, look, size, crease);
    case 'spain':
      _alhambra(c, look, size, crease);
    case 'netherlands':
      _kinderdijk(c, look, size, crease);
    case 'jordan':
      _petra(c, look, size, crease);
    default:
      return _paintSky5(c, look, themeId, size, crease); // (Task 11.5)
  }
  return true;
}

// --- Turkey: Galata Tower above crowded stepped rooftops, dark water behind ---

/// The top of Galata Tower's cone (the gulls circle round it), for a sky of [size].
Offset galataTop(Size size) => Offset(size.width * 0.58, size.height * 0.14);

void _galata(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  // The dark water far behind, with two small ferries.
  final water = h * 0.66;
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.28)!);
  for (final x in [w * 0.18, w * 0.84]) {
    c.drawRect(Rect.fromLTWH(x - 30, water + 6, 60, 10), newPaint()..color = look.far2);
    c.drawRect(Rect.fromLTWH(x - 10, water - 4, 22, 10), newPaint()..color = look.far2);
    c.drawRect(Rect.fromLTWH(x - 6, water - 1, 4, 3), newPaint()..color = skyCream.withValues(alpha: 0.4));
  }
  // The tower: a thick round body (lit on the left), stone bands, the wider gallery near the top, the tall cone.
  final top = galataTop(size), cx = top.dx;
  final body = Rect.fromLTRB(cx - 80, top.dy + 250, cx + 80, h * 0.86);
  _box(c, body, look);
  for (var y = body.top + 60; y < body.bottom; y += 70) {
    c.drawLine(Offset(body.left, y), Offset(body.right, y), crease);
  }
  for (var y = body.top + 90; y < body.bottom - 60; y += 140) {
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromCenter(center: Offset(cx - 26, y), width: 12, height: 30), topLeft: const Radius.circular(6), topRight: const Radius.circular(6)),
        newPaint()..color = look.sky);
  }
  final gallery = Rect.fromLTRB(cx - 96, top.dy + 190, cx + 96, top.dy + 250);
  _box(c, gallery, look);
  for (var x = gallery.left + 14; x < gallery.right - 8; x += 22) {
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x, gallery.top + 14, 10, 30), topLeft: const Radius.circular(5), topRight: const Radius.circular(5)),
        newPaint()..color = Color.lerp(look.sky, look.far2, 0.3)!);
  }
  _two(c, [Offset(cx - 100, gallery.top), Offset(cx, top.dy), Offset(cx, gallery.top)], [Offset(cx, top.dy), Offset(cx + 100, gallery.top), Offset(cx, gallery.top)], look);
  c.drawLine(Offset(cx, top.dy), Offset(cx, top.dy - 30), crease);
  // The crowded rooftops stepping down the hill in front: boxes with low pitched roofs.
  final roofs = Color.lerp(look.far2, look.sky, 0.1)!;
  final window = newPaint()..color = skyCream.withValues(alpha: 0.28);
  for (var row = 0; row < 3; row++) {
    var x = -30.0 + row * 50;
    var k = row;
    while (x < w) {
      final width = 80.0 + (k * 29) % 50, height = 60.0 + (k * 41) % 50;
      final y = h * 0.8 + row * 40 - (x - w * 0.5).abs() * -0.0;
      final r = Rect.fromLTRB(x, y - height, x + width, h);
      _poly(c, [Offset(r.left, r.bottom), Offset(r.left, r.top), Offset(r.center.dx, r.top - 22), Offset(r.right, r.top), Offset(r.right, r.bottom)],
          row == 2 ? Color.lerp(roofs, look.sky, 0.25)! : roofs);
      if (k % 4 == 1) c.drawRect(Rect.fromLTWH(r.left + 14, r.top + 18, 7, 9), window);
      x += width + 4;
      k++;
    }
  }
}

// --- Germany: the Brandenburg Gate (the beams of club light are the live effect) ---

void _brandenburg(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, base = h * 0.82, cx = w * 0.5;
  const half = 360.0;
  // The steps, six tall columns with five passages, the beam, the stepped attic, the chariot on top.
  c.drawRect(Rect.fromLTRB(cx - half - 20, base - 16, cx + half + 20, base), newPaint()..color = look.far2);
  final colTop = base - 300;
  for (var i = 0; i < 6; i++) {
    final x = cx - half + 20 + i * (2 * half - 40) / 5;
    final r = Rect.fromLTRB(x - 22, colTop, x + 22, base - 16);
    _box(c, r, look);
    c.drawLine(Offset(x - 8, colTop), Offset(x - 8, base - 16), crease);
    c.drawLine(Offset(x + 8, colTop), Offset(x + 8, base - 16), crease);
  }
  // (The two side wings: lower blocks either side.)
  for (final s in [-1.0, 1.0]) {
    _box(c, Rect.fromLTRB(cx + s * half + (s < 0 ? -150 : 0), base - 190, cx + s * half + (s < 0 ? 0 : 150), base), look);
  }
  final beam = Rect.fromLTRB(cx - half - 10, colTop - 50, cx + half + 10, colTop);
  _box(c, beam, look);
  c.drawLine(Offset(beam.left, beam.top + 16), Offset(beam.right, beam.top + 16), crease);
  final attic = Rect.fromLTRB(cx - 150, beam.top - 70, cx + 150, beam.top);
  _box(c, attic, look);
  _poly(c, [Offset(cx - 220, beam.top), Offset(cx - 150, beam.top - 40), Offset(cx - 150, beam.top)], look.far);
  _poly(c, [Offset(cx + 150, beam.top), Offset(cx + 150, beam.top - 40), Offset(cx + 220, beam.top)], look.far2);
  // The four-horse chariot: four blocky horses side by side, a chariot and its rider with a staff.
  final q = attic.top;
  for (var i = 0; i < 4; i++) {
    final x = cx - 90 + i * 34;
    _poly(c, [Offset(x - 22, q), Offset(x - 22, q - 26), Offset(x - 6, q - 34), Offset(x + 4, q - 56), Offset(x + 14, q - 50), Offset(x + 10, q - 30), Offset(x + 16, q - 26), Offset(x + 16, q)],
        i < 2 ? look.far : look.far2);
  }
  _box(c, Rect.fromLTRB(cx + 40, q - 44, cx + 90, q), look);
  _poly(c, [Offset(cx + 54, q - 44), Offset(cx + 58, q - 90), Offset(cx + 72, q - 90), Offset(cx + 76, q - 44)], look.far2);
  c.drawLine(Offset(cx + 66, q - 90), Offset(cx + 70, q - 150), crease..strokeWidth = 3);
  crease.strokeWidth = 1.5;
}

// --- Spain: the Alhambra, a long hilltop fortress, cypresses, snowy mountains behind ---

/// The arched windows with a faint glow (the live effect pulses them), for a sky of [size].
List<Rect> alhambraWindows(Size size) {
  final w = size.width, h = size.height;
  return [Rect.fromLTWH(w * 0.33, h * 0.46, 14, 34), Rect.fromLTWH(w * 0.52, h * 0.4, 14, 34), Rect.fromLTWH(w * 0.66, h * 0.47, 14, 34)];
}

void _alhambra(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  // Snowy mountains far behind: faint peaks with pale caps.
  final far = _faded(look, 0.5);
  for (final (x, top, half) in [(0.2, 0.22, 300.0), (0.55, 0.16, 360.0), (0.88, 0.26, 280.0)]) {
    final peak = Offset(w * x, h * top);
    _two(c, [Offset(peak.dx - half, h * 0.6), peak, Offset(peak.dx, h * 0.6)], [peak, Offset(peak.dx + half, h * 0.6), Offset(peak.dx, h * 0.6)], far);
    _poly(c, [peak, Offset(peak.dx - half * 0.22, peak.dy + 50), Offset(peak.dx - half * 0.08, peak.dy + 40), Offset(peak.dx + half * 0.06, peak.dy + 54), Offset(peak.dx + half * 0.2, peak.dy + 46)],
        skyCream.withValues(alpha: 0.16));
  }
  // The hill.
  _two(c, [Offset(0, h), Offset(0, h * 0.7), Offset(w * 0.2, h * 0.58), Offset(w * 0.5, h * 0.55), Offset(w * 0.5, h)],
      [Offset(w * 0.5, h * 0.55), Offset(w * 0.8, h * 0.57), Offset(w, h * 0.66), Offset(w, h), Offset(w * 0.5, h)], _faded(look, -0.1));
  // The long fortress along the top: a crenellated wall and square towers of different heights, thin arched windows.
  final wallTop = h * 0.5;
  final wall = Rect.fromLTRB(w * 0.18, wallTop, w * 0.82, h * 0.58);
  _box(c, wall, look);
  for (var x = wall.left; x < wall.right; x += 24) {
    c.drawRect(Rect.fromLTWH(x, wallTop - 12, 14, 12), newPaint()..color = look.far2);
  }
  final arch = newPaint()..color = Color.lerp(look.sky, look.far2, 0.3)!;
  for (final (x, tall, width) in [(0.22, 150.0, 80.0), (0.32, 110.0, 110.0), (0.5, 200.0, 120.0), (0.64, 130.0, 100.0), (0.76, 170.0, 80.0)]) {
    final r = Rect.fromLTWH(w * x - width / 2, wallTop - tall, width, tall + h * 0.08);
    _box(c, r, look);
    for (var k = 0; k < (width / 40).floor(); k++) {
      c.drawRect(Rect.fromLTWH(r.left + 6 + k * 40, r.top - 10, 24, 10), newPaint()..color = look.far2);
      c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(r.left + 14 + k * 40, r.top + 30, 12, 30), topLeft: const Radius.circular(6), topRight: const Radius.circular(6)), arch);
    }
  }
  for (final win in alhambraWindows(size)) {
    c.drawRRect(RRect.fromRectAndCorners(win, topLeft: Radius.circular(win.width / 2), topRight: Radius.circular(win.width / 2)), arch);
  }
  // Tall pointed cypresses in front.
  for (final (x, tall) in [(0.08, 300.0), (0.12, 240.0), (0.9, 280.0), (0.94, 220.0), (0.4, 180.0)]) {
    final foot = Offset(w * x, h * 0.92);
    _two(c, [Offset(foot.dx - 18, foot.dy), Offset(foot.dx - 10, foot.dy - tall * 0.6), Offset(foot.dx, foot.dy - tall), Offset(foot.dx, foot.dy)],
        [Offset(foot.dx, foot.dy - tall), Offset(foot.dx + 10, foot.dy - tall * 0.6), Offset(foot.dx + 18, foot.dy), Offset(foot.dx, foot.dy)], _faded(look, -0.2));
  }
}

// --- The Netherlands: Kinderdijk's windmills along a straight canal (the sails are the live effect) ---

/// The windmills (where each one's sails turn round, and how big), nearest first, for a sky of [size].
List<(Offset, double)> windmillHubs(Size size) {
  final w = size.width, h = size.height;
  return [for (var i = 0; i < 5; i++) (Offset(w * (0.2 + i * 0.16), h * (0.42 + i * 0.05)), 1.0 - i * 0.17)];
}

void _kinderdijk(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final horizon = h * 0.7;
  // The flat land, the straight canal narrowing away to the right, dull tulip rows and dark reeds.
  _poly(c, [Offset(0, horizon), Offset(w, horizon), Offset(w, h), Offset(0, h)], Color.lerp(look.sky, look.far2, 0.6)!);
  _poly(c, [Offset(0, h * 0.9), Offset(w, horizon + 8), Offset(w, horizon + 14), Offset(0, h)], Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
  for (var i = 0; i < 4; i++) {
    final y0 = horizon + 18 + i * 14;
    c.drawLine(Offset(0, y0 + 60), Offset(w * 0.6, y0), newPaint()
      ..color = _tint(look, i.isEven ? const Color(0xFFB07080) : const Color(0xFF8C8060), 0.28)
      ..strokeWidth = 5);
  }
  final reeds = newPaint()
    ..color = look.far2
    ..strokeWidth = 3;
  for (var x = 10.0; x < w; x += 23) {
    c.drawLine(Offset(x, h * 0.98), Offset(x + 6, h * 0.98 - 40 - (x % 3) * 8), reeds);
  }
  // The mills, smallest (furthest) first: a tapered body, a cap, a door; the sails are drawn live.
  final hubs = windmillHubs(size);
  for (var i = hubs.length - 1; i >= 0; i--) {
    final (hub, s) = hubs[i];
    final foot = hub.dy + 260 * s;
    _two(c, [Offset(hub.dx - 70 * s, foot), Offset(hub.dx - 34 * s, hub.dy + 20 * s), Offset(hub.dx, hub.dy + 14 * s), Offset(hub.dx, foot)],
        [Offset(hub.dx, hub.dy + 14 * s), Offset(hub.dx + 34 * s, hub.dy + 20 * s), Offset(hub.dx + 70 * s, foot), Offset(hub.dx, foot)], look);
    _poly(c, [Offset(hub.dx - 40 * s, hub.dy + 22 * s), Offset(hub.dx - 26 * s, hub.dy - 18 * s), Offset(hub.dx + 26 * s, hub.dy - 18 * s), Offset(hub.dx + 40 * s, hub.dy + 22 * s)], look.far2);
    c.drawRect(Rect.fromLTWH(hub.dx - 10 * s, foot - 44 * s, 20 * s, 44 * s), newPaint()..color = look.sky);
    c.drawLine(Offset(hub.dx - 56 * s, foot - 60 * s), Offset(hub.dx + 56 * s, foot - 60 * s), crease); // (the reefing stage)
  }
}

// --- Jordan: Petra's Treasury, seen through the narrow gap between two dark rock walls ---

/// The candle lights on the ground in front (the live effect flickers them), for a sky of [size].
List<Offset> petraCandles(Size size) {
  final w = size.width, h = size.height;
  return [for (var i = 0; i < 12; i++) Offset(w * (0.36 + (i % 6) * 0.056), h * (0.8 + (i ~/ 6) * 0.03))];
}

void _petra(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, cx = w * 0.5, base = h * 0.78;
  final stone = _pale(look, 0.12);
  // The cliff the front is cut into (all across, behind), then the carved front: a colonnade with a triangular
  // pediment, and above it the round central part with its cone roof and urn, between two broken half-pediments.
  _poly(c, [Offset(w * 0.2, h), Offset(w * 0.2, h * 0.06), Offset(w * 0.8, h * 0.08), Offset(w * 0.8, h)], Color.lerp(look.far2, look.sky, 0.2)!);
  final lower = Rect.fromLTRB(cx - 200, base - 220, cx + 200, base);
  _box(c, lower, look);
  for (var i = 0; i < 6; i++) {
    final x = lower.left + 26 + i * 69.6;
    c.drawRect(Rect.fromLTRB(x - 12, lower.top + 34, x + 12, base), newPaint()..color = i < 3 ? stone : _pale(look, 0.04));
  }
  c.drawRect(Rect.fromLTRB(cx - 28, lower.top + 70, cx + 28, base), newPaint()..color = look.sky); // the doorway
  _two(c, [Offset(cx - 210, lower.top), Offset(cx, lower.top - 70), Offset(cx, lower.top)], [Offset(cx, lower.top - 70), Offset(cx + 210, lower.top), Offset(cx, lower.top)], look);
  final upperBase = lower.top - 80;
  for (final s in [-1.0, 1.0]) {
    final x0 = cx + s * 200, x1 = cx + s * 110;
    _box(c, Rect.fromLTRB(min(x0, x1), upperBase - 170, max(x0, x1), upperBase), look);
    _poly(c, [Offset(x0, upperBase - 170), Offset(x1, upperBase - 170), Offset(x1, upperBase - 210)], s < 0 ? look.far : look.far2);
  }
  final tholos = Rect.fromLTRB(cx - 60, upperBase - 190, cx + 60, upperBase);
  _box(c, tholos, look);
  for (var i = 0; i < 4; i++) {
    c.drawLine(Offset(tholos.left + 15 + i * 30, tholos.top + 10), Offset(tholos.left + 15 + i * 30, tholos.bottom), crease);
  }
  _two(c, [Offset(cx - 66, tholos.top), Offset(cx, tholos.top - 60), Offset(cx, tholos.top)], [Offset(cx, tholos.top - 60), Offset(cx + 66, tholos.top), Offset(cx, tholos.top)], look);
  c.drawOval(Rect.fromCenter(center: Offset(cx, tholos.top - 74), width: 26, height: 30), newPaint()..color = stone); // the urn
  // The two giant dark rock walls of the gorge, close in front on either side: jagged edges.
  final rock = Color.lerp(look.sky, const Color(0xFF000000), 0.2)!;
  final leftEdge = [Offset(w * 0.33, 0), Offset(w * 0.3, h * 0.2), Offset(w * 0.34, h * 0.36), Offset(w * 0.29, h * 0.55), Offset(w * 0.32, h * 0.74), Offset(w * 0.28, h)];
  _poly(c, [Offset(0, 0), ...leftEdge, Offset(0, h)], rock);
  final rightEdge = [Offset(w * 0.67, 0), Offset(w * 0.71, h * 0.18), Offset(w * 0.66, h * 0.38), Offset(w * 0.7, h * 0.58), Offset(w * 0.67, h * 0.78), Offset(w * 0.72, h)];
  _poly(c, [Offset(w, 0), ...rightEdge, Offset(w, h)], rock);
  for (var i = 0; i < leftEdge.length - 1; i++) {
    c.drawLine(leftEdge[i], leftEdge[i + 1] - Offset(60, 0), crease);
    c.drawLine(rightEdge[i], rightEdge[i + 1] + Offset(60, 0), crease);
  }
}

// --- The live effects ---

void _paintLife4(Canvas c, ArenaLook look, String themeId, Size size, double t) {
  final w = size.width, h = size.height;
  switch (themeId) {
    case 'turkey': // seagulls circling the tower top
      final top = galataTop(size);
      _life.color = skyCream.withValues(alpha: 0.35);
      for (var i = 0; i < 3; i++) {
        final a = t * (0.6 + i * 0.1) + i * 2.1;
        final p = top + Offset(cos(a) * (90 + i * 30), 60 + sin(a) * 30);
        final flap = sin(t * 7 + i * 2) * 5;
        _shape
          ..reset()
          ..moveTo(p.dx - 12, p.dy - 4 - flap)
          ..lineTo(p.dx, p.dy + 2)
          ..lineTo(p.dx + 12, p.dy - 4 - flap)
          ..lineTo(p.dx, p.dy - 1)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'germany': // long folded light beams sweeping slowly (muted violet, faint)
      _life.color = Color.lerp(look.sky, const Color(0xFFA68CC0), 0.5)!.withValues(alpha: 0.12);
      for (var i = 0; i < 3; i++) {
        final foot = Offset(w * (0.2 + i * 0.3), h * 0.9);
        final a = -pi / 2 + sin(t * (0.25 + i * 0.07) + i * 2) * 0.55;
        final tip = foot + Offset(cos(a), sin(a)) * h * 1.1;
        final side = Offset(-sin(a), cos(a)) * 40;
        _shape
          ..reset()
          ..moveTo(foot.dx - 6, foot.dy)
          ..lineTo(tip.dx - side.dx, tip.dy - side.dy)
          ..lineTo(tip.dx + side.dx, tip.dy + side.dy)
          ..lineTo(foot.dx + 6, foot.dy)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'spain': // a faint glow pulsing in a few arched windows
      final windows = alhambraWindows(size);
      for (var i = 0; i < windows.length; i++) {
        _life.color = skyCream.withValues(alpha: 0.12 + 0.22 * (0.5 + 0.5 * sin(t * (0.9 + i * 0.3) + i * 2)));
        final r = windows[i];
        c.drawRRect(RRect.fromRectAndCorners(r.deflate(2), topLeft: Radius.circular(r.width / 2), topRight: Radius.circular(r.width / 2)), _life);
      }
    case 'netherlands': // the windmill sails turning slowly (the three nearest mills, four sails each)
      final hubs = windmillHubs(size);
      _life.color = Color.lerp(look.far2, look.light, 0.1)!;
      for (var i = 0; i < 3; i++) {
        final (hub, s) = hubs[i];
        final spin = t * (0.5 - i * 0.08) + i;
        for (var k = 0; k < 4; k++) {
          final a = spin + k * pi / 2;
          final dir = Offset(cos(a), sin(a)), side = Offset(-sin(a), cos(a));
          final p0 = hub + dir * 20 * s, p1 = hub + dir * 170 * s;
          _shape
            ..reset()
            ..moveTo(p0.dx, p0.dy)
            ..lineTo(p1.dx, p1.dy)
            ..lineTo(p1.dx + side.dx * 30 * s, p1.dy + side.dy * 30 * s)
            ..lineTo(p0.dx + side.dx * 30 * s, p0.dy + side.dy * 30 * s)
            ..close();
          c.drawPath(_shape, _life);
        }
      }
    case 'jordan': // the candle lights flickering
      final candles = petraCandles(size);
      for (var i = 0; i < candles.length; i++) {
        _life.color = skyCream.withValues(alpha: 0.3 + 0.25 * (0.5 + 0.5 * sin(t * (6 + i * 1.3) + i * 2.4)) * (0.7 + 0.3 * sin(t * 15.7 + i)));
        c.drawCircle(candles[i], 2.6, _life);
      }
    default:
      _paintLife5(c, look, themeId, size, t);
  }
}
