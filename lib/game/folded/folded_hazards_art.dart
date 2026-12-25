import 'dart:math';
import 'dart:ui';

import '../arena.dart';
import '../station_art.dart';
import 'folded_arena_art.dart' show ArenaLook, block;
import 'folded_items_art.dart';
import 'folded_parts.dart';

// Task 7.3: hazards, walls and stations in the folded paper style (drawing
// only: every hitbox, blast circle and trigger zone is the same as before).
// Things that never change shape (walls at a damage stage, spike walls, pits,
// trees, booths) are recorded once into a Picture and replayed; moving things
// reuse the same Paths and Paints every frame (reset, never rebuilt).

// --- Shared ---

const Color _brick = Color(0xFFC8664A), _brickLight = Color(0xFFDD8466), _brickDark = Color(0xFFA24E36), _brickMortar = Color(0xFF8A3C28);
const Color _cement = Color(0xFFA9ABAD), _cementDark = Color(0xFF8E9093), _bolt = Color(0xFF5B5F66);
const Color _crackInk = Color(0xFF2A2210);
const Color _spikeGrey = Color(0xFFB9BCC0);
const Color _seaDeep = Color(0xFF1F5F8B), _seaMid = Color(0xFF2E78A8), _seaLight = Color(0xFF5FA8D3);
const Color _lavaDeep = Color(0xFFFF7A1A), _lavaMid = Color(0xFFFFB21A), _lavaLight = Color(0xFFFFD23F);
const Color _barkLight = Color(0xFFC49A6C), _barkMid = Color(0xFFA67B4E), _barkDark = Color(0xFF7A5634);
const Color _leafLight = Color(0xFF8CCB72), _leafMid = Color(0xFF5E9E50), _leafDark = Color(0xFF3F7A36);
const Color _droneLight = Color(0xFFDDE5EA), _droneMid = Color(0xFFB7C4CC), _droneDark = Color(0xFF7D8C96);

/// A pusher's colour (fans, springs): the arena's accent, never yellow (yellow means danger).
Color pusherAccent(String themeId) => switch (themeId) {
      'dungeon' => const Color(0xFFFFB347), // torchlight
      'temple' => const Color(0xFF8CC7B0), // jade (the temple's gold is too close to danger yellow)
      'ship' => const Color(0xFFEFE3C8), // sails
      'volcano' => const Color(0xFF8E7A72), // basalt (its lava orange is danger)
      'japan' => const Color(0xFFD89AAE), // cherry blossom
      'egypt' => const Color(0xFF3FA08C), // turquoise
      'brazil' => const Color(0xFF7FC8A0), // palm green
      'uk' => const Color(0xFF9FB3A8), // fog green-grey
      'romania' => const Color(0xFFA9C08A), // moss
      'china' => const Color(0xFF72C099), // jade
      'india' => const Color(0xFF72C0B9), // pool teal
      'france' => const Color(0xFFC0728C), // rose
      'italy' => const Color(0xFF72C072), // pine green
      'us' => const Color(0xFF72C0A6), // copper green
      'australia' => const Color(0xFFC072C0), // violet
      'greece' => const Color(0xFFA6C072), // olive
      'mexico' => const Color(0xFF72C08C), // jungle green
      'peru' => const Color(0xFFC07299), // orchid
      'russia' => const Color(0xFF99C072), // moss
      'turkey' => const Color(0xFF72C0B3), // tile teal
      'germany' => const Color(0xFFA672C0), // club violet
      'spain' => const Color(0xFF72C08C), // cypress green
      'netherlands' => const Color(0xFFC07293), // tulip
      'jordan' => const Color(0xFF72C0B3), // turquoise
      'cambodia' => const Color(0xFF93C072), // lotus leaf
      'thailand' => const Color(0xFF72C0AC), // river teal
      'korea' => const Color(0xFFC07286), // lantern rose
      'iran' => const Color(0xFF72C0B9), // tile turquoise
      'canada' => const Color(0xFF72C099), // aurora green
      'chile' => const Color(0xFFC072C0), // orchid
      'portugal' => const Color(0xFFC0727F), // tile rose
      'norway' => const Color(0xFF72C08C), // fjord green
      'morocco' => const Color(0xFF72C072), // mint
      'southafrica' => const Color(0xFF72C0B3), // protea teal
      _ => const Color(0xFF2F7D5B), // the desk's cutting mat
    };

final Paint _crease = newPaint()
  ..color = paperInk.withValues(alpha: 0.55)
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.2
  ..strokeJoin = StrokeJoin.round;
final Paint _fill = newPaint(), _stroke = newPaint()..style = PaintingStyle.stroke, _layer = newPaint();
final Path _path = Path(), _path2 = Path(), _path3 = Path();

/// One gradient Paint per colour and shape, cached (a facet's gradient runs across its own box).
Paint _facetPaint(List<Offset> pts, Color c) => Facet(pts, c).paint;

/// A facet: [pts] filled with its colour's soft gradient, plus its crease.
void _facet(Canvas canvas, List<Offset> pts, Color c, {bool crease = true}) {
  final path = Path()..addPolygon(pts, true);
  canvas.drawPath(path, _facetPaint(pts, c));
  if (crease) canvas.drawPath(path, _crease);
}

/// Record [draw] once for [key] and replay it after that.
final Map<Object, Picture> _pictures = {};
void _cached(Canvas canvas, Object key, void Function(Canvas) draw) {
  final picture = _pictures.putIfAbsent(key, () {
    final r = PictureRecorder();
    draw(Canvas(r));
    return r.endRecording();
  });
  canvas.drawPicture(picture);
}

/// The ink teeth of a danger edge: a zigzag of small ink triangles along [from] -> [to], pointing to [side].
void _teeth(Canvas canvas, Offset from, Offset to, Offset side, {double size = 5, Color colour = paperInk}) {
  final d = to - from, n = max(1, (d.distance / size).floor()), step = d / n.toDouble();
  final p = Path();
  for (var i = 0; i < n; i++) {
    final a = from + step * i.toDouble(), b = a + step;
    p.addPolygon([a, (a + b) / 2 + side * size * 0.8, b], true);
  }
  canvas.drawPath(p, newPaint()..color = colour);
}

// --- Walls: paper (one crease, tears), brick (terracotta blocks, cracks in stages), cement (flat, bolted) ---

