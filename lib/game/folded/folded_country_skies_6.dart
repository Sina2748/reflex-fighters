part of 'folded_country_skies.dart';

// Task 11.6: the last five country skies: Chile (the moai of Easter Island under a huge low moon), Portugal (Belém
// Tower in the river), Norway (Borgund stave church by a fjord, far off: a church), Morocco (Aït Benhaddou up its
// hillside) and South Africa (Table Mountain with its tablecloth of cloud).

bool _paintSky6(Canvas c, ArenaLook look, String themeId, Size size, Paint crease) {
  switch (themeId) {
    case 'chile':
      _moai(c, look, size, crease);
    case 'portugal':
      _belem(c, look, size, crease);
    case 'norway':
      _borgund(c, look, size, crease);
    case 'morocco':
      _aitBenhaddou(c, look, size, crease);
    case 'southafrica':
      _tableMountain(c, look, size, crease);
    default:
      return _paintSky7(c, look, themeId, size, crease); // (Task 12.0: the second landmarks)
  }
  return true;
}

// --- Chile: a row of moai on a bare hill, a huge low moon behind, the dark ocean ---

/// The moon (centre and radius) and the ocean's top edge, for a sky of [size] (the reflection shimmers under the moon).
(Offset, double, double) moaiMoon(Size size) => (Offset(size.width * 0.62, size.height * 0.5), 230, size.height * 0.74);

