import 'dart:math';
import 'dart:ui';

import '../fighter_art.dart';
import 'folded_parts.dart';

// Task 7.3: the items in the folded paper style (drawing only). Each is drawn
// at the same size and centred on the same point as its classic drawing, so
// grips, held positions and hit zones don't move (the chainsaw's blade is
// still exactly Fighter.sawBladeArt). Every Path, Paint and gradient here is
// built once (the shapes are top-level finals); a frame only transforms them.

/// Every Paint the folded item and hazard art makes goes through here, so the tests can check that none is made
/// per frame (they all are made once: top-level finals, or inside a recording that is cached).
int paintsMade = 0;
Paint newPaint() {
  paintsMade++;
  return Paint();
}

/// Cream paper for pickups (and the fighters' held things).
const Color paperLight = Color(0xFFFBF4E4), paperMid = Color(0xFFF3E9D2), paperDark = Color(0xFFCDBB92), paperInk = Color(0xFF4A3E28);

/// Danger (it knocks out on touch): yellow with ink teeth.
const Color dangerYellow = Color(0xFFFFD23F);

/// The armed mine's light.
const Color mineLight = Color(0xFFE8251A);

/// Mine greys, gas-can greens, flame yellows and oranges.
const Color mineGreyDark = Color(0xFF5B5F66), mineGreyLight = Color(0xFF8A9099);
const Color canGreen = Color(0xFF7A9A3A), canGreenLight = Color(0xFF9DBB57), canGreenDark = Color(0xFF5E7A2A), canGreenInk = Color(0xFF4B6020);
const Color flameYellowFolded = Color(0xFFFFD23F), flameAmber = Color(0xFFFFB21A), flameOrangeFolded = Color(0xFFFF7A1A);

/// The creases: thin ink lines at about 55%.
final Paint itemCrease = newPaint()
  ..color = paperInk.withValues(alpha: 0.55)
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.2
  ..strokeJoin = StrokeJoin.round;
final Paint _white = newPaint()..color = const Color(0xFFFFFFFF);
final Paint _layer = newPaint();
final Paint _fill = newPaint(); // (a flat fill whose colour is set just before use)
final Paint _ink = newPaint()
  ..color = paperInk
  ..strokeWidth = 3
  ..strokeCap = StrokeCap.round;
final Paint _teeth = newPaint()..color = paperInk;

List<Offset> _p(List<List<double>> xy) => [for (final q in xy) Offset(q[0], q[1])];
FoldedPart _part(List<(List<List<double>>, Color)> facets, List<List<double>> outline) =>
    FoldedPart([for (final (pts, c) in facets) (_p(pts), c)], _p(outline));

/// Draw [part] (its gradients and creases), flat white for the hit flash, faded by [alpha].
void _draw(Canvas canvas, FoldedPart part, {bool white = false, double alpha = 1}) {
  if (alpha < 1) canvas.saveLayer(null, _layer..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)));
  part.draw(canvas, itemCrease, flat: white ? _white : null);
  if (alpha < 1) canvas.restore();
}

// --- The stick: a rolled paper tube, a long hexagon with a light top facet and two spiral creases ---

final FoldedPart _stick = _part([
  ([[-55, 0], [-49, -7], [49, -7], [55, 0]], paperLight),
  ([[-55, 0], [55, 0], [49, 7], [-49, 7]], paperMid),
], [[-55, 0], [-49, -7], [49, -7], [55, 0], [49, 7], [-49, 7]]);
final Path _stickSpirals = Path()
  ..moveTo(-22, -7)
  ..lineTo(-13, 7)
  ..moveTo(12, -7)
  ..lineTo(21, 7);

void foldedStick(Canvas canvas, {double alpha = 1, int notches = 0, bool white = false}) {
  _draw(canvas, _stick, white: white, alpha: alpha);
  canvas.drawPath(_stickSpirals, itemCrease);
  for (var i = 0; i < notches; i++) {
    final x = stickLength / 2 - 12 - i * 7;
    canvas.drawLine(Offset(x, -3), Offset(x, 3), _ink); // uses left
  }
}

