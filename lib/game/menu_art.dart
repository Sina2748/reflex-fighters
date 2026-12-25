import 'dart:math';
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextAlign, TextDirection;

import 'ui_text.dart';

// The menus' look (Task "new menus"): folded paper strips, cards, chips, the drifting paper mountains and planes,
// the logo, the gear, the podium and the crown, and every number for where things are (the drawing and the click
// areas both read [MenuLayout], so they never drift apart) and how they move (MenuTiming). Every Paint, Path, shader
// and text layout is made once and reused: [made] counts the ones made, so the tests can check none is made per frame.

/// How many Paints, shaders and text layouts the menu art has made so far (the tests: none per frame).
int menuArtMade = 0;

// --- Colours ---
abstract final class MenuColours {
  static const Color background = Color(0xFF0C1420);
  static const Color paperLight = Color(0xFF2B4664), paper = Color(0xFF20364F), paperFold = Color(0xFF16273A);
  static const Color creamLight = Color(0xFFFBF4E4), cream = Color(0xFFF3E9D2), creamFold = Color(0xFFCDBB92);
  static const Color ink = Color(0xFF2B2416);
  static const Color pointerLight = Color(0xFF64ADDD), pointerDark = Color(0xFF2F6F9B);
  static const Color grey = Color(0xFF9FB0BE);
  static const Color white = Color(0xFFFFFFFF);
  static const Color shadow = Color(0x54000000); // (black 33%)
  static const Color barOn = Color(0xFFA3D5F2), barOnChosen = Color(0xFF2F6F9B), barOff = Color(0xFF16273A), barOffChosen = Color(0xFFCDBB92);
  static const Color gold = Color(0xFFE8C96A), goldDark = Color(0xFFB8923A);
  static const Color veil = Color(0xB8050A10); // over a frozen fight (SETTINGS from pause: 72%)
}

// --- Where things are (the 1280 x 720 view) ---
abstract final class MenuLayout {
  static const double width = 1280, height = 720;

  // Title: the PRESS ANY KEY strip in the floor band.
  static const Rect titlePrompt = Rect.fromLTWH(535, 673, 210, 38);

  // Main menu: the logo, six strips, the stage and its help line.
  static const Offset titleLogo = Offset(640, 146); // the title's logo, centred here (clear of the demo's arena line in the corner)
  static const double titleLogoSize = 104;
  static const Offset menuLogo = Offset(86, 96);
  static const double menuLogoSize = 66;
  static Rect menuStrip(int i) => Rect.fromLTWH(80, 176 + i * 80.0, 410, 70);
  static const double stageFloorY = 566, stageLeft = 560;
  static const double stageFighterSize = 1.45; // the stage fighters for 1 PLAYER, 2 PLAYERS and PARTY 2-4
  static const Offset menuHelp = Offset(920, 636);

  // Settings: four rows, then RESET SETTINGS and BACK side by side, the help line.
  static Rect settingsRow(int i) => Rect.fromLTWH(230, 132 + i * 82.0, 820, 70);
  static const Rect settingsReset = Rect.fromLTWH(230, 460, 390, 70), settingsBack = Rect.fromLTWH(660, 460, 390, 70);
  static const double settingsLeftArrowX = 700, settingsRightArrowX = 1000, arrowHitWidth = 76;
  static const double settingsBarsX = 744, settingsValueX = 904;
  static const Offset settingsHelp = Offset(640, 592);

  // Pause: the card and its four strips.
  static const Rect pauseCard = Rect.fromLTWH(400, 110, 480, 500);
  static Rect pauseStrip(int i) => Rect.fromLTWH(451, 218 + i * 88.0, 378, 72);

  // Results: two strips side by side at the bottom.
  static Rect resultsStrip(int i) => Rect.fromLTWH(300 + i * 370.0, 604, 310, 74);

  // The BACK button (How to Play, High scores, Party, Initials).
  static const Rect back = Rect.fromLTWH(40, 636, 160, 58);

  // High scores: first place on a cream strip, 2 to 10 smaller.
  static Rect scoreRow(int i) => i == 0 ? const Rect.fromLTWH(360, 146, 560, 62) : Rect.fromLTWH(400, 218 + (i - 1) * 44.0, 480, 38);

  // Party: four cards and the START strip.
  static Rect partyCard(int i) => Rect.fromLTWH(55 + i * 300.0, 146, 270, 450);
  static const Rect partyStart = Rect.fromLTWH(540, 636, 200, 58);

