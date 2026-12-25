import 'dart:math';
import 'dart:ui';

import 'fighter.dart';
import 'pickup.dart' show ItemKind;
import 'scale.dart';
import 'art_style.dart';
import 'folded/folded_items_art.dart';

// Every drawing in this file is made at the first version's size (a fighter
// 80 x 160). Fighters are drawn with an extra canvas scale of [fighterScale]
// around the feet, and the game scales items on the floor or in flight the
// same way, so everything shrinks together (see scale.dart).

// --- The rolled-paper stick (on the floor and in the hand) ---
const Color stickPaper = Color(0xFFF3E9D2); // cream paper
const Color stickLines = Color(0xFFB3A27F); // darker diagonal folds
const double stickLength = 110; // pixels (90 until Task 5.10 made the stick reach further)
const double stickThickness = 14;

/// A rolled-paper tube centred on (0, 0), lying along the x axis: a cream
/// rounded rectangle with two thin diagonal lines, and [notches] small
/// marks near the far end (uses left). [alpha] fades it, [white] is the hit flash.
void drawPaperStick(Canvas canvas, {double alpha = 1, int notches = 0, bool white = false}) {
  if (ArtStyle.folded) return foldedStick(canvas, alpha: alpha, notches: notches, white: white);
  const l = stickLength, t = stickThickness;
  Color a(Color c) => (white ? const Color(0xFFFFFFFF) : c).withValues(alpha: alpha);
  final tube = RRect.fromRectAndRadius(const Rect.fromLTWH(-l / 2, -t / 2, l, t), const Radius.circular(t / 2));
  canvas.drawRRect(tube, Paint()..color = a(stickPaper));
  final line = Paint()
    ..color = a(stickLines)
    ..strokeWidth = 1.5;
  for (final x in [-l * 0.22, l * 0.12]) {
    canvas.drawLine(Offset(x - 6, t / 2 - 1), Offset(x + 6, -t / 2 + 1), line); // a fold of the paper
  }
  final notch = Paint()
    ..color = a(stickLines)
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < notches; i++) {
    final x = l / 2 - 10 - i * 7;
    canvas.drawLine(Offset(x, -t / 2 + 3), Offset(x, t / 2 - 3), notch);
  }
}

// --- The paper grenade (on the floor, in the hand and flying; the code calls it a bomb) ---
const Color bombPaper = Color(0xFFFAF4E6); // white-cream paper
const Color bombFolds = Color(0xFFBFB08F); // fold lines
const Color grenadeLever = Color(0xFFD9CBA8); // the lever: a slightly darker paper strip
const Color bombFuseRed = Color(0xFFE53935); // (a mine flashes this colour as it arms)
const double bombSize = 36; // drawn about this wide and tall (BombPickup.size is this times fighterScale)

/// A folded paper grenade centred on (0, 0), about [bombSize] tall: an oval
/// body with folded ridges across it, a cap on top, the lever down its
/// right side and, while [pin] is in, a little pin ring on top. [white] is the hit flash.
void drawPaperBomb(Canvas canvas, {double alpha = 1, bool pin = true, bool white = false}) {
  if (ArtStyle.folded) return foldedBomb(canvas, alpha: alpha, pin: pin, white: white);
  Color a(Color c) => (white ? const Color(0xFFFFFFFF) : c).withValues(alpha: alpha);
  final fold = Paint()
    ..color = a(bombFolds)
    ..strokeWidth = 1.5
    ..style = PaintingStyle.stroke;
  const body = Rect.fromLTWH(-12, -10, 24, 28); // the oval body (a little below the middle, the cap sits on top)
  canvas.drawOval(body, Paint()..color = a(bombPaper));
  canvas.drawOval(body, fold);
  // Folded ridges across the body, curved like the oval.
  for (final y in [-2.0, 4.0, 10.0]) {
    final w = 12 * sqrt(max(0, 1 - pow((y - 4) / 14, 2))); // half the oval's width at this height
    canvas.drawPath(
        Path()
          ..moveTo(-w + 1, y)
          ..quadraticBezierTo(0, y + 3, w - 1, y),
        fold);
  }
  canvas.drawLine(const Offset(0, -10), const Offset(0, 18), fold..strokeWidth = 1); // a crease down the middle
  // The cap on top.
  final cap = RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -15, 12, 6), const Radius.circular(1.5));
  canvas.drawRRect(cap, Paint()..color = a(bombPaper));
  canvas.drawRRect(cap, fold..strokeWidth = 1.5);
  // The lever: from the cap down the right side.
  final lever = Path()
    ..moveTo(4, -15)
    ..lineTo(14, -12)
    ..lineTo(15, 6)
    ..lineTo(12, 6)
    ..lineTo(11, -9)
    ..lineTo(4, -11)
    ..close();
  canvas.drawPath(lever, Paint()..color = a(grenadeLever));
  canvas.drawPath(lever, fold..strokeWidth = 1);
  if (pin) {
    // The pin ring, hooked into the cap on the left.
    canvas.drawCircle(
        const Offset(-8, -18),
        4,
        Paint()
          ..color = a(bombFolds)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8);
  }
}

// --- The paper darts (on the floor, in the hand and flying) ---
const Color dartPaper = Color(0xFFFFFFFF); // white paper
const Color dartFold = Color(0xFFB8B8C8); // the centre fold
const double dartLength = 26; // pixels, nose to tail
const double dartWidth = 12; // across the tail

/// A folded paper dart centred on (0, 0), nose pointing along +x: an
/// arrowhead with a notch at the tail and a fold down the middle.
/// [white] is the hit flash (the whole dart turns flat white).
void drawPaperDart(Canvas canvas, {double alpha = 1, bool white = false}) {
  if (ArtStyle.folded) return foldedDart(canvas, alpha: alpha, white: white);
  const l = dartLength / 2, w = dartWidth / 2;
  final dart = Path()
    ..moveTo(l, 0) // nose
    ..lineTo(-l, -w)
    ..lineTo(-l + 6, 0) // the notch in the tail
    ..lineTo(-l, w)
    ..close();
  canvas.drawPath(dart, Paint()..color = dartPaper.withValues(alpha: alpha));
  if (white) return;
  canvas.drawLine(
      const Offset(-l + 6, 0),
      const Offset(l, 0),
      Paint()
        ..color = dartFold.withValues(alpha: alpha)
        ..strokeWidth = 1.5);
}

/// Three darts in a little fan, as the bundle lies on the floor (centred on (0, 0)).
void drawDartBundle(Canvas canvas) {
  if (ArtStyle.folded) return foldedDartBundle(canvas);
  for (final turn in [-0.45, 0.0, 0.45]) {
    canvas.save();
    canvas.rotate(turn - pi / 2); // pointing up, fanned out
    canvas.translate(2, 0);
    drawPaperDart(canvas);
    canvas.restore();
  }
}

