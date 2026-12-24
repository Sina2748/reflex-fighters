part of 'folded_country_skies.dart';

// Task 13.8: Hwaseong Fortress under a big moon, Château Frontenac's copper roofs, Niagara Falls, the Dom Luís I Bridge
// in Porto, and the Benagil sea cave (indoors, but for the hole in its roof).

/// Task 13.8's backdrop ids.
const backdrops13h = {'moonlitrampart', 'copperroofs', 'thunderfalls', 'doubledeck', 'caveoflight'};

bool _paintSky18(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'moonlitrampart':
      _moonlitRampart(c, look, size, crease);
    case 'copperroofs':
      _copperRoofs(c, look, size, crease);
    case 'thunderfalls':
      _thunderFalls(c, look, size, crease);
    case 'doubledeck':
      _doubleDeck(c, look, size, crease);
    case 'caveoflight':
      _caveOfLight(c, look, size, crease);
    default:
      return _paintSky19(c, look, id, size, crease);
  }
  return true;
}

// --- Moonlit Rampart: a long stone wall winding over low hills, a two-roof gate, round lookout towers, a big moon ---

/// The wall's top line (x -> y) and its flags, for a sky of [size].
double rampartY(Size size, double x) => size.height * (0.6 + 0.06 * sin(x / size.width * 2 * pi * 1.3));
List<double> rampartFlags(Size size) => [for (var i = 0; i < 6; i++) size.width * (0.1 + i * 0.16)];

void _moonlitRampart(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFF8A8478), const Color(0xFF6A6660), 0.22), roof = _hued(look, const Color(0xFF4A4A54), const Color(0xFF3A3A44), 0.3);
  c.drawCircle(Offset(w * 0.78, h * 0.24), 90, newPaint()..color = skyCream.withValues(alpha: 0.2)); // (the big soft moon)
  // The low hills.
  _poly(c, [Offset(0, h), Offset(0, h * 0.62), Offset(w * 0.3, h * 0.54), Offset(w * 0.6, h * 0.62), Offset(w, h * 0.56), Offset(w, h)], Color.lerp(look.sky, look.far2, 0.5)!);
  // The winding wall with its battlements.
  final wall = Path()..moveTo(0, h);
  for (var x = 0.0; x <= w; x += w / 40) {
    wall.lineTo(x, rampartY(size, x));
  }
  wall
    ..lineTo(w, h)
    ..close();
  c.drawPath(wall, newPaint()..color = Color.lerp(stone.far2, look.sky, 0.35)!);
  for (var x = 0.0; x < w; x += w / 60) {
    c.drawRect(Rect.fromLTWH(x, rampartY(size, x) - 12, w / 120, 12), newPaint()..color = stone.far2);
  }
  // Round lookout towers and the gate with two roofs (and its half-round wall in front).
  for (final x in [0.15, 0.4, 0.88]) {
    final y = rampartY(size, w * x);
    _box(c, Rect.fromLTRB(w * x - 30, y - 60, w * x + 30, y + 40), stone);
  }
  final gx = w * 0.62, gy = rampartY(size, gx);
  _box(c, Rect.fromLTRB(gx - 90, gy - 80, gx + 90, gy + 60), stone);
  for (final (k, half, y) in [(0, 120.0, gy - 80), (1, 90.0, gy - 140)]) {
    _two(c, [Offset(gx - half - 16, y + 10), Offset(gx - half + 20, y - 30), Offset(gx, y - 34), Offset(gx, y + 10)], [Offset(gx, y - 34), Offset(gx + half - 20, y - 30), Offset(gx + half + 16, y + 10), Offset(gx, y + 10)], _faded(roof, k * 0.05));
    if (k == 0) _box(c, Rect.fromLTRB(gx - 60, gy - 140, gx + 60, gy - 80), stone);
  }
  c.drawArc(Rect.fromCenter(center: Offset(gx, gy + 60), width: 300, height: 120), pi, pi, false, newPaint()..color = stone.far..style = PaintingStyle.stroke..strokeWidth = 14);
}

