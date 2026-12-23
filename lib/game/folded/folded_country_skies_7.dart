part of 'folded_country_skies.dart';

// Task 12.0: five second landmarks (an arena's own backdrop id, its country's colours): Itsukushima's floating gate
// (a shrine gate, far off, in dull dark wood), the Terracotta Army (indoors: no sky), Hawa Mahal, Abu Simbel (a
// temple: the carved cliff far off) and Mont-Saint-Michel (an abbey, far off).

/// Task 12.0's backdrop ids.
const backdrops12a = {'floatinggate', 'clayarmy', 'palaceofwinds', 'colossuscourt', 'abbeyisland'};

bool _paintSky7(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'floatinggate':
      _floatingGate(c, look, size, crease);
    case 'clayarmy':
      _clayArmy(c, look, size, crease);
    case 'palaceofwinds':
      _palaceOfWinds(c, look, size, crease);
    case 'colossuscourt':
      _colossusCourt(c, look, size, crease);
    case 'abbeyisland':
      _abbeyIsland(c, look, size, crease);
    default:
      return _paintSky8(c, look, id, size, crease); // (Task 12.1)
  }
  return true;
}

// --- Floating Gate: a huge gate standing in a calm bay, low hills behind, its reflection in the water ---

/// The bay's water line and the gate's centre and half width (its legs), for a sky of [size].
(double, double, double) floatingGateSpot(Size size) => (size.height * 0.74, size.width * 0.5, 190);

void _floatingGate(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (water, cx, half) = floatingGateSpot(size);
  // Low wooded hills behind, the dark calm bay.
  final hills = _faded(look, 0.45);
  _two(c, [Offset(0, water), Offset(0, water - 150), Offset(w * 0.16, water - 230), Offset(w * 0.34, water - 160), Offset(w * 0.5, water)],
      [Offset(w * 0.5, water), Offset(w * 0.62, water - 190), Offset(w * 0.8, water - 250), Offset(w, water - 140), Offset(w, water)], hills);
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  // The gate in dull dark wood (never bright red-orange): two thick legs, small back legs, the lower beam and the
  // curved double top beam with upturned ends.
  final wood = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF7A4A3E), 0.3), far2: _tint(look, const Color(0xFF5A3A32), 0.2), light: look.light, mid: look.mid, dark: look.dark);
  final top = water - 480, legTop = top + 50;
  void gate(ArenaLook l, double sign, double base) {
    double y(double v) => base + sign * (v - base); // (the reflection flips it over the water line)
    for (final x in [cx - half, cx + half]) {
      _box(c, Rect.fromLTRB(x - 26, min(y(legTop), y(base + 20)), x + 26, max(y(legTop), y(base + 20))), l);
      for (final dx in [-70.0, 70.0]) {
        c.drawRect(Rect.fromLTRB(x + dx - 9, min(y(top + 220), y(base + 10)), x + dx + 9, max(y(top + 220), y(base + 10))), newPaint()..color = l.far2);
      }
    }
    final nuki = top + 120;
    _box(c, Rect.fromLTRB(cx - half - 70, min(y(nuki), y(nuki + 24)), cx + half + 70, max(y(nuki), y(nuki + 24))), l);
    _box(c, Rect.fromLTRB(cx - 22, min(y(top + 40), y(nuki)), cx + 22, max(y(top + 40), y(nuki))), l); // (the plaque post)
    for (final (dy, thick, reach) in [(0.0, 30.0, 290.0), (30.0, 20.0, 270.0)]) {
      _two(c, [Offset(cx - reach - 20, y(top + dy - 26)), Offset(cx - reach + 30, y(top + dy)), Offset(cx, y(top + dy + 8)), Offset(cx, y(top + dy + thick + 8)), Offset(cx - reach + 30, y(top + dy + thick)), Offset(cx - reach - 10, y(top + dy - 14))],
          [Offset(cx, y(top + dy + 8)), Offset(cx + reach - 30, y(top + dy)), Offset(cx + reach + 20, y(top + dy - 26)), Offset(cx + reach + 10, y(top + dy - 14)), Offset(cx + reach - 30, y(top + dy + thick)), Offset(cx, y(top + dy + thick + 8))], l);
    }
  }

  gate(_faded(wood, 0.72), -1, water); // the reflection, faint
  gate(wood, 1, water);
  c.drawLine(Offset(cx - half - 70, top + 120), Offset(cx + half + 70, top + 120), crease);
  c.drawLine(Offset(cx - 300, top + 30), Offset(cx + 300, top + 30), crease);
}

