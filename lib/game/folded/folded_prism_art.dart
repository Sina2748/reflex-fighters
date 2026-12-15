import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import '../env.dart';
import '../fighter.dart';
import '../fighter_art.dart';
import '../scale.dart';
import 'folded_parts.dart';
import 'folded_poses.dart';
import 'folded_skeleton.dart';

// "Folded Light" Prism (Task 7.0, docs/art/design-language.md): a paper puppet
// on a skeleton, posed by springs. Guard, walk, punch and block are done;
// every other state has a stand-in pose for now. Drawing only: it reads the
// Fighter and never changes it (hitboxes, timings and rules are untouched).

/// Which poses the Test Lab can freeze Prism in, to look at them.
enum FreezePose { off, guard, coil, strike, block, walk }

/// The switches for the new art (the Test Lab changes them).
abstract final class FoldedArt {
  /// true: Prism is drawn in the new folded style; false: the classic triangles.
  /// On in QA (and dev), off in prod until every move is done (see [defaultFor]).
  static bool useFoldedArt = defaultFor(appEnv);

  /// The switch's starting value for a build environment: the folded art everywhere but prod.
  static bool defaultFor(String env) => env != 'prod';

  /// Not [FreezePose.off]: Prism holds this pose whatever it is doing (walk animates on the spot).
  static FreezePose freezePose = FreezePose.off;
}

/// Prism's art with the live switch: the folded art or the classic one
/// ([FoldedArt.useFoldedArt]). Both keep running, so switching is seamless.
class FoldedSwitchArt extends FighterArt {
  final PrismArt classic = PrismArt();
  final FoldedPrismArt folded = FoldedPrismArt();

  FighterArt get _shown => FoldedArt.useFoldedArt ? folded : classic;

  @override
  void update(double dt, Fighter f) {
    classic.update(dt, f);
    folded.update(dt, f);
  }

  @override
  void render(Canvas canvas, Fighter f) => _shown.render(canvas, f);

  @override
  void crumpleStick() {
    classic.crumpleStick();
    folded.crumpleStick();
  }

  @override
  void impact() => folded.impact();

  @override
  void blocked() => folded.blocked();

  @override
  void drawBody(Canvas canvas, ArtColors colors, double drift) => classic.drawBody(canvas, colors, drift);

  @override
  void drawFist(Canvas canvas, Offset tip, ArtColors colors, double drift) => classic.drawFist(canvas, tip, colors, drift);
}

/// One part placed for this frame: where its local space sits.
class _Placed {
  late FoldedPart part;
  double x = 0, y = 0, angle = 0, stretch = 1; // angle in degrees (canvas turn), stretch along the bone
  bool frontArm = false;
}

class _Smear {
  _Smear(this.fist, this.shoulder);
  final Offset fist, shoulder;
  double age = 0;
}

class _Star {
  _Star(this.at);
  final Offset at;
  double age = 0;
}

class _Ghost {
  _Ghost(this.x);
  final double x;
  double age = 0;
}

/// Prism in the folded style.
class FoldedPrismArt extends FighterArt {
  FoldedPrismArt({FoldedPalette palette = FoldedPalette.prism}) : body = FoldedBody.of(palette) {
    for (var i = 0; i < _placed.length; i++) {
      _placed[i] = _Placed();
    }
  }

  final FoldedBody body;
  final PoseSpring spring = PoseSpring(guardPose);
  final FlapSpring flap = FlapSpring();
  final WalkCycle walk = WalkCycle();

  static const double smearLife = 0.09; // seconds the pale punch smear lasts
  static const double starLife = 0.14; // the impact star
  static const double starAhead = 8; // drawn this far in front of the fist
  static const double ghostAlpha = 0.45; // dash afterimages: flat white copies

  /// The whole figure is drawn this much bigger, around the feet, so it stands
  /// [Fighter.bodyHeight] tall like its hitbox and the classic figure (the
  /// skeleton alone is [skeletonHeight] units from the floor to the top of the head).
  static const double skeletonHeight = 152.5;
  static const double figureScale = 160 / skeletonHeight;

  static const double shieldFadeTime = 0.08; // seconds for the block shield to fold out (and away)
  static const double shieldOpacity = 0.4; // the shield's paper, as the guide asks
  static const double shieldFlashTime = 0.18; // it lights up this long when it stops a hit
  static const double shieldGap = 4; // between the front forearm and the shield's back edge (figure units)