void foldedWall(Canvas canvas, Rect r, WallMaterial m, int hits) => _cached(canvas, ('wall', r, m, hits), (c) => _wall(c, r, m, hits));

void _wall(Canvas canvas, Rect r, WallMaterial m, int hits) {
  final tall = r.height >= r.width;
  switch (m) {
    case WallMaterial.paper:
      // Cream paper folded once: a light face and a mid face, one crease between them.
      if (tall) {
        _facet(canvas, [r.topLeft, Offset(r.center.dx + 4, r.top), Offset(r.center.dx - 4, r.bottom), r.bottomLeft], paperLight, crease: false);
        _facet(canvas, [Offset(r.center.dx + 4, r.top), r.topRight, r.bottomRight, Offset(r.center.dx - 4, r.bottom)], paperMid, crease: false);
        canvas.drawLine(Offset(r.center.dx + 4, r.top), Offset(r.center.dx - 4, r.bottom), _crease);
      } else {
        _facet(canvas, [r.topLeft, r.topRight, Offset(r.right, r.center.dy), Offset(r.left, r.center.dy)], paperLight, crease: false);
        _facet(canvas, [Offset(r.left, r.center.dy), Offset(r.right, r.center.dy), r.bottomRight, r.bottomLeft], paperMid, crease: false);
        canvas.drawLine(Offset(r.left, r.center.dy), Offset(r.right, r.center.dy), _crease);
      }
      for (var i = 0; i < hits; i++) {
        // A tear: a jagged rip down (or across) it.
        final rip = Path()..moveTo(r.left + r.width * 0.3, r.top);
        for (var k = 1; k <= 5; k++) {
          rip.lineTo(r.left + r.width * (0.3 + (k.isOdd ? 0.25 : -0.05)), r.top + r.height * k / 5);
        }
        canvas.drawPath(rip, newPaint()
          ..color = _crackInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
      }
    case WallMaterial.brick:
      // Terracotta blocks, each with a light top-left fold; mortar in darker lines.
      canvas.drawRect(r, newPaint()..color = _brick);
      const rowH = 15.0, brickW = 30.0;
      final mortar = newPaint()
        ..color = _brickMortar
        ..strokeWidth = 1.5;
      canvas.save();
      canvas.clipRect(r);
      var row = 0;
      for (var y = r.top; y < r.bottom - 1; y += rowH, row++) {
        for (var x = r.left - (row.isOdd ? brickW / 2 : 0); x < r.right; x += brickW) {
          final b = Rect.fromLTWH(x, y, brickW, rowH);
          _facet(canvas, [b.topLeft, b.topRight, Offset(b.left + 6, b.top + 5)], _brickLight, crease: false);
          _facet(canvas, [b.bottomLeft, b.bottomRight, Offset(b.right - 6, b.bottom - 4)], _brickDark, crease: false);
          canvas.drawLine(Offset(x, y), Offset(x, y + rowH), mortar);
        }
        canvas.drawLine(Offset(r.left, y), Offset(r.right, y), mortar);
      }
      canvas.restore();
      // Cracks in stages: one per hit taken (it breaks on the third).
      final crack = newPaint()
        ..color = _crackInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round;
      for (var i = 0; i < hits; i++) {
        final p = Path();
        if (tall) {
          final y = r.top + r.height * (0.3 + 0.35 * i);
          p.moveTo(r.left + 2, y);
          for (var k = 1; k <= 4; k++) {
            p.lineTo(r.left + r.width * k / 4, y + (k.isOdd ? -8 : 6) * (i.isEven ? 1 : -1));
          }
        } else {
          final x = r.left + r.width * (0.3 + 0.35 * i);
          p.moveTo(x, r.top + 2);
          for (var k = 1; k <= 4; k++) {
            p.lineTo(x + (k.isOdd ? -8 : 6) * (i.isEven ? 1 : -1), r.top + r.height * k / 4);
          }
        }
        canvas.drawPath(p, crack);
        if (i >= 1) {
          // The second crack knocks a chip out of a block.
          final chip = tall ? Offset(r.right - 8, r.top + r.height * 0.62) : Offset(r.left + r.width * 0.62, r.top + 6);
          canvas.drawPath(Path()..addPolygon([chip, chip + const Offset(8, -3), chip + const Offset(4, 7)], true), newPaint()..color = _crackInk);
        }
      }
    case WallMaterial.cement:
      // Flat grey card: no creases, a darker band at the bottom, bolted at the corners.
      canvas.drawRect(r, newPaint()..color = _cement);
      canvas.drawRect(Rect.fromLTRB(r.left, r.bottom - min(8.0, r.height * 0.25), r.right, r.bottom), newPaint()..color = _cementDark);
      final bolt = newPaint()..color = _bolt;
      final xs = [r.left + 6.0, for (var x = r.left + 46.0; x < r.right - 40; x += 40) x, r.right - 6.0];
      for (final x in xs) {
        canvas.drawCircle(Offset(x, r.top + 6), 2, bolt);
        canvas.drawCircle(Offset(x, r.bottom - 6), 2, bolt);
      }
  }
}

/// A floor block or step in the arena's surface tones ([look]: a light top strip, a mid front, a dark underside, a
/// crease), with its material marked on top: paper one fold, brick a mortar grid (and cracks as it is hit), cement
/// bolts. Cached per block, damage and look.
void foldedBlock(Canvas canvas, Rect r, WallMaterial m, int hits, ArenaLook look) => _cached(canvas, ('block', r, m, hits, look.edge, look.mid), (c) {
      block(c, r, look);
      final face = Rect.fromLTRB(r.left, r.top + 6, r.right, r.bottom - min(6.0, r.height * 0.3));
      final mark = newPaint()
        ..color = look.dark.withValues(alpha: 0.8)
        ..strokeWidth = 1.5;
      switch (m) {
        case WallMaterial.paper:
          c.drawLine(Offset(face.left + face.width * 0.62, face.top), Offset(face.left + face.width * 0.5, face.bottom), _crease);
        case WallMaterial.brick:
          const rowH = 15.0, brickW = 30.0;
          c.save();
          c.clipRect(face);
          var row = 0;
          for (var y = face.top; y < face.bottom; y += rowH, row++) {
            if (y > face.top) c.drawLine(Offset(face.left, y), Offset(face.right, y), mark);
            for (var x = face.left + (row.isOdd ? brickW / 2 : brickW); x < face.right; x += brickW) {
              c.drawLine(Offset(x, y), Offset(x, y + rowH), mark);
            }
          }
          c.restore();
          final crack = newPaint()
            ..color = _crackInk
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round;
          for (var i = 0; i < hits; i++) {
            final x = r.left + r.width * (0.3 + 0.35 * i), p = Path()..moveTo(x, r.top + 2);
            for (var k = 1; k <= 4; k++) {
              p.lineTo(x + (k.isOdd ? -8 : 6) * (i.isEven ? 1 : -1), r.top + r.height * k / 4);
            }
            c.drawPath(p, crack);
          }
        case WallMaterial.cement:
          final bolt = newPaint()..color = look.dark;
          for (final x in [r.left + 6.0, for (var x = r.left + 46.0; x < r.right - 40; x += 40) x, r.right - 6.0]) {
            c.drawCircle(Offset(x, face.top + 5), 2, bolt);
            c.drawCircle(Offset(x, face.bottom - 4), 2, bolt);
          }
      }
    });

/// Something broken: torn scraps in its material's colours that slump and fade out.
void foldedCrumble(Canvas canvas, double centreX, double baseY, WallMaterial m, double age, double crumbleTime, {bool wide = false}) {
  final t = (age / crumbleTime).clamp(0.0, 1.0);
  final (light, dark) = switch (m) {
    WallMaterial.paper => (paperLight, paperDark),
    WallMaterial.brick => (_brick, _brickDark),
    WallMaterial.cement => (_cement, _cementDark),
  };
  for (var i = 0; i < 9; i++) {
    final x = centreX + (i - 4) * (wide ? 26.0 : 9.0) * (0.4 + t);
    final y = baseY - 6 - (i % 3) * 7 * (1 - t);
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(i * 0.7 + t * 2);
    _path
      ..reset()
      ..addPolygon(const [Offset(-7, -4), Offset(7, -5), Offset(2, 5)], true);
    canvas.drawPath(_path, _fill..color = (i.isEven ? light : dark).withValues(alpha: 1 - t));
    canvas.restore();
  }
}

// --- Danger: spike walls and thumbtack pits (cream and grey spikes on a yellow-and-ink base) ---

void foldedSpikeWall(Canvas canvas, Rect r) => _cached(canvas, ('spikes', r), (c) {
      c.drawRect(r, newPaint()..color = dangerYellow);
      _teeth(c, r.topLeft, r.bottomLeft, const Offset(1, 0), size: 6);
      _teeth(c, r.bottomRight, r.topRight, const Offset(-1, 0), size: 6);
      for (var y = r.top + 12; y < r.bottom - 4; y += 22) {
        for (final side in [-1.0, 1.0]) {
          final base = side < 0 ? r.left : r.right;
          _facet(c, [Offset(base, y - 5), Offset(base + side * 11, y), Offset(base, y)], paperLight, crease: false);
          _facet(c, [Offset(base, y), Offset(base + side * 11, y), Offset(base, y + 5)], _spikeGrey);
        }
      }
    });

void foldedPit(Canvas canvas, Pit pit, double floor) => _cached(canvas, ('pit', pit.left, pit.width, floor), (c) {
      final base = Rect.fromLTWH(pit.left, floor - 3, pit.width, 12);
      c.drawRect(base, newPaint()..color = dangerYellow);
      _teeth(c, base.bottomLeft, base.bottomRight, const Offset(0, -1), size: 5);
      final n = max(1, (pit.width / 15).floor()), step = pit.width / n;
      for (var i = 0; i < n; i++) {
        final cx = pit.left + step * (i + 0.5), w = step * 0.4;
        _facet(c, [Offset(cx - w, floor), Offset(cx, floor - Pit.tackHeight), Offset(cx, floor)], paperLight, crease: false);
        _facet(c, [Offset(cx, floor - Pit.tackHeight), Offset(cx + w, floor), Offset(cx, floor)], _spikeGrey);
      }
    });

// --- Sea and lava: flat folded wave facets, slowly moving ---

final Path _waveLight = Path(), _waveMid = Path(), _waveDeep = Path();

/// [back] / [front]: draw the lighter row behind / the front rows (a fighter floating in the sea goes between them).
void foldedSea(Canvas canvas, Sea w, double surface, double bottom, double clock, {bool back = true, bool front = true}) {
  final (deep, mid, light) = w.lava ? (_lavaDeep, _lavaMid, _lavaLight) : (_seaDeep, _seaMid, _seaLight);
  const len = 48.0, h = 9.0;
  _waveLight.reset();
  _waveMid.reset();
  _waveDeep.reset();
  final drift = (clock * 10) % len; // the waves move slowly along
  // A lighter row behind, then the front row: each wave two facets (lit side mid, the other deep).
  for (var x = w.left - len * 2 + drift; x <= w.right + len; x += len) {
    final i = ((x - drift) / len).round();
    final bob = sin(clock * 1.6 + i * 0.9) * 2.5;
    final peakBack = Offset(x + len * 0.5 + len * 0.25, surface - 7 - h + bob);
    _waveLight.addPolygon([Offset(x + len * 0.25, surface - 7), peakBack, Offset(x + len * 1.25, surface - 7), Offset(x + len * 1.25, bottom), Offset(x + len * 0.25, bottom)], true);
    final peak = Offset(x + len * 0.5, surface - h - bob);
    _waveMid.addPolygon([Offset(x, surface), peak, Offset(x + len * 0.5, bottom), Offset(x, bottom)], true);
    _waveDeep.addPolygon([peak, Offset(x + len, surface), Offset(x + len, bottom), Offset(x + len * 0.5, bottom)], true);
  }
  if (back) canvas.drawPath(_waveLight, _fill..color = light);
  if (!front) return;
  canvas.drawPath(_waveMid, _fill..color = mid);
  canvas.drawPath(_waveDeep, _fill..color = deep);
  if (w.lava) {
    // Small hexagon bubbles rising and popping.
    _path.reset();
    final n = max(1, (w.width / 90).floor());
    for (var i = 0; i < n; i++) {
      final t = (clock * 0.8 + i * 0.37) % 1;
      if (t > 0.85) continue;
      final c = Offset(w.left + w.width * (i + 0.5) / n + sin(i * 7.3) * 30, surface + 4 - t * 12), r = 2.5 + 5 * t;
      _path.addPolygon([for (var k = 0; k < 6; k++) c + Offset(cos(k * pi / 3) * r, sin(k * pi / 3) * r)], true);
    }
    canvas.drawPath(_path, _fill..color = light);
  }
}

// --- Pushers: springs and fans (the arena's accent and motion lines) ---

/// A zigzag folded-paper accordion standing on [floor], squashed by [squash] (0..1) when it fires.
void foldedSpring(Canvas canvas, Spring s, double floor, double squash, Color accent) {
  final h = Spring.height * (1 - 0.6 * squash);
  const folds = 4;
  final light = Color.lerp(accent, const Color(0xFFFFFFFF), 0.3)!, dark = Color.lerp(accent, const Color(0xFF000000), 0.3)!;
  _path.reset();
  _path2.reset();
  for (var i = 0; i < folds; i++) {
    final y0 = floor - h * i / folds, y1 = floor - h * (i + 1) / folds;
    final band = [Offset(s.left + 4, y0), Offset(s.right - 4, y0), Offset(s.right - 4, y1), Offset(s.left + 4, y1)];
    // Each fold: a band leaning one way, lit or in shadow as it faces.
    (i.isEven ? _path : _path2).addPolygon([band[0], band[1], band[2] + Offset(-6, 0), band[3] + Offset(6, 0)], true);
  }
  canvas.drawPath(_path, _fill..color = light);
  canvas.drawPath(_path2, _fill..color = dark);
  canvas.drawPath(_path, _crease);
  canvas.drawPath(_path2, _crease);
  canvas.drawRect(Rect.fromLTWH(s.left, floor - h - 4, s.width, 5), _fill..color = accent); // the plate
  if (squash > 0.05) {
    // Motion lines up off the plate.
    for (final dx in const [-14.0, 0.0, 14.0]) {
      canvas.drawLine(Offset(s.centreX + dx, floor - h - 10), Offset(s.centreX + dx, floor - h - 10 - 16 * squash),
          _stroke
            ..color = accent.withValues(alpha: 0.8)
            ..strokeWidth = 2);
    }
  }
}

/// A desk fan: a base, a neck, four folded triangle blades turning about [head] ([spin], radians), a thin guard,
/// and wind lines in the blow direction ([dir], 1 right) while it blows.
void foldedFan(Canvas canvas, {required Offset base, required Offset head, required double radius, required double spin, required bool blowing,
    required double dir, required double clock, required Color accent}) {
  final dark = Color.lerp(accent, const Color(0xFF000000), 0.35)!, light = Color.lerp(accent, const Color(0xFFFFFFFF), 0.35)!;
  canvas.drawRect(Rect.fromCenter(center: base, width: 50, height: 10), _fill..color = dark);
  canvas.drawLine(base, head, _stroke
    ..color = dark
    ..strokeWidth = 10);
  _path.reset();
  _path2.reset();
  for (var i = 0; i < 4; i++) {
    final a = spin + i * pi / 2;
    final tip = head + Offset(cos(a), sin(a)) * (radius - 14), side = head + Offset(cos(a + 0.45), sin(a + 0.45)) * (radius * 0.55);
    _path.addPolygon([head, tip, side], true); // the lit half of the blade...
    final back = head + Offset(cos(a - 0.3), sin(a - 0.3)) * (radius * 0.5);
    _path2.addPolygon([head, back, tip], true); // ...and its folded-back half
  }
  canvas.drawPath(_path2, _fill..color = accent);
  canvas.drawPath(_path, _fill..color = light);
  canvas.drawPath(_path, _crease);
  canvas.drawCircle(head, 12, _fill..color = dark);
  canvas.drawCircle(head, radius, _stroke
    ..color = dark
    ..strokeWidth = 4);
  if (blowing) {
    for (var i = 0; i < 4; i++) {
      final t = (clock * 1.2 + i / 4) % 1;
      final x = head.dx + dir * (radius * 0.8 + t * 220), y = head.dy + (i - 1.5) * 34;
      canvas.drawLine(Offset(x, y), Offset(x + dir * 34, y), _stroke
        ..color = accent.withValues(alpha: 0.75 * (1 - t))
        ..strokeWidth = 3);
    }
  }
}

/// An up or down fan, its guard side on: a flat disc with the blades sweeping across, wind lines up or down.
void foldedVerticalFan(Canvas canvas, {required Offset mount, required Offset head, required double radius, required double spin, required bool blowing,
    required double dir, required double clock, required Color accent}) {
  final dark = Color.lerp(accent, const Color(0xFF000000), 0.35)!, light = Color.lerp(accent, const Color(0xFFFFFFFF), 0.35)!;
  canvas.drawRect(Rect.fromCenter(center: mount, width: 60, height: 8), _fill..color = dark);
  canvas.drawLine(mount, head, _stroke
    ..color = dark
    ..strokeWidth = 8);
  final guard = Rect.fromCenter(center: head, width: radius * 2, height: radius * 0.7);
  canvas.drawOval(guard, _fill..color = accent.withValues(alpha: 0.5));
  _path.reset();
  for (var i = 0; i < 4; i++) {
    final across = cos(spin + i * pi / 2) * radius * 0.85;
    _path.addPolygon([head + Offset(across - 5, -radius * 0.22), head + Offset(across + 5, -radius * 0.22), head + Offset(across, radius * 0.22)], true);
  }
  canvas.drawPath(_path, _fill..color = light);
  canvas.drawPath(_path, _crease);
  canvas.drawOval(guard, _stroke
    ..color = dark
    ..strokeWidth = 3);
  if (blowing) {
    for (var i = 0; i < 4; i++) {
      final t = (clock * 1.2 + i / 4) % 1;
      final x = head.dx + (i - 1.5) * 26, y = head.dy + dir * (radius * 0.4 + t * 200);
      canvas.drawLine(Offset(x, y), Offset(x, y + dir * 30), _stroke
        ..color = accent.withValues(alpha: 0.75 * (1 - t))
        ..strokeWidth = 3);
    }
  }
}

// --- Trees and moving platforms ---

/// A tree in the folded style: the trunk and its branches from a cached Picture (drawn once), then its leaves, drawn
/// each frame by [leaves] (they sway, fall and bounce; null: still, as in the builder's and Test Lab's previews),
/// their greens nudged towards [tint] (the arena's accent, so trees differ a little from country to country).
/// Drawing only: the tree's boxes (Tree.base, trunk, branches, top) are exactly as before.
void foldedTree(Canvas canvas, Tree tree, double floor, {TreeLeaves? leaves, Color? tint}) {
  _cached(canvas, ('tree', tree.x, tree.flipped, floor), (c) => _treeWood(c, tree, floor));
  (leaves ?? TreeLeaves.still).draw(canvas, tree, floor, tint);
}

/// The trunk (tapered, flared roots, bark creases and a knot or two, light half and dark half) and the branches
/// (limbs tapering out to the tip with a slight upward curve, a twig or two, under a flat light strip: the top where
/// fighters stand, exactly the branch's width at its height).
void _treeWood(Canvas c, Tree tree, double floor) {
  final t = tree.trunk.rect(floor);
  final cx = t.center.dx, top = t.top, base = t.bottom, halfTop = t.width / 2 - 2, halfBase = t.width / 2 + 9;
  // Roots: flared paper triangles on the floor, both sides, one more on the side away from the low branch.
  final side = tree.flipped ? 1.0 : -1.0;
  for (final (dx, w, h) in [(-1.0, 34.0, 34.0), (1.0, 30.0, 30.0), (side * 0.4, 20.0, 18.0)]) {
    final x0 = cx + dx * halfBase;
    _facet(c, [Offset(x0 - dx.sign * 4, base - h), Offset(x0 + dx * w, base), Offset(x0 - dx.sign * 6, base)], dx <= 0 ? _barkLight : _barkDark, crease: false);
  }
  // The trunk: wider at the base, the light half and the dark half meeting along a slightly crooked fold.
  final midTop = Offset(cx, top), midBase = Offset(cx + 3, base);
  _facet(c, [Offset(cx - halfTop, top), midTop, midBase, Offset(cx - halfBase, base)], _barkLight, crease: false);
  _facet(c, [midTop, Offset(cx + halfTop, top), Offset(cx + halfBase, base), midBase], _barkDark, crease: false);
  c.drawLine(midTop, midBase, _crease);
  // Bark creases (short slanted folds) and two knots.
  for (final (y, dx, len) in [(0.18, -10.0, 26.0), (0.36, 9.0, 30.0), (0.55, -8.0, 22.0), (0.72, 11.0, 28.0), (0.86, -12.0, 20.0)]) {
    final yy = top + (base - top) * y;
    c.drawLine(Offset(cx + dx, yy), Offset(cx + dx + dx.sign * 3, yy + len), _crease);
  }
  for (final (y, dx, r) in [(0.46, -9.0, 4.5), (0.78, 10.0, 3.5)]) {
    final k = Offset(cx + dx, top + (base - top) * y);
    c.drawOval(Rect.fromCenter(center: k, width: r * 2, height: r * 2.6), newPaint()..color = _barkDark.withValues(alpha: 0.9));
    c.drawOval(Rect.fromCenter(center: k + const Offset(0.8, 0.6), width: r, height: r * 1.4), newPaint()..color = _barkMid);
  }
  // The branches.
  for (final b in tree.branches) {
    final y = b.top(floor), out = b.centreX < cx ? -1.0 : 1.0;
    final inner = out < 0 ? b.right : b.left, outer = out < 0 ? b.left : b.right;
    const strip = 5.0, thick = 19.0, tip = 7.0;
    // The limb: thick at the trunk, thin at the tip, its underside curving up towards the tip.
    final limb = Path()
      ..moveTo(inner, y + strip)
      ..lineTo(outer, y + strip)
      ..lineTo(outer, y + strip + tip - 4)
      ..quadraticBezierTo((inner + outer) / 2, y + thick + 2, inner, y + thick + 6)
      ..close();
    c.drawPath(limb, newPaint()..color = _barkMid);
    final under = Path()
      ..moveTo(outer, y + strip + tip - 4)
      ..quadraticBezierTo((inner + outer) / 2, y + thick + 2, inner, y + thick + 6)
      ..lineTo(inner, y + thick + 1)
      ..quadraticBezierTo((inner + outer) / 2, y + thick - 3, outer, y + strip + tip - 6)
      ..close();
    c.drawPath(under, newPaint()..color = _barkDark);
    // A twig or two off the limb.
    for (final (k, len, up) in [(0.55, 16.0, 11.0), (0.82, 11.0, 8.0)]) {
      final x = inner + (outer - inner) * k, at = Offset(x, y + strip + 3);
      _facet(c, [at, at + Offset(out * len, -up), at + Offset(out * 4, 2)], _barkMid, crease: false);
    }
    // The top where fighters stand: a flat light strip, the branch's full width (as before), with its fold line.
    c.drawRect(Rect.fromLTWH(b.left, y, b.width, strip), newPaint()..color = _barkLight);
    c.drawLine(Offset(b.left, y + strip), Offset(b.right, y + strip), _crease);
  }
}

/// A tree's leaves (drawing only): the canopy on the trunk and the clusters at each branch's tip sway gently, each a
/// little out of step; now and then a leaf falls, flutters down and fades on the floor (at most [maxFalling]); a
/// fighter landing on a branch makes its leaves bounce and drops a leaf or two. Still when the game is paused (no
/// time passes) or SCREEN SHAKE is OFF ([update]'s live). Drawn each frame into reused Paths and Paints.
class TreeLeaves {
  TreeLeaves({Random? random}) : _random = random ?? Random();

  /// The leaves at rest (previews: nothing moves).
  static final TreeLeaves still = TreeLeaves(random: Random(1));

  static const double swayPx = 2.5; // how far each cluster wobbles...
  static const double swayPeriod = 2.6; // ...over this many seconds
  static const double fallEveryMin = 4, fallEveryMax = 8; // a leaf falls every 4-8 s
  static const int maxFalling = 3;
  static const double fallSpeed = 55; // px/s down, fluttering side to side
  static const double fadeTime = 0.8; // a fallen leaf fades on the floor over this long
  static const double bounceTime = 0.3; // a branch's leaves bounce this long when a fighter lands on it
  static const double bouncePx = 5;

  final Random _random;
  double _clock = 0;
  bool _live = false;
  double _nextFall = 5;
  final List<_FallingLeaf> _falling = [];

  /// Leaves falling or fading on the floor now (never more than [maxFalling]).
  int get fallingCount => _falling.length;

  /// Where each falling leaf is now (the tests).
  List<Offset> get fallingAt => [for (final f in _falling) Offset(f.x, f.y)];
  final List<double> _bounce = [0, 0, 0]; // per branch, lowest first

  /// The sway's clock (it only moves while live and not paused) and whether the leaves are live (the tests).
  double get clock => _clock;
  bool get live => _live;

  /// The leaf shapes drawn last frame (the clusters' leaves and the falling ones; the tests).
  int shapesLastFrame = 0;

  /// [dt] on ([dt] 0: paused, nothing moves); [live] false (SCREEN SHAKE OFF): no sway and no falling leaves.
  void update(double dt, Tree tree, double floor, {required bool live}) {
    _live = live;
    if (!live) {
      _falling.clear();
      for (var i = 0; i < _bounce.length; i++) {
        _bounce[i] = 0;
      }
      return;
    }
    if (dt <= 0) return;
    _clock += dt;
    for (var i = 0; i < _bounce.length; i++) {
      _bounce[i] = max(0, _bounce[i] - dt);
    }
    _nextFall -= dt;
    if (_nextFall <= 0) {
      _nextFall = fallEveryMin + _random.nextDouble() * (fallEveryMax - fallEveryMin);
      _drop(tree, floor, _random.nextInt(_clusters.length));
    }
    for (final f in _falling) {
      if (f.y < floor - 3) {
        f.age += dt;
        f.y = min(floor - 3, f.y + fallSpeed * dt);
        f.x = f.x0 + sin(f.age * 3.2 + f.phase) * 12;
        f.turn = sin(f.age * 4 + f.phase) * 0.9;
      } else {
        f.faded += dt;
      }
    }
    _falling.removeWhere((f) => f.faded >= fadeTime);
  }

  /// A fighter landed on branch [i] (lowest first): its leaves bounce and a leaf or two drop (if live).
  void branchLanded(int i, Tree tree, double floor) {
    if (!_live || i < 0 || i >= _bounce.length) return;
    _bounce[i] = bounceTime;
    final n = 1 + _random.nextInt(2);
    for (var k = 0; k < n; k++) {
      _drop(tree, floor, _branchClusterStart + i * _perBranch + _random.nextInt(_perBranch));
    }
  }

  void _drop(Tree tree, double floor, int cluster) {
    if (_falling.length >= maxFalling) return;
    final at = _clusterCentre(tree, floor, cluster);
    _falling.add(_FallingLeaf(at.dx, at.dy, _random.nextDouble() * 6));
  }

  // The clusters: 4 on the trunk's top, then 2 at each branch's tip (offsets from the tip; x away from the trunk).
  static const List<(double, double)> _canopy = [(-30, -12), (30, -16), (-12, -40), (16, -58)];
  static const List<(double, double)> _tips = [(-10, -10), (-34, -18)];
  static const int _branchClusterStart = 4, _perBranch = 2;
  static List<int> get _clusters => List.generate(_branchClusterStart + 3 * _perBranch, (i) => i);

  Offset _clusterCentre(Tree tree, double floor, int i) {
    if (i < _branchClusterStart) {
      final (dx, dy) = _canopy[i];
      return Offset(tree.x + dx, floor - Tree.trunkHeight + dy);
    }
    final b = tree.branches[(i - _branchClusterStart) ~/ _perBranch], out = b.centreX < tree.x ? -1.0 : 1.0;
    final (dx, dy) = _tips[(i - _branchClusterStart) % _perBranch];
    final tip = out < 0 ? b.left : b.right;
    return Offset(tip - out * 14 + out * dx + out * 12, b.top(floor) + dy);
  }

  // Each cluster's leaves (offset, size, colour: 0 dark, 1 mid, 2 light, 3 tip): the canopy's bigger, 4 each.
  static const List<(double, double, double, int)> _bigCluster = [(-14, 6, 22, 0), (14, 4, 22, 1), (0, -10, 23, 2), (7, -24, 15, 3)];
  static const List<(double, double, double, int)> _smallCluster = [(-10, 3, 17, 0), (10, 1, 17, 1), (1, -11, 16, 2)];

  static final List<Path> _paths = [Path(), Path(), Path(), Path()]; // the dark, mid, light and tip leaves, then the darker halves
  static final List<Path> _halves = [Path(), Path(), Path(), Path()];
  static final List<Paint> _paints = [for (var i = 0; i < 4; i++) newPaint()];
  static final List<Paint> _halfPaints = [for (var i = 0; i < 4; i++) newPaint()];
  static final Paint _fallPaint = newPaint();
  static final Path _fallPath = Path();
  static final Map<Color?, List<(Color, Color)>> _tints = {};

  /// The four greens (each a lit half and a shaded half), nudged 18% towards [tint].
  static List<(Color, Color)> _greens(Color? tint) => _tints.putIfAbsent(tint, () {
        Color t(Color c) => tint == null ? c : Color.lerp(c, tint, 0.18)!;
        return [
          (t(_leafMid), t(_leafDark)),
          (t(_leafLight), t(_leafMid)),
          (t(const Color(0xFFA3D688)), t(_leafLight)),
          (t(const Color(0xFFC4E6A2)), t(const Color(0xFF9CCF80))), // the lighter tips
        ];
      });

  void draw(Canvas canvas, Tree tree, double floor, Color? tint) {
    final fallPaint = _fallPaint; // (made with the others on the first draw, never later in the middle of a game)
    for (final p in _paths) {
      p.reset();
    }
    for (final p in _halves) {
      p.reset();
    }
    var shapes = 0;
    final n = _branchClusterStart + 3 * _perBranch;
    for (var i = 0; i < n; i++) {
      var c = _clusterCentre(tree, floor, i);
      if (_live) {
        final ph = i * 1.7;
        c += Offset(sin(_clock * 2 * pi / swayPeriod + ph) * swayPx, cos(_clock * 2 * pi / (swayPeriod * 1.3) + ph) * swayPx * 0.4);
        if (i >= _branchClusterStart) {
          final left = _bounce[(i - _branchClusterStart) ~/ _perBranch];
          if (left > 0) c += Offset(0, -sin(pi * (1 - left / bounceTime) * 2) * bouncePx * left / bounceTime);
        }
      }
      for (final (dx, dy, r, col) in i < _branchClusterStart ? _bigCluster : _smallCluster) {
        final m = c + Offset(dx, dy);
        // A folded leaf: a diamond, its left half lit, its right half shaded.
        _paths[col].addPolygon([m + Offset(0, -r), m + Offset(-r * 0.62, 0), m + Offset(0, r * 0.7)], true);
        _halves[col].addPolygon([m + Offset(0, -r), m + Offset(0, r * 0.7), m + Offset(r * 0.62, 0)], true);
        shapes++;
      }
    }
    final greens = _greens(tint);
    for (var k = 0; k < 4; k++) {
      canvas.drawPath(_halves[k], _halfPaints[k]..color = greens[k].$2);
      canvas.drawPath(_paths[k], _paints[k]..color = greens[k].$1);
    }
    for (final f in _falling) {
      final alpha = 1 - (f.faded / fadeTime).clamp(0.0, 1.0);
      final r = 7.0, m = Offset(f.x, f.y), dx = r * 0.62 * (0.4 + 0.6 * f.turn.abs());
      _fallPath
        ..reset()
        ..addPolygon([m + Offset(0, -r), m + Offset(-dx, 0), m + Offset(0, r * 0.7), m + Offset(dx, 0)], true);
      canvas.drawPath(_fallPath, fallPaint..color = greens[1].$1.withValues(alpha: alpha));
      shapes++;
    }
    shapesLastFrame = shapes;
  }
}

class _FallingLeaf {
  _FallingLeaf(this.x0, this.y, this.phase) : x = x0;
  final double x0, phase;
  double x, y, age = 0, faded = 0, turn = 0;
}

/// A block: a light top (where you stand), a mid front, a dark underside.
void _block(Canvas canvas, Rect r, Color light, Color mid, Color dark) {
  const top = 5.0, under = 4.0;
  canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, top), newPaint()..color = light);
  canvas.drawRect(Rect.fromLTRB(r.left, r.top + top, r.right, r.bottom - under), newPaint()..color = mid);
  canvas.drawRect(Rect.fromLTRB(r.left, r.bottom - under, r.right, r.bottom), newPaint()..color = dark);
  canvas.drawLine(Offset(r.left, r.top + top), Offset(r.right, r.top + top), _crease);
}

