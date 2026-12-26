import 'dart:math';
import 'dart:ui';

// The menus' background: a quiet night scene made of classic origami. A paper moon and stars, low folded hills and a
// lake with a paper boat; cranes and a paper plane fly over. Drawing only, from one clock ([time]): nothing is stored, so it can't drift or
// leak. Colours are dimmed towards the night so the text and the fighters stay the brightest things on screen.
abstract final class OrigamiBackdrop {
  static const Color night = Color(0xFF0C1420);
  static const double waterY = 492; // the lake's far edge
  static const double bankY = 664; // the near bank's top, on every menu but the main one (that one has its stage)
  static const double stillAt = 21; // the moment shown when nothing may move (SCREEN SHAKE OFF)

  // --- Drawing ---
  static final Paint _fill = Paint();
  static final Path _path = Path();

  static void _poly(Canvas c, List<Offset> p, Color colour) {
    _path
      ..reset()
      ..addPolygon(p, true);
    c.drawPath(_path, _fill..color = colour);
  }

  /// [c] mixed [k] of the way into the night.
  static Color _dim(int c, double k) => Color.lerp(Color(0xFF000000 | c), night, k)!;

  // Three tones a sheet: light, middle, dark.
  static final _cream = [_dim(0xFBF4E4, .16), _dim(0xDCCFAE, .22), _dim(0xA8986F, .3)];
  static final _creamFar = [_dim(0xFBF4E4, .58), _dim(0xDCCFAE, .62), _dim(0xA8986F, .68)];
  static final _yellow = [_dim(0xFFEBA6, .2), _dim(0xEBC558, .26), _dim(0xAE8A30, .34)];
  static final _sail = [_dim(0xFFF7E6, .3), _dim(0xDDCFB4, .36), _dim(0x9C8E74, .4)];

  /// The whole scene. [bank]: the near bank too (the main menu has its stage there instead).
  static void draw(Canvas c, double time, {bool calm = false, bool bank = true}) {
    final t = calm ? stillAt : time;
    _sky(c, t);
    _lake(c, t);
    for (var i = 0; i < 3; i++) {
      // A far flock, small and dim, in a slanted line.
      final u = _across(t, 74, .15);
      _at(c, Offset(u + 0 - i * 74, 236 + i * 26 + sin(t * .7 + i) * 6), .34, () => _crane(c, t * 5.2 + i * 1.3, _creamFar));
    }
    // The big crane, crossing the open sky on the right.
    final x = _across(t, 38, .52);
    _at(c, Offset(x, 150 + sin(t * .55) * 26), 1.12, () => _crane(c, t * 3.6, _cream), turn: -.05 + cos(t * .55) * .06);
    _plane(c, t);
    if (!bank) return;
    _poly(c, const [Offset(0, bankY + 10), Offset(330, bankY), Offset(760, bankY + 12), Offset(1280, bankY - 4), Offset(1280, 720), Offset(0, 720)], const Color(0xFF0F1B28));
    _poly(c, const [Offset(0, bankY + 10), Offset(330, bankY), Offset(420, 720), Offset(0, 720)], const Color(0xFF122230));
  }

  static void _at(Canvas c, Offset at, double scale, void Function() draw, {double turn = 0}) {
    c.save();
    c.translate(at.dx, at.dy);
    if (turn != 0) c.rotate(turn);
    c.scale(scale, scale);
    draw();
    c.restore();
  }

  /// Across the whole view and round again, once every [seconds], starting [from] (0..1) of the way.
  static double _across(double t, double seconds, double from) => -140 + ((t / seconds + from) % 1) * 1660;

  static void _sky(Canvas c, double t) {
    c.drawRect(const Rect.fromLTWH(0, 0, 1280, 720), _fill..color = night);
    // Paper stars, twinkling.
    for (final (i, (x, y)) in const [(40.0, 60.0), (560.0, 48.0), (650.0, 190.0), (770.0, 70.0), (900.0, 215.0), (985.0, 52.0), (1215.0, 240.0), (1245.0, 60.0), (30.0, 330.0), (545.0, 330.0)].indexed) {
      final r = 5.0 + i % 3 * 2 + sin(t * 1.3 + i * 1.9) * 1.6, a = .3 + .16 * sin(t * 1.3 + i * 1.9);
      final colour = const Color(0xFFF3E9D2).withValues(alpha: a);
      _poly(c, [Offset(x, y - r), Offset(x + r * .28, y), Offset(x, y + r), Offset(x - r * .28, y)], colour);
      _poly(c, [Offset(x - r, y), Offset(x, y - r * .28), Offset(x + r, y), Offset(x, y + r * .28)], colour);
    }
    // The moon: an octagon folded down the middle.
    const m = Offset(1120, 128);
    Offset p(int i) => m + Offset(cos((i + .5) * pi / 4), sin((i + .5) * pi / 4)) * 62;
    _poly(c, [for (var i = 0; i < 8; i++) p(i)], _dim(0xE9DDB8, .48));
    _poly(c, [p(6), p(7), p(0), p(1), m + const Offset(12, 0)], _dim(0xE9DDB8, .62));
    _poly(c, [p(4), p(5), m], _dim(0xFFF6DC, .42));
    // Low folded hills behind the lake.
    void hill(double x, double top, double l, double r, Color a, Color b) {
      _poly(c, [Offset(x - l, waterY + 2), Offset(x, top), Offset(x + r * .3, waterY + 2)], a);
      _poly(c, [Offset(x, top), Offset(x + r, waterY + 2), Offset(x + r * .3, waterY + 2)], b);
    }

    hill(1080, 360, 330, 340, const Color(0xFF101C2A), const Color(0xFF132136));
    hill(60, 370, 260, 380, const Color(0xFF101C2A), const Color(0xFF132136));
    hill(700, 410, 330, 300, const Color(0xFF122030), const Color(0xFF16263E));
    hill(330, 430, 260, 240, const Color(0xFF122030), const Color(0xFF16263E));
  }