  double? _lastX;
  final List<_Smear> _smears = [];
  final List<_Star> _stars = [];
  final List<_Ghost> _ghosts = [];
  double _sinceGhost = FighterArt.afterimageEvery;
  double _shieldShown = 0; // 0 to 1: how far the shield has folded out
  double _shieldFlashLeft = 0;

  // Made once and reused every frame (no Paints, shaders or matrices made per frame).
  final List<_Placed?> _placed = List<_Placed?>.filled(32, null);
  int _count = 0;
  final Path _outline = Path(), _armOutline = Path(), _effects = Path();
  final Float64List _matrix = Float64List(16);
  final Paint _flash = Paint()..color = const Color(0xFFFFFFFF);
  final Paint _shadow = Paint()
    ..color = const Color(0x59000000) // 35% black
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  final Paint _armShadow = Paint()
    ..color = const Color(0x4D000000) // 30% black
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
  final Paint _ghost = Paint();
  final Paint _smear = Paint();
  final Paint _star = Paint();
  final Paint _fade = Paint();
  final Paint _shieldLayer = Paint();

  // (The classic per-character hooks: this art draws everything itself in [render].)
  @override
  void drawBody(Canvas canvas, ArtColors colors, double drift) {}
  @override
  void drawFist(Canvas canvas, Offset tip, ArtColors colors, double drift) {}

  /// The pose being drawn now (after the springs).
  FoldedPose get pose => spring.current;

  @override
  void blocked() => _shieldFlashLeft = shieldFlashTime;

  /// How far the shield is folded out (0 to 1), and how lit up it is by a blocked hit (0 to 1).
  double get shieldShown => _shieldShown;
  double get shieldFlash => _shieldFlashLeft / shieldFlashTime;

  /// The bounds of the figure's outline drawn last (feet space, before [figureScale]; for the tests).
  Rect get outlineBounds => _outline.getBounds();

  @override
  void impact() {
    final p = spring.current, j = FoldedJoints(p);
    _stars.add(_Star(j.fistTip(p) + Offset(starAhead, j.groundLift)));
  }

  // --- Each frame: pick the pose to aim for, and spring towards it ---

  @override
  void update(double dt, Fighter f) {
    super.update(dt, f); // the shared clock, landing squash, knockout fade and stick crumple

    final x = f.position.x;
    var moved = _lastX == null ? 0.0 : x - _lastX!;
    if (moved.abs() > 150) moved = 0; // put back at the start of a round: not a step
    _lastX = x;
    final forward = moved / fighterScale * (f.facingRight ? 1 : -1);

    final front = f.size.x / 2 / fighterScale;
    double? reach; // the punch's stretch is set so the fist reaches here (feet space)
    final freeze = FoldedArt.freezePose;
    final (FoldedPose to, Springiness s) = switch (freeze) {
      FreezePose.guard => (guardPose, idleSpring),
      FreezePose.coil => (coilPose, coilSpring),
      FreezePose.strike => (strikePose, strikeSpring),
      FreezePose.block => (blockPose, blockSpring),
      FreezePose.walk => (_walkOnTheSpot(dt), walkSpring),
      FreezePose.off => _poseFor(f, forward),
    };
    if (freeze == FreezePose.strike) reach = front + Fighter.attackReach / fighterScale;
    if (freeze == FreezePose.off && f.state == FighterState.attacking && f.attackPhase == AttackPhase.active) {
      reach = front + fullReach(f);
    }
    if (reach != null) reach /= figureScale; // the skeleton is drawn bigger, so it reaches less far in its own units
    spring.aim(to, s.$1, s.$2);
    spring.step(dt);
    if (reach != null) spring.force(FoldedPose.iExt, extToReach(spring.current, reach)); // the art shows the true reach
    flap.step(dt,
        leanSpeed: spring.leanSpeed,
        walking: freeze == FreezePose.walk || (freeze == FreezePose.off && f.state == FighterState.walking),
        rising: f.isAirborne && f.verticalSpeed < 0);

    // The pale smear from the shoulder to the fist while a punch strikes.
    for (final m in _smears) {
      m.age += dt;
    }
    _smears.removeWhere((m) => m.age >= smearLife);
    if (reach != null) {
      final p = spring.current, j = FoldedJoints(p), lift = Offset(0, j.groundLift);
      _smears.add(_Smear(j.fistTip(p) + lift, j.shoulderF + lift));
    }
    for (final st in _stars) {
      st.age += dt;
    }
    _stars.removeWhere((st) => st.age >= starLife);

    // The block shield folds out while blocking (or frozen in the block pose), and lights up when it stops a hit.
    final shielding = freeze == FreezePose.block || (freeze == FreezePose.off && f.isBlocking);
    _shieldShown = (_shieldShown + (shielding ? dt : -dt) / shieldFadeTime).clamp(0.0, 1.0);
    if (_shieldFlashLeft > 0) _shieldFlashLeft = max(0, _shieldFlashLeft - dt);

    // Dash afterimages (the classic timings): a flat white copy every few frames.
    for (final g in _ghosts) {
      g.age += dt;
    }
    _ghosts.removeWhere((g) => g.age >= FighterArt.afterimageLife);
    if (f.state == FighterState.dashing) {
      _sinceGhost += dt;
      if (_sinceGhost >= FighterArt.afterimageEvery) {
        _sinceGhost = 0;
        _ghosts.add(_Ghost(x));
        if (_ghosts.length > FighterArt.afterimageCount) _ghosts.removeAt(0);
      }
    } else {
      _sinceGhost = FighterArt.afterimageEvery;
    }
  }