/// A lift or ferry card at [r] (its top where you stand), in the block style, with arrows for the way it moves.
void foldedPlatform(Canvas canvas, Rect r, {required bool lift, ArenaLook? look}) {
  canvas.save();
  canvas.translate(r.left, r.top);
  _cached(canvas, ('platform', r.width, r.height, lift, look?.edge), (c) {
    final b = Rect.fromLTWH(0, 0, r.width, r.height);
    look == null ? _block(c, b, paperLight, paperMid, paperDark) : block(c, b, look);
    final arrow = newPaint()
      ..color = paperInk
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final cy = r.height * 0.55;
    for (final dir in [-1.0, 1.0]) {
      final cx = r.width / 2 + dir * r.width * 0.25;
      c.drawPath(
          lift
              ? (Path()
                ..moveTo(cx - 5, cy + dir * 3)
                ..lineTo(cx, cy - dir * 3)
                ..lineTo(cx + 5, cy + dir * 3))
              : (Path()
                ..moveTo(cx - dir * 3, cy - 5)
                ..lineTo(cx + dir * 3, cy)
                ..lineTo(cx - dir * 3, cy + 5)),
          arrow);
    }
  });
  canvas.restore();
}

/// A small paper dot (the moving platforms' paths, the aiming arcs).
void foldedDot(Canvas canvas, Offset c, double r) {
  canvas.drawCircle(c, r, _fill..color = paperMid);
  canvas.drawCircle(c, r, _crease);
}