// --- Copper Roofs: a huge castle-like hotel on a cliff: steep dull-green copper roofs, one tall square tower ---

/// The hotel's windows (that switch on and off), for a sky of [size].
List<Offset> hotelWindows(Size size) => [for (var i = 0; i < 10; i++) Offset(size.width * (0.32 + (i % 5) * 0.08), size.height * (0.46 + (i ~/ 5) * 0.08))];

void _copperRoofs(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFF7A6A5E), const Color(0xFF5E524A), 0.26), copper = _hued(look, const Color(0xFF5A7A6A), const Color(0xFF465E54), 0.3);
  // The cliff, and the long terrace at its foot.
  _poly(c, [Offset(0, h), Offset(0, h * 0.66), Offset(w * 0.8, h * 0.66), Offset(w, h * 0.74), Offset(w, h)], Color.lerp(look.sky, stone.far2, 0.6)!);
  c.drawRect(Rect.fromLTRB(w * 0.1, h * 0.8, w * 0.9, h * 0.82), newPaint()..color = stone.far);
  // The hotel's wings with steep copper roofs and small roof windows.
  for (final (x0, x1, top) in [(0.24, 0.42, 0.42), (0.42, 0.62, 0.4), (0.62, 0.74, 0.44)]) {
    final r = Rect.fromLTRB(w * x0, h * top, w * x1, h * 0.66);
    _box(c, r, stone);
    _two(c, [Offset(r.left - 6, r.top), Offset(r.left + 30, r.top - 90), Offset(r.center.dx, r.top - 90), Offset(r.center.dx, r.top)], [Offset(r.center.dx, r.top - 90), Offset(r.right - 30, r.top - 90), Offset(r.right + 6, r.top), Offset(r.center.dx, r.top)], copper);
    for (var k = 0; k < 3; k++) {
      final dx = r.left + r.width * (k + 0.5) / 3;
      _poly(c, [Offset(dx - 10, r.top - 30), Offset(dx, r.top - 50), Offset(dx + 10, r.top - 30)], copper.far2);
    }
  }
  // The tall square tower with its steep copper roof.
  final tower = Rect.fromLTRB(w * 0.49, h * 0.22, w * 0.55, h * 0.66);
  _box(c, tower, stone);
  _two(c, [Offset(tower.left - 8, tower.top), Offset(tower.center.dx, tower.top - 120), Offset(tower.center.dx, tower.top)], [Offset(tower.center.dx, tower.top - 120), Offset(tower.right + 8, tower.top), Offset(tower.center.dx, tower.top)], copper);
  for (final p in hotelWindows(size)) {
    c.drawRect(Rect.fromCenter(center: p, width: 10, height: 16), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
  }
}

// --- Thunder Falls: a wide curved curtain of falling water between two dark banks, mist at the bottom, one small boat ---

/// The falls' top edge and foot, for a sky of [size].
(double, double, double, double) fallsShape(Size size) => (size.width * 0.14, size.width * 0.86, size.height * 0.40, size.height * 0.74);

