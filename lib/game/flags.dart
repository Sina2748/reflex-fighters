import 'dart:math';
import 'dart:ui';

import 'arenas.dart';

// The country flags (drawing only): each country theme's flag as a small folded-paper flag, flat colour panels with
// one diagonal crease and a slight wave, in its real colours muted a little to sit with the paper look. Complex
// emblems are cut down to their main shapes (rectangles, stripes, circles, stars), with no small details or text.
// Each is drawn once into a Picture ([pictureFor]) and only ever drawn from there: no Paints per frame. Shown small,
// next to the arena's name in a few UI spots only (never in the world), so it can't be taken for a danger sign or a
// fighter.

abstract final class Flags {
  /// The flag's own size (its Picture is drawn in this box; [draw] scales it).
  static const double width = 60, height = 40;

  /// How much each colour is moved towards the paper cream (0: the real colour).
  static const double mute = 0.16;
  static const Color _paper = Color(0xFFE9DDBE);

  /// The country themes with a flag.
  static const Set<String> countries = {
    'japan', 'egypt', 'brazil', 'uk', 'romania', 'china', 'india', 'france', 'italy', 'us', //
    'australia', 'greece', 'mexico', 'peru', 'russia', 'turkey', 'germany', 'spain', 'netherlands', 'jordan',
    'cambodia', 'thailand', 'korea', 'iran', 'canada', 'chile', 'portugal', 'norway', 'morocco', 'southafrica',
  };

  /// Does theme [themeId] have a flag (a country)?
  static bool has(String themeId) => countries.contains(themeId);

  /// The flag to show for arena [a]: its country theme's, or null (a retired arena, or a theme with no country).
  static String? themeFor(Arena? a) => a == null || Arenas.retired.contains(a.id) || !has(a.themeId) ? null : a.themeId;

  static final Map<String, Picture> _pictures = {};

  /// How many flag Pictures have been made (each once; the tests).
  static int made = 0;

  /// Theme [themeId]'s flag, made the first time it is asked for (null: no flag).
  static Picture? pictureFor(String themeId) {
    if (!has(themeId)) return null;
    return _pictures[themeId] ??= _make(themeId);
  }

  /// Draw theme [themeId]'s flag [h] tall with its top left at [at] (nothing for a theme with no flag).
  static void draw(Canvas canvas, String themeId, Offset at, double h) {
    final p = pictureFor(themeId);
    if (p == null) return;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(h / height);
    canvas.drawPicture(p);
    canvas.restore();
  }

  /// How wide a flag [h] tall is.
  static double widthFor(double h) => h * width / height;

  static Picture _make(String id) {
    made++;
    final r = PictureRecorder();
    final c = Canvas(r);
    const w = width, h = height, wave = 1.6;
    // The paper's slight wave: the top and bottom edges ripple, the flag clipped to that shape.
    final shape = Path()
      ..moveTo(0, 0)
      ..cubicTo(w * 0.33, -wave, w * 0.66, wave, w, 0)
      ..lineTo(w, h)
      ..cubicTo(w * 0.66, h + wave, w * 0.33, h - wave, 0, h)
      ..close();
    c.drawPath(shape.shift(const Offset(1.5, 2)), Paint()..color = const Color(0x55000000)); // a soft shadow under it
    c.save();
    c.clipPath(shape);
    _panels(_Painter(c), id);
    // One diagonal crease: the half above it a touch lighter, the half below a touch darker, a pale fold line.
    c.drawPath(Path()..addPolygon(const [Offset(w * 0.62, -2), Offset(w + 2, -2), Offset(w + 2, h * 0.45)], true)..addPolygon(const [Offset(-2, -2), Offset(w * 0.62, -2), Offset(w * 0.22, h + 2), Offset(-2, h + 2)], true),
        Paint()..color = const Color(0x14FFFFFF));
    c.drawPath(Path()..addPolygon(const [Offset(w * 0.62, -2), Offset(w + 2, h * 0.45), Offset(w + 2, h + 2), Offset(w * 0.22, h + 2)], true), Paint()..color = const Color(0x1C000000));
    c.drawLine(const Offset(w * 0.62, 0), const Offset(w * 0.22, h), Paint()
      ..color = const Color(0x33FFFFFF)
      ..strokeWidth = 0.8);
    c.restore();
    return r.endRecording();
  }