void _moai(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (moon, r, sea) = moaiMoon(size);
  c.drawCircle(moon, r, newPaint()..color = skyCream.withValues(alpha: 0.22));
  c.drawRect(Rect.fromLTRB(0, sea, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  // The bare grass hill and the long stone platform the heads stand on.
  final hill = h * 0.72;
  _two(c, [Offset(0, h), Offset(0, hill + 20), Offset(w * 0.3, hill - 10), Offset(w * 0.5, hill - 14), Offset(w * 0.5, h)],
      [Offset(w * 0.5, hill - 14), Offset(w * 0.75, hill - 6), Offset(w, hill + 30), Offset(w, h), Offset(w * 0.5, h)], _faded(look, -0.1));
  final ahu = hill - 14;
  _box(c, Rect.fromLTRB(w * 0.2, ahu - 26, w * 0.8, ahu), look);
  // Five heads: long faces with heavy brows and long noses, deep eye shadows; two wear flat stone hats.
  for (var i = 0; i < 5; i++) {
    final x = w * (0.26 + i * 0.12), s = 1.0 - (i - 2).abs() * 0.06, top = ahu - 26 - 300 * s;
    final half = 46 * s;
    _two(c, [Offset(x - half, ahu - 26), Offset(x - half * 0.9, top + 40 * s), Offset(x - half * 0.7, top), Offset(x, top - 6 * s), Offset(x, ahu - 26)],
        [Offset(x, top - 6 * s), Offset(x + half * 0.7, top), Offset(x + half * 0.9, top + 40 * s), Offset(x + half, ahu - 26), Offset(x, ahu - 26)], look);
    final brow = top + 70 * s;
    c.drawRect(Rect.fromLTRB(x - half * 0.95, brow - 8 * s, x + half * 0.95, brow + 4 * s), newPaint()..color = look.far2); // the heavy brow
    c.drawRect(Rect.fromLTRB(x - half * 0.7, brow + 4 * s, x - half * 0.15, brow + 22 * s), newPaint()..color = look.sky); // eye shadows
    c.drawRect(Rect.fromLTRB(x + half * 0.15, brow + 4 * s, x + half * 0.7, brow + 22 * s), newPaint()..color = look.sky);
    _poly(c, [Offset(x - 8 * s, brow + 4 * s), Offset(x - 16 * s, brow + 90 * s), Offset(x + 16 * s, brow + 90 * s), Offset(x + 8 * s, brow + 4 * s)], look.far); // the long nose
    c.drawLine(Offset(x - 22 * s, brow + 120 * s), Offset(x + 22 * s, brow + 120 * s), crease); // the tight mouth
    if (i == 1 || i == 3) c.drawRect(Rect.fromLTRB(x - half * 0.8, top - 40 * s, x + half * 0.8, top - 4 * s), newPaint()..color = _tint(look, const Color(0xFF8A5A50), 0.3)); // a stone hat
  }
}

// --- Portugal: Belém Tower standing in the river (the tall ship sailing behind is the live effect) ---

/// The river's top edge, for a sky of [size] (the ship sails along it).
double belemRiver(Size size) => size.height * 0.74;

void _belem(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, river = belemRiver(size), cx = w * 0.46;
  final stone = _pale(look, 0.12);
  // The far bank, the dark green river.
  c.drawRect(Rect.fromLTRB(0, river - 20, w, river), newPaint()..color = Color.lerp(look.sky, look.far2, 0.5)!);
  c.drawRect(Rect.fromLTRB(0, river, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.28)!);
  // The low bastion in front, with its row of small turrets, and the tall square tower behind it.
  final tower = Rect.fromLTRB(cx - 80, river - 440, cx + 80, river - 120);
  _box(c, tower, look);
  for (var i = 0; i < 3; i++) {
    c.drawLine(Offset(tower.left, tower.top + 80 + i * 80), Offset(tower.right, tower.top + 80 + i * 80), crease);
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(cx - 18, tower.top + 30 + i * 80, 36, 40), topLeft: const Radius.circular(18), topRight: const Radius.circular(18)),
        newPaint()..color = Color.lerp(look.sky, look.far2, 0.3)!);
  }
  for (var x = tower.left; x < tower.right; x += 20) {
    c.drawRect(Rect.fromLTWH(x, tower.top - 14, 12, 14), newPaint()..color = look.far2);
  }
  // Round corner turrets with little ribbed domes.
  void turret(double x, double y, double size) {
    c.drawRect(Rect.fromCenter(center: Offset(x, y + size), width: size, height: size * 1.6), newPaint()..color = stone);
    _two(c, [Offset(x - size * 0.6, y + size * 0.2), Offset(x, y - size * 0.7), Offset(x, y + size * 0.2)], [Offset(x, y - size * 0.7), Offset(x + size * 0.6, y + size * 0.2), Offset(x, y + size * 0.2)], look);
  }

  turret(tower.left, tower.top, 26);
  turret(tower.right, tower.top, 26);
  final bastion = Rect.fromLTRB(cx - 220, river - 140, cx + 220, river);
  _box(c, bastion, look);
  for (var i = 0; i < 6; i++) {
    final x = bastion.left + 40 + i * 72;
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x - 10, bastion.top + 40, 20, 32), topLeft: const Radius.circular(10), topRight: const Radius.circular(10)), newPaint()..color = look.sky);
  }
  for (final x in [bastion.left, bastion.right, bastion.left + 110, bastion.right - 110]) {
    turret(x, bastion.top - 10, 20);
  }
  // A few seabirds, far off.
  final bird = newPaint()
    ..color = Color.lerp(look.sky, look.light, 0.25)!
    ..strokeWidth = 2
    ..style = PaintingStyle.stroke;
  for (final (x, y) in [(0.7, 0.2), (0.75, 0.24), (0.2, 0.3)]) {
    c.drawPath(Path()
      ..moveTo(w * x - 10, h * y)
      ..quadraticBezierTo(w * x - 5, h * y - 6, w * x, h * y)
      ..quadraticBezierTo(w * x + 5, h * y - 6, w * x + 10, h * y), bird);
  }
}

// --- Norway: Borgund stave church's stacked roofs and dragon heads, a fjord between sharp cliffs ---

/// The fjord's water line, for a sky of [size] (the longship rocks on it).
double fjordWater(Size size) => size.height * 0.76;

