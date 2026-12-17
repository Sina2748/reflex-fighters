import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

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

  /// [keys] as chips, one each.
  static List<KeyPart> chips(List<String> keys) => [for (final k in keys) KeyPart(k)];

  static double _chipHeight(double size) => size + 9;
  static double _partWidth(KeyPart p, double size) {
    final w = UiText.paint(size, const Color(0xFFFFFFFF)).getLineMetrics(p.text).width;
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
        text.render(canvas, p.text, Vector2(left + w / 2, y), anchor: Anchor.center);
        left += w;
      }
    }
  }
}
