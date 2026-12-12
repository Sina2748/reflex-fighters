import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'fighter.dart';
import 'scale.dart';

/// A thrown paper dart: it flies level for a moment, then drops in a curve
/// and lands on the floor (or a ledge it comes down onto), where it lies
/// harmless for a bit and fades. Touching the other fighter while flying
/// knocks them out (unless they block facing it: then it bounces off). A
/// barrier or a world wall stops it: it drops and can't hit anyone. Only rules here; the game draws it.
class Dart {
  /// Thrown by [thrower] from the front hand at chest height (the middle of
  /// the punch box), towards the way they face.
  Dart.thrownBy(this.thrower)
      : floorY = thrower.floorY,
        arena = thrower.arena,
        x = thrower.position.x + (thrower.facingRight ? 1 : -1) * (thrower.size.x / 2 + width / 2),
        y = thrower.position.y - thrower.size.y * 0.625,
        _speedX = thrower.facingRight ? speed : -speed,
        cause = KoCause.dart,
        robot = null;

  /// Shot by a station's robot ([robot]) driven by [thrower], from ([x], [y]) the way [right] says.
  Dart.shotBy(this.thrower, this.robot, this.x, this.y, {required bool right})
      : floorY = thrower.floorY,
        arena = thrower.arena,
        _speedX = right ? speed : -speed,
        cause = KoCause.robot;

  // --- Tuning numbers ---
  static const double speed = 900; // pixels per second forwards
  static const double straightTime = 0.25; // flies perfectly level this long (~225 px)...
  static const double gravity = 1600 * fighterScale; // ...then drops like this: lands ~537 px from the hand
  // (a shorter fighter throws from lower down, so gravity shrinks with fighterScale to keep the same fall time)
  static const double landedTime = 0.4; // lies on the floor this long...
  static const double fadeTime = 0.2; // ...then fades out over this long and is gone
  static const double width = 24 * fighterScale; // the box that can hit (a bit smaller than the drawing)
  static const double height = 8 * fighterScale;
  static const double bounceSpeedX = 150; // a blocked dart bounces back this fast...
  static const double bounceSpeedUp = 250; // ...and up, then falls
  static const double floatTime = 1; // one that lands in the sea floats this long...
  static const double sinkTime = 0.4; // ...then sinks out of sight over this long and is gone

  final Fighter thrower;

  /// What a hit with it counts as (a robot's dart: "robot").
  final KoCause cause;

  /// The robot that shot it (null: thrown by hand). It goes when the robot's station time is up.
  final Object? robot;
  final double floorY;
  final ArenaLayout arena;

  /// The middle of the dart.
  double x;
  double y;
  double _speedX;
  double _speedY = 0;

  /// Seconds since the throw.
  double age = 0;

  /// Seconds since it landed (0 while it flies).
  double landedAge = 0;

  bool landed = false;

  /// The ledge it landed on (null: the floor or the sea). A lift or ferry carries it (see the match).
  Ledge? onLedge;

  /// It landed in the sea (or lava): it floats, then sinks (see [floatTime]).
  bool inSea = false;

  /// How far it has sunk: 0 while it floats, up to 1 when it is gone.
  double get sunk => inSea ? ((landedAge - floatTime) / sinkTime).clamp(0.0, 1.0) : 0;

  /// Bounced off a shield or stopped by a barrier: it falls and can't hit anyone any more.
  bool blocked = false;

  /// Gone (faded away): the match removes it.
  bool done = false;

  /// Flying and able to hit someone.
  bool get dangerous => !landed && !blocked && !done;

  /// Still in the level part of its flight (the game draws a little trail).
  bool get flyingStraight => !blocked && age < straightTime;

  /// Moving towards the right of the screen.
  bool get goingRight => _speedX > 0;

  /// Which way the nose points, in radians (0 = right): it follows the curve.
  double get angle => landed ? (_speedX >= 0 ? 0.0 : pi) : atan2(_speedY, _speedX);

  /// The box that hits.
  Rect get box => Rect.fromCenter(center: Offset(x, y), width: width, height: height);

  void update(double dt) {
    if (done) return;
    if (landed) {
      landedAge += dt;
      if (landedAge >= (inSea ? floatTime + sinkTime : landedTime + fadeTime)) done = true;
      return;
    }
    age += dt;
    final startY = y;
    x += (_speedX + (blocked ? 0 : thrower.hazards?.nudgeAt(Offset(x, y), floorY) ?? 0)) * dt; // (a fan nudges it a little,
    if (!blocked) y += (thrower.hazards?.nudgeUpAt(Offset(x, y), floorY) ?? 0) * dt; // up or down too)
    if (blocked || age > straightTime) {
      // The exact formula for constant gravity, like a jump or the bomb.
      y += _speedY * dt + gravity * dt * dt / 2;
      _speedY += gravity * dt;
    }
    if (!blocked && (x - width / 2 <= 0 || x + width / 2 >= arena.width)) {
      x = x.clamp(width / 2, arena.width - width / 2); // stopped by a wall...
      blocked = true;
      _speedX = 0; // ...and drops straight down
      _speedY = 0;
    }
    for (final b in thrower.projectileSolids) {
      if (blocked || !box.overlaps(b.rect(floorY))) continue;
      x = goingRight ? b.left - width / 2 : b.right + width / 2; // stopped at its face...
      blocked = true;
      _speedX = 0; // ...and drops straight down
      _speedY = 0;
      if (b is SolidLedge || arena.walls.contains(b)) thrower.hazards?.hit(b); // a wall or floor block takes the hit (cement shrugs it off)
    }
    // Lands on a ledge it comes down onto, otherwise on the floor.
    final ledge = _speedY > 0
        ? arena.landingLedge(x, startY + height / 2, y + height / 2, floorY, moving: thrower.movingLedges, gone: thrower.goneLedges)
        : null;
    final ground = ledge?.top(floorY) ?? floorY;
    if (y >= ground - height / 2) {
      y = ground - height / 2; // lands, lying flat
      landed = true;
      onLedge = ledge;
      inSea = ledge == null && arena.seaUnder(x) != null; // (on the water: it floats, then sinks)
    }
  }

  /// Hit a shield: bounce back and fall, harmless.
  void bounce() {
    blocked = true;
    _speedX = _speedX > 0 ? -bounceSpeedX : bounceSpeedX;
    _speedY = -bounceSpeedUp;
  }
}