  /// [c] moved [mute] of the way to the paper cream.
  static Color muted(Color c) => Color.lerp(c, _paper, mute)!;

  static void _panels(_Painter p, String id) {
    const w = width, h = height;
    switch (id) {
      case 'japan':
        p.rect(0, 0, w, h, 0xFFFFFFFF);
        p.circle(w / 2, h / 2, h * 0.3, 0xFFBC002D);
      case 'egypt':
        p.hStripes([0xFFCE1126, 0xFFFFFFFF, 0xFF000000]);
        p.rect(w / 2 - 3.5, h / 2 - 4, 7, 8, 0xFFC09300); // the eagle: a small gold block
      case 'brazil':
        p.rect(0, 0, w, h, 0xFF009C3B);
        p.poly([Offset(w / 2, 4), Offset(w - 5, h / 2), Offset(w / 2, h - 4), Offset(5, h / 2)], 0xFFFFDF00);
        p.circle(w / 2, h / 2, h * 0.22, 0xFF002776);
        p.rect(w / 2 - h * 0.22, h / 2 - 1, h * 0.44, 2, 0xFFFFFFFF); // the motto band as a plain white strip
      case 'uk':
        p.rect(0, 0, w, h, 0xFF012169);
        p.line(0, 0, w, h, 8, 0xFFFFFFFF);
        p.line(w, 0, 0, h, 8, 0xFFFFFFFF);
        p.line(0, 0, w, h, 2.6, 0xFFC8102E);
        p.line(w, 0, 0, h, 2.6, 0xFFC8102E);
        p.rect(w / 2 - 6, 0, 12, h, 0xFFFFFFFF);
        p.rect(0, h / 2 - 6, w, 12, 0xFFFFFFFF);
        p.rect(w / 2 - 3.5, 0, 7, h, 0xFFC8102E);
        p.rect(0, h / 2 - 3.5, w, 7, 0xFFC8102E);
      case 'romania':
        p.vStripes([0xFF002B7F, 0xFFFCD116, 0xFFCE1126]);
      case 'china':
        p.rect(0, 0, w, h, 0xFFEE1C25);
        p.star(10, 10, 6, 0xFFFFFF00);
        for (final (x, y) in const [(20.0, 4.0), (24.0, 8.0), (24.0, 14.0), (20.0, 18.0)]) {
          p.star(x, y, 2, 0xFFFFFF00);
        }
      case 'india':
        p.hStripes([0xFFFF9933, 0xFFFFFFFF, 0xFF138808]);
        p.ring(w / 2, h / 2, 5, 1.4, 0xFF000080); // the wheel: a plain ring
      case 'france':
        p.vStripes([0xFF0055A4, 0xFFFFFFFF, 0xFFEF4135]);
      case 'italy':
        p.vStripes([0xFF009246, 0xFFFFFFFF, 0xFFCE2B37]);
      case 'us':
        p.hStripes([for (var i = 0; i < 7; i++) i.isEven ? 0xFFB22234 : 0xFFFFFFFF]); // 7 stripes for 13
        p.rect(0, 0, w * 0.42, h * 4 / 7, 0xFF3C3B6E);
        for (var row = 0; row < 3; row++) {
          for (var col = 0; col < 4; col++) {
            p.star(4 + col * 6.0, 4 + row * 7.0, 1.6, 0xFFFFFFFF); // a few stars for 50
          }
        }
      case 'australia':
        p.rect(0, 0, w, h, 0xFF00008B);
        _unionCanton(p, w / 2, h / 2);
        p.star(w * 0.25, h * 0.75, 4.2, 0xFFFFFFFF); // the Commonwealth Star
        for (final (x, y, s) in const [(45.0, 9.0, 2.4), (39.0, 20.0, 2.4), (51.0, 18.0, 2.4), (45.0, 33.0, 2.6)]) {
          p.star(x, y, s, 0xFFFFFFFF); // the Southern Cross (the small fifth star left out)
        }
      case 'greece':
        p.hStripes([for (var i = 0; i < 9; i++) i.isEven ? 0xFF0D5EAF : 0xFFFFFFFF]);
        p.rect(0, 0, h * 5 / 9, h * 5 / 9, 0xFF0D5EAF);
        p.rect(h * 2 / 9, 0, h / 9, h * 5 / 9, 0xFFFFFFFF);
        p.rect(0, h * 2 / 9, h * 5 / 9, h / 9, 0xFFFFFFFF);
      case 'mexico':
        p.vStripes([0xFF006847, 0xFFFFFFFF, 0xFFCE1126]);
        p.circle(w / 2, h / 2, 5.5, 0xFF8C6A2B); // the eagle on the cactus: a plain brown disc
      case 'peru':
        p.vStripes([0xFFD91023, 0xFFFFFFFF, 0xFFD91023]); // (the civil flag: no arms)
      case 'russia':
        p.hStripes([0xFFFFFFFF, 0xFF0039A6, 0xFFD52B1E]);
      case 'turkey':
        p.rect(0, 0, w, h, 0xFFE30A17);
        p.circle(w * 0.36, h / 2, h * 0.25, 0xFFFFFFFF);
        p.circle(w * 0.4, h / 2, h * 0.2, 0xFFE30A17); // the crescent: a red disc over a white one
        p.star(w * 0.55, h / 2, h * 0.11, 0xFFFFFFFF);
      case 'germany':
        p.hStripes([0xFF000000, 0xFFDD0000, 0xFFFFCE00]);
      case 'spain':
        p.rect(0, 0, w, h, 0xFFAA151B);
        p.rect(0, h / 4, w, h / 2, 0xFFF1BF00);
        p.rect(w * 0.27, h / 2 - 4, 6, 8, 0xFFAA151B); // the arms: a small red block
      case 'netherlands':
        p.hStripes([0xFFAE1C28, 0xFFFFFFFF, 0xFF21468B]);
      case 'jordan':
        p.hStripes([0xFF000000, 0xFFFFFFFF, 0xFF007A3D]);
        p.poly([const Offset(0, 0), Offset(w * 0.5, h / 2), const Offset(0, h)], 0xFFCE1126);
        p.star(w * 0.16, h / 2, 3.2, 0xFFFFFFFF, points: 7);
      case 'cambodia':
        p.rect(0, 0, w, h, 0xFF032EA1);
        p.rect(0, h / 4, w, h / 2, 0xFFE00025);
        // Angkor Wat in white: a base and three towers, the middle one tallest.
        p.rect(w / 2 - 12, h / 2 + 3, 24, 4, 0xFFFFFFFF);
        p.rect(w / 2 - 10, h / 2 - 4, 4, 7, 0xFFFFFFFF);
        p.rect(w / 2 - 2.5, h / 2 - 7, 5, 10, 0xFFFFFFFF);
        p.rect(w / 2 + 6, h / 2 - 4, 4, 7, 0xFFFFFFFF);
      case 'thailand':
        p.hStripes([0xFFA51931, 0xFFF4F5F8, 0xFF2D2A4A, 0xFF2D2A4A, 0xFFF4F5F8, 0xFFA51931]);
      case 'korea':
        p.rect(0, 0, w, h, 0xFFFFFFFF);
        // The taegeuk: red over blue (a plain split disc with its two small half discs), the four trigrams as bars.
        p.half(w / 2, h / 2, 9, top: true, 0xFFCD2E3A);
        p.half(w / 2, h / 2, 9, top: false, 0xFF0047A0);
        p.circle(w / 2 - 4.5, h / 2, 4.5, 0xFFCD2E3A);
        p.circle(w / 2 + 4.5, h / 2, 4.5, 0xFF0047A0);
        for (final (x, y, a) in const [(13.0, 9.0, -33.7), (47.0, 9.0, 33.7), (13.0, 31.0, 33.7), (47.0, 31.0, -33.7)]) {
          for (var i = -1; i <= 1; i++) {
            p.bar(x, y, a, i * 2.6, 8, 1.6, 0xFF000000);
          }
        }
      case 'iran':
        p.hStripes([0xFF239F40, 0xFFFFFFFF, 0xFFDA0000]);
        p.circle(w / 2, h / 2, 4, 0xFFDA0000); // the emblem: a plain red disc (no script bands)
      case 'canada':
        p.rect(0, 0, w, h, 0xFFFFFFFF);
        p.rect(0, 0, w / 4, h, 0xFFFF0000);
        p.rect(w * 3 / 4, 0, w / 4, h, 0xFFFF0000);
        p.star(w / 2, h / 2 - 1, 9, 0xFFFF0000, points: 7, inner: 0.55); // the maple leaf as a wide many-pointed star...
        p.rect(w / 2 - 0.8, h / 2 + 4, 1.6, 8, 0xFFFF0000); // ...on its stem
      case 'chile':
        p.rect(0, 0, w, h / 2, 0xFFFFFFFF);
        p.rect(0, h / 2, w, h / 2, 0xFFD52B1E);
        p.rect(0, 0, h / 2, h / 2, 0xFF0039A6);
        p.star(h / 4, h / 4, 4.5, 0xFFFFFFFF);
      case 'portugal':
        p.rect(0, 0, w * 0.4, h, 0xFF006600);
        p.rect(w * 0.4, 0, w * 0.6, h, 0xFFFF0000);
        p.circle(w * 0.4, h / 2, 9, 0xFFFFCC00); // the armillary sphere: a gold disc...
        p.rect(w * 0.4 - 4, h / 2 - 5, 8, 10, 0xFFFFFFFF); // ...the shield, white with a red centre
        p.rect(w * 0.4 - 2.5, h / 2 - 3.5, 5, 7, 0xFFFF0000);
      case 'norway':
        p.rect(0, 0, w, h, 0xFFBA0C2F);
        p.rect(w * 6 / 22 * 1.0, 0, 10, h, 0xFFFFFFFF);
        p.rect(0, h / 2 - 5, w, 10, 0xFFFFFFFF);
        p.rect(w * 6 / 22 + 2.5, 0, 5, h, 0xFF00205B);
        p.rect(0, h / 2 - 2.5, w, 5, 0xFF00205B);
      case 'morocco':
        p.rect(0, 0, w, h, 0xFFC1272D);
        p.starOutline(w / 2, h / 2, 10, 1.8, 0xFF006233); // the green pentagram
      case 'southafrica':
        p.rect(0, 0, w, h / 2, 0xFFE03C31);
        p.rect(0, h / 2, w, h / 2, 0xFF001489);
        // The Y: a white band, the green inside it, then the gold-edged black triangle at the hoist.
        final y = [const Offset(0, 0), Offset(w * 0.36, h / 2), const Offset(0, h)];
        p.polyline([...y], 14, 0xFFFFFFFF);
        p.rect(w * 0.36, h / 2 - 7, w, 14, 0xFFFFFFFF);
        p.polyline([...y], 8, 0xFF007749);
        p.rect(w * 0.36, h / 2 - 4, w, 8, 0xFF007749);
        p.poly([const Offset(0, 4), Offset(w * 0.27, h / 2), const Offset(0, h - 4)], 0xFFFFB612);
        p.poly([const Offset(0, 8), Offset(w * 0.2, h / 2), const Offset(0, h - 8)], 0xFF000000);
    }
  }