  FoldedPose _walkOnTheSpot(double dt) {
    walk.advance(Fighter.walkSpeed / fighterScale * dt);
    return walk.pose;
  }

  static final FoldedPose _throwStandIn = FoldedPose.copy(strikePose)..ext = 1;

  (FoldedPose, Springiness) _poseFor(Fighter f, double forward) {
    final inAir = f.isAirborne;
    switch (f.state) {
      case FighterState.idle:
        return inAir ? (jumpPose, jumpSpring) : (idlePose(clock), idleSpring);
      case FighterState.walking:
        if (inAir) return (jumpPose, jumpSpring);
        walk.advance(forward);
        return (walk.pose, walkSpring);
      case FighterState.attacking:
        return switch (f.attackPhase) {
          AttackPhase.windup => (coilPose, coilSpring),
          AttackPhase.active => (strikePose, strikeSpring),
          _ => (guardPose, recoverSpring),
        };
      case FighterState.blocking:
        return (blockPose, blockSpring);
      case FighterState.dashing:
        return (dashStandIn, defaultSpring);
      case FighterState.stunned:
        return (hurtPose, defaultSpring);
      case FighterState.defeated:
        return (hurtPose, hurtSpring);
      case FighterState.jumping:
        return (jumpPose, jumpSpring);
      case FighterState.throwing:
        return (_throwStandIn, strikeSpring);
    }
  }

  /// The held stick's angle around the fist (as the classic art turns it).
  double _stickAngle(Fighter f) {
    if (f.state != FighterState.attacking) return FighterArt.stickRestAngle;
    final left = f.stateTimeLeft;
    switch (f.attackPhase) {
      case AttackPhase.windup:
        final p = 1 - left / f.attackWindupTime;
        return FighterArt.stickRestAngle + (FighterArt.stickRaisedAngle - FighterArt.stickRestAngle) * p;
      case AttackPhase.active:
        return 0;
      case AttackPhase.recovery:
        final q = left / f.attackRecoveryTime, e = q * q * (3 - 2 * q);
        return FighterArt.stickRestAngle * (1 - e);
      case null:
        return FighterArt.stickRestAngle;
    }
  }

  // --- Drawing ---