// --- Gasoline: a dark wet stripe; burning: layered flickering triangle flames ---

void foldedGasStrip(Canvas canvas, Rect r, {required bool warning}) {
  canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.height / 2)), _fill..color = const Color(0xE62A2433));
  canvas.drawLine(Offset(r.left + 7, r.top + 3), Offset(r.right - 7, r.top + 3), _stroke
    ..color = warning ? flameAmber : const Color(0xFF6A6290)
    ..strokeWidth = 2);
}

/// Begin a frame of flames, add each tongue, then draw them all at once ([flushFlames]).
void beginFlames() {
  _path.reset();
  _path2.reset();
  _path3.reset();
}

/// One flame tongue at [x] standing on [y], [h] tall: three layered triangles (orange, amber, yellow).
void addFlame(double x, double y, double h) {
  _path.addPolygon([Offset(x - 10, y), Offset(x - 2, y - h), Offset(x + 10, y)], true);
  _path2.addPolygon([Offset(x - 7, y), Offset(x + 2, y - h * 0.72), Offset(x + 7, y)], true);
  _path3.addPolygon([Offset(x - 4, y), Offset(x, y - h * 0.42), Offset(x + 4, y)], true);
}

void flushFlames(Canvas canvas) {
  canvas.drawPath(_path, _fill..color = flameOrangeFolded);
  canvas.drawPath(_path2, _fill..color = flameAmber);
  canvas.drawPath(_path3, _fill..color = flameYellowFolded);
}