void _borgund(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, water = fjordWater(size);
  // The sharp cliffs either side of the fjord, far behind, and the water.
  final far = _faded(look, 0.35);
  _two(c, [Offset(0, water), Offset(0, h * 0.12), Offset(w * 0.18, h * 0.2), Offset(w * 0.3, water)], [Offset(w * 0.18, h * 0.2), Offset(w * 0.36, h * 0.5), Offset(w * 0.4, water), Offset(w * 0.3, water)], far);
  _two(c, [Offset(w * 0.62, water), Offset(w * 0.72, h * 0.3), Offset(w * 0.86, h * 0.1), Offset(w * 0.86, water)], [Offset(w * 0.86, h * 0.1), Offset(w, h * 0.16), Offset(w, water), Offset(w * 0.86, water)], far);
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  // The church on the near shore: a dark wooden body, then tiers of short steep roofs (skirts) with plank walls
  // between, narrowing upwards to a tall pointed spire; dragon heads curling out from the upper gable ends.
  final cx = w * 0.5, base = water - 10;
  final wood = Color.lerp(look.far2, look.sky, 0.15)!;
  _box(c, Rect.fromLTRB(cx - 140, base - 80, cx + 140, base), look);
  var y = base - 80;
  for (var i = 0; i < 4; i++) {
    final half = 175 - i * 36.0, wall = 110 - i * 24.0;
    // The roof skirt: steep, from the wall below out to its eaves and up to the next wall.
    _two(c, [Offset(cx - half, y), Offset(cx - half * 0.62, y - 46), Offset(cx, y - 46), Offset(cx, y)], [Offset(cx, y - 46), Offset(cx + half * 0.62, y - 46), Offset(cx + half, y), Offset(cx, y)], look);
    for (var k = 1; k < 4; k++) {
      c.drawLine(Offset(cx - half + k * half * 0.1, y - k * 11.5), Offset(cx + half - k * half * 0.1, y - k * 11.5), crease); // (shingle rows)
    }
    y -= 46;
    final wallRect = Rect.fromLTRB(cx - half * 0.62, y - wall * 0.5, cx + half * 0.62, y);
    c.drawRect(wallRect, newPaint()..color = wood);
    for (var x = wallRect.left + 12; x < wallRect.right; x += 16) {
      c.drawLine(Offset(x, wallRect.top), Offset(x, wallRect.bottom), crease); // (the upright staves)
    }
    if (i >= 1) {
      for (final sx in [-1.0, 1.0]) {
        final tip = Offset(cx + sx * half * 0.62, y - wall * 0.5);
        _poly(c, [tip, tip + Offset(sx * 22, -26), tip + Offset(sx * 32, -18), tip + Offset(sx * 16, -6)], look.far2); // a dragon head
      }
    }
    y -= wall * 0.5;
  }
  _two(c, [Offset(cx - 34, y), Offset(cx, y - 170), Offset(cx, y)], [Offset(cx, y - 170), Offset(cx + 34, y), Offset(cx, y)], look);
  c.drawLine(Offset(cx, y - 170), Offset(cx, y - 200), crease);
}

// --- Morocco: Aït Benhaddou's clay towers and houses packed up a hill, palms, a dry river, camels far off ---

/// The far dunes' line, for a sky of [size] (the camels walk along it).
double benhaddouDunes(Size size) => size.height * 0.62;

