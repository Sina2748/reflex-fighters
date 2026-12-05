import 'dart:math';
import 'dart:ui';

import 'fighter.dart';
import 'pickup.dart';

/// A thrown paper water bomb: it flies forward in an arc, lands, and bursts
/// [fuseTime] seconds after the throw, wherever it is. Every fighter whose
/// body touches the blast circle is knocked out: the thrower too, and
/// blocking doesn't help. Only rules here; the game draws it.
class Bomb {
  /// Thrown by [thrower] towards the way they face. It starts at the
  /// thrower's feet (at its resting height above the floor), so the arc is
  /// the same from wherever it is thrown and lands about 380 px ahead.
  Bomb.thrownBy(this.thrower)
      : floorY = thrower.floorY,
        x = thrower.position.x,
        y = thrower.floorY - BombPickup.size / 2,
        _speedX = thrower.facingRight ? throwSpeedX : -throwSpeedX,
        _speedY = -throwSpeedUp;

  // --- Tuning numbers ---
  static const double throwSpeedX = 650; // pixels per second forwards
  static const double throwSpeedUp = 650; // pixels per second upwards at the throw
  static const double gravity = 2200; // gentler than a jump's, so it's a lob: lands ~384 px ahead after ~0.59 s
  static const double fuseTime = 0.7; // seconds from the throw to the burst (it lands at ~0.59 s)
  static const double blastRadius = 150; // pixels around the middle of the bomb

  final Fighter thrower;
  final double floorY;

  /// The middle of the bomb.
  double x;
  double y;
  double _speedX;
  double _speedY;

  /// Seconds since the throw.
  double age = 0;

  /// It has burst (the match then removes it).
  bool burst = false;

  /// Lying on the floor (after landing).
  bool get landed => _speedY == 0 && y >= restY;

  /// Seconds until it bursts.
  double get fuseLeft => fuseTime - age;

  /// Height of the bomb's middle when it lies on the floor.
  double get restY => floorY - BombPickup.size / 2;

  Offset get centre => Offset(x, y);

  /// Where it will come to rest on the floor (where it is, once landed).
  double get landingX {
    if (landed) return x;
    // Time until it falls to its resting height, from y + v*t + g*t*t/2 = restY.
    final t = (-_speedY + sqrt(_speedY * _speedY + 2 * gravity * (restY - y))) / gravity;
    return (x + _speedX * t).clamp(Fighter.minX, Fighter.maxX);
  }

  /// Move it along its arc. Returns true on the frame it bursts.
  bool update(double dt) {
    if (burst) return false;
    age += dt;
    if (!landed) {
      // The exact formula for constant gravity (like a jump), so the arc is the same at any frame rate.
      x += _speedX * dt;
      y += _speedY * dt + gravity * dt * dt / 2;
      _speedY += gravity * dt;
      if (x <= Fighter.minX || x >= Fighter.maxX) {
        x = x.clamp(Fighter.minX, Fighter.maxX); // hit the arena edge: stops going sideways...
        _speedX = 0; // ...and drops straight down
      }
      if (y >= restY) {
        y = restY; // landed: it sits there
        _speedX = _speedY = 0;
      }
    }
    // A tiny allowance, because adding up 1/60 s sixty times isn't exactly 1.0.
    if (age >= fuseTime - 1e-6) {
      burst = true;
      return true;
    }
    return false;
  }

  /// Does the blast circle touch [f]'s body? (Closest point of the body
  /// rectangle to the bomb's middle, closer than [blastRadius].)
  bool catches(Fighter f) {
    final b = f.body;
    final nearestX = x.clamp(b.left, b.right);
    final nearestY = y.clamp(b.top, b.bottom);
    final dx = x - nearestX, dy = y - nearestY;
    return dx * dx + dy * dy <= blastRadius * blastRadius;
  }
}
