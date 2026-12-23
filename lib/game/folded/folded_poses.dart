import 'dart:math';

import 'folded_skeleton.dart';

// The key poses, copied from POSE in docs/art/reference.html (degrees from
// straight down, forward = positive). The springs fill in the motion between them.

final FoldedPose guardPose = FoldedPose.of(lean: 6, hip: 4, head: 0, uaF: 35, faF: 150, uaB: 15, faB: 140, thF: 22, shF: 4, thB: -24, shB: -12);
final FoldedPose coilPose = FoldedPose.of(lean: -8, hip: 9, head: -4, uaF: 15, faF: 168, uaB: -8, faB: 145, thF: 28, shF: 0, thB: -26, shB: -18);
/// The strike (the reference's, made a lunge): lean 25 so the shoulder is pushed forward, the front foot stepped
/// forward, the arm straight and level. Its stretch is worked out each frame (at most 1.3, see FoldedPrismArt).
final FoldedPose strikePose = FoldedPose.of(ext: 1.3, lean: 25, hip: 16, head: 6, uaF: 90, faF: 90, uaB: -40, faB: 50, thF: 44, shF: 6, thB: -34, shB: -24);
final FoldedPose blockPose = FoldedPose.of(lean: -6, hip: 8, head: -6, uaF: 62, faF: 178, uaB: 48, faB: 172, thF: 24, shF: 2, thB: -26, shB: -14);
final FoldedPose jumpPose = FoldedPose.of(lean: 4, hip: 0, head: -4, uaF: 125, faF: 170, uaB: 100, faB: 150, thF: 80, shF: -12, thB: 12, shB: -50);
final FoldedPose hurtPose = FoldedPose.of(lean: -28, hip: 12, head: -24, uaF: -40, faF: 15, uaB: -60, faB: -20, thF: 12, shF: 35, thB: -22, shB: -8);


// Dash and shove (Task 7.1), from the reference's POSE table.
final FoldedPose dashPose = FoldedPose.of(lean: 28, hip: 12, head: 8, uaF: -35, faF: 5, uaB: -55, faB: -25, thF: 58, shF: 18, thB: -45, shB: -65, footB: 20);
final FoldedPose chargePose = FoldedPose.of(lean: 26, hip: 12, head: 16, uaF: 62, faF: 172, uaB: -40, faB: 15, thF: 52, shF: 12, thB: -42, shB: -40);
final FoldedPose skidPose = FoldedPose.of(lean: -6, hip: 15, head: -4, uaF: 75, faF: 95, uaB: 65, faB: 85, thF: 36, shF: 4, thB: -36, shB: -12, footF: -12);
final FoldedPose shovedPose = FoldedPose.of(lean: -30, hip: 9, head: -24, uaF: 150, faF: 120, uaB: 125, faB: 95, thF: 34, shF: 20, thB: -16, shB: 8, footF: -18);

// The rest are tuned by eye (the reference has no numbers for them).

/// Take-off: stretched long, arms up, toes pointed. ([jumpPose] is the tuck at the top.)
final FoldedPose jumpRisePose = FoldedPose.of(lean: 2, hip: 0, head: -2, uaF: 150, faF: 172, uaB: 130, faB: 160, thF: 6, shF: -4, thB: -6, shB: -14, footF: 25, footB: 30);

/// Falling: the legs reach down for the floor, arms out.
final FoldedPose jumpFallPose = FoldedPose.of(lean: 4, hip: 2, head: 0, uaF: 95, faF: 120, uaB: 70, faB: 100, thF: 40, shF: 8, thB: -14, shB: -30, footF: -10);

/// A low crouch: the landing lag after an air attack, and setting a mine down.
final FoldedPose crouchPose = FoldedPose.of(lean: 12, hip: 6, head: 6, uaF: 40, faF: 70, uaB: 10, faB: 60, thF: 62, shF: -10, thB: 12, shB: -58);

/// Setting a mine down: the crouch, the front hand down by the front foot.
final FoldedPose minePlacePose = FoldedPose.copy(crouchPose)
  ..v[FoldedPose.iUaF] = 30
  ..v[FoldedPose.iFaF] = 18;

/// Grenade wind-up, like a baseball pitch: the throwing arm cocked back low behind the shoulder (upper arm pointing
/// back, forearm up and back, the grenade behind the head at ear height), the other arm pointing forward at the target.
final FoldedPose grenadeWindupPose = FoldedPose.of(lean: -8, hip: 8, head: -4, uaF: -95, faF: -130, uaB: 80, faB: 105, thF: 30, shF: 4, thB: -32, shB: -20);

/// The throw: the arm whips forward and over, stretched like the punch...
final FoldedPose throwWhipPose = FoldedPose.of(ext: 1.3, lean: 18, hip: 9, head: 4, uaF: 120, faF: 95, uaB: -30, faB: 40, thF: 38, shF: 8, thB: -40, shB: -28);

/// ...and follows through, down in front.
final FoldedPose followThroughPose = FoldedPose.of(lean: 22, hip: 10, head: 6, uaF: 50, faF: 25, uaB: -40, faB: 20, thF: 40, shF: 10, thB: -40, shB: -30);