// --- Grenade marks: the landing cross (danger yellow with ink teeth) and the blast circle ---

void foldedLandingCross(Canvas canvas, Offset at, double size) {
  for (final (w, colour) in [(6.0, paperInk), (3.0, dangerYellow)]) {
    final p = _stroke
      ..color = colour
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(at + Offset(-size, -size), at + Offset(size, size), p);
    canvas.drawLine(at + Offset(-size, size), at + Offset(size, -size), p);
  }
}

void foldedBlastCircle(Canvas canvas, Offset at, double radius, double k) {
  canvas.drawCircle(at, radius, _fill..color = dangerYellow.withValues(alpha: 0.06 + 0.06 * k));
  canvas.drawCircle(at, radius, _stroke
    ..color = dangerYellow.withValues(alpha: 0.35 + 0.3 * k)
    ..strokeWidth = 2.5);
}

// --- Stations: the same shapes, in facets with creases; the quadcopter a pale grey-blue folded body ---

void foldedBoothBack(Canvas canvas, Rect r, StationKind kind, Color trim, {required bool counter, int strikes = 0, bool facingRight = true}) {
  _cached(canvas, ('booth', r, kind, trim, counter, strikes, facingRight), (c) {
    final roofH = r.height * 0.18;
    final inside = Rect.fromLTRB(r.left + 4, r.top + roofH, r.right - 4, r.bottom);
    _facet(c, [inside.topLeft, inside.topRight, inside.bottomLeft], Color.lerp(boothShade, const Color(0xFFFFFFFF), 0.15)!, crease: false);
    _facet(c, [inside.topRight, inside.bottomRight, inside.bottomLeft], boothShade);
    c.drawRect(Rect.fromLTWH(r.left, r.top + roofH, 6, r.height - roofH), newPaint()..color = trim);
    c.drawRect(Rect.fromLTWH(r.right - 6, r.top + roofH, 6, r.height - roofH), newPaint()..color = Color.lerp(trim, const Color(0xFF000000), 0.2)!);
    final peak = Offset(r.center.dx, r.top);
    _facet(c, [Offset(r.left - 6, r.top + roofH), peak, Offset(r.center.dx, r.top + roofH)], Color.lerp(trim, const Color(0xFFFFFFFF), 0.2)!);
    _facet(c, [peak, Offset(r.right + 6, r.top + roofH), Offset(r.center.dx, r.top + roofH)], Color.lerp(trim, const Color(0xFF000000), 0.15)!);
    if (kind == StationKind.airStrike) drawStrikeFlag(c, r);
    if (counter) _boothFront(c, r, kind, strikes: strikes, facingRight: facingRight);
  });
}

