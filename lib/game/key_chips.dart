import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import 'gamepad.dart' show PadStyle;
import 'ui_text.dart';

/// One piece of a key label: a key in a little chip ("[F]"), or plain text between chips ("+", "Pause").
class KeyPart {
  const KeyPart(this.text, {this.chip = true});
  const KeyPart.text(this.text) : chip = false;
  final String text;
  final bool chip;

  @override
  bool operator ==(Object other) => other is KeyPart && other.text == text && other.chip == chip;
  @override
  int get hashCode => Object.hash(text, chip);
  @override
  String toString() => chip ? '[$text]' : text;
}

/// Some parts in one colour (a player's keys, or the controller's buttons).
typedef KeyGroup = (List<KeyPart> parts, Color colour);

/// Keys drawn as short, even chips (Task 8.1 tidy): How to Play's cards and hints, and the Tab / Share box.
abstract final class KeyChips {
  static const double partGap = 5; // between the parts of one group
  static const double groupGap = 20; // between two groups (P1's keys, then P2's)
  static const double padX = 6; // the chip's room each side of its letter
  static const double radius = 5;

  /// Whose labels the controller chips show now (the game sets it every frame from the pad that pressed last).
  /// The move data names the buttons the PlayStation way ("Cross", "R1"); [label] gives what this pad has printed.
  static PadStyle style = PadStyle.playStation;

  /// Same positions, other names: bottom / right / left / top face buttons, then the shoulders and the two small ones.
  static const _xbox = {'Cross': 'A', 'Circle': 'B', 'Square': 'X', 'Triangle': 'Y', 'R1': 'RB', 'L1': 'LB', 'Options': 'Menu', 'Share': 'View'};
  static const _nintendo = {'Cross': 'B', 'Circle': 'A', 'Square': 'Y', 'Triangle': 'X', 'R1': 'R', 'L1': 'L', 'Options': '+', 'Share': '-'};

  /// What [button] (a PlayStation name) is called on a [padStyle] pad (default: [style]).
  static String label(String button, [PadStyle? padStyle]) => switch (padStyle ?? style) {
        PadStyle.playStation => button == 'Options' ? 'OPTIONS' : button, // (the word printed on the pad)
        PadStyle.xbox => _xbox[button] ?? button,
        PadStyle.nintendo => _nintendo[button] ?? button,
      };

  /// An Xbox pad's coloured face letters.
  static const xboxColours = {
    'A': Color(0xFF6CC24A), // green
    'B': Color(0xFFE5484D), // red
    'X': Color(0xFF3C8DE0), // blue
    'Y': Color(0xFFF2C230), // yellow
  };

  /// The PlayStation face buttons: drawn as their symbol in a round chip, in the usual colours (not as words).
  static const faceButtons = {
    'Cross': Color(0xFF7CB2F0), // blue
    'Circle': Color(0xFFF0656E), // red
    'Square': Color(0xFFF08FCB), // pink
    'Triangle': Color(0xFF4CD3A5), // green
  };
  static const Color faceBack = Color(0xFF16202E);

  /// Is [p] a face button (a round symbol chip)?
  static bool isFace(KeyPart p) => p.chip && faceButtons.containsKey(p.text);

  /// [keys] as chips, one each (controller buttons too: the face buttons come out as symbols).
  static List<KeyPart> chips(List<String> keys) => [for (final k in keys) KeyPart(k)];

  /// The chip height at text [size] (a face button's round chip is this wide too).
  static double chipHeight(double size) => _chipHeight(size);

  static double _chipHeight(double size) => size + 9;
  /// An Xbox Menu chip: a ☰ drawn before the word (the font has no ☰), [size] wide.
  static bool _isMenu(KeyPart p) => p.chip && _shown(p) == 'Menu';
  static double _menuIcon(double size) => size * 0.75;
  static double _menuGap(double size) => max(4, size * 0.25);

  static double _partWidth(KeyPart p, double size) {
    if (isFace(p)) return _chipHeight(size);
    final w = UiText.paint(size, const Color(0xFFFFFFFF)).getLineMetrics(_shown(p)).width + (_isMenu(p) ? _menuIcon(size) + _menuGap(size) : 0);
    return p.chip ? max(_chipHeight(size), w + 2 * padX) : w; // a one-letter chip is square, so they all look even
  }

