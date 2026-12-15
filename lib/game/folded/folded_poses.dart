import 'dart:math';

import 'folded_skeleton.dart';

// The key poses, copied from POSE in docs/art/reference.html (degrees from
// straight down, forward = positive). The springs fill in the motion between them.

final FoldedPose guardPose = FoldedPose.of(lean: 6, hip: 4, head: 0, uaF: 35, faF: 150, uaB: 15, faB: 140, thF: 22, shF: 4, thB: -24, shB: -12);
final FoldedPose coilPose = FoldedPose.of(lean: -8, hip: 9, head: -4, uaF: 15, faF: 168, uaB: -8, faB: 145, thF: 28, shF: 0, thB: -26, shB: -18);
final FoldedPose strikePose = FoldedPose.of(ext: 1.38, lean: 18, hip: 10, head: 4, uaF: 92, faF: 92, uaB: -35, faB: 55, thF: 38, shF: 8, thB: -40, shB: -28);
final FoldedPose blockPose = FoldedPose.of(lean: -6, hip: 8, head: -6, uaF: 62, faF: 178, uaB: 48, faB: 172, thF: 24, shF: 2, thB: -26, shB: -14);
final FoldedPose jumpPose = FoldedPose.of(lean: 4, hip: 0, head: -4, uaF: 125, faF: 170, uaB: 100, faB: 150, thF: 80, shF: -12, thB: 12, shB: -50);
final FoldedPose hurtPose = FoldedPose.of(lean: -28, hip: 12, head: -24, uaF: -40, faF: 15, uaB: -60, faB: -20, thF: 12, shF: 35, thB: -22, shB: -8);
final FoldedPose winPose = FoldedPose.of(lean: -4, hip: 2, head: -10, uaF: 165, faF: 178, uaB: 25, faB: 150, thF: 18, shF: 2, thB: -20, shB: -10);

/// Dashing, for now: the guard leaning well forward (the dash pose comes in a later task).
final FoldedPose dashStandIn = guardPose.plus(lean: 22);

/// The springs per move (stiffness, damping), from the reference's act() / update().
typedef Springiness = (double k, double z);
const Springiness idleSpring = (300, 0.6);
const Springiness walkSpring = (4000, 1);
const Springiness coilSpring = (1400, 0.7);
const Springiness strikeSpring = (1800, 0.45);
const Springiness recoverSpring = (500, 0.4);
const Springiness blockSpring = (1200, 0.6);
const Springiness jumpSpring = (700, 0.5);
const Springiness hurtSpring = (90, 0.18);
const Springiness defaultSpring = (600, 0.5);

/// Guard, breathing (a 1.3 s loop): weight shifts, the fists bob out of step, the head nods.
const double breathLoop = 1.3;
FoldedPose idlePose(double time) {
  final ph = time * 2 * pi / breathLoop, b = sin(ph), b2 = sin(ph * 2 + 1);
  return guardPose.plus(hip: b * 2, lean: b * 1.5, head: b2 * 2, uaF: sin(ph + 1) * 5, faF: -sin(ph + 1) * 4, uaB: -sin(ph) * 5, thF: b * 2, thB: -b * 2);
}
