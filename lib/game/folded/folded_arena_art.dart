import 'dart:math';
import 'dart:ui';

import '../arena.dart';
import 'folded_country_skies.dart';
import 'folded_items_art.dart' show newPaint, paperInk;

// Task 7.4: the arenas in the folded style (drawing only: no collision shape,
// position or size changes). Three layers, darker at the back:
// 1. the sky: the darkest flat colour and 2-3 huge folded shapes (themed),
//    moving at 0.3 x the camera (parallax), recorded once into a Picture;
// 2. the play layer: the floor, ledges and folding screens, each with a light
//    top strip (where you stand), a mid front and a dark underside strip,
//    recorded once per arena (moving platforms stay live);
// 3. the live things (fighters, items, hazards, effects), unchanged.

/// An arena's colours: [sky] (the back), [far] and [far2] (the sky shapes, lit and shaded), the surfaces ([light]
/// tops, [mid] fronts, [dark] undersides).
class ArenaLook {
  const ArenaLook({required this.sky, required this.far, required this.far2, required this.light, required this.mid, required this.dark, Color? edge})
      : edge = edge ?? light;
  final Color sky, far, far2, light, mid, dark;

  /// The top strip where you stand (the light tone, or lighter where the light tone is too close to the face in
  /// greyscale: the volcano arenas).
  final Color edge;

  /// Everything a step darker (the menus' backdrop).
  ArenaLook darker(double k) => ArenaLook(
      sky: _dim(sky, k), far: _dim(far, k), far2: _dim(far2, k), light: _dim(light, k), mid: _dim(mid, k), dark: _dim(dark, k), edge: _dim(edge, k));
  static Color _dim(Color c, double k) => Color.lerp(c, const Color(0xFF000000), k)!;
}

const _desk = ArenaLook(
    sky: Color(0xFF0E1A2B), far: Color(0xFF1B2D45), far2: Color(0xFF22385A), light: Color(0xFFD9B98A), mid: Color(0xFFB98F5A), dark: Color(0xFF7A5A35));
const _dungeon = ArenaLook(
    sky: Color(0xFF18131F), far: Color(0xFF2A2238), far2: Color(0xFF332A45), light: Color(0xFF9C91B5), mid: Color(0xFF6E6488), dark: Color(0xFF463E5A));
const _temple = ArenaLook(
    sky: Color(0xFF0C221E), far: Color(0xFF173B34), far2: Color(0xFF1D4840), light: Color(0xFF8CC7B0), mid: Color(0xFF5E9C86), dark: Color(0xFF386454));
const _ship = ArenaLook(
    sky: Color(0xFF0A1D30), far: Color(0xFF15344F), far2: Color(0xFF1A3F5F), light: Color(0xFFD2A26A), mid: Color(0xFFA6763F), dark: Color(0xFF6B4A25));
const _volcanoEdge = Color(0xFFC2B0A6); // (a tone step above the light tone: the walkable edge shows in greyscale)
const _volcano = ArenaLook(
    sky: Color(0xFF1E0B0A), far: Color(0xFF351612), far2: Color(0xFF43201A), light: Color(0xFF8E7A72), mid: Color(0xFF5B4A45), dark: Color(0xFF3A2E2B), edge: _volcanoEdge);
const _volcano2 = ArenaLook(
    sky: Color(0xFF120707), far: Color(0xFF2A100D), far2: Color(0xFF361612), light: Color(0xFF8E7A72), mid: Color(0xFF5B4A45), dark: Color(0xFF3A2E2B), edge: _volcanoEdge);

// Task 11.0: the five country themes (their skies: folded_country_skies.dart).
const _japan = ArenaLook(
    sky: Color(0xFF1C1424), far: Color(0xFF33263F), far2: Color(0xFF402F4C), light: Color(0xFFD8C9B4), mid: Color(0xFF9A8A78), dark: Color(0xFF5E5248));
const _egypt = ArenaLook(
    sky: Color(0xFF1D150E), far: Color(0xFF3A2A1B), far2: Color(0xFF46331F), light: Color(0xFFDDBF8E), mid: Color(0xFFA98754), dark: Color(0xFF6A5232));