void foldedBoothFront(Canvas canvas, Rect r, StationKind kind, {int strikes = 0, bool facingRight = true}) =>
    _cached(canvas, ('front', r, kind, strikes, facingRight), (c) => _boothFront(c, r, kind, strikes: strikes, facingRight: facingRight));

void _boothFront(Canvas canvas, Rect r, StationKind kind, {int strikes = 0, bool facingRight = true}) {
  final front = Rect.fromLTRB(r.left + 2, r.top + r.height * 0.5, r.right - 2, r.bottom);
  _facet(canvas, [front.topLeft, front.topRight, Offset(front.right, front.top + 7), Offset(front.left, front.top + 7)], paperLight);
  _facet(canvas, [Offset(front.left, front.top + 7), Offset(front.right, front.top + 7), front.bottomRight, front.bottomLeft], paperMid);
  final c = Offset(front.center.dx, front.center.dy + 3);
  canvas.save();
  if (!facingRight) {
    canvas.translate(2 * c.dx, 0);
    canvas.scale(-1, 1);
  }
  drawStationSign(canvas, c, kind);
  canvas.restore();
  drawCracks(canvas, r, strikes);
}

/// A guided paper missile (Missile.length long), nose at [angle]: a cream folded body, a dark grey nose and fins,
/// amber flame triangles at the tail.
void foldedMissile(Canvas canvas, double angle, double length, {double flame = 1}) {
  final half = length / 2;
  canvas.save();
  canvas.rotate(angle);
  if (flame > 0) {
    _path
      ..reset()
      ..addPolygon([Offset(-half, -4), Offset(-half - 10 - 8 * flame, 0), Offset(-half, 4)], true);
    canvas.drawPath(_path, _fill..color = flameAmber);
  }
  _path
    ..reset()
    ..addPolygon([Offset(half - 9, -5), Offset(-half, -5), Offset(-half, 0), Offset(half - 9, 0)], true);
  canvas.drawPath(_path, _fill..color = paperLight);
  _path2
    ..reset()
    ..addPolygon([Offset(half - 9, 0), Offset(-half, 0), Offset(-half, 5), Offset(half - 9, 5)], true);
  canvas.drawPath(_path2, _fill..color = paperDark);
  _path3
    ..reset()
    ..addPolygon([Offset(half, 0), Offset(half - 9, -5), Offset(half - 9, 5)], true)
    ..addPolygon([Offset(-half, -5), Offset(-half - 5, -10), Offset(-half + 7, -5)], true)
    ..addPolygon([Offset(-half, 5), Offset(-half - 5, 10), Offset(-half + 7, 5)], true);
  canvas.drawPath(_path3, _fill..color = _bolt);
  canvas.drawLine(Offset(-half, 0), Offset(half - 9, 0), _crease);
  canvas.restore();
}

