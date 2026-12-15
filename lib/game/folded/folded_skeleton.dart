import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

// "Folded Light" fighters (docs/art/design-language.md): the skeleton. A pose
// is a handful of numbers (angles in degrees, measured from straight down,
// forward = positive); the joints follow from them. Ported from joints(),
// walkPose() and spring() in docs/art/reference.html. Drawing only: nothing
// here changes the game.
//
// Drawing space is the fighter's "feet space" (see FighterArt): x points the
// way the fighter faces, y goes up as it gets more negative.

const double _rad = pi / 180;

/// Bone lengths, in drawing units.
const double upperArmLength = 24, forearmLength = 22, thighLength = 38, shinLength = 36;

/// How far the fist's front reaches past the hand joint, along the forearm (the fist shape is 12 long, x 1.35).
const double fistTipLength = 12 * 1.35;

/// `rot` in the reference: (x, y) turned by [deg] degrees (clockwise on screen, as canvas.rotate).
Offset rot(double x, double y, double deg) {
  final c = cos(deg * _rad), s = sin(deg * _rad);
  return Offset(x * c - y * s, x * s + y * c);
}

/// `dir` in the reference: a bone of length [l] at angle [deg] from straight down.
Offset dir(double deg, double l) => Offset(l * sin(deg * _rad), l * cos(deg * _rad));

/// One pose: [ext] (arm stretch, 1 = normal), [lean], [hip] (how far the pelvis drops), [head],
/// front/back upper arm and forearm, thigh and shin, and the two feet's tilt.
class FoldedPose {
  FoldedPose.of({
    double ext = 1,
    double lean = 0,
    double hip = 0,
    double head = 0,
    double uaF = 0,
    double faF = 0,
    double uaB = 0,
    double faB = 0,
    double thF = 0,
    double shF = 0,
    double thB = 0,
    double shB = 0,
    double footF = 0,
    double footB = 0,
  }) : v = Float64List.fromList([ext, lean, hip, head, uaF, faF, uaB, faB, thF, shF, thB, shB, footF, footB]);

  FoldedPose.copy(FoldedPose p) : v = Float64List.fromList(p.v);

  static const int count = 14;
  static const int iExt = 0, iLean = 1, iHip = 2, iHead = 3, iUaF = 4, iFaF = 5, iUaB = 6, iFaB = 7;
  static const int iThF = 8, iShF = 9, iThB = 10, iShB = 11, iFootF = 12, iFootB = 13;

  final Float64List v;

  double get ext => v[iExt];
  set ext(double x) => v[iExt] = x;
  double get lean => v[iLean];
  double get hip => v[iHip];
  double get head => v[iHead];
  double get uaF => v[iUaF];
  double get faF => v[iFaF];
  double get uaB => v[iUaB];
  double get faB => v[iFaB];
  double get thF => v[iThF];
  double get shF => v[iShF];
  double get thB => v[iThB];
  double get shB => v[iShB];
  double get footF => v[iFootF];
  double get footB => v[iFootB];

  void setFrom(FoldedPose p) => v.setAll(0, p.v);

  /// This pose with some numbers added (the idle breathing, a lean for the dash).
  FoldedPose plus({double lean = 0, double hip = 0, double head = 0, double uaF = 0, double faF = 0, double uaB = 0, double thF = 0, double thB = 0}) {
    final p = FoldedPose.copy(this);
    p.v[iLean] += lean;
    p.v[iHip] += hip;
    p.v[iHead] += head;
    p.v[iUaF] += uaF;
    p.v[iFaF] += faF;
    p.v[iUaB] += uaB;
    p.v[iThF] += thF;
    p.v[iThB] += thB;
    return p;
  }
}

/// Where the joints are for a pose (`joints()` in the reference), before the
/// figure is lifted so its lowest ankle stands on the floor ([groundLift]).
class FoldedJoints {
  FoldedJoints(FoldedPose p) {
    pelvis = Offset(0, -74 + p.hip);
    neck = pelvis + rot(0, -46, p.lean);
    shoulderF = pelvis + rot(5, -40, p.lean);
    shoulderB = pelvis + rot(-5, -40, p.lean);
    elbowF = shoulderF + dir(p.uaF, upperArmLength * p.ext);
    handF = elbowF + dir(p.faF, forearmLength * p.ext);
    elbowB = shoulderB + dir(p.uaB, upperArmLength);
    handB = elbowB + dir(p.faB, forearmLength);
    hipF = pelvis + const Offset(3, 0);
    hipB = pelvis + const Offset(-3, 0);
    kneeF = hipF + dir(p.thF, thighLength);
    ankleF = kneeF + dir(p.shF, shinLength);
    kneeB = hipB + dir(p.thB, thighLength);
    ankleB = kneeB + dir(p.shB, shinLength);
  }