const Color fanPaper = Color(0xFFF7E3C4); // warm cream folds...
const Color fanEdge = Color(0xFFB98F5A); // ...with darker edges and a handle
const double fanSize = 44; // across when it lies folded on the floor (FanPickup.fanWidth is this times fighterScale)

/// A folded paper hand fan centred on (0, 0): a wedge of pleats opening
/// upwards from a short handle. [open] (0..1) spreads it (1 = wide open, for
/// a swing); [white] is the hit flash.
void drawPaperFan(Canvas canvas,
    {double open = 0.6, double alpha = 1, bool white = false, double length = 30, int pleats = 6, double? spread}) {
  spread ??= 0.5 + 1.2 * open; // radians from one side to the other
  final fill = Paint()..color = (white ? const Color(0xFFFFFFFF) : fanPaper).withValues(alpha: alpha);
  final edge = Paint()
    ..color = fanEdge.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  const pivot = Offset(0, 10);
  final fan = Path()..moveTo(pivot.dx, pivot.dy);
  for (var i = 0; i <= pleats; i++) {
    final a = -pi / 2 - spread / 2 + spread * i / pleats;
    fan.lineTo(pivot.dx + cos(a) * length, pivot.dy + sin(a) * length);
  }
  fan.close();
  canvas.drawPath(fan, fill);
  for (var i = 0; i <= pleats; i++) {
    final a = -pi / 2 - spread / 2 + spread * i / pleats;
    canvas.drawLine(pivot, pivot + Offset(cos(a), sin(a)) * length, edge); // the folds
  }
  canvas.drawLine(pivot, pivot + const Offset(0, 8), edge..strokeWidth = 4); // the handle
}

/// The paper fan wide open in a swing, as big as the area its wind covers
/// (Fighter.attackBox for a fan): a half circle in front of the body, from
/// [Fighter.fanHeightMargin] above the head to as far below the feet, reaching
/// [Fighter.fanReach] past the front. Drawn in the fighter's feet space
/// (unscaled design units, forward = +x); [grow] 0..1 opens it.
const double _swingFront = Fighter.bodyWidth / 2 / fighterScale; // the body's front edge
const double _swingRadius = Fighter.fanReach / fighterScale; // 120: forward to the box's front...
const double _swingMiddle = -Fighter.bodyHeight / 2 / fighterScale; // ...and from mid-body up and down to its top and bottom

/// Where the fully open swinging fan is drawn in the world (the rectangle
/// around its half circle), for [f] facing as it does now.
Rect swingingFanBounds(Fighter f) {
  final dir = f.facingRight ? 1.0 : -1.0;
  final pivot = Offset(f.position.x + dir * _swingFront * fighterScale, f.position.y + _swingMiddle * fighterScale);
  final r = _swingRadius * fighterScale;
  return Rect.fromPoints(pivot.translate(0, -r), pivot.translate(dir * r, r));
}

void drawSwingingFan(Canvas canvas, {double grow = 1, double alpha = 1, bool white = false}) {
  const front = _swingFront, middle = _swingMiddle, radius = _swingRadius;
  canvas.save();
  canvas.translate(front, middle);
  canvas.rotate(pi / 2); // drawPaperFan opens upwards: turn it to open forwards
  canvas.translate(0, -10); // (its pivot sits 10 below the origin)
  drawPaperFan(canvas, length: radius * grow, pleats: 12, spread: pi * (0.4 + 0.6 * grow), alpha: alpha, white: white);
  canvas.restore();
}

const Color jetPaper = Color(0xFFEFE6D6);
const Color jetFlame = Color(0xFFFF8A3D);
const Color fuelGreen = Color(0xFF7BD389);

/// A paper-rocket backpack centred on (0, 0), nose up: a rolled body with
/// two fins, a fuel strip down its side ([fuel] 0..1, null: none shown) and,
/// while it fires, a flickering paper flame ([flame] 0..1) out of the bottom.
void drawJetpack(Canvas canvas, {double? fuel, double flame = 0, double alpha = 1, bool white = false}) {
  if (ArtStyle.folded) return foldedJetpack(canvas, fuel: fuel, flame: flame, alpha: alpha, white: white);
  final paper = Paint()..color = (white ? const Color(0xFFFFFFFF) : jetPaper).withValues(alpha: alpha);
  final line = Paint()
    ..color = stickLines.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  final body = RRect.fromRectAndRadius(const Rect.fromLTWH(-9, -20, 18, 36), const Radius.circular(8));
  if (flame > 0) {
    final h = 14 + 16 * flame;
    final fire = Path()
      ..moveTo(-7, 16)
      ..lineTo(0, 16 + h)
      ..lineTo(7, 16)
      ..close();
    canvas.drawPath(fire, Paint()..color = jetFlame.withValues(alpha: alpha * 0.9));
    canvas.drawPath(
        Path()
          ..moveTo(-3, 16)
          ..lineTo(0, 16 + h * 0.6)
          ..lineTo(3, 16)
          ..close(),
        Paint()..color = const Color(0xFFFFE08A).withValues(alpha: alpha));
  }
  for (final side in [-1.0, 1.0]) {
    canvas.drawPath(
        Path()
          ..moveTo(9 * side, 6)
          ..lineTo(15 * side, 18)
          ..lineTo(9 * side, 16)
          ..close(),
        paper); // a fin
  }
  canvas.drawRRect(body, paper);
  canvas.drawRRect(body, line);
  canvas.drawLine(const Offset(-9, -6), const Offset(9, -6), line); // a fold
  if (fuel != null) {
    canvas.drawRect(const Rect.fromLTWH(-4, -14, 8, 26), Paint()..color = const Color(0xFF3A3328).withValues(alpha: alpha * 0.6));
    canvas.drawRect(Rect.fromLTWH(-4, -14 + 26 * (1 - fuel), 8, 26 * fuel), Paint()..color = fuelGreen.withValues(alpha: alpha));
  }
}

const Color minePaper = Color(0xFFD8D2C4);