const _brazil = ArenaLook(
    sky: Color(0xFF0B1F1A), far: Color(0xFF17382C), far2: Color(0xFF1D4434), light: Color(0xFFD9CDA8), mid: Color(0xFF8F9A6A), dark: Color(0xFF4D5A3C));
const _uk = ArenaLook(
    sky: Color(0xFF141A1A), far: Color(0xFF26302F), far2: Color(0xFF303C3A), light: Color(0xFFC9C2AE), mid: Color(0xFF85806F), dark: Color(0xFF4C4A42));
const _romania = ArenaLook(
    sky: Color(0xFF1A0E14), far: Color(0xFF321C27), far2: Color(0xFF3E2430), light: Color(0xFFB9A9A4), mid: Color(0xFF73635F), dark: Color(0xFF453836));
const _china = ArenaLook(
    sky: Color(0xFF14241F), far: Color(0xFF273F37), far2: Color(0xFF2F4C42), light: Color(0xFFD2CBBC), mid: Color(0xFF988E7C), dark: Color(0xFF5D574B));
const _india = ArenaLook(
    sky: Color(0xFF1C1424), far: Color(0xFF33273F), far2: Color(0xFF3D2F4C), light: Color(0xFFCCB9D5), mid: Color(0xFF90789B), dark: Color(0xFF584960));
const _france = ArenaLook(
    sky: Color(0xFF1A1721), far: Color(0xFF2F2C3A), far2: Color(0xFF393446), light: Color(0xFFD8C7B6), mid: Color(0xFF9F8A75), dark: Color(0xFF625446));
const _italy = ArenaLook(
    sky: Color(0xFF241B14), far: Color(0xFF3F3127), far2: Color(0xFF4C3B2F), light: Color(0xFFD7C7B7), mid: Color(0xFF9D8A76), dark: Color(0xFF615447));
const _us = ArenaLook(
    sky: Color(0xFF142423), far: Color(0xFF273F3D), far2: Color(0xFF2F4C49), light: Color(0xFFBCD2CB), mid: Color(0xFF7C988E), dark: Color(0xFF4B5D57));
const _australia = ArenaLook(
    sky: Color(0xFF122626), far: Color(0xFF254141), far2: Color(0xFF2C4E4E), light: Color(0xFFC1C9CD), mid: Color(0xFF838C91), dark: Color(0xFF505659));
const _greece = ArenaLook(
    sky: Color(0xFF151723), far: Color(0xFF292C3D), far2: Color(0xFF313549), light: Color(0xFFC2C7CB), mid: Color(0xFF848A8F), dark: Color(0xFF505458));
const _mexico = ArenaLook(
    sky: Color(0xFF201523), far: Color(0xFF38293D), far2: Color(0xFF433149), light: Color(0xFFD5C9B9), mid: Color(0xFF9B8D78), dark: Color(0xFF605649));
const _peru = ArenaLook(
    sky: Color(0xFF152317), far: Color(0xFF293D2C), far2: Color(0xFF314935), light: Color(0xFFC7CFBE), mid: Color(0xFF8A947F), dark: Color(0xFF545B4D));
const _russia = ArenaLook(
    sky: Color(0xFF23151E), far: Color(0xFF3D2936), far2: Color(0xFF493141), light: Color(0xFFD8C7B6), mid: Color(0xFF9F8A75), dark: Color(0xFF625446));
const _turkey = ArenaLook(
    sky: Color(0xFF161A22), far: Color(0xFF2B303B), far2: Color(0xFF333A47), light: Color(0xFFD5C7B9), mid: Color(0xFF9B8A78), dark: Color(0xFF605449));
const _germany = ArenaLook(
    sky: Color(0xFF1D1B1B), far: Color(0xFF353131), far2: Color(0xFF403B3B), light: Color(0xFFD7CAB7), mid: Color(0xFF9D8D76), dark: Color(0xFF615647));