  // Initials: three letter cards, their arrows, OK.
  static double initialX(int i) => 640 + (i - 1) * 170.0;
  static Rect initialCard(int i) => Rect.fromLTWH(initialX(i) - 60, 270, 120, 160);
  static const double initialUpY = 226, initialDownY = 474;
  static const Rect initialsOk = Rect.fromLTWH(545, 540, 190, 72);

  // How to Play: the page arrows on the sides.
  static const Rect howToLeft = Rect.fromLTWH(0, 303, 56, 120), howToRight = Rect.fromLTWH(1224, 303, 56, 120); // (beside the cards, at their middle)

  /// A button's touch area: its strip grown to at least [minTouch] high (filling the gaps between strips), and a
  /// little wider to the right, where the chosen strip slides to.
  static const double minTouch = 80;
  static Rect touch(Rect r, {double right = 22}) {
    final grow = max(0.0, (minTouch - r.height) / 2);
    return Rect.fromLTRB(r.left, r.top - grow, r.right + right, r.bottom + grow);
  }
}

// --- How things move (Part B) ---
abstract final class MenuTiming {
  static const double sweep = 0.25; // the paper fold across between screens (the new screen from half way)
  static const double sweepEdge = 90; // its cream front edge
  static const double unfold = 0.22, unfoldStagger = 0.035; // each strip opens from its left edge, one after another
  static const double labelAt = 0.6; // the label shows once a strip is this far open
  static const double slide = 0.1, slideBy = 22; // the chosen strip slides this far right
  static const double glint = 0.35; // a soft white glint runs once across a newly chosen strip
  static const double pressDown = 3; // a pressed strip, this much lower
  static const double logoLetter = 0.3, logoStagger = 0.03; // the logo folds open letter by letter
  static const double stageIn = 0.25, stageSlide = 40; // the stage's picture slides in from the right, fading in
  static const double bar = 0.08; // a settings level bar pops up or down
  static const double rowStagger = 0.03; // high score rows unfold one after another
  static const double joinUnfold = 0.25; // a joined fighter's silhouette unfolds into colour
  static const double pauseOpen = 0.22; // the pause card folds open from its middle
  static const double mountainDrift = 18; // the menus' paper mountains drift this far, slowly
  static const double planeAlpha = 0.35;
  static const double promptFloat = 2; // PRESS ANY KEY floats up and down this much
}

/// The menu text, laid out once per text, size, colour, weight and font ([display]: the graffiti one), and kept.
abstract final class MenuText {
  static final Map<(String, double, int, bool, bool), TextPainter> _laid = {};

  static TextPainter layout(String text, double size, Color colour, {bool bold = false, bool display = false}) {
    return _laid.putIfAbsent((text, size, colour.toARGB32(), bold, display), () {
      menuArtMade++;
      return TextPainter(
          text: TextSpan(text: text, style: UiText.style(size, colour, title: bold, fullSize: true, display: display)),
          textAlign: TextAlign.left,
          textDirection: TextDirection.ltr)
        ..layout();
    });
  }

  /// Draw [text] [size] high (on screen) with its [align] point at [at] (0 left, 0.5 centre, 1 right), vertically
  /// centred on [at]. Returns its width.
  static double draw(Canvas canvas, String text, Offset at, double size, Color colour, {double align = 0, bool bold = false, bool display = false}) {
    if (text.isEmpty) return 0;
    final tp = layout(text, size, colour, bold: bold, display: display);
    tp.paint(canvas, Offset(at.dx - tp.width * align, at.dy - tp.height / 2));
    return tp.width;
  }

  /// Every text laid out so far, and whether in the graffiti font (the tests).
  static Iterable<(String text, bool display)> get laidOut => _laid.keys.map((k) => (k.$1, k.$5));

  static double width(String text, double size, {bool bold = false, bool display = false}) =>
      layout(text, size, MenuColours.white, bold: bold, display: display).width;
}

Paint _paint(Color c) {
  menuArtMade++;
  return Paint()..color = c;
}

/// The menus' drawing helpers.
abstract final class MenuArt {
  static final Paint _fill = _paint(MenuColours.paper), _shadow = _paint(MenuColours.shadow), _flat = _paint(MenuColours.paper);
  static final Paint _glint = _paint(const Color(0x99FFFFFF)), _layer = _paint(MenuColours.white);
  static final Map<(double, double, bool), Paint> _gradients = {};
  static final Path _path = Path();

  /// A strip's gradient for its size (made once per size: in strip space, from its top left).
  static Paint _gradient(double w, double h, bool chosen) => _gradients.putIfAbsent((w, h, chosen), () {
        menuArtMade++;
        return Paint()
          ..shader = Gradient.linear(Offset.zero, Offset(w, h),
              chosen ? const [MenuColours.creamLight, MenuColours.cream] : const [MenuColours.paperLight, MenuColours.paper]);
      });