  /// How wide [groups] are at [size].
  static double width(List<KeyGroup> groups, double size) {
    var w = 0.0;
    for (var g = 0; g < groups.length; g++) {
      final parts = groups[g].$1;
      for (var i = 0; i < parts.length; i++) {
        w += _partWidth(parts[i], size) + (i > 0 ? partGap : 0);
      }
      if (g > 0) w += groupGap;
    }
    return w;
  }

  /// Draw [groups] in a row, centred on [x] ([centred]) or starting at it, with their middle at [y].
  static void draw(Canvas canvas, List<KeyGroup> groups, double x, double y, double size, {bool centred = true}) {
    var left = centred ? x - width(groups, size) / 2 : x;
    final h = _chipHeight(size);
    for (var g = 0; g < groups.length; g++) {
      final (parts, colour) = groups[g];
      if (g > 0) left += groupGap;
      final text = UiText.paint(size, colour);
      for (var i = 0; i < parts.length; i++) {
        if (i > 0) left += partGap;
        final p = parts[i];
        final w = _partWidth(p, size);
        if (isFace(p)) {
          _face(canvas, p.text, Offset(left + w / 2, y), h / 2);
          left += w;
          continue;
        }
        if (p.chip) {
          final r = RRect.fromRectAndRadius(Rect.fromLTWH(left, y - h / 2, w, h), const Radius.circular(radius));
          canvas.drawRRect(r, Paint()..color = colour.withValues(alpha: 0.14));
          canvas.drawRRect(
              r,
              Paint()
                ..color = colour.withValues(alpha: 0.75)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5);
        }
        if (_isMenu(p)) {
          // ☰ then "Menu"
          final iw = _menuIcon(size), ix = left + padX, line = Paint()
            ..color = colour
            ..strokeWidth = max(1.5, size / 9)
            ..strokeCap = StrokeCap.round;
          for (final dy in [-1.0, 0.0, 1.0]) {
            canvas.drawLine(Offset(ix, y + dy * size * 0.22), Offset(ix + iw, y + dy * size * 0.22), line);
          }
          text.render(canvas, _shown(p), Vector2(ix + iw + _menuGap(size), y), anchor: Anchor.centerLeft);
        } else {
          text.render(canvas, _shown(p), Vector2(left + w / 2, y), anchor: Anchor.center);
        }
        left += w;
      }
    }
  }

  /// What a part says on screen (a controller button in this pad's own name; keys and words as they are).
  static String _shown(KeyPart p) => p.chip ? label(p.text) : p.text;

  /// A face button: a dark round chip with the PlayStation symbol in its colour, an Xbox pad's coloured letter,
  /// or a Nintendo pad's plain letter.
  static void _face(Canvas canvas, String button, Offset c, double r) {
    if (style != PadStyle.playStation) {
      final letter = label(button);
      final colour = style == PadStyle.xbox ? xboxColours[letter]! : const Color(0xFFE8EDF2);
      canvas.drawCircle(c, r, Paint()..color = faceBack);
      canvas.drawCircle(
          c,
          r - 0.75,
          Paint()
            ..color = colour.withValues(alpha: style == PadStyle.xbox ? 0.7 : 0.5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
      UiText.paint(r * 1.35, colour, title: true).render(canvas, letter, Vector2(c.dx, c.dy), anchor: Anchor.center);
      return;
    }
    final colour = faceButtons[button]!;
    canvas.drawCircle(c, r, Paint()..color = faceBack);
    canvas.drawCircle(
        c,
        r - 0.75,
        Paint()
          ..color = colour.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    final ink = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.6, r * 0.17)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final k = r * 0.42; // the symbol's half size
    switch (button) {
      case 'Cross':
        canvas.drawLine(c + Offset(-k, -k), c + Offset(k, k), ink);
        canvas.drawLine(c + Offset(k, -k), c + Offset(-k, k), ink);
      case 'Circle':
        canvas.drawCircle(c, k * 1.05, ink);
      case 'Square':
        canvas.drawRect(Rect.fromCenter(center: c, width: k * 1.8, height: k * 1.8), ink);
      case 'Triangle':
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - k * 1.1)
              ..lineTo(c.dx + k * 1.1, c.dy + k * 0.8)
              ..lineTo(c.dx - k * 1.1, c.dy + k * 0.8)
              ..close(),
            ink);
    }
  }
}