void _aitBenhaddou(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, dunes = benhaddouDunes(size);
  // The far dunes (low and faint), the hill, and the dry riverbed along the bottom.
  _poly(c, [Offset(0, dunes), Offset(w * 0.25, dunes - 20), Offset(w * 0.5, dunes - 4), Offset(w * 0.8, dunes - 24), Offset(w, dunes - 6), Offset(w, h), Offset(0, h)], _faded(look, 0.45).far);
  final hillTop = h * 0.3;
  _two(c, [Offset(w * 0.15, h * 0.8), Offset(w * 0.32, h * 0.46), Offset(w * 0.46, hillTop), Offset(w * 0.46, h * 0.8)],
      [Offset(w * 0.46, hillTop), Offset(w * 0.62, h * 0.44), Offset(w * 0.82, h * 0.8), Offset(w * 0.46, h * 0.8)], look);
  // Square towers with notched tops and flat-roofed houses, stepping up the hill.
  final clay = _pale(look, 0.08), window = newPaint()..color = Color.lerp(look.sky, look.far2, 0.3)!;
  for (var i = 0; i < 14; i++) {
    final u = (i * 0.618) % 1;
    final x = w * (0.2 + u * 0.58);
    final ground = h * 0.8 - (1 - ((x - w * 0.46).abs() / (w * 0.32)).clamp(0.0, 1.0)) * (h * 0.8 - hillTop) * 0.92;
    final tower = i % 3 == 0;
    final width = tower ? 50.0 : 80.0 + (i * 13) % 30, tall = tower ? 150.0 : 60.0 + (i * 17) % 40;
    final r = Rect.fromLTWH(x - width / 2, ground - tall, width, tall + 30);
    _two(c, [r.topLeft, Offset(r.center.dx, r.top), Offset(r.center.dx, r.bottom), r.bottomLeft], [Offset(r.center.dx, r.top), r.topRight, r.bottomRight, Offset(r.center.dx, r.bottom)],
        ArenaLook(sky: look.sky, far: clay, far2: _pale(look, 0.02), light: look.light, mid: look.mid, dark: look.dark));
    if (tower) {
      for (var k = 0; k < 3; k++) {
        c.drawRect(Rect.fromLTWH(r.left + 4 + k * 17, r.top - 10, 10, 10), newPaint()..color = clay);
      }
    }
    c.drawRect(Rect.fromLTWH(r.left + width * 0.3, r.top + 20, 6, 10), window);
  }
  // The pale dry riverbed and a few palms.
  c.drawRect(Rect.fromLTRB(0, h * 0.8, w, h), newPaint()..color = _pale(look, 0.04));
  for (final (x, dir) in [(0.08, 1.0), (0.9, -1.0), (0.14, 1.0)]) {
    final foot = Offset(w * x, h * 0.82), top = foot + Offset(dir * 30, -220);
    c.drawLine(foot, top, newPaint()
      ..color = look.far2
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round);
    for (var k = 0; k < 6; k++) {
      final a = -pi / 2 + (k - 2.5) * 0.55;
      final tip = top + Offset(cos(a) * 90, sin(a) * 40 + 34);
      _two(c, [top, tip, top + Offset(cos(a) * 45, sin(a) * 20 + 24)], [top, top + Offset(cos(a) * 45, sin(a) * 20 + 24), tip + const Offset(0, 5)], look);
    }
  }
}

// --- South Africa: Table Mountain with its tablecloth of cloud, city lights and a curved bay below ---

/// The flat top's ends and height, for a sky of [size] (the tablecloth pours over its front edge).
(double, double, double) tableTop(Size size) => (size.width * 0.18, size.width * 0.82, size.height * 0.32);