/// A small folded paper pressure mine centred on (0, 0): a flat
/// eight-pointed paper star on a disc. [alpha] fades it (once set down it
/// lies flat and faint); [blink] (0..1) lights it up as it arms. ([armed] and
/// [clock]: the folded mine's light blinks while armed.)
void drawPaperMine(Canvas canvas, {double alpha = 1, double blink = 0, bool armed = false, double clock = 0}) {
  if (ArtStyle.folded) return foldedMine(canvas, alpha: alpha, blink: blink, armed: armed, clock: clock);
  final c = Color.lerp(minePaper, bombFuseRed, blink)!;
  canvas.drawOval(const Rect.fromLTWH(-20, -5, 40, 10), Paint()..color = c.withValues(alpha: alpha));
  final star = Path();
  for (var i = 0; i < 16; i++) {
    final a = i * pi / 8;
    final r = i.isEven ? 16.0 : 9.0;
    final p = Offset(cos(a) * r, sin(a) * r * 0.3 - 3);
    i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
  }
  star.close();
  canvas.drawPath(star, Paint()..color = c.withValues(alpha: alpha * 0.8));
  canvas.drawPath(
      star,
      Paint()
        ..color = stickLines.withValues(alpha: alpha * 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
}

/// A pack of three paper mines stacked on top of each other, centred on
/// (0, 0) (about 40 x 26): how a mine pickup looks on the floor.
void drawMinePack(Canvas canvas) {
  if (ArtStyle.folded) return foldedMinePack(canvas);
  for (var i = 0; i < 3; i++) {
    canvas.save();
    canvas.translate(i == 1 ? 2 : -1, 8 - i * 8); // the bottom one first, each a little off-centre
    canvas.scale(0.85);
    drawPaperMine(canvas);
    canvas.restore();
  }
}

/// The colour of each kind of item's paper (the ball it crumples into when thrown away).
const Map<ItemKind, Color> itemPaper = {
  ItemKind.stick: stickPaper,
  ItemKind.bomb: bombPaper,
  ItemKind.darts: dartPaper,
  ItemKind.fan: fanPaper,
  ItemKind.jetpack: jetPaper,
  ItemKind.mine: minePaper,
  ItemKind.gasCan: canPaper,
  ItemKind.saw: sawPaper,
};

/// How each kind of item is drawn, centred on (0, 0) at the first version's size.
const Map<ItemKind, void Function(Canvas)> itemDrawing = {
  ItemKind.stick: drawPaperStick,
  ItemKind.bomb: drawPaperBomb,
  ItemKind.darts: drawDartBundle,
  ItemKind.fan: drawPaperFan,
  ItemKind.jetpack: drawJetpack,
  ItemKind.mine: drawMinePack,
  ItemKind.gasCan: drawGasCan,
  ItemKind.saw: drawPaperSaw,
};

// --- The paper chainsaw (on the floor and in the hand) ---
const Color sawPaper = Color(0xFFE9A23B); // orange folded paper body...
const Color sawFolds = Color(0xFFA86E1F); // ...with darker folds
const Color sawBlade = Color(0xFFE4E1DA); // a pale grey paper blade
const Color sawTeeth = Color(0xFF8E897E); // zig-zag paper teeth

/// The paper chainsaw's shape, in its own drawing units (x fighterScale gives
/// game pixels), before [sawCentre] moves it onto (0, 0): the blade runs from
/// x [sawBladeStart] to [sawBladeEnd] (teeth included, nothing past it; 45 px
/// long, Fighter.sawBladeLength), 16 tall with the teeth; the body and handle
/// sit behind it, from x -28. The floor pickup and the held saw are the same drawing.
const double sawBladeStart = -6;
const double sawBladeEnd = sawBladeStart + Fighter.sawBladeLength / fighterScale; // (54)
const double sawArtWidth = sawBladeEnd + 28; // the whole shape, body to blade tip (82)...
const double sawArtHeight = 29; // ...and handle top (-18.25) to body bottom (10.75)
const Offset sawCentre = Offset(sawBladeEnd - sawArtWidth / 2, -3.75); // the middle of that shape (13, -3.75), drawn at (0, 0)

/// A cartoony folded-paper chainsaw centred on (0, 0), [sawArtWidth] x
/// [sawArtHeight], the blade pointing forward (+x): a boxy body with a loop
/// handle on top and a rounded blade with zig-zag teeth along both edges.
/// [spin] (seconds it has been running) moves the teeth along; [white] is the hit flash.
void drawPaperSaw(Canvas canvas, {double spin = 0, double alpha = 1, bool white = false}) {
  if (ArtStyle.folded) return foldedSaw(canvas, spin: spin, alpha: alpha, white: white);
  Color a(Color c) => (white ? const Color(0xFFFFFFFF) : c).withValues(alpha: alpha);
  canvas.save();
  canvas.translate(-sawCentre.dx, -sawCentre.dy);
  const bladeEnd = sawBladeEnd;
  final fold = Paint()
    ..color = a(sawFolds)
    ..strokeWidth = 1.5
    ..style = PaintingStyle.stroke;
  // The blade, behind the body.
  final blade = RRect.fromRectAndRadius(const Rect.fromLTRB(sawBladeStart, -5, bladeEnd, 5), const Radius.circular(5));
  canvas.drawRRect(blade, Paint()..color = a(sawBlade));
  // Teeth along the top and bottom edge, moving forward along the top while it runs.
  final teeth = Path();
  const gap = 5.0;
  final shift = (spin * 90) % gap;
  for (var x = -4.0 + shift; x + gap <= bladeEnd; x += gap) {
    teeth
      ..moveTo(x, -5)
      ..lineTo(x + gap / 2, -8)
      ..lineTo(x + gap, -5)
      ..moveTo(x, 5)
      ..lineTo(x + gap / 2, 8)
      ..lineTo(x + gap, 5);
  }
  canvas.drawPath(
      teeth,
      Paint()
        ..color = a(sawTeeth)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke);
  canvas.drawRRect(blade, fold..color = a(sawTeeth));
  // The body and its folds.
  final body = RRect.fromRectAndRadius(const Rect.fromLTWH(-28, -10, 26, 20), const Radius.circular(3));
  canvas.drawRRect(body, Paint()..color = a(sawPaper));
  canvas.drawRRect(body, fold..color = a(sawFolds));
  canvas.drawLine(const Offset(-20, -10), const Offset(-14, 10), fold);
  // The loop handle on top.
  canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-25, -17, 16, 9), const Radius.circular(4)),
      Paint()
        ..color = a(sawFolds)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke);
  canvas.restore();
}

const Color canPaper = Color(0xFFE0574F); // red folded paper...
const Color canFolds = Color(0xFF9E3A34); // ...with darker folds
const Color canBand = Color(0xFFF3E9D2); // a cream band round the middle
const Color gasDark = Color(0xFF2A2433); // spilled gasoline: a dark strip...
const Color gasShine = Color(0xFFB7A8FF); // ...with a shiny streak
const Color flameOrange = Color(0xFFFF8A3D);
const Color flameYellow = Color(0xFFFFD25A);
const Color ashGrey = Color(0xFF8C8680);

/// A boxy folded paper gas can centred on (0, 0), about 32 x 40: a handle
/// on top and a little spout at the front (the +x side). [white] for the hit flash.
void drawGasCan(Canvas canvas, {double alpha = 1, bool white = false}) {
  if (ArtStyle.folded) return foldedGasCan(canvas, alpha: alpha, white: white);
  final paper = Paint()..color = (white ? const Color(0xFFFFFFFF) : canPaper).withValues(alpha: alpha);
  final fold = Paint()
    ..color = canFolds.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  // The spout: a short tube up and forward from the top front corner.
  final spout = Path()
    ..moveTo(8, -12)
    ..lineTo(17, -22)
    ..lineTo(20, -19)
    ..lineTo(12, -9)
    ..close();
  canvas.drawPath(spout, paper);
  canvas.drawPath(spout, fold);
  // The body, with a slanted top fold.
  final body = Path()
    ..moveTo(-13, -10)
    ..lineTo(-6, -16)
    ..lineTo(13, -16)
    ..lineTo(13, 20)
    ..lineTo(-13, 20)
    ..close();
  canvas.drawPath(body, paper);
  canvas.drawRect(const Rect.fromLTWH(-13, 0, 26, 7), Paint()..color = canBand.withValues(alpha: alpha));
  canvas.drawPath(body, fold);
  canvas.drawLine(const Offset(-13, -10), const Offset(13, -10), fold); // the top fold
  // The handle: an arch over the back of the top.
  canvas.drawArc(const Rect.fromLTWH(-9, -24, 12, 14), pi, pi, false, fold..strokeWidth = 3);
}