  late final Offset pelvis, neck, shoulderF, shoulderB, elbowF, handF, elbowB, handB;
  late final Offset hipF, hipB, kneeF, ankleF, kneeB, ankleB;

  /// How far down the figure is moved so the lower ankle is 5 above the floor (the foot reaches the floor).
  double get groundLift => -(max(ankleF.dy, ankleB.dy) + 5);

  /// The front fist's front tip (before [groundLift]).
  Offset fistTip(FoldedPose p) => handF + dir(p.faF, fistTipLength);

  /// The middle of each fist (half way along it from the hand joint).
  Offset fistCentreF(FoldedPose p) => handF + dir(p.faF, fistTipLength / 2);
  Offset fistCentreB(FoldedPose p) => handB + dir(p.faB, fistTipLength / 2);
}

/// The arm stretch that puts the front fist's tip at [reachX] (feet space,
/// forward from the feet) in pose [p]: the tip's x grows in step with the stretch.
/// At most [maxStretch]: past that the fist falls short (the art lunges the body to cover the rest).
double extToReach(FoldedPose p, double reachX, {double maxStretch = 2.4}) {
  final shoulderX = rot(5, -40, p.lean).dx;
  final perExt = upperArmLength * sin(p.uaF * _rad) + forearmLength * sin(p.faF * _rad);
  if (perExt < 5) return p.ext; // the arm points up or down: stretching it wouldn't move the fist forward
  return ((reachX - shoulderX - fistTipLength * sin(p.faF * _rad)) / perExt).clamp(0.6, maxStretch);
}

/// Two-bone IK for a leg (`ik` in walkPose): the thigh and shin angles that put
/// the ankle at [ankle], from a hip at [hip]. Out of reach, the leg points
/// straight at it. The knee bends forward.
(double thigh, double shin) legIk(Offset hip, Offset ankle) {
  final dx = ankle.dx - hip.dx, dy = ankle.dy - hip.dy;
  final d = min(sqrt(dx * dx + dy * dy), thighLength + shinLength - 0.5);
  final base = atan2(dx, dy) / _rad;
  final cosA = d < 1e-6 ? 1.0 : ((thighLength * thighLength + d * d - shinLength * shinLength) / (2 * thighLength * d)).clamp(-1.0, 1.0);
  final thigh = base + acos(cosA) / _rad;
  final knee = hip + dir(thigh, thighLength);
  return (thigh, atan2(ankle.dx - knee.dx, ankle.dy - knee.dy) / _rad);
}

/// Two-bone IK for an arm: the upper arm and forearm angles that put the
/// middle of the fist at [target], from a shoulder at [shoulder] (arm not
/// stretched). Out of reach, the arm points straight at it. The elbow bends down.
(double upper, double fore) armIk(Offset shoulder, Offset target) {
  const upper = upperArmLength, lower = forearmLength + fistTipLength / 2;
  final dx = target.dx - shoulder.dx, dy = target.dy - shoulder.dy;
  final d = min(sqrt(dx * dx + dy * dy), upper + lower - 0.5);
  final base = atan2(dx, dy) / _rad;
  final cosA = d < 1e-6 ? 1.0 : ((upper * upper + d * d - lower * lower) / (2 * upper * d)).clamp(-1.0, 1.0);
  final ua = base - acos(cosA) / _rad;
  final elbow = shoulder + dir(ua, upper);
  return (ua, atan2(target.dx - elbow.dx, target.dy - elbow.dy) / _rad);
}

/// How a walk looks: step length, how high the swinging foot lifts, how far the hips drop, the lean.
class WalkStyle {
  const WalkStyle({required this.stride, required this.lift, required this.hip, required this.lean, required this.forearm});
  final double stride, lift, hip, lean, forearm;

  /// The reference page's walk (190 units/s there).
  static const reference = WalkStyle(stride: 62, lift: 17, hip: 4, lean: 12, forearm: 125);

  /// The game's: 440 px/s is about 590 units/s, so a light run: longer steps,
  /// lower hips (so the feet can reach), more lean, arms bent more.
  static const run = WalkStyle(stride: 84, lift: 24, hip: 12, lean: 20, forearm: 138);

  /// Carrying the chainsaw (60% speed): heavier, a wide stance, low hips, the feet barely lifting, little lean.
  static const heavy = WalkStyle(stride: 76, lift: 12, hip: 15, lean: 6, forearm: 130);
}