  @override
  void render(Canvas canvas, Fighter f) {
    final defeat = defeatProgress;
    if (defeat >= 1) return; // fully faded out
    final p = spring.current, j = FoldedJoints(p), lift = j.groundLift;
    _place(j, p);

    canvas.save();
    canvas.translate(f.size.x / 2, f.size.y); // to the feet
    if (!f.facingRight) canvas.scale(-1, 1); // forward is always +x (the light flips too)
    canvas.scale(fighterScale);
    drawGroundShadow(canvas, f, 1 - defeat);
    final fading = defeat > 0;
    if (fading) canvas.saveLayer(null, _fade..color = Color.fromRGBO(0, 0, 0, 1 - defeat)); // the knockout fade
    drawJetpackOnBack(canvas, f, 1);

    // Jump stretch and landing squash, around the feet (as the classic art).
    var stretchY = 1.0, widen = 1.0;
    if (f.isAirborne && f.state != FighterState.defeated) {
      final v = (f.verticalSpeed / Fighter.jumpSpeed).clamp(-1.0, 1.0);
      stretchY = 1 + FighterArt.jumpStretch * max(0.0, -v) - FighterArt.jumpTuck * (1 - v.abs());
    }
    final squash = landSquashLeft;
    if (squash > 0) {
      stretchY *= 1 - FighterArt.landSquash * squash;
      widen = 1 + FighterArt.landSquash * 0.6 * squash;
    }
    canvas.save();
    canvas.scale(widen, stretchY);
    canvas.save();
    canvas.scale(figureScale); // as tall as the hitbox (the held items are drawn outside this, at their usual size)

    // Behind the fighter: dash afterimages, the punch smear.
    for (final g in _ghosts) {
      canvas.save();
      canvas.translate((g.x - f.position.x) * (f.facingRight ? 1 : -1) / fighterScale / figureScale, lift);
      canvas.drawPath(_outline, _ghost..color = Color.fromRGBO(255, 255, 255, ghostAlpha * (1 - g.age / FighterArt.afterimageLife)));
      canvas.restore();
    }
    if (_smears.length > 1) {
      _effects
        ..reset()
        ..moveTo(_smears.first.shoulder.dx, _smears.first.shoulder.dy);
      for (final m in _smears) {
        _effects.lineTo(m.fist.dx, m.fist.dy);
      }
      _effects.close();
      canvas.drawPath(_effects, _smear..color = body.palette.light.withValues(alpha: 0.45));
    }

    canvas.translate(0, lift); // the lower foot on the floor
    // One soft shadow for the whole fighter, then the parts back to front, the front arm last with its own shadow.
    canvas.save();
    canvas.translate(3, 4);
    canvas.drawPath(_outline, _shadow);
    canvas.restore();
    final flat = f.isFlashing ? _flash : null;
    var armShadowDone = false;
    for (var i = 0; i < _count; i++) {
      final pl = _placed[i]!;
      if (pl.frontArm && !armShadowDone) {
        armShadowDone = true;
        canvas.save();
        canvas.translate(2, 3);
        canvas.drawPath(_armOutline, _armShadow);
        canvas.restore();
      }
      canvas.save();
      canvas.translate(pl.x, pl.y);
      canvas.rotate(pl.angle * pi / 180);
      if (pl.stretch != 1) canvas.scale(1, pl.stretch);
      pl.part.draw(canvas, body.crease, flat: flat);
      canvas.restore();
    }

    if (_shieldShown > 0) _drawShield(canvas, j, p);

    // The impact star.
    canvas.translate(0, -lift); // (the stars were stored with the lift in)
    for (final st in _stars) {
      final k = st.age / starLife, r = 8 + k * 26;
      _effects.reset();
      for (var i = 0; i < 8; i++) {
        final a = i * 45 + 15.0;
        final p1 = st.at + rot(0, -r, a), p2 = st.at + rot(3, -r * 0.35, a), p3 = st.at + rot(-3, -r * 0.35, a);
        _effects.addPolygon([p1, p2, p3], true);
      }
      canvas.drawPath(_effects, _star..color = Color.fromRGBO(255, 255, 255, 1 - k));
    }
    canvas.restore(); // (figure scale)

    // Held items in the new fist, at their usual size.
    final tip = (j.fistTip(p) + Offset(0, lift)) * figureScale;
    drawHeldItems(canvas, f, tip, attacking: f.state == FighterState.attacking, stickAngle: _stickAngle(f));
    canvas.restore(); // (squash)

    drawHeldSawAtRest(canvas, f); // fixed, exactly where it cuts
    drawStickCrumple(canvas);
    if (fading) canvas.restore();
    canvas.restore();
  }

  /// The block shield: a pale folded paper hexagon just in front of the
  /// forearms (it follows them as they rise). Its paper is see-through
  /// ([shieldOpacity]), its pale creases stronger so it reads at booth size; a
  /// blocked hit lights it up white for a moment.
  void _drawShield(Canvas canvas, FoldedJoints j, FoldedPose p) {
    final cx = _shieldCentre(j, p), cy = j.pelvis.dy - 10;
    final k = _shieldShown, flash = shieldFlash;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(0.55 + 0.45 * k, k); // folds out from a crease along its middle
    const bounds = Rect.fromLTRB(-shieldHalfWidth - 2, -shieldHalfHeight - 2, shieldHalfWidth + 2, shieldHalfHeight + 2);
    canvas.saveLayer(bounds, _shieldLayer..color = Color.fromRGBO(0, 0, 0, k * (shieldOpacity + (0.9 - shieldOpacity) * flash)));
    for (final facet in body.shield.facets) {
      canvas.drawPath(facet.path, flash > 0.35 ? _flash : facet.paint);
    }
    canvas.restore(); // (the layer)
    final crease = body.shieldCrease; // pale creases: the arenas are mostly dark, so ink ones read as grey glass
    crease.color = crease.color.withValues(alpha: (0.85 + 0.15 * flash) * k);
    canvas.drawPath(body.shield.creases, crease);
    canvas.restore();
  }