/// How a fighter looks. Only drawing lives here: nothing in this file changes
/// the hitboxes or the rules in fighter.dart.
///
/// Drawing happens in "feet space": (0, 0) is the middle of the fighter's
/// feet, x points the way the fighter faces and y goes up as it gets more
/// negative. Feet space is at the first version's size (an 80 x 160 body):
/// the whole fighter is then scaled by [fighterScale] around the feet. The base class works out the pose (lean, stretch, bob, where the
/// fist is) and each character class only draws its own shapes.
abstract class FighterArt {
  // --- Tuning numbers for the animations ---
  static const double breathAmount = 0.03; // idle: scale 1.0 to 1.03
  static const double breathsPerSecond = 1.0;
  static const double walkBobHeight = 5; // pixels
  static const double walkBobsPerSecond = 2.5;
  static const double windupLean = -0.10; // radians, negative = leaning back
  static const double attackLean = 0.08;
  static const double attackStretch = 1.12; // body stretches forward when the hit is active
  static const double dashLean = 0.14;
  static const double stunWobble = 0.12; // radians each way
  static const double stunWobblesPerSecond = 6;
  static const double defeatFadeTime = 0.5; // starts after the white hit flash
  static const double defeatDrift = 60; // how far the pieces fly apart, in pixels
  static const double afterimageEvery = 0.035; // seconds between dash afterimages
  static const double afterimageLife = 0.12;
  static const int afterimageCount = 3;
  static const double restReach = 4; // fist sticks out this far when not attacking
  static const Offset sawOffset = Offset(14 + 13, -2 - 3.75); // the held chainsaw's middle (sawCentre), from the fist: its blade starts where Fighter.sawBladeArt does
  static const double jumpLean = 0.05; // radians forward while in the air
  static const double jumpStretch = 0.12; // taller by this much at take-off
  static const double jumpTuck = 0.08; // shorter by this much at the top of the jump
  static const double landSquash = 0.15; // shorter by this much just after landing
  static const double landSquashTime = 0.12; // seconds to spring back
  static const double shadowWidth = 76; // pixels, when standing on the floor
  static const double shadowHeight = 12;
  static const double shadowAlpha = 0.5;
  static const double shadowMinSize = 0.45; // shadow shrinks to this at the top of a jump
  static const double stickRestAngle = -0.6; // radians: held stick points forward and up
  static const double stickRaisedAngle = -1.8; // raised back over the shoulder at the end of the windup
  static const double crumpleTime = 0.3; // seconds for a broken stick to drop and fade
  static const double crumpleBallSize = 7; // radius of the little paper ball at the end
  static const double throwReach = 26; // the fist swings this much further forward when throwing...
  static const double throwLift = 34; // ...and this much higher
  static const Offset bombInHand = Offset(-8, -bombSize / 2 - 2); // held bomb's middle, from the fist tip (raised a little)
  static const Offset dartInHand = Offset(2, -10); // held dart's middle, from the fist tip
  static const double dartPipSize = 3.5; // dots above the hand: darts left (mines left in the pack too)
  static const double dartPipGap = 10;

  static const Color eyeColor = Color(0xFF0E1A2B);

  double _clock = 0;
  double _defeatTime = 0;
  double _sinceAfterimage = afterimageEvery;
  bool _wasAirborne = false;
  double _crumpleAge = crumpleTime; // >= crumpleTime: no crumple showing
  Offset _stickCentre = Offset.zero; // where the held stick was last drawn (feet space)
  double _landLeft = 0; // landing squash time still to go
  final List<_Afterimage> _afterimages = [];

  // --- What each character draws ---

  /// Draw the body: legs, torso, head and eye (not the fist).
  /// [drift] goes from 0 to 1 while the defeated fighter falls apart.
  void drawBody(Canvas canvas, ArtColors colors, double drift);

  /// Draw the arm and fist, with the fist's front tip at [tip].
  void drawFist(Canvas canvas, Offset tip, ArtColors colors, double drift);

  // --- Shared animation code ---

  void update(double dt, Fighter f) {
    _clock += dt;

    // The pieces only start drifting once the white hit flash is over.
    if (f.state == FighterState.defeated) {
      if (!f.isFlashing) _defeatTime += dt;
    } else {
      _defeatTime = 0;
    }

    if (_crumpleAge < crumpleTime) _crumpleAge += dt;

    // Landing squash: starts the moment the feet touch the floor.
    if (_landLeft > 0) _landLeft -= dt;
    if (_wasAirborne && !f.isAirborne && f.state != FighterState.defeated) _landLeft = landSquashTime;
    _wasAirborne = f.isAirborne;

    // Dash afterimages: drop a copy every few frames, each one fades out.
    for (final a in _afterimages) {
      a.age += dt;
    }
    _afterimages.removeWhere((a) => a.age >= afterimageLife);
    if (f.state == FighterState.dashing) {
      _sinceAfterimage += dt;
      if (_sinceAfterimage >= afterimageEvery) {
        _sinceAfterimage = 0;
        _afterimages.add(_Afterimage(f.position.x));
        if (_afterimages.length > afterimageCount) _afterimages.removeAt(0);
      }
    } else {
      _sinceAfterimage = afterimageEvery; // next dash leaves one straight away
    }
  }

  /// The stick broke (used up or knocked away): show it crumpling where it was.
  void crumpleStick() => _crumpleAge = 0;

  /// A punch (or swing) of this fighter's landed or was blocked ([landed]: it
  /// knocked the other fighter out). Only art styles with an impact star use it (see lib/game/folded/).
  /// [at]: where it touched (feet space: forward, up negative), for a star right there (the stick meeting the other fighter).
  void impact({bool landed = false, Offset? at}) {}

  /// This fighter's shield stopped a hit. Only art styles that light their
  /// shield up use it (see lib/game/folded/).
  void blocked() {}

  /// This fighter's dash just shoved the other one. Only art styles with a
  /// shoulder-charge pose use it (see lib/game/folded/).
  void shoveLanded() {}

  /// The round is over (a knockout or time-out: the round-over or match-over
  /// pause). The match sets it every frame; fighters aren't stepped then, so
  /// their state stays as it was at the end. Only art styles with springy
  /// poses use it, to ease back to their guard (drawing only).
  bool roundOver = false;