// --- Clay Army: rows of clay soldiers fading into a dim earthen vault, a few clay horses in front ---

/// The vault's light shafts (their top centres, all at the roof), for a sky of [size].
List<double> clayShafts(Size size) => [size.width * 0.28, size.width * 0.52, size.width * 0.76];

/// The roof line (where the shafts start) and the floor line, for a sky of [size].
(double, double) clayVault(Size size) => (size.height * 0.2, size.height * 0.8);

void _clayArmy(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (roof, floor) = clayVault(size);
  final earth = _tint(look, const Color(0xFF6E5442), 0.35), earth2 = _tint(look, const Color(0xFF574334), 0.25);
  // The dim vault: a wide arched roof of beams, the earthen walls.
  c.drawRect(Offset.zero & size, newPaint()..color = Color.lerp(look.sky, earth2, 0.35)!);
  for (var i = 0; i < 9; i++) {
    final x = w * i / 8;
    _poly(c, [Offset(x - 120, 0), Offset(x + 120, 0), Offset(x + 90, roof - 40), Offset(x, roof), Offset(x - 90, roof - 40)], i.isEven ? earth : earth2);
    c.drawLine(Offset(x, 0), Offset(x, roof), crease);
  }
  // The light shafts from the roof (the dust drifts in them, the live effect).
  for (final x in clayShafts(size)) {
    _poly(c, [Offset(x - 26, roof), Offset(x + 26, roof), Offset(x + 120, floor), Offset(x - 70, floor)], skyCream.withValues(alpha: 0.05));
  }
  // Rows of soldiers, far to near: each smaller and fainter further back, earth walls between the rows.
  for (var row = 0; row < 4; row++) {
    final k = 0.55 + row * 0.15, base = h * (0.5 + row * 0.08), l = _faded(ArenaLook(sky: look.sky, far: earth, far2: earth2, light: look.light, mid: look.mid, dark: look.dark), 0.6 - row * 0.18);
    final step = 70 * k;
    for (var x = (row.isEven ? 0.0 : step / 2) + 20; x < w; x += step) {
      final s = 1 + 0.05 * sin(x * 0.37 + row); // (no two quite alike)
      final top = base - 150 * k * s;
      _two(c, [Offset(x - 16 * k, base), Offset(x - 18 * k, top + 40 * k), Offset(x, top + 32 * k), Offset(x, base)],
          [Offset(x, top + 32 * k), Offset(x + 18 * k, top + 40 * k), Offset(x + 16 * k, base), Offset(x, base)], l); // the armoured body
      c.drawCircle(Offset(x, top + 20 * k), 11 * k, newPaint()..color = l.far); // the head
      c.drawRect(Rect.fromLTRB(x - 4 * k, top + 2 * k, x + 5 * k, top + 10 * k), newPaint()..color = l.far2); // the topknot
    }
    _box(c, Rect.fromLTRB(0, base, w, base + 16 * k), _faded(ArenaLook(sky: look.sky, far: earth2, far2: earth, light: look.light, mid: look.mid, dark: look.dark), 0.4 - row * 0.1));
    c.drawLine(Offset(0, base), Offset(w, base), crease);
  }
  // A few clay horses in front.
  final horse = ArenaLook(sky: look.sky, far: earth, far2: earth2, light: look.light, mid: look.mid, dark: look.dark);
  for (final x in [w * 0.18, w * 0.24, w * 0.7, w * 0.76]) {
    final base = floor - 6;
    _box(c, Rect.fromLTRB(x - 60, base - 92, x + 50, base - 52), horse); // the body
    _poly(c, [Offset(x + 40, base - 90), Offset(x + 66, base - 140), Offset(x + 92, base - 128), Offset(x + 70, base - 112), Offset(x + 60, base - 80)], earth); // neck and head
    for (final lx in [-52.0, -32.0, 22.0, 40.0]) {
      c.drawRect(Rect.fromLTRB(x + lx, base - 54, x + lx + 11, base), newPaint()..color = earth2);
    }
  }
  c.drawRect(Rect.fromLTRB(0, floor, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
}

// --- Palace of Winds: a tall flat honeycomb front of tiny domed windows, narrowing to a crown ---

/// The front's floors: 5, each [hawaRow] wide and [hawaFloor] tall, centred at [hawaCentre].
const hawaFloors = 5;
double hawaFloor(Size size) => 96;
double hawaCentre(Size size) => size.width * 0.5;
double hawaBase(Size size) => size.height * 0.84;

/// How many windows across floor [f] (0 the bottom).
int hawaRow(int f) => 13 - f * 2;

/// Window [k] of floor [f]: its centre.
Offset hawaWindow(Size size, int f, int k) {
  final n = hawaRow(f), cell = 46.0;
  return Offset(hawaCentre(size) + (k - (n - 1) / 2) * cell, hawaBase(size) - hawaFloor(size) * (f + 0.55));
}

void _palaceOfWinds(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, cx = hawaCentre(size), base = hawaBase(size), fh = hawaFloor(size);
  final rose = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFFA77A80), 0.32), far2: _tint(look, const Color(0xFF86606A), 0.22), light: look.light, mid: look.mid, dark: look.dark);
  // A dusty street and low walls either side.
  _two(c, [Offset(0, base), Offset(0, base - 140), Offset(w * 0.25, base - 140), Offset(w * 0.25, base)], [Offset(w * 0.75, base), Offset(w * 0.75, base - 120), Offset(w, base - 120), Offset(w, base)], _faded(rose, 0.5));
  c.drawRect(Rect.fromLTRB(0, base, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
  // Five floors, each narrower: a row of bay windows with little domes on top.
  for (var f = 0; f < hawaFloors; f++) {
    final n = hawaRow(f), half = n * 23.0 + 10, y0 = base - fh * f, y1 = y0 - fh;
    _box(c, Rect.fromLTRB(cx - half, y1, cx + half, y0), rose);
    c.drawLine(Offset(cx - half, y1), Offset(cx + half, y1), crease);
    for (var k = 0; k < n; k++) {
      final p = hawaWindow(size, f, k);
      c.drawRect(Rect.fromCenter(center: p.translate(0, 12), width: 30, height: 40), newPaint()..color = k < n / 2 ? rose.far : rose.far2); // the bay
      c.drawRRect(RRect.fromRectAndCorners(Rect.fromCenter(center: p.translate(0, 10), width: 14, height: 22), topLeft: const Radius.circular(7), topRight: const Radius.circular(7)),
          newPaint()..color = Color.lerp(look.sky, rose.far2, 0.3)!); // the tiny window
      _poly(c, [Offset(p.dx - 16, p.dy - 8), Offset(p.dx, p.dy - 26), Offset(p.dx + 16, p.dy - 8)], k < n / 2 ? rose.far2 : rose.far); // its dome
    }
  }
  // The crown: a pointed gable of small domes at the top.
  final top = base - fh * hawaFloors;
  _two(c, [Offset(cx - 90, top), Offset(cx, top - 120), Offset(cx, top)], [Offset(cx, top - 120), Offset(cx + 90, top), Offset(cx, top)], rose);
  for (final dx in [-60.0, 0.0, 60.0]) {
    _poly(c, [Offset(cx + dx - 14, top - (dx == 0 ? 120 : 50)), Offset(cx + dx, top - (dx == 0 ? 150 : 76)), Offset(cx + dx + 14, top - (dx == 0 ? 120 : 50))], rose.far2);
  }
}

// --- Colossus Court: four seated kings carved into a sandstone cliff, one broken, a small dark door ---

/// The cliff's foot and the kings' x centres, for a sky of [size].
(double, List<double>) colossusSpots(Size size) => (size.height * 0.8, [size.width * 0.27, size.width * 0.41, size.width * 0.59, size.width * 0.73]);

void _colossusCourt(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (foot, xs) = colossusSpots(size);
  final stone = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFFA0805A), 0.28), far2: _tint(look, const Color(0xFF7E6446), 0.2), light: look.light, mid: look.mid, dark: look.dark);
  // The cliff: a wide slab cut flat in front, rough hills either side.
  _two(c, [Offset(0, foot), Offset(0, foot - 330), Offset(w * 0.16, foot - 420), Offset(w * 0.2, foot)], [Offset(w * 0.8, foot), Offset(w * 0.84, foot - 440), Offset(w, foot - 360), Offset(w, foot)], _faded(stone, 0.4));
  _box(c, Rect.fromLTRB(w * 0.19, foot - 560, w * 0.81, foot), stone);
  c.drawRect(Rect.fromLTRB(0, foot, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
  // The four kings: headdress, face, chest, knees and shins on a throne block. The second is broken off at the waist.
  for (var i = 0; i < 4; i++) {
    final x = xs[i], broken = i == 1;
    final throne = Rect.fromLTRB(x - 92, foot - 190, x + 92, foot);
    _box(c, throne, _faded(stone, -0.15));
    _two(c, [Offset(x - 70, foot), Offset(x - 70, foot - 170), Offset(x - 8, foot - 170), Offset(x - 8, foot)], [Offset(x + 8, foot), Offset(x + 8, foot - 170), Offset(x + 70, foot - 170), Offset(x + 70, foot)], _faded(stone, 0.15)); // the shins
    c.drawLine(Offset(x - 74, foot - 170), Offset(x + 74, foot - 170), crease); // the knees
    if (broken) {
      for (final (dx, dy, r) in [(-140.0, 18.0, 34.0), (-60.0, 26.0, 26.0), (110.0, 20.0, 40.0), (160.0, 30.0, 22.0)]) {
        _poly(c, [Offset(x + dx - r, foot + dy), Offset(x + dx - r * 0.6, foot + dy - r), Offset(x + dx + r * 0.4, foot + dy - r * 1.1), Offset(x + dx + r, foot + dy)], stone.far2); // the fallen pieces
      }
      _poly(c, [Offset(x - 70, foot - 170), Offset(x - 62, foot - 250), Offset(x - 20, foot - 220), Offset(x + 10, foot - 270), Offset(x + 40, foot - 230), Offset(x + 70, foot - 250), Offset(x + 70, foot - 170)], stone.far2); // the jagged stump
      continue;
    }
    _two(c, [Offset(x - 70, foot - 170), Offset(x - 62, foot - 330), Offset(x, foot - 330), Offset(x, foot - 170)], [Offset(x, foot - 330), Offset(x + 62, foot - 330), Offset(x + 70, foot - 170), Offset(x, foot - 170)], stone); // the chest
    _two(c, [Offset(x - 74, foot - 300), Offset(x - 58, foot - 420), Offset(x - 30, foot - 470), Offset(x, foot - 476), Offset(x, foot - 330), Offset(x - 40, foot - 330)],
        [Offset(x, foot - 476), Offset(x + 30, foot - 470), Offset(x + 58, foot - 420), Offset(x + 74, foot - 300), Offset(x + 40, foot - 330), Offset(x, foot - 330)], stone); // the striped headdress
    for (var s = 0; s < 4; s++) {
      c.drawLine(Offset(x - 60, foot - 330 - s * 28), Offset(x - 40, foot - 340 - s * 28), crease);
      c.drawLine(Offset(x + 60, foot - 330 - s * 28), Offset(x + 40, foot - 340 - s * 28), crease);
    }
    _box(c, Rect.fromLTRB(x - 30, foot - 440, x + 30, foot - 350), _faded(stone, -0.1)); // the face
    c.drawRect(Rect.fromLTRB(x - 10, foot - 350, x + 10, foot - 322), newPaint()..color = stone.far2); // the beard
    _poly(c, [Offset(x - 22, foot - 476), Offset(x, foot - 530), Offset(x + 22, foot - 476)], stone.far); // the tall crown
  }
  // The small dark door in the middle.
  final dx = w * 0.5;
  c.drawRect(Rect.fromLTRB(dx - 26, foot - 110, dx + 26, foot), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.15)!);
  _box(c, Rect.fromLTRB(dx - 40, foot - 130, dx + 40, foot - 110), stone);
}