  /// The shield's middle (x, skeleton units): just past the front forearm and fist.
  double _shieldCentre(FoldedJoints j, FoldedPose p) => max(max(j.elbowF.dx, j.handF.dx), j.fistTip(p).dx) + shieldGap + shieldHalfWidth;

  /// The shield's back corners (x, skeleton units, fully folded out; for the tests).
  double get shieldBackEdge {
    final p = spring.current;
    return _shieldCentre(FoldedJoints(p), p) - shieldHalfWidth;
  }

  /// Where every part goes this frame (draw order from parts() in the
  /// reference), and the outlines for the two soft shadows.
  void _place(FoldedJoints j, FoldedPose p) {
    _count = 0;
    _outline.reset();
    _armOutline.reset();
    final b = body, fl = flap.value;

    void put(FoldedPart part, Offset at, double angle, {double stretch = 1, bool frontArm = false}) {
      final pl = _placed[_count++]!
        ..part = part
        ..x = at.dx
        ..y = at.dy
        ..angle = angle
        ..stretch = stretch
        ..frontArm = frontArm;
      final r = angle * pi / 180, c = cos(r), s = sin(r);
      _matrix
        ..[0] = c
        ..[1] = s
        ..[4] = -s * stretch
        ..[5] = c * stretch
        ..[10] = 1
        ..[12] = pl.x
        ..[13] = pl.y
        ..[15] = 1;
      _outline.addPath(part.outline, Offset.zero, matrix4: _matrix);
      if (frontArm) _armOutline.addPath(part.outline, Offset.zero, matrix4: _matrix);
    }

    // Back arm, back leg, front leg (a limb's space turns by minus its angle, a foot's by plus).
    put(b.upperArmB[litSide(p.uaB)]!, j.shoulderB, -p.uaB);
    put(b.forearmB[litSide(p.faB)]!, j.elbowB, -p.faB);
    put(b.fistB, j.handB, -p.faB);
    put(b.thighB[litSide(p.thB)]!, j.hipB, -p.thB);
    put(b.shinB[litSide(p.shB)]!, j.kneeB, -p.shB);
    put(b.footB, j.ankleB, p.footB);
    put(b.thighF[litSide(p.thF)]!, j.hipF, -p.thF);
    put(b.shinF[litSide(p.shF)]!, j.kneeF, -p.shF);
    put(b.footF, j.ankleF, p.footF);
    // Torso, then the belt: the tails and skirt panels trail with the flap.
    put(b.torso, j.pelvis, p.lean);
    final fa = p.lean + fl, ta = p.lean + fl * 2.2;
    put(b.belt.tailLow, j.pelvis, ta);
    put(b.belt.tailHigh, j.pelvis, ta * 0.8);
    put(b.belt.panelBack, j.pelvis, fa);
    put(b.belt.panelMiddle, j.pelvis, fa * 0.7 + p.lean * 0.3);
    put(b.belt.panelFront, j.pelvis, fa);
    put(b.belt.band, j.pelvis, p.lean);
    put(b.belt.knot, j.pelvis, p.lean);
    // Head, then the headband and its two tails.
    final a = p.lean + p.head, tails = a + fl * 2.4;
    put(b.head.neck, j.neck, a);
    put(b.head.ear, j.neck, a);
    put(b.head.head, j.neck, a);
    put(b.head.eye, j.neck, a);
    put(b.head.bandTailLow, j.neck, tails);
    put(b.head.bandTailHigh, j.neck, tails * 0.85);
    put(b.head.band, j.neck, a);
    // The front arm last, so a punch is never hidden. Its two bones stretch with ext.
    put(b.upperArmF[litSide(p.uaF)]!, j.shoulderF, -p.uaF, stretch: p.ext, frontArm: true);
    put(b.forearmF[litSide(p.faF)]!, j.elbowF, -p.faF, stretch: p.ext, frontArm: true);
    put(b.fistF, j.handF, -p.faF, frontArm: true);
  }
}
