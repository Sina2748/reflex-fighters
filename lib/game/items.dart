import 'dart:ui';

import 'arena.dart';
import 'bomb.dart';
import 'fighter.dart';
import 'scale.dart';

/// A small folded paper mine, set down at its owner's feet (on the floor or
/// the ledge they stand on). It arms after [armTime]; from then on the other
/// fighter coming anywhere inside its blast circle ([blastRadius], as big as
/// a bomb's) sets it off, on the ground or in the air: a burst that can't be
/// blocked and knocks out whoever it reaches (the owner too, if they stand
/// in it). The owner can walk over it safely. A bomb blast that reaches it
/// sets it off too. Only rules here; the game draws it.
class Mine {
  Mine.placedBy(this.owner)
      : x = owner.mineSpotX, // (kept wholly on the surface: the feet may be past its end)
        ledge = owner.standingLedge,
        floorY = owner.floorY;

  // --- Tuning numbers ---
  static const double armTime = 0.8; // seconds after it is set down before it can go off
  static const double blastRadius = Bomb.blastRadius; // its burst reaches as far as a bomb's (112.5)
  static const double width = Fighter.mineWidth; // how wide it is drawn lying flat (30)
  static const double height = 8 * fighterScale; // flat

  final Fighter owner;

  /// Where its middle is (a lift or ferry it lies on carries it).
  double x;

  /// The ledge it lies on (null: the floor).
  final Ledge? ledge;
  final double floorY;

  /// Seconds since it was set down.
  double age = 0;

  bool get armed => age >= armTime;

  /// The y of the surface it lies on.
  double get surfaceY => floorY - (ledge?.height ?? 0);

  Offset get centre => Offset(x, surfaceY - height / 2);

  /// The mine's rectangle, lying on its surface.
  Rect get rect => Rect.fromCenter(center: centre, width: width, height: height);

  void update(double dt) => age += dt;

  /// Does [f] set it off? Only the other fighter, only once armed: any part
  /// of their body inside the blast circle (so it can't be jumped over: the
  /// circle is wider than a jump).
  bool setOffBy(Fighter f) => armed && f != owner && f.state != FighterState.defeated && reaches(f.body);

  /// How far from its middle (sideways) a fighter standing on its floor or
  /// ledge sets it off: the blast circle plus half a body.
  static double triggerHalfWidth(Fighter f) => blastRadius + f.size.x / 2;

  /// Does its burst reach the rectangle [r] (a body)? Closest point of the
  /// rectangle to its middle, within [blastRadius].
  bool reaches(Rect r) {
    final c = centre;
    final dx = c.dx - c.dx.clamp(r.left, r.right), dy = c.dy - c.dy.clamp(r.top, r.bottom);
    return dx * dx + dy * dy <= blastRadius * blastRadius;
  }
}
