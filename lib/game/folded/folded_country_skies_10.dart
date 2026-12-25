part of 'folded_country_skies.dart';

// Task 12.3: the last five second landmarks: Ko Tapu in Phang Nga Bay, the Si-o-se-pol bridge in Isfahan, the Torres
// del Paine, Trolltunga, and Jemaa el-Fnaa's night market in Marrakech (its minaret far off).

/// Task 12.3's backdrop ids.
const backdrops12d = {'needlerock', 'thirtythreearches', 'howlingtowers', 'trollstongue', 'nightmarket'};

bool _paintSky10(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'needlerock':
      _needleRock(c, look, size, crease);
    case 'thirtythreearches':
      _thirtyThreeArches(c, look, size, crease);
    case 'howlingtowers':
      _howlingTowers(c, look, size, crease);
    case 'trollstongue':
      _trollsTongue(c, look, size, crease);
    case 'nightmarket':
      _nightMarket(c, look, size, crease);
    default:
      return _paintSky11(c, look, id, size, crease); // (Task 13.1)
  }
  return true;
}

// --- Needle Rock: a tall rock, thin at the bottom and fat at the top, in a green bay between steep bushy islands ---

/// The bay's water line, for a sky of [size].
double needleBay(Size size) => size.height * 0.78;

void _needleRock(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, bay = needleBay(size);
  final green = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF4E6650), 0.32), far2: _tint(look, const Color(0xFF3E5240), 0.26), light: look.light, mid: look.mid, dark: look.dark);
  // Steep bushy islands either side, far ones fainter.
  for (final (x, tall, wide, k) in [(0.08, 520.0, 260.0, 0.0), (0.24, 380.0, 200.0, 0.35), (0.76, 440.0, 220.0, 0.3), (0.94, 560.0, 280.0, 0.0)]) {
    final cx = w * x, l = _faded(green, k);
    _two(c, [Offset(cx - wide / 2, bay), Offset(cx - wide * 0.46, bay - tall * 0.7), Offset(cx - wide * 0.2, bay - tall), Offset(cx, bay - tall - 10), Offset(cx, bay)],
        [Offset(cx, bay - tall - 10), Offset(cx + wide * 0.24, bay - tall * 0.94), Offset(cx + wide * 0.44, bay - tall * 0.6), Offset(cx + wide / 2, bay), Offset(cx, bay)], l);
    for (var i = 0; i < 4; i++) {
      c.drawCircle(Offset(cx + (i - 1.5) * wide * 0.2, bay - tall + 10 + 14 * (i % 2)), wide * 0.16, newPaint()..color = l.far2); // (the bushes on top)
    }
  }
  c.drawRect(Rect.fromLTRB(0, bay, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF1E3A34), 0.4)!);
  // The needle: narrow at the waterline, swelling to a fat top with bushes, a dark notch where the sea wore it away.
  final cx = w * 0.5, stone = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF8A7A66), 0.22), far2: _tint(look, const Color(0xFF6A5E50), 0.16), light: look.light, mid: look.mid, dark: look.dark);
  _two(c, [Offset(cx - 34, bay), Offset(cx - 50, bay - 120), Offset(cx - 110, bay - 330), Offset(cx - 100, bay - 470), Offset(cx - 10, bay - 520), Offset(cx, bay - 520), Offset(cx, bay)],
      [Offset(cx, bay - 520), Offset(cx + 70, bay - 500), Offset(cx + 120, bay - 400), Offset(cx + 96, bay - 260), Offset(cx + 46, bay - 110), Offset(cx + 30, bay), Offset(cx, bay)], stone);
  for (var k = 1; k < 5; k++) {
    c.drawLine(Offset(cx - 100 + k * 6, bay - 80 * k - 120), Offset(cx + 90 - k * 4, bay - 80 * k - 100), crease); // (the rock's bands)
  }
  for (var i = 0; i < 3; i++) {
    c.drawCircle(Offset(cx - 60 + i * 60, bay - 516 + 8 * (i % 2)), 34, newPaint()..color = green.far2);
  }
}

// --- Thirty-Three Arches: a long, low bridge of two rows of pointed arches, each softly lit, reflected in a dark river ---

/// The river's surface and the bridge's arch spans (left edges), for a sky of [size].
double archesRiver(Size size) => size.height * 0.66;
const _archCount = 15;
double archSpan(Size size) => size.width / _archCount;