const _spain = ArenaLook(
    sky: Color(0xFF231519), far: Color(0xFF3D292E), far2: Color(0xFF493137), light: Color(0xFFD8BEB6), mid: Color(0xFF9F7F75), dark: Color(0xFF624D46));
const _netherlands = ArenaLook(
    sky: Color(0xFF182018), far: Color(0xFF2D392D), far2: Color(0xFF364536), light: Color(0xFFD5CCB9), mid: Color(0xFF9B9078), dark: Color(0xFF605849));
const _jordan = ArenaLook(
    sky: Color(0xFF221816), far: Color(0xFF3C2D2A), far2: Color(0xFF483632), light: Color(0xFFDBBDB3), mid: Color(0xFFA27D71), dark: Color(0xFF644C44));
const _cambodia = ArenaLook(
    sky: Color(0xFF172315), far: Color(0xFF2C3D29), far2: Color(0xFF354931), light: Color(0xFFCECBC0), mid: Color(0xFF928F81), dark: Color(0xFF5A584F));
const _thailand = ArenaLook(
    sky: Color(0xFF221622), far: Color(0xFF3C2A3C), far2: Color(0xFF483248), light: Color(0xFFD8C7B6), mid: Color(0xFF9F8A75), dark: Color(0xFF625446));
const _korea = ArenaLook(
    sky: Color(0xFF15231C), far: Color(0xFF293D33), far2: Color(0xFF31493D), light: Color(0xFFD2BCBF), mid: Color(0xFF987C80), dark: Color(0xFF5D4B4E));
const _iran = ArenaLook(
    sky: Color(0xFF1C1523), far: Color(0xFF33293D), far2: Color(0xFF3D3149), light: Color(0xFFD8CAB6), mid: Color(0xFF9F8D75), dark: Color(0xFF625646));
const _canada = ArenaLook(
    sky: Color(0xFF142422), far: Color(0xFF273F3B), far2: Color(0xFF2F4C47), light: Color(0xFFCDC7C1), mid: Color(0xFF918A83), dark: Color(0xFF595450));
const _chile = ArenaLook(
    sky: Color(0xFF161C22), far: Color(0xFF2B333B), far2: Color(0xFF333D47), light: Color(0xFFCACFBE), mid: Color(0xFF8D947F), dark: Color(0xFF565B4D));
const _portugal = ArenaLook(
    sky: Color(0xFF15231E), far: Color(0xFF293D36), far2: Color(0xFF314941), light: Color(0xFFD2CBBC), mid: Color(0xFF988E7C), dark: Color(0xFF5D574B));
const _norway = ArenaLook(
    sky: Color(0xFF171E21), far: Color(0xFF2C353A), far2: Color(0xFF344046), light: Color(0xFFD5C5B9), mid: Color(0xFF9B8778), dark: Color(0xFF605249));
const _morocco = ArenaLook(
    sky: Color(0xFF231A15), far: Color(0xFF3D3029), far2: Color(0xFF493931), light: Color(0xFFDBC4B3), mid: Color(0xFFA28671), dark: Color(0xFF645144));
const _southafrica = ArenaLook(
    sky: Color(0xFF1A1622), far: Color(0xFF302A3C), far2: Color(0xFF3A3248), light: Color(0xFFD2C7BC), mid: Color(0xFF988A7C), dark: Color(0xFF5D544B));

/// The look for an arena of theme [themeId] (Paper Volcano II, [arenaId] 'volcano2', has its own darker sky).
/// Arenas made in the builder use their theme's look.
ArenaLook lookForArena(String themeId, {String arenaId = ''}) => switch (themeId) {
      'dungeon' => _dungeon,
      'temple' => _temple,
      'ship' => _ship,
      'volcano' => arenaId == 'volcano2' ? _volcano2 : _volcano,
      'japan' => _japan,
      'egypt' => _egypt,
      'brazil' => _brazil,
      'uk' => _uk,
      'romania' => _romania,
      'china' => _china,
      'india' => _india,
      'france' => _france,
      'italy' => _italy,
      'us' => _us,
      'australia' => _australia,
      'greece' => _greece,
      'mexico' => _mexico,
      'peru' => _peru,
      'russia' => _russia,
      'turkey' => _turkey,
      'germany' => _germany,
      'spain' => _spain,
      'netherlands' => _netherlands,
      'jordan' => _jordan,
      'cambodia' => _cambodia,
      'thailand' => _thailand,
      'korea' => _korea,
      'iran' => _iran,
      'canada' => _canada,
      'chile' => _chile,
      'portugal' => _portugal,
      'norway' => _norway,
      'morocco' => _morocco,
      'southafrica' => _southafrica,
      _ => _desk,
    };