void _thunderFalls(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (left, right, top, foot) = fallsShape(size);
  final w = size.width, h = size.height;
  final water = Color.lerp(look.sky, const Color(0xFF8AA0A8), 0.24)!, bank = Color.lerp(look.sky, const Color(0xFF14181A), 0.5)!;
  // The curtain of water, curved (deeper in the middle), and the two dark banks.
  final curtain = Path()
    ..moveTo(left, top)
    ..quadraticBezierTo(w * 0.5, top + 50, right, top)
    ..lineTo(right, foot)
    ..quadraticBezierTo(w * 0.5, foot + 30, left, foot)
    ..close();
  c.drawPath(curtain, newPaint()..color = water);
  _poly(c, [Offset(0, h), Offset(0, top - 40), Offset(left + 30, top - 20), Offset(left, foot), Offset(left - 30, h)], bank);
  _poly(c, [Offset(w, h), Offset(w, top - 30), Offset(right - 30, top - 10), Offset(right, foot), Offset(right + 30, h)], bank);
  // The river below and the cloud of mist at the foot.
  c.drawRect(Rect.fromLTRB(0, foot + 20, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF1A2A30), 0.4)!);
  for (var i = 0; i < 7; i++) {
    c.drawOval(Rect.fromCenter(center: Offset(left + (right - left) * (i + 0.5) / 7, foot + 6), width: 160, height: 60), newPaint()..color = Color.lerp(look.sky, look.light, 0.16)!.withValues(alpha: 0.5));
  }
  _poly(c, [Offset(w * 0.6 - 40, foot + 60), Offset(w * 0.6 + 40, foot + 58), Offset(w * 0.6 + 30, foot + 72), Offset(w * 0.6 - 30, foot + 72)], bank); // (the small boat)
}

// --- Double Deck: a tall iron arch with one road on top and a second hanging low between its feet, stacked houses ---

/// The top road's height and ends, for a sky of [size].
(double, double, double) deckTop(Size size) => (size.height * 0.36, size.width * 0.22, size.width * 0.78);

void _doubleDeck(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (top, l, r) = deckTop(size);
  final w = size.width, h = size.height, river = h * 0.8;
  final iron = Color.lerp(look.far2, const Color(0xFF30343A), 0.3)!, house = _hued(look, const Color(0xFF7A6050), const Color(0xFF5E4A40), 0.26);
  // Stacked houses on both banks.
  for (var i = 0; i < 12; i++) {
    final left = i < 6, x = left ? w * (0.02 + i * 0.035) : w * (0.77 + (i - 6) * 0.035), y = h * (0.4 + 0.07 * (left ? (5 - i) : (i - 6)));
    _box(c, Rect.fromLTRB(x, y, x + w * 0.03, river), house);
  }
  // The arch between its feet, the top road on it, and the low road hanging between the feet.
  final arch = newPaint()
    ..color = iron
    ..style = PaintingStyle.stroke
    ..strokeWidth = 14;
  c.drawPath(Path()..moveTo(w * 0.3, river)..quadraticBezierTo(w * 0.5, top - 60, w * 0.7, river), arch);
  c.drawRect(Rect.fromLTRB(l, top - 6, r, top + 10), newPaint()..color = iron);
  for (var i = 0; i < 9; i++) {
    final x = l + (r - l) * i / 8;
    c.drawLine(Offset(x, top + 10), Offset(x, river - 120 + (x - w * 0.5).abs() * 0.6), newPaint()..color = iron..strokeWidth = 3);
  }
  c.drawRect(Rect.fromLTRB(w * 0.33, river - 80, w * 0.67, river - 68), newPaint()..color = iron);
  c.drawRect(Rect.fromLTRB(0, river, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF101C24), 0.45)!);
}

// --- Cave of Light: inside a round sea cave: a domed striped roof with a big round hole, arches to the sea, a beach ---

/// The hole in the roof and the beach, for a sky of [size].
(Rect, double) caveShape(Size size) => (Rect.fromCenter(center: Offset(size.width * 0.5, size.height * 0.2), width: size.width * 0.26, height: size.height * 0.12), size.height * 0.8);