void _thirtyThreeArches(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, river = archesRiver(size), span = archSpan(size);
  final brick = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF8A6E52), 0.18), far2: _tint(look, const Color(0xFF6A5442), 0.12), light: look.light, mid: look.mid, dark: look.dark);
  final glow = skyCream.withValues(alpha: 0.16), dim = Color.lerp(look.sky, brick.far2, 0.2)!;
  c.drawRect(Rect.fromLTRB(0, river, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!);
  final top = river - 210;
  _box(c, Rect.fromLTRB(0, top, w, river), brick);
  c.drawLine(Offset(0, top + 18), Offset(w, top + 18), crease);
  for (var i = 0; i < _archCount; i++) {
    final x = i * span, cx = x + span / 2;
    // The lower row: a tall pointed arch down to the water, lit softly from inside.
    c.drawPath(Path()
      ..moveTo(cx - span * 0.32, river)
      ..lineTo(cx - span * 0.32, river - 80)
      ..quadraticBezierTo(cx - span * 0.3, river - 130, cx, river - 150)
      ..quadraticBezierTo(cx + span * 0.3, river - 130, cx + span * 0.32, river - 80)
      ..lineTo(cx + span * 0.32, river)
      ..close(), newPaint()..color = i.isEven ? glow : dim);
    // The upper row: two small arches over each.
    for (final dx in [-0.2, 0.2]) {
      c.drawPath(Path()
        ..moveTo(cx + span * dx - 10, river - 165)
        ..lineTo(cx + span * dx - 10, river - 185)
        ..lineTo(cx + span * dx, river - 198)
        ..lineTo(cx + span * dx + 10, river - 185)
        ..lineTo(cx + span * dx + 10, river - 165)
        ..close(), newPaint()..color = look.sky);
    }
  }
  // The reflection: the lit arches faint on the dark river.
  for (var i = 0; i < _archCount; i += 2) {
    final cx = i * span + span / 2;
    _poly(c, [Offset(cx - span * 0.32, river), Offset(cx + span * 0.32, river), Offset(cx + span * 0.22, river + 110), Offset(cx - span * 0.22, river + 110)], skyCream.withValues(alpha: 0.07));
  }
}

// --- Howling Towers: three sharp granite towers over a snowy ridge and a dark lake ---

/// The towers' tops (x and y), for a sky of [size].
List<Offset> towerTops(Size size) => [Offset(size.width * 0.38, size.height * 0.16), Offset(size.width * 0.5, size.height * 0.1), Offset(size.width * 0.62, size.height * 0.18)];