/// `walkPose` in the reference: the pose at walk [phase] (radians; one turn =
/// two steps), [dir] 1 walking forward, -1 backing off. Each foot is planted on
/// the floor while the body passes over it (IK keeps it there), lifts on an arc
/// to swing forward, the heel lifts and the toe pushes off.
FoldedPose walkPose(double phase, double dir, {WalkStyle style = WalkStyle.run}) {
  final s = style.stride, h = style.lift;
  (double, double, double) leg(double q) {
    q = q % (2 * pi);
    double x, y, tilt;
    if (q < pi) {
      final u = q / pi; // planted: the body passes over it
      x = s / 2 - s * u;
      y = 0;
      tilt = u > 0.7 ? (u - 0.7) / 0.3 * 20 * dir : 0; // heel lifts
    } else {
      final u = (q - pi) / pi, e = (1 - cos(pi * u)) / 2; // swinging forward on an arc
      x = -s / 2 + s * e;
      y = -h * sin(pi * u);
      tilt = (u < 0.35 ? 20 * (1 - u / 0.35) : -10 * sin(pi * (u - 0.35) / 0.65)) * dir; // toe pushes off, then toe up
    }
    return (x * dir, y, tilt);
  }

  final (fx, fy, fTilt) = leg(phase);
  final (bx, by, bTilt) = leg(phase + pi);
  final hip = style.hip + 3 * cos(2 * phase); // the hips bob twice per step cycle
  final py = -74 + hip;
  final (thF, shF) = legIk(Offset(3, py), Offset(fx, -5 + fy));
  final (thB, shB) = legIk(Offset(-3, py), Offset(bx, -5 + by));
  return FoldedPose.of(
    lean: style.lean * dir + 2 * cos(2 * phase),
    hip: hip,
    head: -2 * cos(2 * phase),
    thF: thF,
    shF: shF,
    thB: thB,
    shB: shB,
    footF: fTilt,
    footB: bTilt,
    uaF: 28 + 0.7 * bx, // the arms swing opposite to the legs
    faF: style.forearm + 0.4 * bx,
    uaB: 14 + 0.7 * fx,
    faB: style.forearm - 10 + 0.4 * fx,
  );
}

/// The walk's phase, moved on by how far the fighter actually moved (not by
/// time): standing still (or pushing against a wall) it stays put.
class WalkCycle {
  WalkCycle({this.style = WalkStyle.run});

  /// Can change mid-walk (picking up the chainsaw): the phase carries on.
  WalkStyle style;
  double phase = 0;
  double dir = 1;

  /// [forward]: how far the fighter moved this frame, in drawing units, positive the way it faces.
  void advance(double forward) {
    if (forward == 0) return;
    phase += 2 * pi * forward.abs() / (2 * style.stride); // two steps per turn
    dir = forward.sign;
  }

  FoldedPose get pose => walkPose(phase, dir, style: style);
}

/// Every pose number chasing its target like a spring (`spring()` in the
/// reference): [stiffness] and [damping] (1 = no overshoot) per move. Stiff
/// springs run in small sub-steps so a slow frame can't make them explode.
class PoseSpring {
  PoseSpring(FoldedPose start)
      : current = FoldedPose.copy(start),
        target = start;

  final FoldedPose current;
  final Float64List _speed = Float64List(FoldedPose.count);
  FoldedPose target;
  double stiffness = 600, damping = 0.5;

  static const double maxSubStep = 0.006; // seconds
  static const double maxFrame = 0.1; // a longer frame (the tab was hidden) counts as this

  /// How fast the lean is changing (the loose flaps trail it).
  double get leanSpeed => _speed[FoldedPose.iLean];

  void aim(FoldedPose to, double k, double z) {
    target = to;
    stiffness = k;
    damping = z;
  }

  void step(double dt) {
    dt = min(dt, maxFrame);
    if (dt <= 0) return;
    final w = sqrt(stiffness), c = 2 * damping * w;
    final n = max(1, (dt / maxSubStep).ceil()), h = dt / n;
    final cur = current.v, tgt = target.v;
    for (var i = 0; i < n; i++) {
      for (var k = 0; k < FoldedPose.count; k++) {
        final x = cur[k] - tgt[k];
        _speed[k] += (-stiffness * x - c * _speed[k]) * h;
        cur[k] += _speed[k] * h;
      }
    }
  }

  /// Set one number straight away (the punch's stretch), with no speed left over.
  void force(int key, double value) {
    current.v[key] = value;
    _speed[key] = 0;
  }
}

/// The loose parts' lag (belt tails, skirt panels, headband tails): a soft
/// spring trailing the body's lean, walking and jumping.
class FlapSpring {
  double value = 0, _speed = 0;

  void step(double dt, {required double leanSpeed, required bool walking, required bool rising}) {
    dt = min(dt, PoseSpring.maxFrame);
    final want = -leanSpeed * 0.05 - (walking ? 8 : 0) - (rising ? 10 : 0);
    final n = max(1, (dt / 0.02).ceil()), h = dt / n;
    for (var i = 0; i < n; i++) {
      _speed += (-140 * (value - want) - 9 * _speed) * h;
      value += _speed * h;
    }
  }
}
