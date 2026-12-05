import 'dart:math';
import 'dart:ui';

import 'fighter.dart';

/// Something that now and then lands on the arena floor for a fighter to pick
/// up: the rolled-paper [StickPickup], the paper [BombPickup] or the
/// [DartPickup] bundle. Only rules
/// here (when it appears, where, for how long, who picks it up); the game
/// draws it. Each kind has its own timer, and only one of each exists at a time.
abstract class FloorPickup {
  FloorPickup({Random? random}) : _random = random ?? Random() {
    reset();
  }

  // --- Tuning numbers shared by every item ---
  static const double lifeTime = 8; // seconds it stays on the floor
  static const double blinkTime = 2; // it blinks for the last seconds before it goes
  static const double minDistance = 200; // appears at least this far from both fighters
  static const double itemGap = 150; // ...and at least this far from another item on the floor

  // --- Each kind sets its own ---
  double get firstMinWait; // seconds before the round's first one appears...
  double get firstMaxWait; // ...picked at random in between
  double get nextMinWait; // seconds before the next one, after the last is used up or gone...
  double get nextMaxWait;
  double get width; // size on the floor (also used to see who touches it)
  double get height;

  /// Does [f] already hold this kind of item?
  bool heldBy(Fighter f);

  /// [f] walked over it: put it in their hand.
  void giveTo(Fighter f);

  final Random _random;

  /// Where the middle of the item is on the floor, or null when there is none.
  double? x;

  /// Seconds before the item on the floor disappears.
  double timeLeft = 0;

  /// Seconds until the next one appears (null while one is on the floor or in use).
  double? _waitLeft;

  bool get onFloor => x != null;

  /// True in the last [blinkTime] seconds, so the game can make it blink.
  bool get isBlinking => onFloor && timeLeft <= blinkTime;

  /// Seconds until the next one appears, or null if none is on its way.
  double? get waitLeft => _waitLeft;

  /// The item's rectangle, lying on the floor at [floorY].
  Rect rect(double floorY) => Rect.fromLTWH(x! - width / 2, floorY - height, width, height);

  /// New round: nothing on the floor, and the short first wait starts again.
  void reset() {
    x = null;
    timeLeft = 0;
    _waitLeft = _rollWait(firstMinWait, firstMaxWait);
  }

  double _rollWait(double lo, double hi) => lo + _random.nextDouble() * (hi - lo);

  /// Runs every frame of the fight (only then). Returns the fighter who
  /// picked the item up this frame, or null. Player 1 ([p1]) wins a tie.
  /// [others] are where other items lie on the floor (a new one keeps its
  /// distance). [inUse] says one is still in play somewhere else (a thrown
  /// bomb), so no new one may appear yet.
  Fighter? update(double dt, Fighter p1, Fighter p2, {List<double> others = const [], bool inUse = false}) {
    if (onFloor) {
      // Picked up? Body touching it, standing on the floor, hands free.
      final r = rect(p1.floorY);
      for (final f in [p1, p2]) {
        if (f.canPickUp && f.body.overlaps(r)) {
          giveTo(f);
          x = null;
          return f;
        }
      }
      timeLeft -= dt;
      if (timeLeft <= 0) x = null; // gone
      return null;
    }
    if (inUse || heldBy(p1) || heldBy(p2)) {
      _waitLeft = null; // one is still in play: no new one until it's gone
      return null;
    }
    _waitLeft ??= _rollWait(nextMinWait, nextMaxWait); // the last one is gone: a longer wait
    _waitLeft = _waitLeft! - dt;
    if (_waitLeft! <= 0) {
      final spot = spawnX(p1.position.x, p2.position.x, others: others);
      if (spot == null) return null; // no room right now: try again next frame
      _waitLeft = null;
      x = spot;
      timeLeft = lifeTime;
    }
    return null;
  }

