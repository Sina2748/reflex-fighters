import 'dart:math';

import '../fighter.dart' show DanceMove;
import 'folded_poses.dart';
import 'folded_skeleton.dart';

// The winner's dances (drawing only, see Fighter.dance), in the folded look: each is a pose at time t plus three
// numbers the drawing applies to the whole figure: how high it is lifted off the floor ([DanceFrame.rise]), how far
// it sways sideways ([DanceFrame.sway]) and how far round it has turned ([DanceFrame.turn], 1 = a whole turn, drawn
// as the paper figure narrowing to its edge and opening out again). All three are back to 0 at the dance's end, so it
// eases straight back into the guard. Nothing here moves the fighter.

/// One moment of a dance.
class DanceFrame {
  final FoldedPose pose = FoldedPose.copy(guardPose);
  double rise = 0, sway = 0, turn = 0;

  /// Rising off the floor right now (the headband and belt tails trail it).
  bool rising = false;

  /// Stepping (the tails flap as in a walk).
  bool stepping = false;
}

/// The springs the dance poses are followed with: quick enough to hit each beat, a little give.
const Springiness danceSpring = (1100, 0.7);

double _ease(double k) {
  final x = k.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// [out] = dance [m] at [t] seconds in.
void danceAt(DanceMove m, double t, DanceFrame out) {
  out
    ..rise = 0
    ..sway = 0
    ..turn = 0
    ..rising = false
    ..stepping = false;
  switch (m) {
    case DanceMove.hop:
      _hop(t, out);
    case DanceMove.shuffle:
      _shuffle(t, out);
    case DanceMove.spin:
      _spin(t, out);
  }
}

void _set(FoldedPose p, {double lean = 0, double hip = 0, double head = 0, double uaF = 0, double faF = 0, double uaB = 0, double faB = 0,
    double thF = 0, double shF = 0, double thB = 0, double shB = 0, double footF = 0, double footB = 0}) {
  p.v
    ..[FoldedPose.iExt] = 1
    ..[FoldedPose.iLean] = lean
    ..[FoldedPose.iHip] = hip
    ..[FoldedPose.iHead] = head
    ..[FoldedPose.iUaF] = uaF
    ..[FoldedPose.iFaF] = faF
    ..[FoldedPose.iUaB] = uaB
    ..[FoldedPose.iFaB] = faB
    ..[FoldedPose.iThF] = thF
    ..[FoldedPose.iShF] = shF
    ..[FoldedPose.iThB] = thB
    ..[FoldedPose.iShB] = shB
    ..[FoldedPose.iFootF] = footF
    ..[FoldedPose.iFootB] = footB;
}

/// a) Hop-hop (1.3 s): two little hops with both fists pumping up on each, then a last pump held.
void _hop(double t, DanceFrame out) {
  const hops = [(0.08, 0.42), (0.56, 0.9)], height = 26.0;
  var air = 0.0, crouch = 0.0;
  for (final (a, b) in hops) {
    if (t >= a && t < b) {
      final k = (t - a) / (b - a);
      air = sin(pi * k);
      out.rising = k < 0.5;
    } else if (t >= a - 0.08 && t < a) {
      crouch = sin(pi * (t - a + 0.08) / 0.08); // dip before take-off
    } else if (t >= b && t < b + 0.08) {
      crouch = sin(pi * (t - b) / 0.08); // and on landing
    }
  }
  out.rise = height * air;
  final end = t > 0.9 ? _ease((t - 0.9) / 0.4) : 0.0; // the last pump, then easing back down
  final up = max(air, t > 0.9 ? 1 - end : 0.0);
  _set(out.pose,
      lean: 2 - 4 * air,
      hip: 4 + 10 * crouch,
      head: -6 * up,
      uaF: 70 + 100 * up, // the fists from by the chest up over the head
      faF: 200 - 22 * up,
      uaB: 55 + 105 * up,
      faB: 195 - 25 * up,
      thF: 14 + 16 * crouch + 18 * air,
      shF: 2 - 8 * crouch - 20 * air,
      thB: -14 + 10 * crouch + 8 * air,
      shB: -10 - 14 * crouch - 26 * air,
      footF: 20 * air,
      footB: 25 * air);
}

/// b) Side shuffle (1.5 s): a little paper jig, the body swaying from side to side on bouncing knees, the feet
/// stepping in and out, the arms swinging opposite.
void _shuffle(double t, DanceFrame out) {
  const beat = 0.5; // one sway each way
  final fade = min(1.0, min(t / 0.15, (1.5 - t) / 0.2)).clamp(0.0, 1.0); // in and out of the jig smoothly
  final ph = 2 * pi * t / beat, s = sin(ph), bounce = sin(2 * ph).abs();
  double g(int i, double dance) => _mix(guardPose.v[i], dance, fade); // (from and back to the guard)
  out
    ..sway = 16 * s * fade
    ..stepping = true;
  _set(out.pose,
      lean: g(FoldedPose.iLean, 4 + 6 * s),
      hip: g(FoldedPose.iHip, 5 + 7 * bounce),
      head: g(FoldedPose.iHead, -8 * s),
      uaF: g(FoldedPose.iUaF, 30 + 65 * s), // the elbows open: the fists swing well out, front and back
      faF: g(FoldedPose.iFaF, 95 + 30 * s),
      uaB: g(FoldedPose.iUaB, 10 - 65 * s),
      faB: g(FoldedPose.iFaB, 95 - 30 * s),
      thF: g(FoldedPose.iThF, 20 + 14 * s),
      shF: g(FoldedPose.iShF, 4 - 12 * bounce),
      thB: g(FoldedPose.iThB, -22 + 14 * s),
      shB: g(FoldedPose.iShB, -12 - 12 * bounce),
      footF: 10 * max(0.0, s) * fade,
      footB: 10 * max(0.0, -s) * fade);
}

/// c) Spin (1.4 s): up onto the front foot, the back knee raised and the arms in, one whole turn; then a pose with
/// the front fist up high.
void _spin(double t, DanceFrame out) {
  const start = 0.1, end = 0.75;
  final k = ((t - start) / (end - start)).clamp(0.0, 1.0);
  out.turn = k >= 1 ? 0 : _ease(k);
  final tuck = t < start ? _ease(t / start) : (t < end ? 1.0 : 1 - _ease((t - end) / 0.12));
  final pose = t < end ? 0.0 : _ease((t - end) / 0.2);
  final relax = t > 1.15 ? _ease((t - 1.15) / 0.25) : 0.0; // back towards the guard for the hand-over
  final strike = pose * (1 - relax);
  _set(out.pose,
      lean: 2 * tuck - 6 * strike,
      hip: 2 * tuck + 4 * (1 - tuck),
      head: -10 * strike,
      uaF: _mix(_mix(35, 60, tuck), 172, strike),
      faF: _mix(_mix(150, 165, tuck), 178, strike),
      uaB: _mix(_mix(15, 45, tuck), 20, strike),
      faB: _mix(_mix(140, 170, tuck), 70, strike),
      thF: _mix(22, 2, tuck),
      shF: _mix(4, 0, tuck),
      thB: _mix(-24, 62, tuck), // the back knee up
      shB: _mix(-12, -40, tuck),
      footF: -6 * tuck,
      footB: 30 * tuck);
}

/// [a] moved [k] of the way to [b].
double _mix(double a, double b, double k) => a + (b - a) * k;