  /// The Union Jack, small, in the top-left [cw] x [ch] (Australia's canton).
  static void _unionCanton(_Painter p, double cw, double ch) {
    p.line(0, 0, cw, ch, 4.4, 0xFFFFFFFF);
    p.line(cw, 0, 0, ch, 4.4, 0xFFFFFFFF);
    p.line(0, 0, cw, ch, 1.4, 0xFFC8102E);
    p.line(cw, 0, 0, ch, 1.4, 0xFFC8102E);
    p.rect(cw / 2 - 3.2, 0, 6.4, ch, 0xFFFFFFFF);
    p.rect(0, ch / 2 - 3.2, cw, 6.4, 0xFFFFFFFF);
    p.rect(cw / 2 - 1.9, 0, 3.8, ch, 0xFFC8102E);
    p.rect(0, ch / 2 - 1.9, cw, 3.8, 0xFFC8102E);
  }
}

/// Flat shapes in muted colours (only while a flag's Picture is made).
class _Painter {
  _Painter(this.c);
  final Canvas c;

  Paint _p(int argb) => Paint()..color = Flags.muted(Color(argb));

  void rect(double x, double y, double w, double h, int argb) => c.drawRect(Rect.fromLTWH(x, y, w, h), _p(argb));

  void circle(double x, double y, double r, int argb) => c.drawCircle(Offset(x, y), r, _p(argb));