  /// The classic look's winner dance: just a bounce, this high (feet units).
  static const double danceBounce = 18;

  // --- For other art styles (lib/game/folded/): the shared timers and the held items, drawn as here ---

  /// Seconds the art has been running.
  double get clock => _clock;

  /// 0 while standing; 0 -> 1 as a knocked-out fighter fades (after its white flash).
  double get defeatProgress => (_defeatTime / defeatFadeTime).clamp(0.0, 1.0);

  /// 1 just after landing, back to 0 over [landSquashTime].
  double get landSquashLeft => _landLeft > 0 ? _landLeft / landSquashTime : 0;

  /// Where the fist reaches when the attack is active (feet space, past the body's front): see [_fullReach].
  double fullReach(Fighter f) => _fullReach(f);

  /// The soft oval on the floor under the fighter (feet space).
  void drawGroundShadow(Canvas canvas, Fighter f, double opacity) => _drawShadow(canvas, f, opacity);

  /// The jetpack on the back (feet space), drawn behind the body.
  void drawJetpackOnBack(Canvas canvas, Fighter f, double alpha) {
    if (!f.holdsJetpack) return;
    final front = f.size.x / 2 / fighterScale, fistY = -f.size.y * 0.625 / fighterScale;
    canvas.save();
    canvas.translate(-front - 4, fistY + 6);
    final flicker = f.thrusting ? 0.6 + 0.4 * sin(_clock * 40) : 0.0;
    drawJetpack(canvas, fuel: f.jetFuel / Fighter.jetFuelTime, flame: flicker, alpha: alpha, white: f.isFlashing);
    canvas.restore();
  }

  /// The held items (not the jetpack or the chainsaw) around the front fist's tip [tip] (feet space).
  /// [attacking]: only the stick and the fan show, as while a classic fighter attacks.
  void drawHeldItems(Canvas canvas, Fighter f, Offset tip, {required bool attacking, required double stickAngle, double alpha = 1}) {
    if (f.holdsStick) _drawHeldStick(canvas, f, tip, stickAngle, alpha);
    if (f.holdsFan) _drawHeldFan(canvas, f, tip, alpha);
    if (attacking) return;
    if (f.holdsBomb) _drawHeldBomb(canvas, f, tip);
    if (f.holdsDarts) _drawHeldDarts(canvas, f, tip);
    if (f.holdsMine) _drawHeldMine(canvas, f, tip);
    if (f.holdsGasCan || f.isPouring) _drawHeldGasCan(canvas, f, tip);
  }

  /// The held chainsaw at its fixed spot, exactly where it cuts (Fighter.sawBladeArt), and its fuel bar.
  void drawHeldSawAtRest(Canvas canvas, Fighter f) {
    if (!f.holdsSaw) return;
    _drawHeldSaw(canvas, f, Offset(f.size.x / 2 / fighterScale + restReach, -f.size.y * 0.625 / fighterScale));
  }

  /// A broken stick crumpling where it was held.
  void drawStickCrumple(Canvas canvas) => _drawCrumple(canvas);

  /// Where the held stick (or fan) is drawn now (its middle, feet space): a broken one crumples from there.
  /// (For art styles that draw the held items themselves.)
  set stickCrumpleAt(Offset feet) => _stickCentre = feet;

  void render(Canvas canvas, Fighter f) {
    final defeat = (_defeatTime / defeatFadeTime).clamp(0.0, 1.0);
    if (defeat >= 1) return; // fully faded out
    // (The crumple shows even while the knocked-out fighter fades.)
    final drift = 1 - (1 - defeat) * (1 - defeat); // fast at first, then slows down
    final pose = _pose(f);
    final front = f.size.x / 2 / fighterScale; // the body's front edge, in feet space
    final fistY = -f.size.y * 0.625 / fighterScale; // middle of Fighter.attackBox

    canvas.save();
    canvas.translate(f.size.x / 2, f.size.y); // move to the feet
    if (!f.facingRight) canvas.scale(-1, 1); // mirror, so "forward" is always +x
    canvas.scale(fighterScale); // the drawing is at the first version's size: shrink it around the feet
    _drawShadow(canvas, f, 1 - defeat);
    final dance = f.dance;
    if (dance != null && !f.isAirborne) canvas.translate(0, -danceBounce * sin(pi * (f.danceT * 4 / dance.length % 1)).abs()); // the winner bounces (four little bounces)

    // Dash afterimages, behind the fighter.
    for (final a in _afterimages) {
      final fade = 1 - a.age / afterimageLife;
      final colors = _colors(f, alpha: 0.45 * fade);
      canvas.save();
      canvas.translate((a.x - f.position.x) * (f.facingRight ? 1 : -1) / fighterScale, 0);
      canvas.rotate(dashLean);
      drawBody(canvas, colors, 0);
      drawFist(canvas, Offset(front + restReach, fistY), colors, 0);
      canvas.restore();
    }

    final colors = _colors(f, alpha: 1 - defeat);
    final tip = Offset(front + pose.reach, fistY - pose.fistLift);

    if (f.holdsJetpack) {
      // The paper rocket on the back (behind the body), with its fuel strip and, while it fires, a flicker of flame.
      canvas.save();
      canvas.translate(-front - 4, fistY + 6);
      final flicker = f.thrusting ? 0.6 + 0.4 * sin(_clock * 40) : 0.0;
      drawJetpack(canvas, fuel: f.jetFuel / Fighter.jetFuelTime, flame: flicker, alpha: 1 - defeat, white: f.isFlashing);
      canvas.restore();
    }

    canvas.save();
    canvas.translate(0, pose.bob);
    canvas.rotate(pose.lean); // turns around the feet
    canvas.translate((pose.stretchX - 1) * front, 0); // stretch towards the front
    canvas.scale(pose.stretchX * pose.scale * pose.widen, pose.scale * pose.stretchY / sqrt(pose.stretchX));
    drawBody(canvas, colors, drift);
    canvas.restore();

    if (pose.fistFollowsBody) {
      canvas.save();
      canvas.translate(0, pose.bob);
      canvas.rotate(pose.lean);
      canvas.scale(pose.scale);
      drawFist(canvas, tip, colors, drift);
      if (f.holdsStick) _drawHeldStick(canvas, f, tip, pose.stickAngle, 1 - defeat);
      if (f.holdsBomb) _drawHeldBomb(canvas, f, tip);
      if (f.holdsDarts) _drawHeldDarts(canvas, f, tip);
      if (f.holdsFan) _drawHeldFan(canvas, f, tip, 1 - defeat);
      if (f.holdsMine) _drawHeldMine(canvas, f, tip);
      if (f.holdsGasCan || f.isPouring) _drawHeldGasCan(canvas, f, tip);
      canvas.restore();
      // The chainsaw at the fist's rest spot, without the body's bob, lean or breathing: exactly where it cuts (Fighter.sawBladeArt).
      if (f.holdsSaw) _drawHeldSaw(canvas, f, Offset(front + restReach, fistY));
    } else {
      // While attacking, the fist (and stick or fan) are drawn exactly where the attack hitbox is.
      drawFist(canvas, tip, colors, drift);
      if (f.holdsStick) _drawHeldStick(canvas, f, tip, pose.stickAngle, 1 - defeat);
      if (f.holdsFan) _drawHeldFan(canvas, f, tip, 1 - defeat);
    }
    _drawCrumple(canvas);

    if (f.isBlocking) _drawShield(canvas, f, colors);
    canvas.restore();
  }