/// Darts: the hand cocked beside the head...
final FoldedPose dartCockPose = FoldedPose.of(lean: -2, hip: 5, head: -2, uaF: 140, faF: 205, uaB: 30, faB: 120, thF: 24, shF: 4, thB: -26, shB: -14);

/// ...then a flick: the arm snaps straight forward, the fist pointing at the target.
final FoldedPose dartFlickPose = FoldedPose.of(ext: 1.15, lean: 12, hip: 7, head: 2, uaF: 92, faF: 90, uaB: -20, faB: 60, thF: 32, shF: 6, thB: -34, shB: -22);

/// Stick wind-up: the arm raised up and back (upper arm pointing back and up), the fist behind the head, and the
/// stick raised behind it (FoldedPrismArt.stickWindupAngle).
final FoldedPose stickWindupPose = FoldedPose.of(lean: -10, hip: 8, head: -6, uaF: -150, faF: -120, uaB: 30, faB: 110, thF: 28, shF: 0, thB: -28, shB: -18);

/// The stick's follow-through: low in front.
final FoldedPose stickFollowPose = FoldedPose.of(lean: 20, hip: 12, head: 4, uaF: 60, faF: 45, uaB: -30, faB: 40, thF: 40, shF: 10, thB: -40, shB: -30);

/// Knocked out into the sea: soaked through, the head and arms hang, the knees give.
final FoldedPose soggyPose = FoldedPose.of(lean: 8, hip: 12, head: 32, uaF: -4, faF: 4, uaB: -8, faB: -2, thF: 14, shF: -6, thB: -10, shB: -18);

/// Floating on its back in the sea after a knockout there (Task 8.10; drawn turned a quarter, front up): arms and
/// legs a little spread, limp.
final FoldedPose floatPose = FoldedPose.of(lean: 0, hip: 0, head: 6, uaF: 55, faF: 70, uaB: -45, faB: -60, thF: 20, shF: 8, thB: -20, shB: -10);

/// Flying the jetpack at [time]: legs dangling and swinging, arms out for balance (one forward, one back: side on, both forward looked like a sleepwalker).
FoldedPose jetpackPose(double time) {
  final a = sin(time * 2 * pi * 0.9), b = sin(time * 2 * pi * 0.9 + 0.8);
  return FoldedPose.of(lean: 4, hip: 0, head: -2, uaF: 80 + 6 * b, faF: 100 + 6 * b, uaB: -60 - 6 * b, faB: -40 - 6 * b, thF: 8 + 7 * a, shF: -4 + 9 * b, thB: -6 - 7 * a, shB: -14 - 9 * b, footF: 20, footB: 25);
}

/// Pouring the gas can: the front arm tilted forward and down (set over the walk or guard, with this much more lean).
const double pourUpperArm = 70, pourForearm = 35, pourLean = 8;

/// Air attacks and the air block keep the legs tucked (as at the top of a jump).
void tuckLegs(FoldedPose p) {
  for (final i in const [FoldedPose.iThF, FoldedPose.iShF, FoldedPose.iThB, FoldedPose.iShB, FoldedPose.iFootF, FoldedPose.iFootB]) {
    p.v[i] = jumpPose.v[i];
  }
}

/// [into] = [a] moved [t] of the way to [b] (0 to 1), every number.
void lerpPose(FoldedPose into, FoldedPose a, FoldedPose b, double t) {
  for (var i = 0; i < FoldedPose.count; i++) {
    into.v[i] = a.v[i] + (b.v[i] - a.v[i]) * t;
  }
}

/// The springs per move (stiffness, damping), from the reference's act() / update().
typedef Springiness = (double k, double z);
const Springiness idleSpring = (300, 0.6);
const Springiness walkSpring = (4000, 1);
const Springiness runSpring = (12000, 1); // the run's quicker steps: the feet land on time
const Springiness coilSpring = (1400, 0.7);
const Springiness strikeSpring = (1800, 0.45);
const Springiness recoverSpring = (500, 0.4);
const Springiness blockSpring = (1200, 0.6);
const Springiness jumpSpring = (700, 0.5);
const Springiness hurtSpring = (90, 0.18);
const Springiness defaultSpring = (600, 0.5);
const Springiness dashSpring = (2500, 0.8); // dash and charge, from act()
const Springiness skidSpring = (900, 0.5); // the skid at a dash's end
const Springiness shovedSpring = (320, 0.32); // being shoved: loose, so the body whips back
const Springiness recoverSkidSpring = (700, 0.45); // catching the balance after a shove
const Springiness dizzySpring = (300, 0.35); // stunned after a blocked punch: wobbly
const Springiness settleSpring = (600, 0.85); // easing back to the guard when the round is over: no wobble, ~0.2 s
const Springiness flickSpring = (2500, 0.6); // a dart flick: very quick

/// Guard, breathing (a 1.3 s loop): weight shifts, the fists bob out of step, the head nods.
const double breathLoop = 1.3;
FoldedPose idlePose(double time) {
  final ph = time * 2 * pi / breathLoop, b = sin(ph), b2 = sin(ph * 2 + 1);
  return guardPose.plus(hip: b * 2, lean: b * 1.5, head: b2 * 2, uaF: sin(ph + 1) * 5, faF: -sin(ph + 1) * 4, uaB: -sin(ph) * 5, thF: b * 2, thB: -b * 2);
}