  void ring(double x, double y, double r, double stroke, int argb) => c.drawCircle(
      Offset(x, y),
      r,
      _p(argb)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke);

  void half(double x, double y, double r, int argb, {required bool top}) =>
      c.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), top ? pi : 0, pi, true, _p(argb));

  void poly(List<Offset> points, int argb) => c.drawPath(Path()..addPolygon(points, true), _p(argb));

  void polyline(List<Offset> points, double stroke, int argb) => c.drawPath(
      Path()..addPolygon(points, false),
      _p(argb)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeJoin = StrokeJoin.miter);

  void line(double x0, double y0, double x1, double y1, double stroke, int argb) => c.drawLine(Offset(x0, y0), Offset(x1, y1), _p(argb)..strokeWidth = stroke);

  /// A bar [len] long, [thick] thick, centred [off] across from (x, y), turned [deg] degrees (Korea's trigrams).
  void bar(double x, double y, double deg, double off, double len, double thick, int argb) {
    c.save();
    c.translate(x, y);
    c.rotate(deg * pi / 180);
    c.drawRect(Rect.fromCenter(center: Offset(0, off), width: len, height: thick), _p(argb));
    c.restore();
  }

  Path _starPath(double x, double y, double r, int points, double inner) {
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final a = -pi / 2 + i * pi / points, rr = i.isEven ? r : r * inner;
      final pt = Offset(x + rr * cos(a), y + rr * sin(a));
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path..close();
  }

  void star(double x, double y, double r, int argb, {int points = 5, double inner = 0.4}) => c.drawPath(_starPath(x, y, r, points, inner), _p(argb));

  /// A five-pointed star drawn as its outline (Morocco's pentagram: the lines join point to point).
  void starOutline(double x, double y, double r, double stroke, int argb) {
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final a = -pi / 2 + (i * 2 % 5) * 2 * pi / 5;
      final pt = Offset(x + r * cos(a), y + r * sin(a));
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(
        path,
        _p(argb)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeJoin = StrokeJoin.miter);
  }

  void hStripes(List<int> colours) {
    final h = Flags.height / colours.length;
    for (var i = 0; i < colours.length; i++) {
      rect(0, i * h - 0.3, Flags.width, h + 0.6, colours[i]);
    }
  }

  void vStripes(List<int> colours) {
    final w = Flags.width / colours.length;
    for (var i = 0; i < colours.length; i++) {
      rect(i * w - 0.3, 0, w + 0.6, Flags.height, colours[i]);
    }
  }
}