/// A broken stick's little crumpled paper ball, radius [r] at [c].
final FoldedPart _ball = _part([
  ([[0, -1], [-0.95, -0.3], [-0.5, 0.85]], paperLight),
  ([[0, -1], [0.95, -0.3], [0.2, 0.1]], paperMid),
  ([[0, -1], [0.2, 0.1], [-0.5, 0.85]], paperMid),
  ([[0.95, -0.3], [0.6, 0.8], [0.2, 0.1]], paperDark),
  ([[0.2, 0.1], [0.6, 0.8], [-0.5, 0.85]], paperDark),
], [[0, -1], [0.95, -0.3], [0.6, 0.8], [-0.5, 0.85], [-0.95, -0.3]]);

void foldedPaperBall(Canvas canvas, Offset c, double r, {double alpha = 1}) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.scale(r, r);
  if (alpha < 1) canvas.saveLayer(null, _layer..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)));
  for (final f in _ball.facets) {
    canvas.drawPath(f.path, f.paint);
  }
  if (alpha < 1) canvas.restore();
  canvas.restore();
}

// --- The grenade: an origami water bomb (a 4-facet diamond) with a small yellow pin tab ---

final FoldedPart _bomb = _part([
  ([[0, -16], [-15, 2], [0, 2]], paperLight),
  ([[0, -16], [15, 2], [0, 2]], paperMid),
  ([[-15, 2], [0, 19], [0, 2]], paperMid),
  ([[15, 2], [0, 19], [0, 2]], paperDark),
], [[0, -16], [15, 2], [0, 19], [-15, 2]]);
final FoldedPart _pin = _part([
  ([[-3, -22], [3, -22], [4, -16], [-4, -16]], dangerYellow),
], [[-3, -22], [3, -22], [4, -16], [-4, -16]]);

void foldedBomb(Canvas canvas, {double alpha = 1, bool pin = true, bool white = false}) {
  _draw(canvas, _bomb, white: white, alpha: alpha);
  if (pin) _draw(canvas, _pin, white: white, alpha: alpha);
}

// --- Darts: origami shuriken (4-point stars, light and dark facets) ---

final FoldedPart _shuriken = () {
  const r = 13.0, i = 4.5;
  final facets = <(List<List<double>>, Color)>[];
  const tips = [[0.0, -r], [r, 0.0], [0.0, r], [-r, 0.0]];
  const inner = [[i, -i], [i, i], [-i, i], [-i, -i]];
  for (var k = 0; k < 4; k++) {
    facets.add(([tips[k], inner[k], [0, 0]], k.isEven ? paperLight : paperDark));
    facets.add(([tips[k], inner[(k + 3) % 4], [0, 0]], paperMid));
  }
  return _part(facets, [tips[0], inner[0], tips[1], inner[1], tips[2], inner[2], tips[3], inner[3]]);
}();
final Paint _shurikenCentre = newPaint()..color = paperInk;

void foldedDart(Canvas canvas, {double alpha = 1, bool white = false}) {
  _draw(canvas, _shuriken, white: white, alpha: alpha);
  if (!white) canvas.drawRect(const Rect.fromLTWH(-1.6, -1.6, 3.2, 3.2), _shurikenCentre);
}

/// Three shuriken in a little stack, as the bundle lies on the floor.
void foldedDartBundle(Canvas canvas) {
  for (final (x, y, turn) in const [(-9.0, 4.0, 0.3), (9.0, 4.0, -0.2), (0.0, -6.0, 0.7)]) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(turn);
    foldedDart(canvas);
    canvas.restore();
  }
}

// --- The mine: a flat folded hexagon disc in grey with yellow teeth round the edge, and a red light when armed ---

final FoldedPart _mine = _part([
  ([[-20, 0], [-12, -6], [12, -6], [20, 0]], mineGreyLight),
  ([[-20, 0], [20, 0], [12, 5], [-12, 5]], mineGreyDark),
], [[-20, 0], [-12, -6], [12, -6], [20, 0], [12, 5], [-12, 5]]);
final Path _mineTeeth = () {
  final p = Path();
  for (var x = -14.0; x < 12; x += 7) {
    p.addPolygon([Offset(x, 5), Offset(x + 3.5, 1), Offset(x + 7, 5)], true);
  }
  return p;
}();
final Paint _mineTeethPaint = newPaint()..color = dangerYellow;
final Path _mineLightPath = Path()..addPolygon(const [Offset(-4, -6), Offset(4, -6), Offset(5, -3), Offset(-5, -3)], true);
final Paint _mineLightPaint = newPaint();