/// The menus' and title's own fixed look: The Desk's sky and mountains, a little darker.
final ArenaLook menuLook = _desk.darker(0.25);

// --- 1. The sky ---

/// The sky picture: [skyWidth] x [skyHeight] screen pixels, drawn at (-[skyMargin].dx, -[skyMargin].dy) plus the
/// parallax shift (so it still covers the screen as it slides).
const Offset skyMargin = Offset(220, 130);

/// The parallax: the sky moves this much of the camera's movement.
const double parallax = 0.3;

/// The sky's pictures, made once per (look, theme, screen size) and replayed after that.
abstract final class FoldedSky {
  static final Map<Object, Picture> _made = {};

  /// How many times a sky picture has been recorded (the tests check it isn't every frame).
  static int rebuilds = 0;

  /// Forget every cached sky (the tests).
  static void clear() => _made.clear();

  /// Draw the sky for [backdropId] (an arena's backdrop: its theme's id, or its own landmark's, Task 12.0) in [look]
  /// on a [screen] (screen space), slid by [shift] (the parallax). Cached per backdrop, so two arenas of one country
  /// keep their own pictures.
  static void draw(Canvas canvas, ArenaLook look, String backdropId, Size screen, Offset shift) {
    final themeId = backdropId;
    final picture = _made.putIfAbsent((look.sky, look.far, backdropId, screen), () {
      rebuilds++;
      final r = PictureRecorder();
      _paintSky(Canvas(r), look, themeId, Size(screen.width + 2 * skyMargin.dx, screen.height + 2 * skyMargin.dy));
      return r.endRecording();
    });
    final s = Offset(shift.dx.clamp(-skyMargin.dx, skyMargin.dx), shift.dy.clamp(-skyMargin.dy, skyMargin.dy));
    canvas.save();
    canvas.translate(-skyMargin.dx + s.dx, -skyMargin.dy + s.dy);
    canvas.drawPicture(picture);
    canvas.restore();
  }

  /// Task 11.0: the country themes' small live effect (petals, stars, a cable car, fog, bats) over the sky, at [t]
  /// seconds of game time, slid with it by [shift] (the same parallax). Nothing for the other themes.
  static void drawLife(Canvas canvas, ArenaLook look, String backdropId, Size screen, Offset shift, double t) {
    final themeId = backdropId;
    if (!countryBackdrops.contains(themeId)) return;
    final s = Offset(shift.dx.clamp(-skyMargin.dx, skyMargin.dx), shift.dy.clamp(-skyMargin.dy, skyMargin.dy));
    canvas.save();
    canvas.translate(-skyMargin.dx + s.dx, -skyMargin.dy + s.dy);
    paintCountryLife(canvas, look, themeId, Size(screen.width + 2 * skyMargin.dx, screen.height + 2 * skyMargin.dy), t);
    canvas.restore();
  }
}

/// A shape in two facets: [lit] in the far colour, [shaded] in the darker far colour.
void _two(Canvas c, List<Offset> lit, List<Offset> shaded, ArenaLook look) {
  c.drawPath(Path()..addPolygon(lit, true), newPaint()..color = look.far);
  c.drawPath(Path()..addPolygon(shaded, true), newPaint()..color = look.far2);
}

