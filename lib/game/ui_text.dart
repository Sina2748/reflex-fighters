
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// How every piece of text in the game looks, in one place: the fonts, their
/// weights and how big text is. Change these to restyle all the text at once.
/// Fredoka for everything, apart from the big words ([display]: the logo, the
/// page titles, the fight's banners and pop-up words), in a graffiti font.
class UiText {
  // --- Tuning numbers ---
  static const String fontFamily = 'Fredoka'; // rounded and playful (bundled in assets/fonts, works offline)
  static const double scale = 0.85; // text is drawn at this much of the size each screen asks for...
  // ...apart from the big game title and the round banners, which ask for fullSize.
  static const double textWeight = 600; // SemiBold for menus, the HUD and everything else
  static const double titleWeight = 700; // Bold for big titles and banners
  static const String displayFamily = 'SedgwickAveDisplay'; // the graffiti font for the big words (bundled in assets/fonts)...
  static const double displayScale = 1.2; // ...its letters are narrower: drawn this much bigger

  /// The style for text asked for at [size] (before [scale]) in [colour].
  /// [title]: the bold weight. [fullSize]: not made smaller (the game title and round banners).
  /// [display]: the graffiti font, [displayScale] times bigger (it has one weight: no weight settings).
  static TextStyle style(double size, Color colour, {bool title = false, bool fullSize = false, bool display = false}) {
    final asked = fullSize ? size : size * scale;
    if (display) return TextStyle(fontFamily: displayFamily, fontSize: asked * displayScale, color: colour);
    final weight = title ? titleWeight : textWeight;
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: asked,
      color: colour,
      fontWeight: title ? FontWeight.w700 : FontWeight.w600, // matches the weight it is registered under in pubspec.yaml
      fontVariations: [FontVariation('wght', weight)], // the variable font's own weight axis
    );
  }

  /// [style] as a Flame text renderer.
  static TextPaint paint(double size, Color colour, {bool title = false, bool fullSize = false, bool display = false}) =>
      TextPaint(style: style(size, colour, title: title, fullSize: fullSize, display: display));
}
