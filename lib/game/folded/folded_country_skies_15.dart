part of 'folded_country_skies.dart';

// Task 13.5: the leaning wharf houses of Bryggen, the dye vats of the Chouara tannery, Corvin Castle and its long
// bridge, the Turda salt mine's bell-shaped cave (indoors), and the Ik Kil cenote.

/// Task 13.5's backdrop ids.
const backdrops13e = {'crookedwharf', 'dyevats', 'ravensbridge', 'saltcathedral', 'sinkhole'};

bool _paintSky15(Canvas c, ArenaLook look, String id, Size size, Paint crease) {
  switch (id) {
    case 'crookedwharf':
      _crookedWharf(c, look, size, crease);
    case 'dyevats':
      _dyeVats(c, look, size, crease);
    case 'ravensbridge':
      _ravensBridge(c, look, size, crease);
    case 'saltcathedral':
      _saltCathedral(c, look, size, crease);
    case 'sinkhole':
      _sinkhole(c, look, size, crease);
    default:
      return _paintSky16(c, look, id, size, crease);
  }
  return true;
}

// --- Crooked Wharf: a row of narrow wooden houses with steep pointed roofs, all leaning a little, over a dark harbour ---

/// The harbour's surface, for a sky of [size].
double wharfWater(Size size) => size.height * 0.72;

void _crookedWharf(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, water = wharfWater(size);
  _two(c, [Offset(w * 0.05, water), Offset(w * 0.4, h * 0.26), Offset(w * 0.55, h * 0.3), Offset(w * 0.55, water)], [Offset(w * 0.55, h * 0.3), Offset(w * 0.8, h * 0.34), Offset(w * 0.98, water), Offset(w * 0.55, water)], _faded(look, 0.3)); // (the mountain)
  const hues = [Color(0xFF7A5A4A), Color(0xFF8A7A5A), Color(0xFF6A5A5A), Color(0xFF7A6A52), Color(0xFF5E5A60)];
  for (var i = 0; i < 9; i++) {
    final x = w * (0.18 + i * 0.072), tall = h * (0.2 + 0.03 * (i % 3)), lean = (i.isEven ? 1 : -1) * 8.0, hw = w * 0.032;
    final colour = _hued(look, hues[i % hues.length], Color.lerp(hues[i % hues.length], const Color(0xFF000000), 0.25)!, 0.28);
    final base = water - 10, eave = base - tall;
    _two(c, [Offset(x - hw, base), Offset(x - hw + lean, eave), Offset(x + lean, eave), Offset(x, base)], [Offset(x + lean, eave), Offset(x + hw + lean, eave), Offset(x + hw, base), Offset(x, base)], colour);
    _two(c, [Offset(x - hw - 4 + lean, eave), Offset(x + lean * 1.4, eave - 70), Offset(x + lean * 1.4, eave)], [Offset(x + lean * 1.4, eave - 70), Offset(x + hw + 4 + lean, eave), Offset(x + lean * 1.4, eave)], _faded(colour, -0.1));
    for (var k = 0; k < 3; k++) {
      c.drawRect(Rect.fromLTWH(x - 8 + lean * (0.3 + k * 0.2), eave + 20 + k * 40, 16, 18), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
    }
  }
  c.drawRect(Rect.fromLTRB(0, water, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E1820), 0.45)!);
}

// --- Dye Vats: dozens of round stone vats packed like a honeycomb, each a different dull colour, old houses around ---

/// The vats: (middle, radius x, colour index), for a sky of [size].
List<(Offset, double, int)> dyeVatList(Size size) {
  final w = size.width, h = size.height;
  return [
    for (var row = 0; row < 4; row++)
      for (var i = 0; i < 8; i++) (Offset(w * (0.18 + i * 0.09 + (row.isOdd ? 0.045 : 0)), h * (0.52 + row * 0.08)), w * 0.04, (row * 3 + i) % 5),
  ];
}

