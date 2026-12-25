import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'fighter.dart';
import 'scale.dart';

/// The kinds of item (an arena can make each drop more or less often, see arenas.dart).
enum ItemKind { stick, bomb, darts, fan, jetpack, mine, gasCan, saw }

/// Something that now and then lands on the arena floor for a fighter to pick
/// up: the rolled-paper [StickPickup], the paper [BombPickup], the
/// [DartPickup] bundle, the jetpack, the mine or the gas can. Only rules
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
  static const double ledgeSpawnChance = 0.6; // chance it appears on top of a ledge (any row, if there is room) instead of the floor
  static const int spotTries = 6; // a new one tries this many random spots and takes the one furthest from the other items
  static const double fanClearance = 40; // ...never on a desk fan's base
  static const double spikeClearance = 40; // ...nor right by a spike wall (it slides off the tacks)
  static const int maxOnFloor = 5; // no more than this many items lie around at once (all kinds together)

  // --- Each kind sets its own ---
  ItemKind get kind;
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

  /// May [f] pick it up now (besides having free hands)? Yes, unless a kind
  /// says otherwise. (None does now: a mine pack can be picked up with your
  /// mines still down; it's setting a 4th one down that is refused.)
  bool canTake(Fighter f) => true;

  final Random _random;

  /// How often it drops in this arena: 1 normal, 2 twice as often (waits
  /// halved), 0 never (see [Arena.itemWeights]). Takes effect from the next wait.
  double dropWeight = 1;

  /// Where the middle of the item is on the floor, or null when there is none.
  double? x;

  /// The ledge it lies on (null: on the floor).
  Ledge? ledge;

  /// How far above the floor it lies (0 on the floor, the ledge's height on a ledge).
  double get level => ledge?.height ?? 0;

  /// Seconds before the item on the floor disappears.
  double timeLeft = 0;

  /// Seconds until the next one appears (null while one is on the floor or in use).
  double? _waitLeft;

  bool get onFloor => x != null;

  /// True in the last [blinkTime] seconds, so the game can make it blink.
  bool get isBlinking => onFloor && timeLeft <= blinkTime;

  /// Seconds until the next one appears, or null if none is on its way.
  double? get waitLeft => _waitLeft;

  /// The item's rectangle, lying on the floor at [floorY] (or on its ledge).
  Rect rect(double floorY) => Rect.fromLTWH(x! - width / 2, floorY - level - height, width, height);

  /// New round: nothing on the floor, and the short first wait starts again.
  void reset() {
    x = null;
    ledge = null;
    timeLeft = 0;
    _waitLeft = dropWeight > 0 ? _rollWait(firstMinWait, firstMaxWait) : null;
  }

  /// Put one on the floor at [x] (or on [ledge]) right now, for its full [lifeTime] (Test Lab).
  void place(double x, {Ledge? ledge}) {
    this.x = x;
    this.ledge = ledge;
    timeLeft = lifeTime;
    _waitLeft = null;
  }

  double _rollWait(double lo, double hi) => (lo + _random.nextDouble() * (hi - lo)) / dropWeight;

  /// Runs every frame of the fight (only then). Returns the fighter who
  /// picked the item up this frame, or null. The first of [fighters] wins a tie (player 1). Fighters out of the
  /// round (Fighter.isOut) neither take items nor keep new ones away.
  /// [others] are where other items lie on the floor (a new one keeps its
  /// distance). [inUse] says one is still in play somewhere else (a thrown
  /// bomb), so no new one may appear yet. [arena] has the ledges it may
  /// appear on and the barriers it keeps clear of.
  /// [otherSpots] are the other items as (x, height above the floor): the
  /// new one prefers a spot far from them. [full] says [maxOnFloor] items
  /// already lie around: then it waits.
  Fighter? update(double dt, List<Fighter> fighters,
      {List<double> others = const [],
      List<Offset> otherSpots = const [],
      bool inUse = false,
      bool full = false,
      ArenaLayout arena = ArenaLayout.empty}) {
    if (onFloor) {
      // Picked up? Body touching it, hands free, standing on the same floor or ledge, or in the air (jumping through it).
      final r = rect(fighters.first.floorY);
      for (final f in fighters) {
        if (!f.isOut && f.canPickUp && canTake(f) && (f.isAirborne || f.standingLedge == ledge) && f.body.overlaps(r)) {
          giveTo(f);
          x = ledge = null;
          return f;
        }
      }
      timeLeft -= dt;
      if (timeLeft <= 0) x = ledge = null; // gone
      return null;
    }
    if (dropWeight <= 0) return null; // never drops in this arena
    if (inUse || fighters.any(heldBy)) {
      _waitLeft = null; // one is still in play: no new one until it's gone
      return null;
    }
    _waitLeft ??= _rollWait(nextMinWait, nextMaxWait); // the last one is gone: a longer wait
    _waitLeft = _waitLeft! - dt;
    if (_waitLeft! <= 0 && !full) {
      final spot = _spawnSpot([for (final f in fighters) if (!f.isOut) f.position.x], others, otherSpots, arena);
      if (spot == null) return null; // no room right now: try again next frame
      _waitLeft = null;
      x = spot.$1;
      ledge = spot.$2;
      timeLeft = lifeTime;
    }
    return null;
  }

  /// Where a new one appears: anywhere across the world, on a ledge
  /// ([ledgeSpawnChance], any ledge with room) or on the floor. It tries
  /// [spotTries] random spots and takes the one furthest from the other items.
  (double, Ledge?)? _spawnSpot(List<double> fighterXs, List<double> others, List<Offset> otherSpots, ArenaLayout arena) {
    (double, Ledge?)? best;
    var bestScore = -1.0;
    for (var i = 0; i < spotTries; i++) {
      final spot = _randomSpot(fighterXs, others, arena);
      if (spot == null) continue;
      final at = Offset(spot.$1, spot.$2?.height ?? 0);
      var score = double.infinity; // no other items: any spot will do
      for (final o in otherSpots) {
        score = min(score, (o - at).distance);
      }
      if (best == null || score > bestScore) {
        best = spot;
        bestScore = score;
      }
    }
    return best;
  }

  /// One random spot a new one could appear at (the tests: [_spawnSpot] tries several).
  (double, Ledge?)? pickSpot(List<double> fighterXs, List<double> others, ArenaLayout arena) => _randomSpot(fighterXs, others, arena);

  (double, Ledge?)? _randomSpot(List<double> fighterXs, List<double> others, ArenaLayout arena) {
    final ledges = [for (final l in arena.ledges) if (l is! SolidLedge) l]; // (not on a floor block: it might break under it)
    if (ledges.isNotEmpty && _random.nextDouble() < ledgeSpawnChance) {
      final ledge = ledges[_random.nextInt(ledges.length)];
      final x = spawnX(fighterXs, others: others, from: ledge.left + width / 2, to: ledge.right - width / 2);
      if (x != null) return (x, ledge);
    }
    final x = spawnX(fighterXs,
        others: others,
        from: arena.minX,
        to: arena.maxX,
        barriers: [
          ...arena.barriers,
          ...arena.walls,
          for (final t in arena.trees) t.trunk,
          for (final w in arena.spikeWalls) Barrier(centreX: w.centreX, width: w.width + 2 * spikeClearance, height: w.height), // items slide off the tacks
          for (final s in arena.springs)
            if (!s.raised) Barrier(centreX: s.centreX, width: s.width, height: Spring.height), // not on a spring
          for (final f in arena.fans) Barrier(centreX: f.x, width: 2 * fanClearance, height: 1), // nor a fan's base
        ],
        pits: [
          ...arena.pits,
          for (final w in arena.sea) Pit(centreX: (w.fromX + w.toX) / 2, width: w.width + 40), // never on (or right at) the water
          ..._slivers(arena), // nor behind a wall too close to the world's edge for a fighter to get there
        ]);
    return x == null ? null : (x, null);
  }

  /// The strips of floor between the world's edge and a wall standing too close to it for a fighter to fit (an item
  /// there could never be picked up), as pits to keep items off.
  static List<Pit> _slivers(ArenaLayout arena) {
    const body = Fighter.bodyWidth;
    final edgeLo = arena.minX - body / 2, edgeHi = arena.maxX + body / 2; // (the faces a fighter's body stops at)
    return [
      for (final w in arena.walls)
        if (w.reachesDownTo(0)) ...[
          if (w.centreX - w.width / 2 - edgeLo < body) Pit(centreX: (edgeLo + w.centreX) / 2, width: w.centreX - edgeLo),
          if (edgeHi - (w.centreX + w.width / 2) < body) Pit(centreX: (w.centreX + edgeHi) / 2, width: edgeHi - w.centreX),
        ],
    ];
  }

  /// A random spot between [from] and [to] (the arena edges if not given)
  /// at least [minDistance] from every fighter (at [fighterXs]), [itemGap] from
  /// the other items at [others], clear of the [barriers] (and walls) and
  /// never over a pit's tacks. Null if there is no such spot.
  double? spawnX(List<double> fighterXs,
      {List<double> others = const [],
      double from = Fighter.minX,
      double to = Fighter.maxX,
      List<Barrier> barriers = const [],
      List<Pit> pits = const []}) {
    // The allowed stretches of floor: the whole arena minus a gap around each fighter (and item, and barrier).
    var free = [(from, to)];
    void cut(double centre, double gap) {
      free = [
        for (final (lo, hi) in free) ...[
          if (min(hi, centre - gap) > lo) (lo, min(hi, centre - gap)),
          if (max(lo, centre + gap) < hi) (max(lo, centre + gap), hi),
        ],
      ];
    }

    for (final x in fighterXs) {
      cut(x, minDistance);
    }
    for (final other in others) {
      cut(other, itemGap);
    }
    for (final barrier in barriers) {
      cut(barrier.centreX, barrier.width / 2 + width / 2); // never under a barrier
    }
    for (final pit in pits) {
      cut(pit.centreX, pit.width / 2 + width / 2); // never on the tacks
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

  @override
  ItemKind get kind => ItemKind.stick;

  // (Every item's waits were cut by about a third in Task 4.5: items drop more often.)
  static const double minWait = 0.7; // seconds before the round's first stick appears...
  static const double maxWait = 2; // ...picked at random in between
  static const double laterMinWait = 2; // seconds before each later stick in the same round...
  static const double laterMaxWait = 4; // ...after the last one is gone
  static const double stickWidth = 110 * fighterScale; // size on the floor (scale.dart; 90 before the longer stick)
  static const double stickHeight = 14 * fighterScale;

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

  @override
  ItemKind get kind => ItemKind.bomb;

  static const double minWait = 1.3; // seconds before the round's first bomb appears...
  static const double maxWait = 2.7;
  static const double laterMinWait = 2.7; // seconds before each later bomb, after the last one burst or went...
  static const double laterMaxWait = 4.7;
  static const double size = 36 * fighterScale; // a puffy paper balloon about this wide and tall (27)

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

  @override
  ItemKind get kind => ItemKind.darts;

  static const double minWait = 2; // seconds before the round's first bundle appears...
  static const double maxWait = 3.3;
  static const double laterMinWait = 2.7; // seconds before each later bundle, after the last was used up or went...
  static const double laterMaxWait = 4.7;
  static const double bundleWidth = 40 * fighterScale; // three darts in a little fan
  static const double bundleHeight = 22 * fighterScale;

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

/// The folded paper hand fan (see the fan numbers in fighter.dart).
class FanPickup extends FloorPickup {
  FanPickup({super.random});

  @override
  ItemKind get kind => ItemKind.fan;

  static const double minWait = 3; // seconds before the round's first fan appears...
  static const double maxWait = 5;
  static const double laterMinWait = 5; // ...and each later one, after the last is used up or gone
  static const double laterMaxWait = 8;
  static const double fanWidth = 44 * fighterScale; // lying folded on the floor
  static const double fanHeight = 18 * fighterScale;

  @override
  double get firstMinWait => minWait;
  @override
  double get firstMaxWait => maxWait;
  @override
  double get nextMinWait => laterMinWait;
  @override
  double get nextMaxWait => laterMaxWait;
  @override
  double get width => fanWidth;
  @override
  double get height => fanHeight;

  @override
  bool heldBy(Fighter f) => f.holdsFan;

  @override
  void giveTo(Fighter f) => f.pickUpFan();
}

/// The paper-rocket jetpack (see the jetpack numbers in fighter.dart).
class JetpackPickup extends FloorPickup {
  JetpackPickup({super.random});

  @override
  ItemKind get kind => ItemKind.jetpack;

  static const double minWait = 3; // seconds before the round's first jetpack appears...
  static const double maxWait = 6;
  static const double laterMinWait = 5; // ...and each later one, after the last burned out or went
  static const double laterMaxWait = 8;
  static const double packWidth = 30 * fighterScale;
  static const double packHeight = 44 * fighterScale;

  @override
  double get firstMinWait => minWait;
  @override
  double get firstMaxWait => maxWait;
  @override
  double get nextMinWait => laterMinWait;
  @override
  double get nextMaxWait => laterMaxWait;
  @override
  double get width => packWidth;
  @override
  double get height => packHeight;

  @override
  bool heldBy(Fighter f) => f.holdsJetpack;

  @override
  void giveTo(Fighter f) => f.pickUpJetpack();
}

/// A pack of [Fighter.minesPerPack] folded paper pressure mines (see items.dart).
class MinePickup extends FloorPickup {
  MinePickup({super.random});

  @override
  ItemKind get kind => ItemKind.mine;

  static const double minWait = 3; // seconds before the round's first mine appears...
  static const double maxWait = 5;
  static const double laterMinWait = 5; // ...and each later pack, after the last one's mines were all set down (or thrown away) or it went
  static const double laterMaxWait = 8;
  static const double pickupWidth = 40 * fighterScale; // in the open it's easy to see; once set down it lies flat and faint
  static const double pickupHeight = 26 * fighterScale; // a little stack of 3

  @override
  double get firstMinWait => minWait;
  @override
  double get firstMaxWait => maxWait;
  @override
  double get nextMinWait => laterMinWait;
  @override
  double get nextMaxWait => laterMaxWait;
  @override
  double get width => pickupWidth;
  @override
  double get height => pickupHeight;

  @override
  bool heldBy(Fighter f) => f.holdsMine;

  @override
  void giveTo(Fighter f) => f.pickUpMine();
}

/// The paper chainsaw (see the saw numbers in fighter.dart). Rare, like the
/// jetpack, and only one in the world at a time (none drops while one is held).
class SawPickup extends FloorPickup {
  SawPickup({super.random});

  @override
  ItemKind get kind => ItemKind.saw;

  static const double minWait = 3; // seconds before the round's first chainsaw appears...
  static const double maxWait = 6;
  static const double laterMinWait = 5; // ...and each later one, after the last ran out of fuel, was thrown away or went
  static const double laterMaxWait = 8;
  static const double sawWidth = 82 * fighterScale; // lying on its side: the drawing's size (sawArtWidth x sawArtHeight in fighter_art.dart; a test checks)
  static const double sawHeight = 29 * fighterScale;

  @override
  double get firstMinWait => minWait;
  @override
  double get firstMaxWait => maxWait;
  @override
  double get nextMinWait => laterMinWait;
  @override
  double get nextMaxWait => laterMaxWait;
  @override
  double get width => sawWidth;
  @override
  double get height => sawHeight;

  @override
  bool heldBy(Fighter f) => f.holdsSaw;

  @override
  void giveTo(Fighter f) => f.pickUpSaw();
}

/// The folded paper gas can (see gas.dart for the trail and its fire).
class GasCanPickup extends FloorPickup {
  GasCanPickup({super.random});

  @override
  ItemKind get kind => ItemKind.gasCan;

  static const double minWait = 4; // seconds before the round's first gas can appears...
  static const double maxWait = 7;
  static const double laterMinWait = 6; // ...and each later one, after the last one's fire is out (or it went)
  static const double laterMaxWait = 9;
  static const double canWidth = 32 * fighterScale; // a boxy paper can (24 x 30)
  static const double canHeight = 40 * fighterScale;

  @override
  double get firstMinWait => minWait;
  @override
  double get firstMaxWait => maxWait;
  @override
  double get nextMinWait => laterMinWait;
  @override
  double get nextMaxWait => laterMaxWait;
  @override
  double get width => canWidth;
  @override
  double get height => canHeight;

  @override
  bool heldBy(Fighter f) => f.holdsGasCan || f.isPouring;

  @override
  void giveTo(Fighter f) => f.pickUpGasCan();
}