void _paintSky(Canvas c, ArenaLook look, String themeId, Size size) {
  final w = size.width, h = size.height;
  c.drawRect(Offset.zero & size, newPaint()..color = look.sky);
  final crease = newPaint()
    ..color = const Color(0xFF000000).withValues(alpha: 0.18)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  if (paintCountrySky(c, look, themeId, size, crease)) return; // (Task 11.0: Japan, Egypt, Brazil, the UK, Romania)
  switch (themeId) {
    case 'dungeon':
      // Stone arches: two short pillars and a round top (a half circle in 7 folded facets), lit on the left.
      const segments = 7;
      for (final (cx, aw, top) in [(w * 0.22, w * 0.24, h * 0.40), (w * 0.62, w * 0.32, h * 0.30), (w * 0.95, w * 0.2, h * 0.48)]) {
        final outer = aw / 2, ring = aw * 0.16, inner = outer - ring, spring = top + outer; // (where the round top starts)
        _two(c, [Offset(cx - outer, h), Offset(cx - outer, spring), Offset(cx - inner, spring), Offset(cx - inner, h)],
            [Offset(cx + inner, h), Offset(cx + inner, spring), Offset(cx + outer, spring), Offset(cx + outer, h)], look);
        for (var i = 0; i < segments; i++) {
          final a0 = pi + pi * i / segments, a1 = pi + pi * (i + 1) / segments;
          Offset at(double a, double r) => Offset(cx + cos(a) * r, spring + sin(a) * r);
          final facet = [at(a0, outer), at(a1, outer), at(a1, inner), at(a0, inner)];
          c.drawPath(Path()..addPolygon(facet, true), newPaint()..color = i < segments ~/ 2 ? look.far : look.far2);
          if (i > 0) c.drawLine(at(a0, outer), at(a0, inner), crease);
        }
      }
    case 'temple':
      // Stacked roofs: two pagodas, three roofs each, upturned at the ends.
      for (final (cx, k) in [(w * 0.3, 1.0), (w * 0.78, 0.7)]) {
        var y = h * 0.28 / k;
        for (var i = 0; i < 3; i++) {
          final rw = (130 + i * 70) * k, rh = 40 * k, body = 60 * k;
          _two(c, [Offset(cx - rw, y + rh), Offset(cx - rw - 14 * k, y + rh - 12 * k), Offset(cx, y), Offset(cx, y + rh)],
              [Offset(cx, y), Offset(cx + rw + 14 * k, y + rh - 12 * k), Offset(cx + rw, y + rh), Offset(cx, y + rh)], look);
          c.drawLine(Offset(cx, y), Offset(cx, y + rh), crease);
          final bw = rw * 0.62;
          _two(c, [Offset(cx - bw, y + rh), Offset(cx, y + rh), Offset(cx, y + rh + body), Offset(cx - bw, y + rh + body)],
              [Offset(cx, y + rh), Offset(cx + bw, y + rh), Offset(cx + bw, y + rh + body), Offset(cx, y + rh + body)], look);
          y += rh + body;
        }
        final b = Rect.fromLTRB(cx - 160 * k, y, cx + 160 * k, h);
        _two(c, [b.topLeft, Offset(b.center.dx, b.top), Offset(b.center.dx, b.bottom), b.bottomLeft], [Offset(b.center.dx, b.top), b.topRight, b.bottomRight, Offset(b.center.dx, b.bottom)], look);
      }
    case 'ship':
      // Sails and a mast: big folded sails on a mast and a yard, far away.
      for (final (mx, k) in [(w * 0.35, 1.0), (w * 0.8, 0.65)]) {
        final top = h * 0.12 + (1 - k) * h * 0.25, bottom = h * 0.85;
        c.drawRect(Rect.fromLTRB(mx - 6 * k, top, mx + 6 * k, h), newPaint()..color = look.far2);
        for (final (y0, y1, sw) in [(top + 30 * k, top + 230 * k, 190 * k), (top + 250 * k, bottom, 240 * k)]) {
          _two(c, [Offset(mx - sw, y0), Offset(mx, y0), Offset(mx, y1), Offset(mx - sw * 0.9, y1)],
              [Offset(mx, y0), Offset(mx + sw, y0 + 10 * k), Offset(mx + sw * 0.85, y1 - 6 * k), Offset(mx, y1)], look);
          c.drawLine(Offset(mx, y0), Offset(mx, y1), crease);
        }
        c.drawLine(Offset(mx, top), Offset(mx + 280 * k, h), crease);
        c.drawLine(Offset(mx, top), Offset(mx - 280 * k, h), crease);
      }
    case 'volcano':
      // A volcano cone with a faint glow over its crater, and a smaller one behind.
      for (final (cx, cw, top) in [(w * 0.8, w * 0.28, h * 0.42), (w * 0.38, w * 0.42, h * 0.2)]) {
        final crater = cw * 0.18;
        _two(c, [Offset(cx - cw, h), Offset(cx - crater, top), Offset(cx, top + 8), Offset(cx + crater * 0.2, h)],
            [Offset(cx, top + 8), Offset(cx + crater, top), Offset(cx + cw, h), Offset(cx + crater * 0.2, h)], look);
        c.drawLine(Offset(cx, top + 8), Offset(cx + crater * 0.2, h), crease);
      }
      final glowAt = Offset(w * 0.38, h * 0.2);
      c.drawCircle(
          glowAt,
          w * 0.16,
          newPaint()
            ..shader = Gradient.radial(glowAt, w * 0.16, [const Color(0x40FF7A1A), const Color(0x00FF7A1A)]));
    default:
      // The Desk: folded paper mountains, a giant pencil and a book far away.
      for (final (a, peakX, peakY, b) in [(-0.05, 0.2, 0.42, 0.48), (0.32, 0.62, 0.3, 0.95), (0.7, 0.92, 0.5, 1.12)]) {
        final peak = Offset(w * peakX, h * peakY);
        _two(c, [Offset(w * a, h), peak, Offset(peak.dx + (w * b - peak.dx) * 0.3, h)], [peak, Offset(w * b, h), Offset(peak.dx + (w * b - peak.dx) * 0.3, h)], look);
        c.drawLine(peak, Offset(peak.dx + (w * b - peak.dx) * 0.3, h), crease);
      }
      // The pencil, lying slanted across the far sky.
      c.save();
      c.translate(w * 0.72, h * 0.2);
      c.rotate(-0.32);
      _two(c, const [Offset(-260, -16), Offset(200, -16), Offset(200, 0), Offset(-260, 0)], const [Offset(-260, 0), Offset(200, 0), Offset(200, 16), Offset(-260, 16)], look);
      _two(c, const [Offset(200, -16), Offset(262, 0), Offset(200, 0)], const [Offset(200, 0), Offset(262, 0), Offset(200, 16)], look);
      c.restore();
      // A closed book, standing far off on the left.
      final book = Rect.fromLTWH(w * 0.08, h * 0.12, 120, 170);
      _two(c, [book.topLeft, book.topRight, book.bottomRight, book.bottomLeft], [book.topRight, book.topRight + const Offset(22, -14), book.bottomRight + const Offset(22, -14), book.bottomRight], look);
  }
}