void _dyeVats(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height;
  final mud = _hued(look, const Color(0xFF8A7058), const Color(0xFF6A5644), 0.28);
  // Old houses with small windows behind, hides hanging on the walls.
  for (var i = 0; i < 8; i++) {
    final x = w * (0.08 + i * 0.11), r = Rect.fromLTRB(x, h * (0.24 + 0.04 * (i % 3)), x + w * 0.1, h * 0.5);
    _box(c, r, _faded(mud, 0.2));
    for (var k = 0; k < 2; k++) {
      c.drawRect(Rect.fromLTWH(r.left + 20 + k * 50, r.top + 30, 14, 18), newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.3)!);
    }
    if (i.isOdd) _poly(c, [Offset(r.left + 70, r.top + 70), Offset(r.left + 110, r.top + 66), Offset(r.left + 104, r.top + 130), Offset(r.left + 76, r.top + 126)], _pale(look, 0.18));
  }
  c.drawRect(Rect.fromLTRB(0, h * 0.48, w, h), newPaint()..color = mud.far2);
  const dyes = [Color(0xFF8A5A4A), Color(0xFF7A7046), Color(0xFF5A6A5A), Color(0xFF6A5A70), Color(0xFF9A8A6A)];
  for (final (p, r, k) in dyeVatList(size)) {
    c.drawOval(Rect.fromCenter(center: p, width: r * 2 + 16, height: r * 0.7 + 12), newPaint()..color = _pale(look, 0.12)); // (the stone rim)
    c.drawOval(Rect.fromCenter(center: p, width: r * 2, height: r * 0.7), newPaint()..color = _tint(look, dyes[k], 0.34));
  }
}

// --- Raven's Bridge: a dark castle with sharp roofs and round towers, reached over a very long bridge on tall posts ---

/// The bridge's deck height and its ends, for a sky of [size].
(double, double, double) ravenDeck(Size size) => (size.height * 0.56, size.width * 0.05, size.width * 0.54);

void _ravensBridge(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (deck, from, to) = ravenDeck(size);
  final w = size.width, h = size.height;
  final stone = _hued(look, const Color(0xFF6A6058), const Color(0xFF524A44), 0.26), roof = _hued(look, const Color(0xFF4A4650), const Color(0xFF3A3640), 0.3), wood = _tint(look, const Color(0xFF5E4A3A), 0.3);
  // The castle on its rock at the right.
  _two(c, [Offset(w * 0.52, h), Offset(w * 0.56, deck + 20), Offset(w * 0.70, deck - 10), Offset(w * 0.70, h)], [Offset(w * 0.70, deck - 10), Offset(w * 0.84, deck + 30), Offset(w * 0.88, h), Offset(w * 0.70, h)], _faded(stone, 0.15));
  _box(c, Rect.fromLTRB(w * 0.56, deck - 150, w * 0.82, deck + 20), stone);
  for (final (x, top, tw) in [(0.57, 0.36, 40.0), (0.64, 0.30, 50.0), (0.73, 0.33, 46.0), (0.81, 0.38, 40.0)]) {
    final r = Rect.fromLTRB(w * x - tw / 2, h * top, w * x + tw / 2, deck + 20);
    _box(c, r, stone);
    _two(c, [Offset(r.left - 8, r.top), Offset(r.center.dx, r.top - 80), Offset(r.center.dx, r.top)], [Offset(r.center.dx, r.top - 80), Offset(r.right + 8, r.top), Offset(r.center.dx, r.top)], roof);
  }
  // The long bridge on tall stone posts, with its rail.
  c.drawRect(Rect.fromLTRB(from, deck, to, deck + 14), newPaint()..color = wood);
  c.drawRect(Rect.fromLTRB(from, deck - 26, to, deck - 22), newPaint()..color = wood);
  for (var i = 0; i < 7; i++) {
    final x = from + (to - from) * (i + 0.5) / 7;
    _box(c, Rect.fromLTRB(x - 14, deck + 14, x + 14, h), _faded(stone, 0.1));
    c.drawLine(Offset(x, deck - 24), Offset(x, deck), crease);
  }
}

/// Where the ravens perch on the rail, for a sky of [size].
List<double> ravenSpots(Size size) {
  final (_, from, to) = ravenDeck(size);
  return [from + (to - from) * 0.22, from + (to - from) * 0.5, from + (to - from) * 0.71];
}

