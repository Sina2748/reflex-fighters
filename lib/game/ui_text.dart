
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// How every piece of text in the game looks, in one place: the font, its
/// weights and how big text is. Change these to restyle all the text at once.
class UiText {
  // --- Tuning numbers ---
  static const String fontFamily = 'Fredoka'; // rounded and playful (bundled in assets/fonts, works offline)
  static const double scale = 0.85; // text is drawn at this much of the size each screen asks for...
  // ...apart from the big game title and the round banners, which ask for fullSize.
  static const double textWeight = 600; // SemiBold for menus, the HUD and everything else
  static const double titleWeight = 700; // Bold for big titles and banners

  /// The style for text asked for at [size] (before [scale]) in [colour].
  /// [title]: the bold weight. [fullSize]: not made smaller (the game title and round banners).
  static TextStyle style(double size, Color colour, {bool title = false, bool fullSize = false}) {
    final weight = title ? titleWeight : textWeight;
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fullSize ? size : size * scale,
      color: colour,
      fontWeight: title ? FontWeight.w700 : FontWeight.w600, // matches the weight it is registered under in pubspec.yaml
      fontVariations: [FontVariation('wght', weight)], // the variable font's own weight axis
    );
  }

  /// [style] as a Flame text renderer.
  static TextPaint paint(double size, Color colour, {bool title = false, bool fullSize = false}) =>
      TextPaint(style: style(size, colour, title: title, fullSize: fullSize));
}