/// [blink] (0..1) lights it as it arms; [armed] with [clock]: the light blinks slowly after that.
void foldedMine(Canvas canvas, {double alpha = 1, double blink = 0, bool armed = false, double clock = 0}) {
  if (alpha < 1) canvas.saveLayer(null, _layer..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)));
  _draw(canvas, _mine);
  canvas.drawPath(_mineTeeth, _mineTeethPaint);
  final on = max(blink, armed && (clock * 1.5) % 1 < 0.35 ? 1.0 : 0.0);
  _mineLightPaint.color = Color.lerp(const Color(0xFF5A1C18), mineLight, on)!;
  canvas.drawPath(_mineLightPath, _mineLightPaint);
  if (alpha < 1) canvas.restore();
}

/// Three mines stacked, as the pack lies on the floor (centred on (0, 0)).
void foldedMinePack(Canvas canvas) {
  for (var i = 0; i < 3; i++) {
    canvas.save();
    canvas.translate(i == 1 ? 2 : -1, 8 - i * 8);
    canvas.scale(0.85);
    foldedMine(canvas);
    canvas.restore();
  }
}

// --- The gas can: a green folded box with a spout (the handle on top, where the hand grips it) ---

final FoldedPart _can = _part([
  ([[-13, -10], [-6, -16], [0, -16], [0, 20], [-13, 20]], canGreenLight),
  ([[0, -16], [13, -16], [13, 20], [0, 20]], canGreen),
], [[-13, -10], [-6, -16], [13, -16], [13, 20], [-13, 20]]);
final FoldedPart _spout = _part([
  ([[8, -12], [17, -22], [20, -19], [12, -9]], canGreenDark),
], [[8, -12], [17, -22], [20, -19], [12, -9]]);
final Path _canFold = Path()
  ..moveTo(-9, 2)
  ..lineTo(9, 12);
final Paint _canFoldPaint = newPaint()
  ..color = canGreenInk
  ..style = PaintingStyle.stroke
  ..strokeWidth = 2;
final Paint _canHandle = newPaint()
  ..color = canGreenDark
  ..style = PaintingStyle.stroke
  ..strokeWidth = 3;

void foldedGasCan(Canvas canvas, {double alpha = 1, bool white = false}) {
  if (alpha < 1) canvas.saveLayer(null, _layer..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)));
  _draw(canvas, _spout, white: white);
  _draw(canvas, _can, white: white);
  if (!white) canvas.drawPath(_canFold, _canFoldPaint);
  canvas.drawArc(const Rect.fromLTWH(-9, -24, 12, 14), pi, pi, false, white ? _white : _canHandle);
  if (alpha < 1) canvas.restore();
}

// --- The jetpack: two cream paper tanks, flame triangles under them while it thrusts ---

final FoldedPart _tanks = _part([
  ([[-9, -18], [-5, -20], [-5, 16], [-9, 14]], paperLight),
  ([[-5, -20], [-1, -18], [-1, 14], [-5, 16]], paperMid),
  ([[1, -18], [5, -20], [5, 16], [1, 14]], paperLight),
  ([[5, -20], [9, -18], [9, 14], [5, 16]], paperMid),
], [[-9, -18], [-5, -20], [-1, -18], [1, -18], [5, -20], [9, -18], [9, 14], [5, 16], [1, 14], [-1, 14], [-5, 16], [-9, 14]]);
final Path _flameOuter = Path(), _flameInner = Path();
final Paint _flameOuterPaint = newPaint()..color = flameAmber, _flameInnerPaint = newPaint()..color = flameYellowFolded;
final Paint _fuelBack = newPaint()..color = const Color(0x993A3328), _fuelFill = newPaint()..color = fuelGreen;