// --- Salt Cathedral: inside a huge bell-shaped salt cave, striped walls closing in towards the top, a dark lake ---

/// The cave's lake surface and the lamps' hooks, for a sky of [size].
double saltLake(Size size) => size.height * 0.8;
List<Offset> saltLamps(Size size) => [for (var i = 0; i < 5; i++) Offset(size.width * (0.38 + i * 0.06), size.height * (0.34 + 0.04 * (i % 2)))];

void _saltCathedral(Canvas c, ArenaLook look, Size size, Paint crease) {
  final w = size.width, h = size.height, lake = saltLake(size);
  final salt = _faded(_hued(look, const Color(0xFF8A847A), const Color(0xFF6A665E), 0.24), 0.3);
  // The whole view is rock (indoors: no sky): the bell-shaped hollow is a little lighter, its walls striped.
  c.drawRect(Offset.zero & size, newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.35)!);
  final bell = Path()
    ..moveTo(w * 0.06, h)
    ..cubicTo(w * 0.16, h * 0.56, w * 0.32, h * 0.22, w * 0.5, h * 0.2)
    ..cubicTo(w * 0.68, h * 0.22, w * 0.84, h * 0.56, w * 0.94, h)
    ..close();
  c.drawPath(bell, newPaint()..color = salt.far2);
  for (var k = 1; k < 12; k++) {
    final y = h * 0.2 + (h * 0.8) * k / 12, half = w * (0.04 + 0.38 * sqrt(k / 12));
    c.drawLine(Offset(w * 0.5 - half, y), Offset(w * 0.5 + half, y), newPaint()..color = salt.far..strokeWidth = 6); // (the salt's stripes)
  }
  // The lamp cords hanging from the roof.
  for (final hook in saltLamps(size)) {
    c.drawLine(Offset(hook.dx, h * 0.21), hook, crease);
  }
  // The dark lake with its small round island.
  c.drawRect(Rect.fromLTRB(0, lake, w, h), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0A1218), 0.55)!);
  c.drawOval(Rect.fromCenter(center: Offset(w * 0.5, lake + 20), width: w * 0.12, height: 30), newPaint()..color = salt.far2);
}

// --- The Sinkhole: a round hole in the jungle seen from inside: dark rock walls, long hanging roots, a round pool ---

/// The hole's opening at the top, the pool, and where the roots hang from, for a sky of [size].
(Rect, double) sinkholeShape(Size size) => (Rect.fromCenter(center: Offset(size.width * 0.5, size.height * 0.22), width: size.width * 0.44, height: size.height * 0.14), size.height * 0.82);
List<double> sinkholeRoots(Size size) => [for (var i = 0; i < 10; i++) size.width * (0.3 + i * 0.045)];

void _sinkhole(Canvas c, ArenaLook look, Size size, Paint crease) {
  final (hole, pool) = sinkholeShape(size);
  final w = size.width, h = size.height;
  final rock = _hued(look, const Color(0xFF5A5248), const Color(0xFF443E38), 0.3);
  // Dark rock all round, the sky only through the round hole at the top (soft light below it).
  c.drawRect(Offset.zero & size, newPaint()..color = Color.lerp(look.sky, const Color(0xFF000000), 0.4)!);
  c.drawOval(hole, newPaint()..color = look.sky);
  _poly(c, [hole.centerLeft, hole.centerRight, Offset(w * 0.66, pool), Offset(w * 0.34, pool)], skyCream.withValues(alpha: 0.06)); // (the light falling in)
  // The rock walls curving in, layered.
  for (final (k, side) in [(0, -1.0), (0, 1.0), (1, -1.0), (1, 1.0)]) {
    final edge = w * 0.5 + side * w * (0.3 + k * 0.1);
    _poly(c, [Offset(w * 0.5 + side * w * 0.6, 0), Offset(w * 0.5 + side * hole.width / 2 * (1 + k * 0.4), hole.center.dy), Offset(edge, h * 0.5), Offset(w * 0.5 + side * w * (0.26 + k * 0.1), pool), Offset(w * 0.5 + side * w * 0.6, h)],
        k == 0 ? rock.far : rock.far2);
  }
  // Vines hanging down from the rim (the swaying roots are the live effect).
  c.drawOval(Rect.fromCenter(center: Offset(w * 0.5, pool + 20), width: w * 0.42, height: 50), newPaint()..color = Color.lerp(look.sky, const Color(0xFF0E1E1E), 0.5)!);
}

