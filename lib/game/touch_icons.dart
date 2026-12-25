import 'dart:ui';

// The phone's touch buttons' icons (Part C): folded paper in three flat tones, each polygon in a 100 x 100 box, drawn
// in this order. The numbers are exactly the ones given for the attack (a sword), jump (two feet jumping), dash (two
// legs running) and drop (a hand letting go of a sword) icons; the block shield and the pause bars are the same
// style. Each icon's paths are built once ([TouchIcon.paths]).

/// The three tones: light, mid, dark.
enum IconTone {
  light(Color(0xFFFFFFFF)),
  mid(Color(0xFFC6D3DE)),
  dark(Color(0xFF8B9FB0));

  const IconTone(this.colour);
  final Color colour;
}

/// One icon: its polygons (tone, points in the 100 x 100 box), drawn in order.
enum TouchIcon {
  attack([(IconTone.light, [Offset(82.7, 17.3), Offset(37.0, 63.0), Offset(30.1, 56.1), Offset(68.2, 18.0)]), (IconTone.mid, [Offset(82.7, 17.3), Offset(82.0, 31.8), Offset(43.9, 69.9), Offset(37.0, 63.0)]), (IconTone.light, [Offset(20.4, 46.4), Offset(53.6, 79.6), Offset(45.3, 82.4), Offset(17.6, 54.7)]), (IconTone.mid, [Offset(37.0, 63.0), Offset(53.6, 79.6), Offset(45.3, 82.4), Offset(31.5, 68.5)]), (IconTone.dark, [Offset(28.0, 65.1), Offset(34.9, 72.0), Offset(21.1, 85.9), Offset(14.1, 78.9)]), (IconTone.light, [Offset(19.7, 80.3), Offset(19.7, 90.7), Offset(9.3, 90.7), Offset(9.3, 80.3)])]),
  jump([(IconTone.light, [Offset(18.5, 8.0), Offset(26.0, 8.0), Offset(26.0, 36.0), Offset(19.5, 36.0)]), (IconTone.mid, [Offset(26.0, 8.0), Offset(33.5, 8.0), Offset(32.5, 36.0), Offset(26.0, 36.0)]), (IconTone.light, [Offset(17.9, 31.5), Offset(35.3, 36.4), Offset(49.5, 57.2), Offset(13.4, 42.6)]), (IconTone.dark, [Offset(13.4, 42.6), Offset(49.5, 57.2), Offset(48.7, 64.4), Offset(10.7, 49.1)]), (IconTone.light, [Offset(54.5, 4.0), Offset(62.0, 4.0), Offset(62.0, 28.0), Offset(55.5, 28.0)]), (IconTone.mid, [Offset(62.0, 4.0), Offset(69.5, 4.0), Offset(68.5, 28.0), Offset(62.0, 28.0)]), (IconTone.light, [Offset(53.9, 23.5), Offset(71.3, 28.4), Offset(85.5, 49.2), Offset(49.4, 34.6)]), (IconTone.dark, [Offset(49.4, 34.6), Offset(85.5, 49.2), Offset(84.7, 56.4), Offset(46.7, 41.1)]), (IconTone.light, [Offset(21.4, 70.0), Offset(24.0, 70.0), Offset(24.0, 92.0), Offset(21.4, 92.0)]), (IconTone.light, [Offset(24.0, 70.0), Offset(26.6, 70.0), Offset(26.6, 92.0), Offset(24.0, 92.0)]), (IconTone.light, [Offset(39.4, 76.0), Offset(42.0, 76.0), Offset(42.0, 96.0), Offset(39.4, 96.0)]), (IconTone.light, [Offset(42.0, 76.0), Offset(44.6, 76.0), Offset(44.6, 96.0), Offset(42.0, 96.0)]), (IconTone.light, [Offset(57.4, 64.0), Offset(60.0, 64.0), Offset(60.0, 86.0), Offset(57.4, 86.0)]), (IconTone.light, [Offset(60.0, 64.0), Offset(62.6, 64.0), Offset(62.6, 86.0), Offset(60.0, 86.0)]), (IconTone.light, [Offset(75.4, 70.0), Offset(78.0, 70.0), Offset(78.0, 92.0), Offset(75.4, 92.0)]), (IconTone.light, [Offset(78.0, 70.0), Offset(80.6, 70.0), Offset(80.6, 92.0), Offset(78.0, 92.0)])]),
  dash([(IconTone.mid, [Offset(43.7, 4.5), Offset(52.0, 8.0), Offset(40.0, 36.0), Offset(33.1, 33.0)]), (IconTone.dark, [Offset(52.0, 8.0), Offset(60.3, 11.5), Offset(46.9, 39.0), Offset(40.0, 36.0)]), (IconTone.mid, [Offset(36.0, 29.7), Offset(40.0, 36.0), Offset(18.0, 50.0), Offset(14.5, 44.5)]), (IconTone.dark, [Offset(40.0, 36.0), Offset(44.0, 42.3), Offset(21.5, 55.5), Offset(18.0, 50.0)]), (IconTone.mid, [Offset(16.1, 40.3), Offset(25.8, 54.5), Offset(23.4, 78.3), Offset(6.0, 45.6)]), (IconTone.dark, [Offset(6.0, 45.6), Offset(23.4, 78.3), Offset(18.4, 83.1), Offset(0.1, 48.7)]), (IconTone.light, [Offset(46.2, 14.9), Offset(52.0, 8.0), Offset(76.0, 28.0), Offset(71.2, 33.8)]), (IconTone.mid, [Offset(52.0, 8.0), Offset(57.8, 1.1), Offset(80.8, 22.2), Offset(76.0, 28.0)]), (IconTone.light, [Offset(68.8, 26.1), Offset(76.0, 28.0), Offset(68.0, 58.0), Offset(61.7, 56.3)]), (IconTone.mid, [Offset(76.0, 28.0), Offset(83.2, 29.9), Offset(74.3, 59.7), Offset(68.0, 58.0)]), (IconTone.light, [Offset(58.1, 57.5), Offset(74.2, 51.6), Offset(96.8, 59.6), Offset(60.9, 68.6)]), (IconTone.dark, [Offset(60.9, 68.6), Offset(96.8, 59.6), Offset(100.3, 65.6), Offset(62.5, 75.0)]), (IconTone.light, [Offset(2.0, 22.6), Offset(2.0, 20.0), Offset(28.0, 20.0), Offset(28.0, 22.6)]), (IconTone.light, [Offset(2.0, 20.0), Offset(2.0, 17.4), Offset(28.0, 17.4), Offset(28.0, 20.0)]), (IconTone.light, [Offset(0.0, 36.6), Offset(0.0, 34.0), Offset(20.0, 34.0), Offset(20.0, 36.6)]), (IconTone.light, [Offset(0.0, 34.0), Offset(0.0, 31.4), Offset(20.0, 31.4), Offset(20.0, 34.0)]), (IconTone.light, [Offset(8.0, 86.6), Offset(8.0, 84.0), Offset(40.0, 84.0), Offset(40.0, 86.6)]), (IconTone.light, [Offset(8.0, 84.0), Offset(8.0, 81.4), Offset(40.0, 81.4), Offset(40.0, 84.0)])]),
  drop([(IconTone.dark, [Offset(37.0, 2.0), Offset(50.0, 2.0), Offset(50.0, 24.0), Offset(33.0, 24.0)]), (IconTone.dark, [Offset(50.0, 2.0), Offset(63.0, 2.0), Offset(67.0, 24.0), Offset(50.0, 24.0)]), (IconTone.light, [Offset(27.0, 20.0), Offset(50.0, 20.0), Offset(50.0, 40.0), Offset(31.0, 38.0)]), (IconTone.mid, [Offset(50.0, 20.0), Offset(73.0, 20.0), Offset(69.0, 38.0), Offset(50.0, 40.0)]), (IconTone.light, [Offset(26.7, 16.8), Offset(30.0, 23.0), Offset(5.3, 36.1), Offset(5.2, 29.6)]), (IconTone.mid, [Offset(30.0, 23.0), Offset(33.3, 29.2), Offset(10.6, 39.9), Offset(5.3, 36.1)]), (IconTone.light, [Offset(31.5, 33.4), Offset(38.0, 36.0), Offset(29.8, 56.4), Offset(25.5, 51.4)]), (IconTone.mid, [Offset(38.0, 36.0), Offset(44.5, 38.6), Offset(36.3, 55.8), Offset(29.8, 56.4)]), (IconTone.light, [Offset(44.0, 37.0), Offset(51.0, 37.0), Offset(51.0, 61.0), Offset(45.2, 58.0)]), (IconTone.mid, [Offset(51.0, 37.0), Offset(58.0, 37.0), Offset(56.8, 58.0), Offset(51.0, 61.0)]), (IconTone.light, [Offset(57.5, 37.6), Offset(64.0, 35.0), Offset(71.9, 54.5), Offset(65.4, 53.9)]), (IconTone.mid, [Offset(64.0, 35.0), Offset(70.5, 32.4), Offset(76.1, 49.5), Offset(71.9, 54.5)]), (IconTone.light, [Offset(29.9, 74.5), Offset(36.6, 72.4), Offset(38.7, 79.2), Offset(31.9, 81.3)]), (IconTone.dark, [Offset(36.8, 82.7), Offset(40.6, 75.7), Offset(50.3, 80.8), Offset(46.5, 87.9)]), (IconTone.light, [Offset(40.4, 99.4), Offset(48.4, 84.3), Offset(54.6, 87.6), Offset(48.0, 100.0)]), (IconTone.mid, [Offset(48.4, 84.3), Offset(56.4, 69.3), Offset(61.2, 75.3), Offset(54.6, 87.6)]), (IconTone.light, [Offset(51.3, 93.8), Offset(54.6, 87.6), Offset(74.0, 98.0), Offset(64.6, 100.9)]), (IconTone.mid, [Offset(54.6, 87.6), Offset(57.9, 81.5), Offset(71.1, 88.5), Offset(74.0, 98.0)])]),
  block([
    (IconTone.light, [Offset(50, 12), Offset(82, 24), Offset(78, 58), Offset(50, 90)]),
    (IconTone.mid, [Offset(50, 12), Offset(50, 90), Offset(22, 58), Offset(18, 24)]),
  ]),
  pause([
    (IconTone.light, [Offset(26, 20), Offset(42, 20), Offset(42, 80), Offset(26, 80)]),
    (IconTone.light, [Offset(58, 20), Offset(74, 20), Offset(74, 80), Offset(58, 80)]),
  ]);

  const TouchIcon(this.polygons);
  final List<(IconTone, List<Offset>)> polygons;

  static final Map<TouchIcon, List<(Paint, Path)>> _built = {};

  /// This icon's paths, one per polygon with its tone's paint (built once).
  List<(Paint, Path)> get paths => _built.putIfAbsent(this, () => [for (final (tone, pts) in polygons) (Paint()..color = tone.colour, Path()..addPolygon(pts, true))]);

  /// Draw it [width] wide (its 100 x 100 box scaled), centred on [centre].
  void draw(Canvas canvas, Offset centre, double width) {
    canvas.save();
    canvas.translate(centre.dx - width / 2, centre.dy - width / 2);
    canvas.scale(width / 100);
    for (final (paint, path) in paths) {
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }
}