// --- Abbey Island: a steep island town rising to an abbey with one thin spire, wet sand and shallow water ---

/// The sand's top and bottom (the tide slides over it), for a sky of [size].
(double, double) abbeySands(Size size) => (size.height * 0.74, size.height * 0.86);

void _abbeyIsland(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, cx = w * 0.5;
  final (sand, bottom) = abbeySands(size);
  // The flat wet sand, and shallow water beyond and in front.
  c.drawRect(Rect.fromLTRB(0, sand - 30, w, sand), newPaint()..color = Color.lerp(look.sky, look.far2, 0.4)!);
  c.drawRect(Rect.fromLTRB(0, sand, w, bottom), newPaint()..color = Color.lerp(look.far2, look.light, 0.08)!);
  c.drawRect(Rect.fromLTRB(0, bottom, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  // The island: a broad rock with ramparts at its foot, houses climbing it, the abbey on top, one thin spire.
  _two(c, [Offset(cx - 330, sand), Offset(cx - 230, sand - 160), Offset(cx - 120, sand - 300), Offset(cx, sand - 360), Offset(cx, sand)],
      [Offset(cx, sand - 360), Offset(cx + 140, sand - 280), Offset(cx + 240, sand - 150), Offset(cx + 320, sand), Offset(cx, sand)], _faded(look, 0.1));
  _box(c, Rect.fromLTRB(cx - 330, sand - 60, cx + 320, sand), look); // the ramparts
  for (var x = cx - 320; x < cx + 310; x += 26) {
    c.drawRect(Rect.fromLTWH(x, sand - 72, 14, 12), newPaint()..color = look.far2);
  }
  for (final (dx, dy, bw, bh) in [(-240.0, 60.0, 80.0, 70.0), (-160.0, 110.0, 70.0, 80.0), (-90.0, 170.0, 70.0, 80.0), (120.0, 150.0, 80.0, 70.0), (190.0, 90.0, 70.0, 60.0), (60.0, 210.0, 60.0, 70.0)]) {
    final r = Rect.fromLTWH(cx + dx, sand - dy - bh, bw, bh);
    _box(c, r, _faded(look, -0.05));
    _two(c, [Offset(r.left - 6, r.top), Offset(r.center.dx, r.top - 30), Offset(r.center.dx, r.top)], [Offset(r.center.dx, r.top - 30), Offset(r.right + 6, r.top), Offset(r.center.dx, r.top)], look);
    c.drawRect(Rect.fromCenter(center: r.center, width: 10, height: 14), newPaint()..color = skyCream.withValues(alpha: 0.28)); // a lit window
  }
  final abbey = Rect.fromLTRB(cx - 150, sand - 390, cx + 150, sand - 280);
  _box(c, abbey, look);
  for (var i = 0; i < 6; i++) {
    final x = abbey.left + 20 + i * 50;
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x, abbey.top + 40, 16, 44), topLeft: const Radius.circular(8), topRight: const Radius.circular(8)), newPaint()..color = look.sky);
  }
  _two(c, [Offset(abbey.left - 10, abbey.top), Offset(cx, abbey.top - 70), Offset(cx, abbey.top)], [Offset(cx, abbey.top - 70), Offset(abbey.right + 10, abbey.top), Offset(cx, abbey.top)], look);
  _box(c, Rect.fromLTRB(cx - 22, abbey.top - 110, cx + 22, abbey.top - 40), look); // the tower
  _two(c, [Offset(cx - 22, abbey.top - 110), Offset(cx, abbey.top - 250), Offset(cx, abbey.top - 110)], [Offset(cx, abbey.top - 250), Offset(cx + 22, abbey.top - 110), Offset(cx, abbey.top - 110)], look); // the thin spire
  c.drawLine(Offset(cx - 330, sand - 60), Offset(cx + 320, sand - 60), crease);
}