// --- The live effects ---

void _paintLife15(Canvas c, ArenaLook look, String id, Size size, double t) {
  final w = size.width;
  switch (id) {
    case 'crookedwharf': // small boats at the front bob up and down
      final water = wharfWater(size);
      _life.color = Color.lerp(look.sky, const Color(0xFF000000), 0.5)!;
      for (var i = 0; i < 4; i++) {
        final x = w * (0.22 + i * 0.17), y = water + 24 + sin(t * 1.6 + i * 1.3) * 4;
        _shape
          ..reset()
          ..moveTo(x - 40, y - 8)
          ..lineTo(x + 40, y - 8)
          ..lineTo(x + 28, y + 6)
          ..lineTo(x - 28, y + 6)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'dyevats': // slow rings spread in three or four of the vats
      final vats = dyeVatList(size);
      _life
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (var i = 0; i < 4; i++) {
        final (p, r, _) = vats[(i * 7 + 3) % vats.length];
        final k = (t * 0.4 + i * 0.27) % 1;
        _life.color = Color.lerp(look.sky, look.light, 0.3)!.withValues(alpha: 0.5 * (1 - k));
        c.drawOval(Rect.fromCenter(center: p, width: r * 2 * k, height: r * 0.7 * k), _life);
      }
      _life.style = PaintingStyle.fill;
    case 'ravensbridge': // two or three ravens hop and flap on the bridge rail
      final (deck, _, _) = ravenDeck(size);
      _life.color = const Color(0xFF000000).withValues(alpha: 0.6);
      for (final (i, x) in ravenSpots(size).indexed) {
        final hop = max(0.0, sin(t * 2.2 + i * 2.1)) * 10, flap = sin(t * 9 + i) * 5;
        final y = deck - 28 - hop;
        c.drawOval(Rect.fromCenter(center: Offset(x, y - 6), width: 14, height: 10), _life);
        _shape
          ..reset()
          ..moveTo(x - 2, y - 8)
          ..lineTo(x - 12, y - 12 - flap)
          ..lineTo(x + 4, y - 6)
          ..close();
        c.drawPath(_shape, _life);
      }
    case 'saltcathedral': // the hanging lamps swing a little and shine in the lake
      final lake = saltLake(size);
      for (final (i, hook) in saltLamps(size).indexed) {
        final a = sin(t * 0.9 + i * 1.4) * 0.12, lamp = hook + Offset(sin(a) * 40, 0);
        _life.color = skyCream.withValues(alpha: 0.45);
        c.drawCircle(lamp, 7, _life);
        _life.color = skyCream.withValues(alpha: 0.14);
        c.drawOval(Rect.fromCenter(center: Offset(lamp.dx, lake + 30 + i * 6), width: 10, height: 26), _life);
      }
    case 'sinkhole': // the hanging roots sway and thin drops fall
      final (hole, pool) = sinkholeShape(size);
      _life
        ..color = _tint(look, const Color(0xFF4E5A40), 0.35)
        ..strokeWidth = 2;
      for (final (i, x) in sinkholeRoots(size).indexed) {
        final top = Offset(x, hole.center.dy + 10), length = 180.0 + 60 * (i % 3), sway = sin(t * 0.8 + i * 0.9) * 14;
        c.drawLine(top, top + Offset(sway, length), _life);
      }
      _life.color = skyCream.withValues(alpha: 0.3);
      for (var i = 0; i < 2; i++) {
        final fall = (t * 160 + i * 300) % (pool - hole.center.dy - 200);
        c.drawCircle(Offset(w * (0.42 + i * 0.16), hole.center.dy + 200 + fall), 2, _life);
      }
    default:
      _paintLife16(c, look, id, size, t);
  }
}