/// The station's quadcopter (Task 8.6; the middle of its bottom at 0,0, [w] x [h]): a pale grey-blue folded body,
/// arms in the arena's [trim], four spinning rotors ([spin], radians), leaning by [tilt] (radians, + clockwise).
void foldedDrone(Canvas canvas, double w, double h,
    {required bool facingRight, double tilt = 0, double spin = 0, double alpha = 1, Color trim = _droneDark}) {
  if (alpha < 1) canvas.saveLayer(null, _layer..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)));
  canvas.save();
  canvas.translate(0, -h / 2);
  canvas.rotate(tilt);
  final arm = _stroke
    ..color = trim
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(Offset(-w * 0.4, -h * 0.15), Offset(w * 0.4, -h * 0.15), arm);
  final b = Rect.fromCenter(center: Offset(0, h * 0.1), width: w * 0.42, height: h * 0.5);
  _path
    ..reset()
    ..addPolygon([b.topLeft, b.topRight, b.bottomLeft], true);
  canvas.drawPath(_path, _fill..color = _droneLight);
  _path2
    ..reset()
    ..addPolygon([b.topRight, b.bottomRight, b.bottomLeft], true);
  canvas.drawPath(_path2, _fill..color = _droneMid);
  canvas.drawPath(_path, _crease);
  final dir = facingRight ? 1.0 : -1.0;
  canvas.drawCircle(Offset(dir * w * 0.1, h * 0.08), 2.2, _fill..color = dangerYellow); // its eye
  canvas.drawRect(Rect.fromLTWH(facingRight ? w * 0.18 : -w * 0.18 - 8, h * 0.18, 8, 3), _fill..color = _droneDark); // its dart gun
  // Four rotors (two at each end, one behind the other), their blades spinning.
  for (final x in [-w * 0.4, w * 0.4]) {
    canvas.drawLine(Offset(x, -h * 0.15), Offset(x, -h * 0.4), _crease);
    for (final k in [0.0, pi / 2]) {
      final reach = 8 * cos(spin + k + x).abs();
      _path3
        ..reset()
        ..addPolygon([Offset(x - reach, -h * 0.4 - k), Offset(x, -h * 0.4 - k - 1.5), Offset(x + reach, -h * 0.4 - k), Offset(x, -h * 0.4 - k + 1.5)], true);
      canvas.drawPath(_path3, _fill..color = _droneDark.withValues(alpha: 0.85));
    }
  }
  canvas.restore();
  if (alpha < 1) canvas.restore();
}

/// (So the gallery can show the danger teeth on their own.)
void foldedDangerTeeth(Canvas canvas, Offset from, Offset to) => _teeth(canvas, from, to, const Offset(0, -1));