void foldedJetpack(Canvas canvas, {double? fuel, double flame = 0, double alpha = 1, bool white = false}) {
  if (alpha < 1) canvas.saveLayer(null, _layer..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)));
  if (flame > 0) {
    final h = 10 + 14 * flame;
    _flameOuter.reset();
    _flameInner.reset();
    for (final x in const [-5.0, 5.0]) {
      _flameOuter.addPolygon([Offset(x - 4, 15), Offset(x, 15 + h), Offset(x + 4, 15)], true);
      _flameInner.addPolygon([Offset(x - 2, 15), Offset(x, 15 + h * 0.55), Offset(x + 2, 15)], true);
    }
    canvas.drawPath(_flameOuter, _flameOuterPaint);
    canvas.drawPath(_flameInner, _flameInnerPaint);
  }
  _draw(canvas, _tanks, white: white);
  if (fuel != null) {
    canvas.drawRect(const Rect.fromLTWH(-2.5, -14, 5, 26), _fuelBack);
    canvas.drawRect(Rect.fromLTWH(-2.5, -14 + 26 * (1 - fuel), 5, 26 * fuel), _fuelFill);
  }
  if (alpha < 1) canvas.restore();
}

// --- The chainsaw: a cream body with a yellow blade and ink teeth (the blade still exactly Fighter.sawBladeArt) ---

final FoldedPart _sawBody = _part([
  ([[-28, -10], [-2, -10], [-15, 0]], paperLight),
  ([[-28, -10], [-15, 0], [-28, 10]], paperMid),
  ([[-2, -10], [-2, 10], [-15, 0]], paperMid),
  ([[-28, 10], [-15, 0], [-2, 10]], paperDark),
], [[-28, -10], [-2, -10], [-2, 10], [-28, 10]]);
final RRect _bladeShape = RRect.fromRectAndRadius(const Rect.fromLTRB(sawBladeStart, -5, sawBladeEnd, 5), const Radius.circular(5));
final Paint _bladePaint = newPaint()..color = dangerYellow;
final Path _sawTeeth = () {
  final p = Path();
  for (var x = sawBladeStart - 10; x <= sawBladeEnd + 10; x += 5) {
    p.addPolygon([Offset(x, -5), Offset(x + 2.5, -8), Offset(x + 5, -5)], true);
    p.addPolygon([Offset(x, 5), Offset(x + 2.5, 8), Offset(x + 5, 5)], true);
  }
  return p;
}();
const Rect _teethClip = Rect.fromLTRB(sawBladeStart + 2, -8, sawBladeEnd - 1, 8);
final RRect _sawHandleShape = RRect.fromRectAndRadius(const Rect.fromLTWH(-25, -17, 16, 9), const Radius.circular(4));
final Paint _sawHandle = newPaint()
  ..color = paperInk
  ..style = PaintingStyle.stroke
  ..strokeWidth = 2.5;

/// Centred on (0, 0) like drawPaperSaw ([sawCentre] moved onto the origin); [spin] runs the teeth along.
void foldedSaw(Canvas canvas, {double spin = 0, double alpha = 1, bool white = false}) {
  if (alpha < 1) canvas.saveLayer(null, _layer..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)));
  canvas.save();
  canvas.translate(-sawCentre.dx, -sawCentre.dy);
  canvas.drawRRect(_bladeShape, white ? _white : _bladePaint);
  canvas.save();
  canvas.clipRect(_teethClip);
  canvas.translate((spin * 90) % 5, 0); // the teeth run along the blade
  canvas.drawPath(_sawTeeth, white ? _white : _teeth);
  canvas.restore();
  _draw(canvas, _sawBody, white: white);
  canvas.drawRRect(_sawHandleShape, _sawHandle);
  canvas.restore();
  if (alpha < 1) canvas.restore();
}

// --- Item-on-the-floor arrows: small folded paper arrows ---

/// A folded paper arrow [length] long, pointing along +x (built once per size).
final Map<(double, double), FoldedPart> _arrows = {};
FoldedPart foldedArrow(double length, double width) => _arrows.putIfAbsent((length, width), () {
      final l = length / 2, w = width / 2;
      return _part([
        ([[l, 0], [-l, -w], [-l / 2, 0]], paperLight),
        ([[l, 0], [-l / 2, 0], [-l, w]], paperDark),
      ], [[l, 0], [-l, -w], [-l / 2, 0], [-l, w]]);
    });

void drawFoldedArrow(Canvas canvas, double length, double width) => _draw(canvas, foldedArrow(length, width));

/// A flat fill of [colour] in [path] (a cached Paint, its colour set here).
void fillPath(Canvas canvas, Path path, Color colour) => canvas.drawPath(path, _fill..color = colour);
