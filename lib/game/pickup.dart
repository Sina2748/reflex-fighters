import 'dart:math';
import 'dart:ui';

import 'fighter.dart';

/// The rolled-paper stick that now and then lands on the arena floor.
/// Only rules here (when it appears, where, for how long, who picks it up);
/// the game draws it. Only one stick exists at a time.
class StickPickup {
  StickPickup({Random? random}) : _random = random ?? Random() {
    reset();
  }

  // --- Tuning numbers ---
  static const double minWait = 2; // seconds before the round's first stick appears...
  static const double maxWait = 4; // ...picked at random in between
  static const double nextMinWait = 6; // seconds before each later stick in the same round...
  static const double nextMaxWait = 10; // ...after the last one is gone
  static const double lifeTime = 8; // seconds it stays on the floor
  static const double blinkTime = 2; // it blinks for the last seconds before it goes
  static const double minDistance = 200; // appears at least this far from both fighters
  static const double width = 90; // size on the floor (also used to see who touches it)
  static const double height = 14;

  final Random _random;

  /// Where the middle of the stick is on the floor, or null when there is none.
  double? x;

  /// Seconds before the stick on the floor disappears.
  double timeLeft = 0;

  /// Seconds until the next stick appears (null while one is on the floor or held).
  double? _waitLeft;

  bool get onFloor => x != null;

  /// True in the last [blinkTime] seconds, so the game can make it blink.
  bool get isBlinking => onFloor && timeLeft <= blinkTime;

  /// Seconds until the next stick appears, or null if none is on its way.
  double? get waitLeft => _waitLeft;

  /// The stick's rectangle, lying on the floor at [floorY].
  Rect rect(double floorY) => Rect.fromLTWH(x! - width / 2, floorY - height, width, height);

  /// New round: no stick anywhere, and the short first wait starts again.
  void reset() {
    x = null;
    timeLeft = 0;
    _waitLeft = _rollWait(minWait, maxWait);
  }

  double _rollWait(double lo, double hi) => lo + _random.nextDouble() * (hi - lo);

  /// Runs every frame of the fight (only then). Returns the fighter who
  /// picked the stick up this frame, or null. Player 1 ([p1]) wins a tie.
  Fighter? update(double dt, Fighter p1, Fighter p2) {
    if (onFloor) {
      // Picked up? Body touching the stick, standing on the floor, hands free.
      final r = rect(p1.floorY);
      for (final f in [p1, p2]) {
        if (f.canPickUpStick && f.body.overlaps(r)) {
          f.pickUpStick();
          x = null;
          return f;
        }
      }
      timeLeft -= dt;
      if (timeLeft <= 0) x = null; // gone
      return null;
    }
    if (p1.holdsStick || p2.holdsStick) {
      _waitLeft = null; // someone has it: no new one until it's gone
      return null;
    }
    _waitLeft ??= _rollWait(nextMinWait, nextMaxWait); // the last stick is gone: a longer wait
    _waitLeft = _waitLeft! - dt;
    if (_waitLeft! <= 0) {
      _waitLeft = null;
      x = spawnX(p1.position.x, p2.position.x);
      timeLeft = lifeTime;
    }
    return null;
  }

  /// A random spot on the floor at least [minDistance] from both fighters,
  /// inside the arena edges.
  double spawnX(double a, double b) {
    // The allowed stretches of floor: the whole arena minus a gap around each fighter.
    var free = [(Fighter.minX, Fighter.maxX)];
    for (final f in [a, b]) {
      free = [
        for (final (lo, hi) in free) ...[
          if (min(hi, f - minDistance) > lo) (lo, min(hi, f - minDistance)),
          if (max(lo, f + minDistance) < hi) (max(lo, f + minDistance), hi),
        ],
      ];
    }
    final total = free.fold(0.0, (sum, s) => sum + s.$2 - s.$1);
    if (total <= 0) return (Fighter.minX + Fighter.maxX) / 2; // can't happen in this arena
    // Pick a point along the free stretches, as if they were laid end to end.
    var pick = _random.nextDouble() * total;
    for (final (lo, hi) in free) {
      if (pick <= hi - lo) return lo + pick;
      pick -= hi - lo;
    }
    return free.last.$2;
  }
}