// --- 2. The play layer ---

/// The play layer's pictures: the floor, and the ledges and folding screens, made once per arena (and screen) and
/// replayed after that.
abstract final class FoldedPlay {
  static final Map<Object, Picture> _made = {};

  /// How many times a play picture has been recorded (the tests check it is only when the arena changes).
  static int rebuilds = 0;

  static Picture _picture(Object key, void Function(Canvas) paint) => _made.putIfAbsent(key, () {
        rebuilds++;
        final r = PictureRecorder();
        paint(Canvas(r));
        return r.endRecording();
      });

  /// The floor: a light top strip, a mid front, a dark underside band, a few creases; not over the sea stretches.
  static void drawFloor(Canvas canvas, ArenaLayout layout, ArenaLook look, double width, double floorY, double bottom) {
    canvas.drawPicture(_picture(('floor', layout, look.edge, floorY, bottom, width), (c) {
      var x = 0.0;
      final stretches = [...layout.sea]..sort((a, b) => a.left.compareTo(b.left));
      for (final s in [...stretches, null]) {
        final right = s?.left ?? width;
        if (right > x) _floorPiece(c, Rect.fromLTRB(x, floorY, right, bottom), look);
        x = max(x, s?.right ?? width);
      }
    }));
  }

  /// The ledges and the folding screens (not the floor blocks, trees or moving platforms: those draw themselves).
  static void drawPieces(Canvas canvas, ArenaLayout layout, ArenaLook look, double floorY, {required double topThickness, required double faceHeight}) {
    canvas.drawPicture(_picture(('pieces', layout, look.edge, floorY), (c) {
      final trees = layout.treeLedges;
      for (final l in layout.ledges) {
        if (l is SolidLedge || trees.contains(l)) continue;
        block(c, Rect.fromLTWH(l.left, l.top(floorY), l.width, topThickness + faceHeight), look);
      }
      for (final b in layout.barriers) {
        _screen(c, b.rect(floorY), look);
      }
    }));
  }