// --- The live effects ---

void _paintLife7(Canvas c, ArenaLook look, String id, Size size, double t) {
  switch (id) {
    case 'floatinggate': // the gate's reflection ripples: thin lines shifting across it
      final (water, cx, half) = floatingGateSpot(size);
      _life
        ..color = skyCream.withValues(alpha: 0.14)
        ..strokeWidth = 2;
      for (var i = 0; i < 9; i++) {
        final y = water + 16 + i * 22.0, reach = (half + 120) * (0.9 - i * 0.05) * (0.75 + 0.25 * sin(t * 1.1 + i * 1.7));
        final x = cx + sin(t * 0.8 + i * 2.1) * 18;
        c.drawLine(Offset(x - reach, y), Offset(x - reach * 0.3, y), _life);
        c.drawLine(Offset(x + reach * 0.35, y), Offset(x + reach, y), _life);
      }
    case 'clayarmy': // dust specks drifting slowly down the light shafts
      final (roof, floor) = clayVault(size);
      final shafts = clayShafts(size);
      for (var i = 0; i < 12; i++) {
        final x0 = shafts[i % 3], fall = (t * (9 + (i % 4) * 3) + i * 57) % (floor - roof);
        final u = fall / (floor - roof);
        final x = x0 + 25 * u + sin(t * 0.7 + i * 1.9) * (18 + 50 * u);
        _life.color = skyCream.withValues(alpha: 0.32 * sin(pi * u));
        c.drawCircle(Offset(x, roof + fall), 2.2, _life);
      }
    case 'palaceofwinds': // a few of the tiny windows glow softly on and off
      for (var i = 0; i < 8; i++) {
        final f = i % hawaFloors, k = (i * 5 + 2) % hawaRow(f);
        final glow = 0.5 + 0.5 * sin(t * (0.6 + 0.13 * i) + i * 2.4);
        _life.color = skyCream.withValues(alpha: 0.25 + 0.25 * glow);
        final p = hawaWindow(size, f, k);
        c.drawRRect(RRect.fromRectAndCorners(Rect.fromCenter(center: p.translate(0, 10), width: 14, height: 22), topLeft: const Radius.circular(7), topRight: const Radius.circular(7)), _life);
      }
    case 'colossuscourt': // a thin sun ray moving slowly back and forth across the cliff face
      final (foot, xs) = colossusSpots(size);
      final x = xs.first - 60 + (xs.last - xs.first + 120) * (0.5 - 0.5 * cos(t * 0.12));
      _life.color = skyCream.withValues(alpha: 0.09);
      _shape
        ..reset()
        ..moveTo(x - 10, foot - 560)
        ..lineTo(x + 26, foot - 560)
        ..lineTo(x + 86, foot)
        ..lineTo(x + 40, foot)
        ..close();
      c.drawPath(_shape, _life);
    case 'abbeyisland': // the tide line sliding slowly in and out over the sand
      final (sand, bottom) = abbeySands(size);
      final tide = bottom - (bottom - sand) * (0.5 - 0.5 * cos(t * 0.15));
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!;
      c.drawRect(Rect.fromLTRB(0, tide, size.width, bottom + 1), _life);
      _life
        ..color = skyCream.withValues(alpha: 0.22)
        ..strokeWidth = 2;
      c.drawLine(Offset(0, tide), Offset(size.width, tide), _life);
    default:
      _paintLife8(c, look, id, size, t); // (Task 12.1)
  }
}