  _Pose _pose(Fighter f) {
    final pose = _Pose();
    switch (f.state) {
      case FighterState.idle:
        pose.scale = 1 + breathAmount * (0.5 - 0.5 * cos(2 * pi * breathsPerSecond * _clock));
      case FighterState.walking:
        pose.bob = -walkBobHeight * sin(pi * walkBobsPerSecond * _clock).abs();
      case FighterState.attacking:
        pose.fistFollowsBody = false;
        switch (f.attackPhase) {
          // With a stick, the fist goes less far: the stick reaches the end of the attack box.
          case AttackPhase.windup:
            final p = 1 - f.stateTimeLeft / f.attackWindupTime; // 0 -> 1
            pose.lean = windupLean * p;
            pose.reach = restReach - 14 * p; // pull the fist back
            pose.stickAngle = stickRestAngle + (stickRaisedAngle - stickRestAngle) * p; // raise the stick
          case AttackPhase.active:
            pose.lean = attackLean;
            pose.stretchX = attackStretch;
            pose.reach = _fullReach(f); // the full reach of the hitbox
            pose.stickAngle = 0; // straight forward, along the attack box
          case AttackPhase.recovery:
            final q = f.stateTimeLeft / f.attackRecoveryTime; // 1 -> 0
            final e = q * q * (3 - 2 * q); // smooth ease back to rest
            pose.lean = attackLean * e;
            pose.stretchX = 1 + (attackStretch - 1) * e;
            pose.reach = restReach + (_fullReach(f) - restReach) * e;
            pose.stickAngle = stickRestAngle * (1 - e);
          case null:
            break;
        }
      case FighterState.blocking:
        pose.lean = -0.03; // brace behind the shield
        pose.reach = restReach - 12;
      case FighterState.dashing:
        pose.lean = dashLean;
      case FighterState.stunned:
        pose.lean = stunWobble * sin(2 * pi * stunWobblesPerSecond * _clock);
      case FighterState.defeated:
        break;
      case FighterState.jumping:
        pose.lean = jumpLean;
      case FighterState.throwing:
        // The arm swings forward and up (the bomb or dart is already flying; the game draws it).
        final p = 1 - f.stateTimeLeft / f.throwDuration; // 0 -> 1
        pose.lean = attackLean * p;
        pose.reach = restReach + throwReach * p;
        pose.fistLift = throwLift * p;
    }

    // In the air: stretch up on take-off, tuck at the top (also during an air punch).
    if (f.isAirborne && f.state != FighterState.defeated) {
      final v = (f.verticalSpeed / Fighter.jumpSpeed).clamp(-1.0, 1.0); // -1 take-off, 0 top, +1 falling
      pose.stretchY = 1 + jumpStretch * max(0.0, -v) - jumpTuck * (1 - v.abs());
    }
    // Just landed: squash down and out, then spring back.
    if (_landLeft > 0) {
      final k = _landLeft / landSquashTime; // 1 -> 0
      pose.stretchY *= 1 - landSquash * k;
      pose.widen = 1 + landSquash * 0.6 * k;
    }
    return pose;
  }

  /// How far the fist reaches when the attack is active (in feet space): the
  /// punch's reach, or for a stick swing, short of the box end by the length of the stick.
  double _fullReach(Fighter f) {
    final reach = f.currentReach / fighterScale;
    return f.isStickSwing ? reach - stickLength + stickGrip : reach;
  }

  /// How far behind the fist tip the stick starts (where the hand grips it).
  static const double stickGrip = 10;

  /// The stick in the front hand, turning around the fist by [angle].
  void _drawHeldStick(Canvas canvas, Fighter f, Offset tip, double angle, double alpha) {
    final grip = Offset(tip.dx - stickGrip, tip.dy);
    canvas.save();
    canvas.translate(grip.dx, grip.dy);
    canvas.rotate(angle);
    canvas.translate(stickLength / 2, 0); // the stick sticks out forward from the hand
    drawPaperStick(canvas, alpha: alpha, notches: f.stickUses, white: f.isFlashing);
    canvas.restore();
    _stickCentre = grip + Offset(cos(angle), sin(angle)) * (stickLength / 2);
  }

  /// The bomb held just above the front fist.
  void _drawHeldBomb(Canvas canvas, Fighter f, Offset tip) {
    canvas.save();
    canvas.translate(tip.dx + bombInHand.dx, tip.dy + bombInHand.dy);
    drawPaperBomb(canvas, white: f.isFlashing);
    canvas.restore();
    final pip = Paint()..color = dartPaper; // a dot for each grenade left, like the darts
    for (var i = 0; i < f.bombsLeft; i++) {
      canvas.drawCircle(Offset(tip.dx - 20 + i * dartPipGap, tip.dy - 30), dartPipSize, pip);
    }
  }

  /// A dart held in the front hand, pointing forward, with a dot above
  /// the hand for each dart left in the bundle.
  void _drawHeldDarts(Canvas canvas, Fighter f, Offset tip) {
    canvas.save();
    canvas.translate(tip.dx + dartInHand.dx, tip.dy + dartInHand.dy);
    canvas.rotate(-0.25); // nose a little up
    drawPaperDart(canvas, white: f.isFlashing);
    canvas.restore();
    final pip = Paint()..color = dartPaper;
    for (var i = 0; i < f.dartsLeft; i++) {
      canvas.drawCircle(Offset(tip.dx - 20 + i * dartPipGap, tip.dy - 30), dartPipSize, pip);
    }
  }

  /// The paper fan held up in the front hand: folded at rest, spread wide in a swing.
  void _drawHeldFan(Canvas canvas, Fighter f, Offset tip, double alpha) {
    if (f.isFanSwing) {
      // Opens out over the wind-up, wide open while it can hit, folds back during the recovery.
      final left = f.stateTimeLeft;
      final grow = switch (f.attackPhase) {
        AttackPhase.windup => 1 - left / f.attackWindupTime,
        AttackPhase.recovery => left / f.attackRecoveryTime,
        _ => 1.0,
      };
      if (grow > 0.15) {
        drawSwingingFan(canvas, grow: grow.clamp(0.0, 1.0), alpha: alpha * 0.9, white: f.isFlashing);
        _stickCentre = Offset(tip.dx + 14, tip.dy - 14);
        return;
      }
    }
    canvas.save();
    canvas.translate(tip.dx + 6, tip.dy - 12);
    canvas.rotate(f.isFanSwing ? 0.9 : 0.35); // tipped forward
    drawPaperFan(canvas, open: f.isFanSwing ? 1 : 0.35, alpha: alpha, white: f.isFlashing);
    canvas.restore();
    _stickCentre = Offset(tip.dx + 14, tip.dy - 14); // a used-up fan crumples here (see [_drawCrumple])
  }