  /// Forget every cached picture (the tests).
  static void clear() => _made.clear();
}

/// A block (`block()` in the reference): a light top strip with bevelled ends (where you stand), a mid front, a dark
/// underside strip, and a crease under the top.
void block(Canvas c, Rect r, ArenaLook look) {
  const top = 6.0;
  final under = min(6.0, r.height * 0.3);
  c.drawRect(r, newPaint()..color = look.mid);
  c.drawPath(
      Path()..addPolygon([r.topLeft, r.topRight, Offset(r.right - 4, r.top + top), Offset(r.left + 4, r.top + top)], true),
      newPaint()..color = look.edge);
  c.drawRect(Rect.fromLTRB(r.left, r.bottom - under, r.right, r.bottom), newPaint()..color = look.dark);
  c.drawLine(Offset(r.left + 4, r.top + top), Offset(r.right - 4, r.top + top), _creasePaint());
}

Paint _creasePaint() => newPaint()
  ..color = paperInk.withValues(alpha: 0.35)
  ..strokeWidth = 1;

void _floorPiece(Canvas c, Rect r, ArenaLook look) {
  const top = 9.0, mid = 46.0;
  c.drawRect(r, newPaint()..color = look.dark);
  c.drawRect(Rect.fromLTRB(r.left, r.top, r.right, min(r.bottom, r.top + mid)), newPaint()..color = look.mid);
  c.drawRect(Rect.fromLTRB(r.left, r.top, r.right, r.top + top), newPaint()..color = look.edge);
  final crease = _creasePaint();
  c.drawLine(Offset(r.left, r.top + top), Offset(r.right, r.top + top), crease);
  // A few folds down the front, slanted like creased card.
  for (var x = r.left + 90; x < r.right - 20; x += 230) {
    c.drawLine(Offset(x, r.top + top), Offset(x - 14, r.top + mid), crease);
  }
}

/// A folding screen: panels with alternate light and mid faces, a light top strip on each, a dark strip at the bottom.
void _screen(Canvas c, Rect r, ArenaLook look) {
  const n = 4, zig = 6.0;
  final w = r.width / n;
  final crease = _creasePaint();
  for (var i = 0; i < n; i++) {
    final x0 = r.left + i * w, x1 = x0 + w;
    final y0 = r.top + (i.isEven ? 0 : zig), y1 = r.top + (i.isEven ? zig : 0);
    c.drawPath(Path()..addPolygon([Offset(x0, y0), Offset(x1, y1), Offset(x1, r.bottom), Offset(x0, r.bottom)], true),
        newPaint()..color = i.isEven ? look.mid : Color.lerp(look.mid, look.dark, 0.35)!);
    c.drawPath(Path()..addPolygon([Offset(x0, y0), Offset(x1, y1), Offset(x1, y1 + 5), Offset(x0, y0 + 5)], true), newPaint()..color = look.light);
    if (i > 0) c.drawLine(Offset(x0, y0), Offset(x0, r.bottom), crease);
  }
  c.drawRect(Rect.fromLTRB(r.left, r.bottom - 6, r.right, r.bottom), newPaint()..color = look.dark);
}
