import 'dart:math';
import 'dart:ui';

import '../fighter.dart';
import '../fighter_art.dart';

// Task 7.1b: holding items (drawing only). Each held item has a grip point
// (where the fist closes on it, in the item's own drawing units) and is drawn
// in the hand's frame, so it turns with the hand; the fist is drawn over it.
// Each item also has a carry pose for the arm that holds it while it isn't
// being used. Angles are in degrees from straight down, forward positive (as
// the skeleton's): an item's "axis" is its drawing's +x direction.

/// What the fighter has in its hands, as the folded art draws it.
enum HeldItem { none, stick, grenade, darts, fan, gasCan, mines, saw, jetpack }

/// The item [f] holds (one at a time; a gas can that is pouring still counts).
HeldItem heldItemOf(Fighter f) {
  if (f.holdsSaw) return HeldItem.saw;
  if (f.holdsStick) return HeldItem.stick;
  if (f.holdsFan) return HeldItem.fan;
  if (f.holdsBomb) return HeldItem.grenade;
  if (f.holdsDarts) return HeldItem.darts;
  if (f.holdsGasCan || f.isPouring) return HeldItem.gasCan;
  if (f.holdsMine) return HeldItem.mines;
  if (f.holdsJetpack) return HeldItem.jetpack;
  return HeldItem.none;
}

/// How one item is held: in which hand, where the fist grips it, the arm's carry pose (upper arm, forearm) and
/// the angle its axis points at when the arm is in that pose.
class Grip {
  const Grip({required this.front, required this.grip, required this.upper, required this.fore, required this.axis});

  /// true: the front hand; false: the back hand.
  final bool front;

  /// Where the fist holds it, in the item's own drawing units.
  final Offset grip;

  /// The holding arm's carry pose.
  final double upper, fore;

  /// Where the item's axis points (from straight down) while the arm is in the carry pose.
  final double axis;

  /// How far the item is turned from the forearm: it keeps this as the hand moves.
  double get turn => fore - axis;
}

/// The stick: gripped near its lower third, resting back over the shoulder at about 45 degrees.
const Grip stickGrip = Grip(front: true, grip: Offset(-stickLength / 6, 0), upper: 25, fore: 165, axis: 225);

/// How far the stick reaches past the fist's grip (its long end, two thirds of it).
const double stickBeyondGrip = stickLength * 2 / 3;

/// The grenade: in the palm, at chest height, upright.
const Grip grenadeGrip = Grip(front: true, grip: Offset(0, 16), upper: 20, fore: 120, axis: 90);

/// The darts: a little fan of them between the fingers, at chest height, pointing forward.
const Grip dartsGrip = Grip(front: true, grip: Offset.zero, upper: 20, fore: 110, axis: 90);

/// The fan, folded: held up by its handle, tipped a little forward.
const Grip fanGrip = Grip(front: true, grip: Offset(0, 16), upper: 30, fore: 150, axis: 70);

/// The gas can: hanging by its handle from the back hand, the arm held back so the can shows behind the body.
const Grip gasCanGrip = Grip(front: false, grip: Offset(-3, -21), upper: -35, fore: -25, axis: 90);

/// Pouring: the can in the front hand, tipped forward (the arm: the pour pose).
const Grip pourGrip = Grip(front: true, grip: Offset(-3, -21), upper: 70, fore: 35, axis: 38);

/// The mine pack: tucked under the back arm, carried at the hip and held back so it shows behind the body.
const Grip minesGrip = Grip(front: false, grip: Offset(0, 10), upper: -50, fore: -40, axis: 90);

/// The pouring can's spout tip, in the can's drawing units (the drips fall from here).
const Offset canSpout = Offset(18, -21);

/// How [item] is held right now (null: not in a hand: none, the jetpack, the two-handed chainsaw).
Grip? gripFor(HeldItem item, Fighter f) => switch (item) {
      HeldItem.stick => stickGrip,
      HeldItem.grenade => grenadeGrip,
      HeldItem.darts => dartsGrip,
      HeldItem.fan => fanGrip,
      HeldItem.gasCan => f.isPouring ? pourGrip : gasCanGrip,
      HeldItem.mines => minesGrip,
      HeldItem.none || HeldItem.saw || HeldItem.jetpack => null,
    };

/// The stick's axis, from straight down, at the top of the wind-up (up and back, behind the head) and at the
/// end of the follow-through (low in front). At the hit it lies along the (level) forearm.
const double stickWindupAxis = 210, stickFollowAxis = 60;

/// Draw [item] in its own units (the grip and axis as above).
void drawHeldItemShape(Canvas canvas, HeldItem item, Fighter f, {required double alpha, required double clock}) {
  final white = f.isFlashing;
  switch (item) {
    case HeldItem.stick:
      drawPaperStick(canvas, alpha: alpha, notches: f.stickUses, white: white);
    case HeldItem.grenade:
      drawPaperBomb(canvas, white: white, alpha: alpha);
    case HeldItem.darts:
      for (final turn in const [-0.3, 0.0, 0.3]) {
        canvas.save();
        canvas.rotate(turn); // fanned out between the fingers
        canvas.translate(dartLength / 2 - 4, 0);
        drawPaperDart(canvas, white: white, alpha: alpha);
        canvas.restore();
      }
    case HeldItem.fan:
      drawPaperFan(canvas, open: f.isFanSwing ? 1 : 0.35, alpha: alpha, white: white);
    case HeldItem.gasCan:
      drawGasCan(canvas, white: white, alpha: alpha);
    case HeldItem.mines:
      drawMinePack(canvas);
    case HeldItem.none || HeldItem.saw || HeldItem.jetpack:
      break;
  }
}

/// Darts or mines left, as dots: how many to show.
int pipsFor(HeldItem item, Fighter f) => switch (item) {
      HeldItem.darts => f.dartsLeft,
      HeldItem.grenade => f.bombsLeft,
      HeldItem.mines => f.minesLeft,
      _ => 0,
    };

/// The shortest turn from [from] to [to] (degrees).
double turnBetween(double from, double to) => ((to - from + 540) % 360) - 180;

/// [a] moved [k] (0..1) of the shortest way to [b] (degrees).
double lerpAngle(double a, double b, double k) => a + turnBetween(a, b) * k;

/// (A local point turned by [deg] degrees, as canvas.rotate turns it.)
Offset turned(Offset p, double deg) {
  final r = deg * pi / 180, c = cos(r), s = sin(r);
  return Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);
}
