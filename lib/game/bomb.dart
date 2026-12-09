import 'dart:ui';

import 'arena.dart';
import 'fighter.dart';
import 'pickup.dart';
import 'scale.dart';

/// A thrown paper water bomb: it flies forward in an arc, lands (on the
/// floor, or on a ledge it comes down onto), and bursts [fuseTime] seconds
/// after the throw, wherever it is. It bounces off a barrier. Every fighter
/// whose body touches the blast circle is knocked out: the thrower too, and
/// blocking doesn't help (nor does a barrier). Only rules here; the game draws it.
class Bomb {
  /// Thrown by [thrower] towards the way they face. It starts at the
  /// thrower's feet (at its resting height above what they stand on), so the
  /// arc is the same from wherever it is thrown and lands about 380 px ahead.
  Bomb.thrownBy(this.thrower)
      : floorY = thrower.floorY,
        arena = thrower.arena,
        x = thrower.position.x,
        y = thrower.position.y - BombPickup.size / 2,
        _speedX = thrower.facingRight ? throwSpeedX : -throwSpeedX,
        _speedY = -throwSpeedUp;

  /// A copy of [b] in flight (to work out where it will land).
  Bomb._copy(Bomb b)
      : thrower = b.thrower,
        floorY = b.floorY,
        arena = b.arena,
        x = b.x,
        y = b.y,
        _speedX = b._speedX,
        _speedY = b._speedY,
        landed = b.landed;

  // --- Tuning numbers ---
  static const double throwSpeedX = 650; // pixels per second forwards
  static const double throwSpeedUp = 650; // pixels per second upwards at the throw
  static const double gravity = 2200; // gentler than a jump's, so it's a lob: lands ~384 px ahead after ~0.59 s
  static const double fuseTime = 0.7; // seconds from the throw to the burst (it lands at ~0.59 s)
  static const double blastRadius = 150 * fighterScale; // pixels around the middle of the bomb (112.5)
  static const double floatTime = 1; // one that lands in the sea floats this long (no blast: it fizzled)...
  static const double sinkTime = 0.4; // ...then sinks out of sight over this long and is gone
  static const double barrierBounce = 0.5; // bouncing off a barrier keeps this much of its sideways speed (reversed)

  final Fighter thrower;
  final double floorY;
  final ArenaLayout arena;

  /// The middle of the bomb.
  double x;
  double y;
  double _speedX;
  double _speedY;

  /// Seconds since the throw.
  double age = 0;

  /// It has burst (the match then removes it).
  bool burst = false;

  /// Lying on the floor or a ledge (after landing).
  bool landed = false;

  /// The ledge it landed on (null: the floor or the sea). A lift or ferry carries it (see the match).
  Ledge? onLedge;

  /// It landed in the sea (or lava): it fizzles out without a blast, floats for
  /// [floatTime] and sinks. (The match removes it once [sunkAway].)
  bool inSea = false;

  /// Seconds since it landed in the sea.
  double seaAge = 0;

  /// How far it has sunk: 0 while it floats, up to 1 when it is gone.
  double get sunk => inSea ? ((seaAge - floatTime) / sinkTime).clamp(0.0, 1.0) : 0;

  /// It fizzled in the sea and has sunk out of sight.
  bool get sunkAway => inSea && seaAge >= floatTime + sinkTime;

  /// Seconds until it bursts.
  double get fuseLeft => fuseTime - age;

  Offset get centre => Offset(x, y);

  /// Where it will come to rest (where it is, once landed): it flies a copy
  /// of itself forward, so bounces and ledges are counted too.
  double get landingX {
    if (landed) return x;
    final copy = Bomb._copy(this);
    for (var i = 0; i < 1000 && !copy.landed; i++) {
      copy._fly(1 / 120);
    }
    return copy.x;
  }

  /// Will it come down in the sea (and fizzle, no blast)? It flies a copy of itself forward, like [landingX].
  bool get landsInSea {
    if (landed) return inSea;
    final copy = Bomb._copy(this);
    for (var i = 0; i < 1000 && !copy.landed; i++) {
      copy._fly(1 / 120);
    }
    return arena.seaUnder(copy.x) != null && copy.y >= floorY - BombPickup.size / 2 - 0.5;
  }

  /// Move it along its arc. Returns true on the frame it bursts (never once it is in the sea).
  bool update(double dt) {
    if (burst) return false;
    age += dt;
    if (inSea) {
      seaAge += dt; // fizzled: it just floats and sinks
      return false;
    }
    if (!landed) {
      x += (thrower.hazards?.nudgeAt(centre, floorY) ?? 0) * dt; // a fan nudges it a little...
      y += (thrower.hazards?.nudgeUpAt(centre, floorY) ?? 0) * dt; // ...up or down too
      _fly(dt);
      if (landed && arena.seaUnder(x) != null && y >= floorY - BombPickup.size / 2 - 0.5) {
        inSea = true; // splash: the fuse goes out
        return false;
      }
    }
    // A tiny allowance, because adding up 1/60 s sixty times isn't exactly 1.0.
    if (age >= fuseTime - 1e-6) {
      burst = true;
      return true;
    }
    return false;
  }

  void _fly(double dt) {
    const half = BombPickup.size / 2;
    final startX = x, startY = y;
    // The exact formula for constant gravity (like a jump), so the arc is the same at any frame rate.
    x += _speedX * dt;
    y += _speedY * dt + gravity * dt * dt / 2;
    _speedY += gravity * dt;
    if (x <= arena.minX || x >= arena.maxX) {
      x = x.clamp(arena.minX, arena.maxX); // hit a wall: stops going sideways...
      _speedX = 0; // ...and drops straight down
    }
    for (final b in thrower.solidBarriers) {
      if (!Rect.fromCenter(center: centre, width: BombPickup.size, height: BombPickup.size).overlaps(b.rect(floorY))) continue;
      final fromASide = startX + half <= b.left || startX - half >= b.right;
      final goLeft = fromASide ? startX < b.centreX : x < b.centreX;
      x = goLeft ? b.left - half : b.right + half;
      if (fromASide) _speedX = -_speedX * barrierBounce; // hit its side: bounce back (coming down on top: just slide off)
    }
    // Lands on a ledge it comes down onto, otherwise on the floor.
    final ledge = _speedY > 0 ? arena.landingLedge(x, startY + half, y + half, floorY, moving: thrower.movingLedges) : null;
    final restY = (ledge?.top(floorY) ?? floorY) - half;
    if (y >= restY) {
      y = restY; // landed: it sits there
      _speedX = _speedY = 0;
      landed = true;
      onLedge = ledge;
    }
  }

  /// Does the blast circle touch [f]'s body? (Closest point of the body
  /// rectangle to the bomb's middle, closer than [blastRadius].)
  bool catches(Fighter f) => reaches(f.body);

  /// Does the blast circle touch the rectangle [b] (a body, or a wall)?
  bool reaches(Rect b) {
    final nearestX = x.clamp(b.left, b.right);
    final nearestY = y.clamp(b.top, b.bottom);
    final dx = x - nearestX, dy = y - nearestY;
    return dx * dx + dy * dy <= blastRadius * blastRadius;
  }
}