  static void _poly(Canvas canvas, List<Offset> pts, Paint paint) {
    _path
      ..reset()
      ..addPolygon(pts, true);
    canvas.drawPath(_path, paint);
  }

  /// The paper strip: its top right corner folded over ([fold] of its height), a hard shadow, one faint crease (the
  /// lower part a little darker). [chosen]: cream with ink text and the blue pointer in front of the label. [open]
  /// (0..1): unfolding from its left edge (a thin flap at the right end while it opens). [glint] (0..1): the white
  /// glint running across, or < 0 for none. The label (if any) is left-aligned 54 from the strip's left edge.
  static void strip(Canvas canvas, Rect r, {required bool chosen, double open = 1, String? label, double labelSize = 34, double glint = -1, bool center = false}) {
    if (open <= 0) return;
    final w = r.width * min(1.0, open), h = r.height, k = h * 0.34;
    canvas.save();
    canvas.translate(r.left, r.top);
    canvas.drawRect(Rect.fromLTWH(5, 6, w, h), _shadow);
    _poly(canvas, [Offset.zero, Offset(w - k, 0), Offset(w, k), Offset(w, h), Offset(0, h)], _gradient(r.width, h, chosen));
    _poly(canvas, [Offset(0, h * 0.62), Offset(w, h * 0.5), Offset(w, h), Offset(0, h)], _flat..color = chosen ? const Color(0x55CDBB92) : const Color(0x22000000));
    _poly(canvas, [Offset(w - k, 0), Offset(w, k), Offset(w - k, k)], _fill..color = chosen ? MenuColours.creamFold : MenuColours.paperFold);
    if (open < 1) _poly(canvas, [Offset(w - 10, 0), Offset(w + 14, 5), Offset(w + 14, h - 5), Offset(w - 10, h)], _fill);
    if (glint >= 0 && glint < 1) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, w - k, h));
      final gx = glint * w;
      _poly(canvas, [Offset(gx - 26, 0), Offset(gx + 6, 0), Offset(gx - 14, h), Offset(gx - 46, h)], _glint);
      canvas.restore();
    }
    if (label != null && open >= MenuTiming.labelAt) {
      final colour = chosen ? MenuColours.ink : MenuColours.cream;
      if (center) {
        MenuText.draw(canvas, label, Offset(w / 2, h / 2 + 1), labelSize, colour, align: 0.5);
      } else {
        if (chosen) pointer(canvas, Offset(18, h / 2));
        MenuText.draw(canvas, label, Offset(54, h / 2 + 1), labelSize, colour);
      }
    }
    canvas.restore();
  }

  /// The small two-tone blue folded triangle in front of a chosen strip's label (its left tip at [at]).
  static void pointer(Canvas canvas, Offset at) {
    _poly(canvas, [at + const Offset(0, -11), at + const Offset(18, 0), at], _fill..color = MenuColours.pointerLight);
    _poly(canvas, [at, at + const Offset(18, 0), at + const Offset(0, 11)], _fill..color = MenuColours.pointerDark);
  }

  /// A folded paper card (the pause box, Still there?, a Party card): [fill] with its top right corner folded.
  static void card(Canvas canvas, Rect r, Color fill, Color fold, {double foldSize = 34, bool shadow = true}) {
    if (shadow) canvas.drawRect(r.shift(const Offset(8, 8)), _fill..color = const Color(0x66000000));
    _poly(canvas, [r.topLeft, Offset(r.right - foldSize, r.top), Offset(r.right, r.top + foldSize), r.bottomRight, r.bottomLeft], _fill..color = fill);
    _poly(canvas, [Offset(r.right - foldSize, r.top), Offset(r.right, r.top + foldSize), Offset(r.right - foldSize, r.top + foldSize)], _fill..color = fold);
  }

  /// A key chip (a rounded outline with the key's name) with its left end at [at]; returns its width.
  static final Paint _chipLine = _paint(MenuColours.grey)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  static double chip(Canvas canvas, String text, Offset at, {double size = 18, Color colour = MenuColours.grey}) {
    final w = max(28.0, MenuText.width(text, size) + 14);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(at.dx, at.dy - 14, w, 28), const Radius.circular(5)), _chipLine..color = colour);
    MenuText.draw(canvas, text, Offset(at.dx + w / 2, at.dy + 1), size, colour, align: 0.5);
    return w;
  }

  /// The crown over first place: two gold halves.
  static void crown(Canvas canvas, Offset c, double s) {
    final x = c.dx, y = c.dy;
    _poly(canvas, [Offset(x - s, y + s * .6), Offset(x - s, y - s * .4), Offset(x - s * .45, y + s * .1), Offset(x, y - s * .75), Offset(x, y + s * .6)], _fill..color = MenuColours.gold);
    _poly(canvas, [Offset(x, y + s * .6), Offset(x, y - s * .75), Offset(x + s * .45, y + s * .1), Offset(x + s, y - s * .4), Offset(x + s, y + s * .6)], _fill..color = MenuColours.goldDark);
  }

  /// The SETTINGS picture: a folded paper gear with 8 teeth, light and dark facets, turned [turn] radians.
  static void gear(Canvas canvas, Offset c, double turn) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn);
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.rotate(i * pi / 4);
      _poly(canvas, const [Offset(-24, -88), Offset(-17, -128), Offset(0, -128), Offset(0, -80)], _fill..color = MenuColours.creamLight);
      _poly(canvas, const [Offset(0, -80), Offset(0, -128), Offset(17, -128), Offset(24, -88)], _fill..color = MenuColours.creamFold);
      _poly(canvas, const [Offset.zero, Offset(-38, -92), Offset(0, -92)], _fill..color = i.isOdd ? MenuColours.cream : MenuColours.creamLight);
      _poly(canvas, const [Offset.zero, Offset(0, -92), Offset(38, -92)], _fill..color = i.isOdd ? MenuColours.creamFold : MenuColours.cream);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 34, _fill..color = const Color(0xFF14233A));
    canvas.restore();
  }

  /// The stage's paper floor on the main menu (from [MenuLayout.stageLeft] to the right edge).
  static void stageFloor(Canvas canvas) {
    const y = MenuLayout.stageFloorY, l = MenuLayout.stageLeft;
    _poly(canvas, const [Offset(l, y), Offset(1280, y), Offset(1280, 720), Offset(l - 40, 720)], _fill..color = const Color(0xFF0F1B29));
    _poly(canvas, const [Offset(l, y), Offset(1280, y), Offset(1280, y + 10), Offset(l - 3, y + 10)], _fill..color = MenuColours.paperLight);
  }

  /// The menus' background: three folded paper mountains, drifting a little sideways ([time]; still when [calm]), and
  /// three small dim paper planes gliding across.
  static void backdrop(Canvas canvas, double time, {bool calm = false}) {
    canvas.drawRect(const Rect.fromLTWH(0, 0, 1280, 720), _fill..color = MenuColours.background);
    final s = calm ? 0.0 : sin(time * 0.12) * MenuTiming.mountainDrift;
    void mountain(double x, double top, double l, double r, Color a, Color b) {
      _poly(canvas, [Offset(x - l, 720), Offset(x, top), Offset(x + r * .32, 720)], _fill..color = a);
      _poly(canvas, [Offset(x, top), Offset(x + r, 720), Offset(x + r * .32, 720)], _fill..color = b);
    }

    mountain(1010 + s * .5, 250, 420, 470, const Color(0xFF111E2D), const Color(0xFF14233A));
    mountain(125 + s, 300, 330, 400, const Color(0xFF152230), const Color(0xFF1A2A45));
    mountain(700 + s * .8, 380, 300, 360, const Color(0xFF152230), const Color(0xFF1A2A45));
    if (calm) return;
    for (var i = 0; i < 3; i++) {
      final u = (time * (.018 + i * .006) + i * .37) % 1, x = -60 + u * 1400, y = 90 + i * 70 + sin(time * .8 + i * 2) * 16;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(cos(time * .8 + i * 2) * .12);
      _poly(canvas, const [Offset(-22, -8), Offset(24, 0), Offset(-14, 3)], _fill..color = MenuColours.cream.withValues(alpha: MenuTiming.planeAlpha));
      _poly(canvas, const [Offset(-14, 3), Offset(24, 0), Offset(-18, 13)], _fill..color = const Color(0xFF8D8468).withValues(alpha: MenuTiming.planeAlpha));
      canvas.restore();
    }
  }

  /// "FOLDED FIGHTERS", [size] high, its left end (or centre, [centred]) at [at]. [open] (0..): how far the letters
  /// have folded open (each letter [MenuTiming.logoLetter] long, [MenuTiming.logoStagger] after the one before); a
  /// large value: all open.
  static const String _logo = 'FOLDED FIGHTERS';
  static void logo(Canvas canvas, Offset at, double size, {bool centred = false, double open = 99}) {
    final full = MenuText.width(_logo, size, bold: true, display: true);
    var x = centred ? at.dx - full / 2 : at.dx;
    for (var i = 0; i < _logo.length; i++) {
      final ch = _logo[i], w = MenuText.width(ch, size, bold: true, display: true);
      final u = ((open - i * MenuTiming.logoStagger) / MenuTiming.logoLetter).clamp(0.0, 1.0);
      if (u > 0 && ch != ' ') {
        final e = _back(u);
        canvas.save();
        canvas.translate(x, at.dy);
        canvas.scale(1, max(0.02, e));
        MenuText.draw(canvas, ch, const Offset(3, 4), size, const Color(0x88000000), bold: true, display: true);
        MenuText.draw(canvas, ch, Offset.zero, size, MenuColours.white, bold: true, display: true);
        canvas.restore();
      }
      x += w;
    }
  }

  /// The paper fold sweeping across between screens, [u] (0..1) of the way.
  static void sweep(Canvas canvas, double u) {
    final a = u * 2 * 1700 - 300, b = (u - .5) * 2 * 1700 - 300;
    _poly(canvas, [Offset(b, 0), Offset(a, 0), Offset(a - 260, 720), Offset(b - 260, 720)], _fill..color = MenuColours.paper);
    _poly(canvas, [Offset(a - MenuTiming.sweepEdge, 0), Offset(a, 0), Offset(a - 260, 720), Offset(a - 260 - MenuTiming.sweepEdge, 720)], _fill..color = MenuColours.cream);
    _poly(canvas, [Offset(b, 0), Offset(b + 60, 0), Offset(b - 200, 720), Offset(b - 260, 720)], _fill..color = MenuColours.paperFold);
  }

  /// The settings' level bars for [value] of [count] (0: OFF), from [at] (the first bar's bottom left). [shown] per
  /// bar (0..1, the pop): grows up from its foot.
  static void bars(Canvas canvas, Offset at, int value, int count, bool chosen, {List<double>? shown}) {
    for (var q = 1; q < count; q++) {
      final x = at.dx + (q - 1) * 26, on = q <= value, full = count == 2 ? 26.0 : 12.0 + q * 8;
      final k = shown == null ? 1.0 : shown[q - 1], hh = full * (on ? max(0.35, k) : 1);
      _poly(canvas, [Offset(x, at.dy - hh), Offset(x + 18, at.dy - hh - 4), Offset(x + 18, at.dy), Offset(x, at.dy)],
          _fill..color = on ? (chosen ? MenuColours.barOnChosen : MenuColours.barOn) : (chosen ? MenuColours.barOffChosen : MenuColours.barOff));
    }
  }

  /// A small arrow pointing left ([dir] -1) or right (1) at [c], faded when [enabled] is false.
  static void arrow(Canvas canvas, Offset c, int dir, Color colour, {bool enabled = true, double size = 1}) {
    _poly(canvas, [c + Offset(dir * 12.0 * size, 0), c + Offset(-dir * 8.0 * size, -16 * size), c + Offset(-dir * 8.0 * size, 16 * size)],
        _fill..color = enabled ? colour : colour.withValues(alpha: 0.25));
  }

  /// An arrow pointing up ([dir] -1) or down (1) at [c] (the initials' letter arrows).
  static void upDown(Canvas canvas, Offset c, int dir, Color colour) {
    _poly(canvas, [c + Offset(-26, -dir * 13.0), c + Offset(26, -dir * 13.0), c + Offset(0, dir * 15.0)], _fill..color = colour);
  }

  /// A layer at [alpha] (a fade-in): call [draw] inside it.
  static void faded(Canvas canvas, double alpha, void Function() draw) {
    if (alpha >= 1) return draw();
    if (alpha <= 0) return;
    canvas.saveLayer(null, _layer..color = Color.fromRGBO(255, 255, 255, alpha));
    draw();
    canvas.restore();
  }

  /// Fill the whole view with [colour] (a veil).
  static void fillView(Canvas canvas, Color colour) => canvas.drawRect(const Rect.fromLTWH(0, 0, 1280, 720), _fill..color = colour);

  static double _back(double t) {
    const c = 1.7;
    final u = t - 1;
    return 1 + (c + 1) * u * u * u + c * u * u; // ease out with a small overshoot
  }

  /// An ease-out with a small overshoot (the unfolding strips), for [t] 0..1.
  static double overshoot(double t) => t <= 0 ? 0 : (t >= 1 ? 1 : _back(t));

  /// A smooth ease (0..1).
  static double ease(double t) {
    final x = t.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }
}