  /// A random spot on the floor at least [minDistance] from both fighters
  /// ([a] and [b]) and [itemGap] from the other items at [others], inside
  /// the arena edges. Null if there is no such spot.
  double? spawnX(double a, double b, {List<double> others = const []}) {
    // The allowed stretches of floor: the whole arena minus a gap around each fighter (and item).
    var free = [(Fighter.minX, Fighter.maxX)];
    void cut(double centre, double gap) {
      free = [
        for (final (lo, hi) in free) ...[
          if (min(hi, centre - gap) > lo) (lo, min(hi, centre - gap)),
          if (max(lo, centre + gap) < hi) (max(lo, centre + gap), hi),
        ],
      ];
    }

    cut(a, minDistance);
    cut(b, minDistance);
    for (final other in others) {
      cut(other, itemGap);
    }
    final total = free.fold(0.0, (sum, s) => sum + s.$2 - s.$1);
    if (total <= 0) return null;
    // Pick a point along the free stretches, as if they were laid end to end.
    var pick = _random.nextDouble() * total;
    for (final (lo, hi) in free) {
      if (pick <= hi - lo) return lo + pick;
      pick -= hi - lo;
    }
    return free.last.$2;
  }
}

/// The rolled-paper stick (see the stick numbers in fighter.dart).
class StickPickup extends FloorPickup {
  StickPickup({super.random});

  static const double minWait = 2; // seconds before the round's first stick appears...
  static const double maxWait = 4; // ...picked at random in between
  static const double laterMinWait = 6; // seconds before each later stick in the same round...
  static const double laterMaxWait = 10; // ...after the last one is gone
  static const double stickWidth = 90;
  static const double stickHeight = 14;

  @override
  double get firstMinWait => minWait;
  @override
  double get firstMaxWait => maxWait;
  @override
  double get nextMinWait => laterMinWait;
  @override
  double get nextMaxWait => laterMaxWait;
  @override
  double get width => stickWidth;
  @override
  double get height => stickHeight;

  @override
  bool heldBy(Fighter f) => f.holdsStick;

  @override
  void giveTo(Fighter f) => f.pickUpStick();
}

/// The folded paper water bomb (see bomb.dart for throwing and bursting).
class BombPickup extends FloorPickup {
  BombPickup({super.random});

  static const double minWait = 4; // seconds before the round's first bomb appears...
  static const double maxWait = 7;
  static const double laterMinWait = 8; // seconds before each later bomb, after the last one burst or went...
  static const double laterMaxWait = 12;
  static const double size = 36; // a puffy paper balloon about this wide and tall

  @override
  double get firstMinWait => minWait;
  @override
  double get firstMaxWait => maxWait;
  @override
  double get nextMinWait => laterMinWait;
  @override
  double get nextMaxWait => laterMaxWait;
  @override
  double get width => size;
  @override
  double get height => size;

  @override
  bool heldBy(Fighter f) => f.holdsBomb;

  @override
  void giveTo(Fighter f) => f.pickUpBomb();
}

/// A bundle of folded paper darts (see dart.dart for how they fly).
class DartPickup extends FloorPickup {
  DartPickup({super.random});

  static const double minWait = 5; // seconds before the round's first bundle appears...
  static const double maxWait = 8;
  static const double laterMinWait = 8; // seconds before each later bundle, after the last was used up or went...
  static const double laterMaxWait = 12;
  static const double bundleWidth = 40; // three darts in a little fan
  static const double bundleHeight = 22;

  @override
  double get firstMinWait => minWait;
  @override
  double get firstMaxWait => maxWait;
  @override
  double get nextMinWait => laterMinWait;
  @override
  double get nextMaxWait => laterMaxWait;
  @override
  double get width => bundleWidth;
  @override
  double get height => bundleHeight;

  @override
  bool heldBy(Fighter f) => f.holdsDarts;

  @override
  void giveTo(Fighter f) => f.pickUpDarts();
}