void _tableMountain(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final (left, right, top) = tableTop(size);
  final foot = h * 0.72;
  // The long flat-topped mountain, with Devil's Peak and Lion's Head either side.
  _two(c, [Offset(0, foot), Offset(w * 0.06, h * 0.42), Offset(w * 0.12, h * 0.36), Offset(left, top), Offset(w * 0.5, top), Offset(w * 0.5, foot)],
      [Offset(w * 0.5, top), Offset(right, top), Offset(w * 0.9, h * 0.44), Offset(w * 0.96, h * 0.5), Offset(w, foot), Offset(w * 0.5, foot)], look);
  for (var x = left + 60; x < right; x += 110) {
    c.drawLine(Offset(x, top + 10), Offset(x - 30, foot), crease); // (gullies down the face)
  }
  // The tablecloth: a sheet of cloud lying on the top, its front edge hanging a little over.
  final cloth = Path()..moveTo(left - 20, top + 4);
  for (var x = left; x <= right + 20; x += 40) {
    cloth.lineTo(x, top - 10 - sin(x * 0.05) * 6);
  }
  for (var x = right + 20; x >= left - 20; x -= 40) {
    cloth.lineTo(x, top + 20 + sin(x * 0.07) * 10);
  }
  cloth.close();
  c.drawPath(cloth, newPaint()..color = skyCream.withValues(alpha: 0.22));
  // The city at its foot: a band of small lights, and the curved dark bay in front.
  final city = Color.lerp(look.sky, look.far2, 0.6)!;
  c.drawRect(Rect.fromLTRB(0, foot - 10, w, h * 0.8), newPaint()..color = city);
  final lights = newPaint()..color = skyCream.withValues(alpha: 0.35);
  final r = Random(23);
  for (var i = 0; i < 60; i++) {
    c.drawRect(Rect.fromLTWH(w * r.nextDouble(), foot - 6 + r.nextDouble() * (h * 0.08), 3, 2), lights);
  }
  final bay = Path()
    ..moveTo(0, h * 0.8)
    ..quadraticBezierTo(w * 0.5, h * 0.74, w, h * 0.8)
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  c.drawPath(bay, newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
}

// --- The live effects ---

void _paintLife6(Canvas c, ArenaLook look, String themeId, Size size, double t) {
  final w = size.width;
  switch (themeId) {
    case 'chile': // the moon's reflection shimmering on the ocean
      final (moon, r, sea) = moaiMoon(size);
      _life
        ..color = skyCream.withValues(alpha: 0.16)
        ..strokeWidth = 2;
      for (var i = 0; i < 9; i++) {
        final y = sea + 10 + i * 14.0;
        final half = r * (0.5 - i * 0.04) * (0.7 + 0.3 * sin(t * 1.3 + i * 1.9));
        final x = moon.dx + sin(t * 0.9 + i * 2.3) * 12;
        c.drawLine(Offset(x - half, y), Offset(x + half, y), _life);
      }
    case 'portugal': // a tall sailing ship moving slowly across, behind the tower
      final river = belemRiver(size);
      final x = ((t * 14) % (w + 400)) - 200, y = river - 8;
      _life.color = Color.lerp(look.sky, look.far2, 0.55)!;
      _shape
        ..reset()
        ..moveTo(x - 90, y - 24)
        ..lineTo(x + 100, y - 24)
        ..lineTo(x + 80, y)
        ..lineTo(x - 76, y)
        ..close();
      c.drawPath(_shape, _life);
      _life.color = Color.lerp(look.sky, look.light, 0.18)!;
      for (final (dx, tall) in [(-50.0, 130.0), (10.0, 170.0), (64.0, 120.0)]) {
        _shape
          ..reset()
          ..moveTo(x + dx - 24, y - 34)
          ..lineTo(x + dx - 18, y - 34 - tall)
          ..lineTo(x + dx + 22, y - 30 - tall)
          ..lineTo(x + dx + 26, y - 34)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'norway': // the longship rocking gently on the fjord
      final water = fjordWater(size);
      final x = w * 0.74, y = water + 14;
      final roll = sin(t * 1.1) * 0.06;
      c.save();
      c.translate(x, y);
      c.rotate(roll);
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.45)!;
      _shape
        ..reset()
        ..moveTo(-110, -28)
        ..quadraticBezierTo(-90, 4, 0, 6)
        ..quadraticBezierTo(90, 4, 110, -28)
        ..lineTo(96, -8)
        ..lineTo(-96, -8)
        ..close();
      c.drawPath(_shape, _life);
      _life.color = Color.lerp(look.sky, look.light, 0.16)!;
      c.drawRect(const Rect.fromLTWH(-34, -98, 68, 72), _life); // (the square sail, down to the hull)
      c.restore();
    case 'morocco': // a line of camels walking slowly across the far dunes
      final dunes = benhaddouDunes(size);
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!;
      for (var i = 0; i < 5; i++) {
        final x = ((t * 12 + i * 46) % (w + 300)) - 150, y = dunes - 14 + sin(t * 3 + i) * 1.5;
        final step = sin(t * 4 + i * 1.3) * 3;
        _shape
          ..reset()
          ..moveTo(x - 18, y + 14)
          ..lineTo(x - 16 + step, y)
          ..lineTo(x - 10, y - 8)
          ..lineTo(x, y - 4)
          ..lineTo(x + 8, y - 10)
          ..lineTo(x + 14, y - 2)
          ..lineTo(x + 20, y - 16)
          ..lineTo(x + 26, y - 14)
          ..lineTo(x + 18, y + 2)
          ..lineTo(x + 16 - step, y + 14)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'southafrica': // the tablecloth pouring slowly over the front edge
      final (left, right, top) = tableTop(size);
      // (Soft, wide puffs rolling a little way down the face and fading: cloud, not drips.)
      for (var i = 0; i < 8; i++) {
        final x = left + (right - left) * ((i * 0.618 + 0.05) % 1);
        final fall = (t * (6 + (i % 3) * 2) + i * 23) % 90;
        _life.color = skyCream.withValues(alpha: 0.11 * (1 - fall / 90));
        c.drawOval(Rect.fromCenter(center: Offset(x + fall * 0.2, top + 20 + fall), width: 90 - fall * 0.3, height: 26 + fall * 0.2), _life);
      }
    default:
      _paintLife7(c, look, themeId, size, t); // (Task 12.0)
  }
}