void _howlingTowers(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, lake = h * 0.8, ridge = h * 0.56;
  final granite = ArenaLook(sky: look.sky, far: _pale(look, 0.12), far2: _pale(look, 0.02), light: look.light, mid: look.mid, dark: look.dark);
  final snow = Color.lerp(look.far2, look.light, 0.2)!;
  // The towers rising from the ridge: tall sharp spikes, lit on the left.
  for (final (i, t) in towerTops(size).indexed) {
    final half = 70.0 + 10 * i;
    _two(c, [Offset(t.dx - half, ridge + 30), Offset(t.dx - half * 0.5, t.dy + 120), Offset(t.dx - 8, t.dy + 10), Offset(t.dx, t.dy), Offset(t.dx, ridge + 30)],
        [Offset(t.dx, t.dy), Offset(t.dx + 10, t.dy + 20), Offset(t.dx + half * 0.45, t.dy + 140), Offset(t.dx + half, ridge + 30), Offset(t.dx, ridge + 30)], granite);
    c.drawLine(Offset(t.dx - half * 0.3, t.dy + 200), Offset(t.dx + half * 0.3, t.dy + 230), crease);
  }
  // The snowy ridge, dark rock below, and the lake.
  _two(c, [Offset(0, lake), Offset(0, ridge + 60), Offset(w * 0.3, ridge), Offset(w * 0.5, ridge + 20), Offset(w * 0.5, lake)], [Offset(w * 0.5, ridge + 20), Offset(w * 0.72, ridge - 10), Offset(w, ridge + 70), Offset(w, lake), Offset(w * 0.5, lake)], _faded(look, 0.1));
  _poly(c, [Offset(w * 0.18, ridge + 26), Offset(w * 0.3, ridge), Offset(w * 0.5, ridge + 20), Offset(w * 0.72, ridge - 10), Offset(w * 0.86, ridge + 34), Offset(w * 0.72, ridge + 24), Offset(w * 0.5, ridge + 46), Offset(w * 0.3, ridge + 30)], snow);
  c.drawRect(Rect.fromLTRB(0, lake, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!);
}

// --- Troll's Tongue: a thin slab sticking straight out from a cliff high above a long lake, snowy peaks beyond ---

/// The aurora's band (its middle height), for a sky of [size].
double auroraHeight(Size size) => size.height * 0.22;

void _trollsTongue(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, lake = h * 0.82;
  // Snowy mountains on the far side of the lake.
  final far = _faded(look, 0.4), snow = Color.lerp(look.far2, look.light, 0.22)!;
  for (final (x, peak) in [(0.45, 0.4), (0.62, 0.32), (0.8, 0.42), (0.96, 0.36)]) {
    _two(c, [Offset(w * (x - 0.14), lake), Offset(w * x, h * peak), Offset(w * x, lake)], [Offset(w * x, h * peak), Offset(w * (x + 0.14), lake), Offset(w * x, lake)], far);
    _poly(c, [Offset(w * (x - 0.04), h * peak + 70), Offset(w * x, h * peak), Offset(w * (x + 0.04), h * peak + 70), Offset(w * x, h * peak + 50)], snow);
  }
  c.drawRect(Rect.fromLTRB(0, lake, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!);
  // The near cliff on the left, high up, and the tongue: a thin slab sticking straight out over the drop.
  final top = h * 0.42;
  _two(c, [Offset(0, h), Offset(0, top - 40), Offset(w * 0.18, top), Offset(w * 0.24, h)], [Offset(w * 0.18, top), Offset(w * 0.26, top + 120), Offset(w * 0.3, h), Offset(w * 0.24, h)], look);
  _two(c, [Offset(w * 0.17, top), Offset(w * 0.17, top - 16), Offset(w * 0.33, top - 30), Offset(w * 0.33, top - 14)], [Offset(w * 0.33, top - 30), Offset(w * 0.4, top - 36), Offset(w * 0.4, top - 24), Offset(w * 0.33, top - 14)], look);
  c.drawLine(Offset(w * 0.17, top - 16), Offset(w * 0.4, top - 36), crease);
}

// --- Night Market: rows of tents and food stalls, soft hanging lamps, rising smoke, a square minaret far behind ---

/// The market's stall line and the lamps' hooks (x, y), for a sky of [size].
double marketStalls(Size size) => size.height * 0.74;
Offset marketLamp(Size size, int i) => Offset(size.width * (0.1 + i * 0.16), marketStalls(size) - 150 - 20 * (i % 2));

void _nightMarket(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, stalls = marketStalls(size);
  final clay = ArenaLook(sky: look.sky, far: _tint(look, const Color(0xFF8A6450), 0.3), far2: _tint(look, const Color(0xFF6A4E40), 0.24), light: look.light, mid: look.mid, dark: look.dark);
  // The square minaret far behind, and low walls.
  final far = _faded(clay, 0.45), mx = w * 0.7;
  _box(c, Rect.fromLTRB(mx - 50, h * 0.24, mx + 50, stalls), far);
  _box(c, Rect.fromLTRB(mx - 22, h * 0.19, mx + 22, h * 0.24), far);
  for (var k = 0; k < 3; k++) {
    c.drawRect(Rect.fromLTWH(mx - 24, h * 0.3 + k * 80, 48, 30), newPaint()..color = Color.lerp(look.sky, far.far2, 0.3)!);
  }
  _two(c, [Offset(0, stalls), Offset(0, stalls - 120), Offset(w * 0.5, stalls - 100), Offset(w * 0.5, stalls)], [Offset(w * 0.5, stalls - 100), Offset(w, stalls - 130), Offset(w, stalls), Offset(w * 0.5, stalls)], _faded(clay, 0.3));
  // Rows of tents: pointed and flat canopies over stalls.
  for (var i = 0; i < 9; i++) {
    final x = w * (0.02 + i * 0.11), tw = w * 0.1, roof = stalls - 110 - 14 * (i % 3);
    _box(c, Rect.fromLTRB(x, roof + 30, x + tw, stalls), _faded(clay, 0.15));
    _two(c, [Offset(x - 10, roof + 34), Offset(x + tw / 2, roof - (i.isEven ? 40 : 10)), Offset(x + tw / 2, roof + 34)], [Offset(x + tw / 2, roof - (i.isEven ? 40 : 10)), Offset(x + tw + 10, roof + 34), Offset(x + tw / 2, roof + 34)], clay);
    c.drawRect(Rect.fromLTRB(x + tw * 0.15, roof + 60, x + tw * 0.85, stalls - 20), newPaint()..color = skyCream.withValues(alpha: 0.12)); // (the stall's glow)
  }
  c.drawRect(Rect.fromLTRB(0, stalls, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.25)!);
}

// --- The live effects ---

void _paintLife10(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width;
  switch (id) {
    case 'needlerock': // a long-tail boat gliding slowly across the bay
      final bay = needleBay(size), x = ((t * 18) % (w + 300)) - 150, y = bay + 22;
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.4)!;
      _shape
        ..reset()
        ..moveTo(x - 70, y - 14)
        ..quadraticBezierTo(x - 40, y + 4, x + 40, y + 2)
        ..lineTo(x + 76, y - 18)
        ..lineTo(x + 60, y - 6)
        ..lineTo(x - 50, y - 6)
        ..close();
      c.drawPath(_shape, _life);
      _life
        ..color = Color.lerp(look.sky, look.light, 0.16)!
        ..strokeWidth = 2;
      c.drawLine(Offset(x - 70, y - 10), Offset(x - 100, y + 6), _life); // (the long-tail propeller shaft)
      c.drawRect(Rect.fromLTWH(x - 10, y - 26, 30, 20), _life); // (the canopy)
    case 'thirtythreearches': // the arch lights shimmering in the river's reflection
      final river = archesRiver(size), span = archSpan(size);
      _life
        ..color = skyCream.withValues(alpha: 0.18)
        ..strokeWidth = 3;
      for (var k = 0; k < 12; k++) {
        final i = (k * 2) % _archCount, cx = i * span + span / 2;
        final y = river + 20 + (k % 3) * 28, half = span * (0.18 - (k % 3) * 0.04) * (0.7 + 0.3 * sin(t * 2.1 + k * 1.3));
        final x = cx + sin(t * 1.4 + k * 2.2) * 6;
        c.drawLine(Offset(x - half, y), Offset(x + half, y), _life);
      }
    case 'howlingtowers': // torn cloud strips streaming past the tower tops
      final tops = towerTops(size);
      for (var i = 0; i < 6; i++) {
        final y = tops[i % 3].dy + 60 + (i ~/ 3) * 70, x = ((t * (70 + i * 12) + i * 330) % (w + 600)) - 300;
        _life.color = skyCream.withValues(alpha: 0.1 + 0.04 * (i % 2));
        _shape
          ..reset()
          ..moveTo(x - 160, y + 6)
          ..lineTo(x - 60, y - 8)
          ..lineTo(x + 40, y - 4)
          ..lineTo(x + 170, y - 14)
          ..lineTo(x + 120, y + 6)
          ..lineTo(x - 20, y + 12)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'trollstongue': // a soft, dull green-grey northern light ribbon waving slowly (muted, never bright)
      final mid = auroraHeight(size);
      _life.color = Color.lerp(look.far2, const Color(0xFF7E9A88), 0.35)!.withValues(alpha: 0.4);
      _shape
        ..reset()
        ..moveTo(0, mid);
      for (var k = 1; k <= 8; k++) {
        _shape.lineTo(w * k / 8, mid + sin(t * 0.4 + k * 0.9) * 50);
      }
      for (var k = 8; k >= 0; k--) {
        _shape.lineTo(w * k / 8, mid + 40 + 30 * (0.5 + 0.5 * sin(t * 0.6 + k * 1.3)) + sin(t * 0.4 + k * 0.9) * 50);
      }
      _shape.close();
      c.drawPath(_shape, _life);
    case 'nightmarket': // smoke curls rising from the stalls; the hanging lamps sway
      final stalls = marketStalls(size);
      for (var i = 0; i < 6; i++) {
        final rise = (t * 22 + i * 47) % 220, x = w * (0.07 + i * 0.16) + sin(t * 0.8 + rise * 0.03 + i) * 16;
        _life.color = skyCream.withValues(alpha: 0.16 * (1 - rise / 220));
        c.drawOval(Rect.fromCenter(center: Offset(x, stalls - 130 - rise), width: 24 + rise * 0.18, height: 14 + rise * 0.06), _life);
      }
      for (var i = 0; i < 6; i++) {
        final hook = marketLamp(size, i), a = sin(t * 1.3 + i * 1.1) * 0.25;
        final lamp = hook + Offset(sin(a), cos(a)) * 40;
        _life.color = skyCream.withValues(alpha: 0.4);
        c.drawCircle(lamp, 9, _life);
      }
    default:
      _paintLife11(c, look, id, size, t); // (Task 13.1)
  }
}