void _caveOfLight(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (hole, beach) = caveShape(size);
  final w = size.width, h = size.height;
  final rock = _faded(_hued(look, const Color(0xFF7A6050), const Color(0xFF5E4A3E), 0.22), 0.35);
  // The dome: rock everywhere (indoors), banded, with the sky only through the hole and the two arches.
  c.drawRect(Offset.zero & size, newPaint()..color = rock.far2);
  for (var k = 0; k < 10; k++) {
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.2), width: w * (0.3 + k * 0.14), height: h * (0.16 + k * 0.12)), newPaint()..color = (k.isEven ? rock.far : rock.far2)..style = PaintingStyle.stroke..strokeWidth = 18);
  }
  c.drawOval(hole, newPaint()..color = look.sky);
  for (final x in [0.12, 0.88]) {
    final a = Rect.fromCenter(center: Offset(w * x, beach), width: w * 0.16, height: h * 0.44);
    c.drawArc(a, pi, pi, true, newPaint()..color = Color.lerp(look.sky, const Color(0xFF1A2C38), 0.3)!); // (an arch open to the sea)
  }
  c.drawRect(Rect.fromLTRB(0, beach, w, h), newPaint()..color = Color.lerp(rock.far, look.sky, 0.3)!);
}

// --- The live effects ---

void _paintLife18(Canvas c, ArenaLook look, String id, Size size, double t) {
  switch (id) {
    case 'moonlitrampart': // flags on the wall wave slowly
      _life.color = Color.lerp(look.sky, look.light, 0.22)!;
      for (final (i, x) in rampartFlags(size).indexed) {
        final y = rampartY(size, x) - 60, wave = sin(t * 2 + i * 1.1) * 6;
        c.drawRect(Rect.fromLTWH(x - 1, y, 2, 50), _life);
        _shape
          ..reset()
          ..moveTo(x, y)
          ..lineTo(x + 30, y + 4 + wave)
          ..lineTo(x + 28, y + 20 + wave)
          ..lineTo(x, y + 18)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'copperroofs': // a few windows switch on and off
      for (final (i, p) in hotelWindows(size).indexed) {
        final on = 0.5 + 0.5 * sin(t * (0.3 + i * 0.07) + i * 2.3);
        if (on < 0.55) continue;
        _life.color = skyCream.withValues(alpha: 0.25 + 0.3 * on);
        c.drawRect(Rect.fromCenter(center: p, width: 10, height: 16), _life);
      }
    case 'thunderfalls': // the water slides down in strips and the mist breathes
      final (left, right, top, foot) = fallsShape(size);
      _life
        ..color = Color.lerp(look.sky, look.light, 0.3)!.withValues(alpha: 0.4)
        ..strokeWidth = 2;
      for (var i = 0; i < 10; i++) {
        final x = left + (right - left) * (i + 0.5) / 10, fall = (t * 80 + i * 37) % (foot - top);
        c.drawLine(Offset(x, top + 20 + fall), Offset(x, top + 60 + fall), _life);
      }
      _life.color = Color.lerp(look.sky, look.light, 0.2)!.withValues(alpha: 0.2 + 0.1 * sin(t * 0.7));
      c.drawOval(Rect.fromCenter(center: Offset((left + right) / 2, foot - 10), width: (right - left) * 0.8, height: 50 + 10 * sin(t * 0.7)), _life);
    case 'doubledeck': // a small tram glides over the top road
      final (top, l, r) = deckTop(size);
      final x = l + (r - l) * (0.5 + 0.5 * sin(t * 0.2));
      _life.color = Color.lerp(look.sky, look.light, 0.24)!;
      c.drawRect(Rect.fromLTRB(x - 34, top - 26, x + 34, top - 6), _life);
      _life.color = skyCream.withValues(alpha: 0.35);
      c.drawRect(Rect.fromLTRB(x - 26, top - 22, x + 26, top - 14), _life);
    case 'caveoflight': // the light beam from the hole moves slowly across the sand
      final (hole, beach) = caveShape(size);
      final x = hole.center.dx + sin(t * 0.15) * hole.width;
      _life.color = skyCream.withValues(alpha: 0.06);
      _shape
        ..reset()
        ..moveTo(hole.left + 20, hole.center.dy)
        ..lineTo(hole.right - 20, hole.center.dy)
        ..lineTo(x + 140, beach + 30)
        ..lineTo(x - 140, beach + 30)
        ..close();
      c.drawPath(_shape, _life);
    default:
      _paintLife19(c, look, id, size, t);
  }
}