  /// The chainsaw held in the front hand, blade forward, with its fuel bar
  /// above the head. Running, paper shreds fly off the teeth. Its blade
  /// (teeth included) is exactly Fighter.sawBladeArt: [sawOffset] from the fist plus drawPaperSaw's shape.
  void _drawHeldSaw(Canvas canvas, Fighter f, Offset tip) {
    canvas.save();
    canvas.translate(tip.dx + sawOffset.dx, tip.dy + sawOffset.dy);
    drawPaperSaw(canvas, spin: f.sawRunning ? _clock : 0, white: f.isFlashing); // (the same size as on the floor; its blade is Fighter.sawBladeArt)
    final bladeEnd = sawBladeEnd - sawCentre.dx; // (the tip, from the saw's middle)
    if (f.sawRunning) {
      final shred = _sawShred;
      for (var i = 0; i < 5; i++) {
        final t = (_clock * 3 + i / 5) % 1; // each shred flies off and fades, one after another
        final p = Offset(bladeEnd - 20 + t * 30, (i.isEven ? -1 : 1) * (6 + t * 22) + sin(i * 2.3) * 4); // (off the teeth near its tip: just paper, they hurt nobody)
        canvas.drawRect(Rect.fromCenter(center: p, width: 4, height: 3), shred..color = sawBlade.withValues(alpha: 1 - t));
      }
    }
    canvas.restore();
    // The fuel bar over the head (like the jetpack's strip, lying flat).
    const w = 40.0, top = -186.0;
    canvas.drawRect(const Rect.fromLTWH(-w / 2, top, w, 6), _fuelBack);
    canvas.drawRect(Rect.fromLTWH(-w / 2, top, w * f.sawFuel / Fighter.sawFuelTime, 6), _fuelFill);
  }

  // (Made once and reused every frame.)
  static final Paint _sawShred = Paint(), _fuelBack = Paint()..color = const Color(0x993A3328), _fuelFill = Paint()..color = fuelGreen;
  static final Paint _shadowPaint = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

  /// The gas can held in the front hand: upright when full, tipped forward
  /// with drips falling from the spout while it pours.
  void _drawHeldGasCan(Canvas canvas, Fighter f, Offset tip) {
    canvas.save();
    canvas.translate(tip.dx + 6, tip.dy - 4);
    if (f.isPouring) {
      final drip = Paint()..color = gasDark.withValues(alpha: 0.85);
      for (var i = 0; i < 3; i++) {
        final fall = ((_clock * 3 + i / 3) % 1) * 45; // drops falling straight down from the tipped spout
        canvas.drawCircle(Offset(22, 3 + fall), 2.5, drip);
      }
      canvas.rotate(0.9); // tipped forward
    }
    canvas.scale(0.8);
    drawGasCan(canvas, white: f.isFlashing);
    canvas.restore();
  }

  /// A mine held in the front hand, with a dot above the hand for each
  /// mine left in the pack (like the darts).
  void _drawHeldMine(Canvas canvas, Fighter f, Offset tip) {
    canvas.save();
    canvas.translate(tip.dx + 4, tip.dy - 6);
    canvas.scale(0.8);
    drawPaperMine(canvas);
    canvas.restore();
    final pip = Paint()..color = minePaper;
    for (var i = 0; i < f.minesLeft; i++) {
      canvas.drawCircle(Offset(tip.dx - 20 + i * dartPipGap, tip.dy - 30), dartPipSize, pip);
    }
  }

  /// Where a held bomb's middle is in the world (standing still, no pose):
  /// the game starts a thrown bomb's drawing from here.
  static Offset heldBombPosition(Fighter f) {
    final forward = f.size.x / 2 + (restReach + bombInHand.dx) * fighterScale;
    return Offset(f.position.x + (f.facingRight ? forward : -forward),
        f.position.y - f.size.y * 0.625 + bombInHand.dy * fighterScale);
  }

  /// A broken stick: the tube squashes into a little paper ball, which drops
  /// to the floor and fades out.
  void _drawCrumple(Canvas canvas) {
    if (_crumpleAge >= crumpleTime) return;
    final t = _crumpleAge / crumpleTime; // 0 -> 1
    final fade = 1 - t;
    final y = _stickCentre.dy * (1 - t * t); // falls towards the floor (y = 0)
    final squash = (t * 3).clamp(0.0, 1.0); // 0 = tube, 1 = ball (in the first third)
    if (squash < 1) {
      canvas.save();
      canvas.translate(_stickCentre.dx, y);
      const ball = crumpleBallSize * 2;
      canvas.scale(1 + (ball / stickLength - 1) * squash, 1 + (ball / stickThickness - 1) * squash);
      drawPaperStick(canvas, alpha: fade);
      canvas.restore();
    } else {
      if (ArtStyle.folded) return foldedPaperBall(canvas, Offset(_stickCentre.dx, y), crumpleBallSize, alpha: fade);
      canvas.drawCircle(Offset(_stickCentre.dx, y), crumpleBallSize, Paint()..color = stickPaper.withValues(alpha: fade));
    }
  }