  static void _lake(Canvas c, double t) {
    c.drawRect(const Rect.fromLTRB(0, waterY, 1280, 720), _fill..color = const Color(0xFF132A40));
    // Folded ripples, sliding slowly.
    for (var i = 0; i < 16; i++) {
      final row = i % 4, y = waterY + 14 + row * 24.0 + row * row * 5, w = 34.0 + row * 14;
      final x = (i * 337.0 + t * (5 + row * 3)) % 1400 - 60;
      _poly(c, [Offset(x - w, y), Offset(x, y - 2.5), Offset(x + w, y), Offset(x, y + 2.5)], const Color(0xFF214360));
    }
    // The boat, rocking, with its broken reflection.
    final bx = _across(t, 80, .46), by = waterY + 30 + sin(t * 1.4) * 2.5;
    _poly(c, [Offset(bx - 50, by + 22), Offset(bx + 50, by + 22), Offset(bx + 30, by + 34), Offset(bx - 34, by + 34)], const Color(0x30DCE8F0));
    _at(c, Offset(bx, by), .95, () {
      _poly(c, const [Offset(-34, 0), Offset(0, -54), Offset(0, 4)], _sail[0]);
      _poly(c, const [Offset(34, 0), Offset(0, -54), Offset(0, 4)], _sail[2]);
      _poly(c, const [Offset(-80, -20), Offset(-30, 0), Offset(0, 0), Offset(0, 26), Offset(-46, 26)], _sail[1]);
      _poly(c, const [Offset(80, -20), Offset(30, 0), Offset(0, 0), Offset(0, 26), Offset(46, 26)], _sail[2]);
      _poly(c, const [Offset(-46, 26), Offset(0, 0), Offset(46, 26)], _sail[0]);
    }, turn: sin(t * 1.1) * .05);
  }

  /// A paper crane flying right, its wings at [flap] (radians); the body dips as they push down.
  static void _crane(Canvas c, double flap, List<Color> p) {
    final f = .28 + sin(flap) * .78, dip = cos(flap) * 3;
    c.save();
    c.translate(0, dip);
    // The far wing.
    _poly(c, [const Offset(-4, 0), const Offset(34, -2), Offset(26, -84 * f - 6)], p[2]);
    // The tail, the neck and the bent head.
    _poly(c, const [Offset(-10, 4), Offset(-78, -36), Offset(2, -8)], p[1]);
    _poly(c, const [Offset(-10, 4), Offset(-78, -36), Offset(2, 14)], p[2]);
    _poly(c, const [Offset(8, -8), Offset(66, -48), Offset(18, 6)], p[0]);
    _poly(c, const [Offset(18, 6), Offset(66, -48), Offset(10, 14)], p[1]);
    _poly(c, const [Offset(66, -48), Offset(92, -34), Offset(59, -39)], p[2]);
    // The body.
    _poly(c, const [Offset(-14, 2), Offset(6, -10), Offset(6, 24)], p[1]);
    _poly(c, const [Offset(22, 2), Offset(6, -10), Offset(6, 24)], p[2]);
    // The near wing: two facets along its fold.
    final tip = Offset(-20, -92 * f);
    _poly(c, [const Offset(-28, 1), const Offset(0, 6), tip], p[0]);
    _poly(c, [const Offset(0, 6), const Offset(22, 2), tip], p[1]);
    c.restore();
  }

  /// The paper plane: glides across and, once on the way, flies a loop.
  static void _plane(Canvas c, double t) {
    final u = (t / 26 + .3) % 1;
    const l0 = .52, l1 = .62; // the loop's part of the way
    final along = u < l0 ? u : (u < l1 ? l0 : u - (l1 - l0));
    var at = Offset(-80 + along / (1 - (l1 - l0)) * 1460, 300 - along * 60 + sin(t * .9) * 10);
    var turn = -.05 + cos(t * .9) * .06;
    if (u >= l0 && u < l1) {
      final a = (u - l0) / (l1 - l0) * 2 * pi;
      at += Offset(sin(a) * 46, (cos(a) - 1) * 46);
      turn -= a;
    }
    _at(c, at, 1, () {
      _poly(c, const [Offset(-26, -11), Offset(32, 0), Offset(-16, 2)], _yellow[0]);
      _poly(c, const [Offset(-16, 2), Offset(32, 0), Offset(-14, 13)], _yellow[2]);
      _poly(c, const [Offset(-16, 2), Offset(32, 0), Offset(-24, 7)], _yellow[1]);
    }, turn: turn);
  }
}