  /// A soft oval on the floor under the fighter. It gets smaller and fainter
  /// the higher the fighter is, so players can judge where it will land.
  void _drawShadow(Canvas canvas, Fighter f, double opacity) {
    const peak = Fighter.jumpSpeed * Fighter.jumpSpeed / (2 * Fighter.gravity); // top of a jump
    final h = f.heightAboveGround.clamp(0.0, peak); // on the floor or the ledge below
    final k = 1 - (1 - shadowMinSize) * h / peak; // 1 on the floor, shadowMinSize at the top
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, h / fighterScale), width: shadowWidth * k, height: shadowHeight * k),
      _shadowPaint..color = const Color(0xFF000000).withValues(alpha: shadowAlpha * k * opacity),
    );
  }

  ArtColors _colors(Fighter f, {required double alpha}) {
    var main = f.color;
    if (f.isFlashing) {
      main = const Color(0xFFFFFFFF);
    } else if (f.state == FighterState.stunned) {
      main = Color.lerp(main, const Color(0xFF000000), 0.35)!;
    } else if (f.state == FighterState.dashing) {
      main = Color.lerp(main, const Color(0xFFFFFFFF), 0.3)!;
    } else if (f.state == FighterState.defeated) {
      main = Color.lerp(main, const Color(0xFF607D8B), 0.5)!;
    }
    final dark = f.isFlashing ? main : Color.lerp(main, const Color(0xFF000000), 0.3)!;
    final light = f.isFlashing ? main : Color.lerp(main, const Color(0xFFFFFFFF), 0.35)!;
    Color a(Color c) => c.withValues(alpha: c.a * alpha);
    return ArtColors(main: a(main), dark: a(dark), light: a(light), eye: a(eyeColor));
  }

  /// A tall glowing hexagon just in front of the body.
  void _drawShield(Canvas canvas, Fighter f, ArtColors colors) {
    final cx = f.size.x / 2 / fighterScale + 18;
    final cy = -f.size.y / 2 / fighterScale;
    const rx = 16.0, ry = 66.0;
    final hex = Path()
      ..moveTo(cx, cy - ry)
      ..lineTo(cx + rx, cy - ry / 2)
      ..lineTo(cx + rx, cy + ry / 2)
      ..lineTo(cx, cy + ry)
      ..lineTo(cx - rx, cy + ry / 2)
      ..lineTo(cx - rx, cy - ry / 2)
      ..close();
    final pulse = 0.75 + 0.25 * sin(2 * pi * 3 * _clock); // the glow shimmers a little
    final glow = colors.light;
    canvas.drawPath(
        hex,
        Paint()
          ..color = glow.withValues(alpha: 0.6 * pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawPath(hex, Paint()..color = glow.withValues(alpha: 0.25));
    canvas.drawPath(
        hex,
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round);
  }

  /// Draw one piece of the body. When defeated ([drift] > 0) the piece moves
  /// away from the body in direction [dir].
  void part(Canvas canvas, double drift, Offset dir, void Function() draw) {
    if (drift == 0) return draw();
    canvas.save();
    canvas.translate(dir.dx * drift * defeatDrift, dir.dy * drift * defeatDrift);
    draw();
    canvas.restore();
  }

  static Path triangle(Offset a, Offset b, Offset c) => Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy)
    ..lineTo(c.dx, c.dy)
    ..close();
}

/// Player 1: angular, made of triangles, with a diamond head.
class PrismArt extends FighterArt {
  @override
  void drawBody(Canvas canvas, ArtColors colors, double drift) {
    final t = FighterArt.triangle;
    // Legs: two tall triangles.
    part(canvas, drift, const Offset(-0.8, 0.2), () {
      canvas.drawPath(t(const Offset(-34, 0), const Offset(-8, 0), const Offset(-18, -64)), Paint()..color = colors.dark);
    });
    part(canvas, drift, const Offset(0.8, 0.2), () {
      canvas.drawPath(t(const Offset(8, 0), const Offset(34, 0), const Offset(18, -64)), Paint()..color = colors.main);
    });
    // Torso: a big upside-down triangle with a light facet in it.
    part(canvas, drift, const Offset(-0.2, -0.3), () {
      canvas.drawPath(t(const Offset(-40, -128), const Offset(40, -128), const Offset(0, -46)), Paint()..color = colors.main);
      canvas.drawPath(t(const Offset(4, -124), const Offset(34, -124), const Offset(8, -88)), Paint()..color = colors.light);
    });
    // Head: a diamond, with a triangle eye on the side it faces.
    part(canvas, drift, const Offset(0.1, -1), () {
      final head = Path()
        ..moveTo(0, -160)
        ..lineTo(15, -144)
        ..lineTo(0, -128)
        ..lineTo(-15, -144)
        ..close();
      canvas.drawPath(head, Paint()..color = colors.light);
      canvas.drawPath(t(const Offset(3, -149), const Offset(12, -144), const Offset(3, -139)), Paint()..color = colors.eye);
    });
  }

  @override
  void drawFist(Canvas canvas, Offset tip, ArtColors colors, double drift) {
    part(canvas, drift, const Offset(1, -0.4), () {
      final base = tip.dx - 26;
      // Arm: a thin wedge from the shoulder to the fist.
      canvas.drawPath(
          FighterArt.triangle(const Offset(10, -126), const Offset(22, -108), Offset(base, tip.dy)), Paint()..color = colors.dark);
      // Fist: a sharp triangle pointing forward.
      canvas.drawPath(
          FighterArt.triangle(Offset(base, tip.dy - 12), tip, Offset(base, tip.dy + 12)), Paint()..color = colors.light);
    });
  }
}

/// Player 2: round, made of circles and rounded rectangles, with a circle head.
class EmberArt extends FighterArt {
  @override
  void drawBody(Canvas canvas, ArtColors colors, double drift) {
    // Legs: two rounded bars.
    part(canvas, drift, const Offset(-0.8, 0.2), () {
      canvas.drawRRect(RRect.fromLTRBR(-30, -58, -10, 0, const Radius.circular(10)), Paint()..color = colors.dark);
    });
    part(canvas, drift, const Offset(0.8, 0.2), () {
      canvas.drawRRect(RRect.fromLTRBR(10, -58, 30, 0, const Radius.circular(10)), Paint()..color = colors.main);
    });
    // Torso: a soft rounded block with a glowing round core.
    part(canvas, drift, const Offset(-0.2, -0.3), () {
      canvas.drawRRect(RRect.fromLTRBR(-36, -126, 36, -50, const Radius.circular(26)), Paint()..color = colors.main);
      canvas.drawCircle(const Offset(6, -90), 13, Paint()..color = colors.light);
    });
    // Head: a circle, with a round eye on the side it faces.
    part(canvas, drift, const Offset(0.1, -1), () {
      canvas.drawCircle(const Offset(0, -143), 17, Paint()..color = colors.light);
      canvas.drawCircle(const Offset(8, -145), 4.5, Paint()..color = colors.eye);
    });
  }

  @override
  void drawFist(Canvas canvas, Offset tip, ArtColors colors, double drift) {
    part(canvas, drift, const Offset(1, -0.4), () {
      const r = 13.0;
      final centre = Offset(tip.dx - r, tip.dy);
      // Arm: a thick line with round ends.
      canvas.drawLine(
          const Offset(16, -112),
          centre,
          Paint()
            ..color = colors.dark
            ..strokeWidth = 10
            ..strokeCap = StrokeCap.round);
      // Fist: a circle whose front edge is at the tip.
      canvas.drawCircle(centre, r, Paint()..color = colors.light);
    });
  }
}

/// The colours to draw one copy of a fighter with (already tinted and faded).
class ArtColors {
  const ArtColors({required this.main, required this.dark, required this.light, required this.eye});
  final Color main;
  final Color dark;
  final Color light;
  final Color eye;
}

class _Pose {
  double lean = 0; // radians, positive leans forward
  double scale = 1; // breathing
  double stretchX = 1; // body stretch towards the front
  double stretchY = 1; // taller (>1) or squashed (<1), from the feet up
  double widen = 1; // wider on both sides (landing squash)
  double stickAngle = FighterArt.stickRestAngle; // radians, the held stick around the fist
  double bob = 0; // pixels, negative is up
  double reach = FighterArt.restReach; // how far the fist tip is past the body front
  double fistLift = 0; // pixels the fist is raised (throwing)
  bool fistFollowsBody = true;
}

class _Afterimage {
  _Afterimage(this.x);
  final double x; // where the fighter was (world x)
  double age = 0;
}
