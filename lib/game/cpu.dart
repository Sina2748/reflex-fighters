import 'dart:math';

import 'arena.dart';
import 'bomb.dart';
import 'controls.dart';
import 'dart.dart';
import 'fighter.dart';
import 'ledge_graph.dart';
import 'scale.dart';

/// How good a CPU opponent is.
class CpuLevel {
  const CpuLevel({
    required this.reactionTime,
    required this.blockChance,
    required this.attackRange,
    required this.aggression,
    this.alwaysFetchItems = false,
    this.firstAttackDelay = 0,
  });

  /// Seconds between seeing the player's attack start and raising the shield.
  final double reactionTime;

  /// 0..1: chance it tries to block when the player starts an attack in reach.
  final double blockChance;

  /// Distance between the two fighters' centres at which it attacks.
  /// (An attack can land up to body width + reach apart: 112.5 at fighterScale 0.75.)
  final double attackRange;

  /// 0..1: each time it decides, the chance it walks in or attacks instead of waiting.
  final double aggression;

  /// Goes for every item on the floor or a ledge (climbing if needed), even
  /// one nearer the other fighter, before anything else but blocking and
  /// running from a bomb. (Only the demo; the others fetch an item only when it's nearer to them.)
  final bool alwaysFetchItems;

  /// Seconds into a round before it attacks or throws at all, so the round
  /// starts with some moving about. (Only the demo; 0 for the others.)
  final double firstAttackDelay;

  /// Opponent 1 in Survival. Every opponent reacts fast enough to block a
  /// punch (reactionTime under [blockLimit]); harder ones block more often.
  static const easy = CpuLevel(reactionTime: 0.07, blockChance: 0.3, attackRange: 130 * fighterScale, aggression: 0.5);

  /// The hardest it gets, from opponent [maxOpponent] on.
  static const hardest =
      CpuLevel(reactionTime: 0.04, blockChance: 0.7, attackRange: 140 * fighterScale, aggression: 0.85);

  /// The title screen's demo: blocks a lot and fast, attacks rarely, grabs
  /// every item and waits a moment before attacking, so a round lasts long
  /// enough to show off the moves and the items (about 6-10 s on average:
  /// aggression went from 0.35 to 0.45 when the walls and pits came, which slowed rounds down).
  static const demo = CpuLevel(
    reactionTime: 0.06,
    blockChance: 0.8,
    attackRange: 135 * fighterScale,
    aggression: 0.45,
    alwaysFetchItems: true,
    firstAttackDelay: 1.5,
  );

  /// An attack can land 0.10 s after it starts (as soon as the windup ends),
  /// and the CPU sees it one frame late, so slower reactions never block in time.
  static const double blockLimit = 0.10;

  /// From this opponent on, every number is at its [hardest].
  static const int maxOpponent = 10;

  /// The level of Survival opponent [n] (1, 2, 3 ...): small even steps from
  /// [easy] to [hardest], then it stays at [hardest].
  static CpuLevel forOpponent(int n) {
    // Goes from [from] at opponent 1 to [to] at opponent [last], in even steps.
    double steps(double from, double to, int last) => from + (to - from) * (n.clamp(1, last) - 1) / (last - 1);
    return CpuLevel(
      reactionTime: steps(easy.reactionTime, hardest.reactionTime, maxOpponent),
      blockChance: steps(easy.blockChance, hardest.blockChance, maxOpponent),
      attackRange: steps(easy.attackRange, hardest.attackRange, maxOpponent),
      aggression: steps(easy.aggression, hardest.aggression, maxOpponent),
    );
  }
}

/// What the CPU is doing between decisions.
enum _Plan { wait, approach, backOff, fetchItem }

/// Controls a fighter by "pressing keys": it only writes into the fighter's
/// [PlayerInput], exactly like the keyboard does for a human. It never changes
/// the fighter's state, timers or position, so it follows the same rules.
class CpuBrain {
  CpuBrain(this.level, {Random? random}) : _random = random ?? Random();

  // --- Tuning numbers ---
  static const double thinkEvery = 0.2; // seconds between decisions
  static const double threatRange = 160 * fighterScale; // the player's attack counts as "in reach" this close (120)
  static const double blockHoldTime = 0.4; // how long it holds the shield up
  static const double backOffChance = 0.4; // chance to step back after attacking
  static const double backOffTime = 0.35; // seconds of walking away (after the attack ends)
  static const double dashDistance = 450; // only dashes in from further than this
  static const double dashChance = 0.25; // chance to dash in when it decides to approach from far
  static const double throwMinDistance = 250; // throws a bomb when the player is this far...
  static const double throwMaxDistance = 500; // ...up to this far (it lands ~384 px ahead)
  static const double tooCloseBackOffTime = 0.3; // seconds it steps back when too close to throw
  static const double dangerMargin = 60; // runs from a bomb this much further than the blast reaches
  static const double edgeMargin = 20; // this close to an arena edge counts as trapped
  static const double jumpWhenFuseLeft = 0.3; // trapped: jumps this long before the burst
  static const double dartMinDistance = 250; // throws darts when the player is this far...
  static const double dartMaxDistance = 520; // ...up to this far (a dart lands ~590 px from the thrower)
  static const double dartThreatRange = 300; // notices an incoming dart this close
  static const double barrierJumpDistance = 140; // jumps a barrier in its way once its body is this close to it
  static const double ledgeJumpGap = 30; // to reach an item on a ledge, jumps from this far outside the ledge's end...
  static const double ledgeSpotSize = 12; // ...give or take this much
  static const double airSteerSlack = 4; // in the air, stops steering this close above where it wants to land
  static const double ledgeEdgeKeep = 8; // jumping from a ledge (or landing on one), stays this far inside its ends
  static const double pitJumpDistance = 60; // walking towards a pit, jumps once this close to its edge
  static const double pitSafety = 4; // in the air, aims to come down at least this far outside a pit

  /// Time an attack takes from button press to being able to move again.
  static const double attackTime = Fighter.windupTime + Fighter.activeTime + Fighter.recoveryTime;

  /// How good it is. The match changes this at the start of each Survival round.
  CpuLevel level;
  final Random _random;

  _Plan _plan = _Plan.wait;
  double _planLeft = 0;
  double _thinkLeft = 0;
  double? _blockIn; // counting down to raising the shield
  double _blockLeft = 0; // shield is up while this is above 0
  bool _sawAttack = false; // already reacted to the player's current attack
  final _sawDarts = <Dart>{}; // incoming darts it already decided about
  double? _airGoal; // where it aimed to land when it jumped onto a ledge
  double? _goalX; // where it is walking to this frame (null: nowhere in particular)
  double _roundTime = 0; // seconds of fighting this round (for [CpuLevel.firstAttackDelay])

  /// Not attacking yet: too early in the round (see [CpuLevel.firstAttackDelay]).
  bool get _holdingFire => _roundTime < level.firstAttackDelay;

  /// Forget everything (new round). The fighter's own reset clears its keys.
  void reset() {
    _roundTime = 0;
    _plan = _Plan.wait;
    _planLeft = 0;
    _thinkLeft = 0;
    _blockIn = null;
    _blockLeft = 0;
    _sawAttack = false;
    _sawDarts.clear();
    _airGoal = null;
  }

  /// Distance at which it attacks: further with a stick, because the stick reaches further.
  double attackRangeFor(Fighter me) =>
      level.attackRange + (me.holdsStick ? Fighter.stickReach - Fighter.attackReach : 0);

  /// Distance at which it stops walking in: throwing distance with a bomb or darts, attack range otherwise.
  double _stopRangeFor(Fighter me) =>
      me.holdsBomb ? throwMaxDistance : (me.holdsDarts ? dartMaxDistance : attackRangeFor(me));

  /// The nearest item on the floor (at [items]) that is closer to it than to
  /// the player, if its hands are free. Null if there's none worth fetching.
  double? _itemToFetch(Fighter me, Fighter opponent, List<double> items) {
    if (me.holdsItem) return null;
    double? best;
    for (final x in items) {
      final mine = (x - me.position.x).abs();
      if (!level.alwaysFetchItems && mine >= (x - opponent.position.x).abs()) continue; // the player would get there first
      if (best == null || mine < (best - me.position.x).abs()) best = x;
    }
    return best;
  }

  /// Called every frame of the fight, before the fighters move. [items] are
  /// where items lie (on the floor or a ledge); [ledgeItems] says which ledge
  /// each item lying on a ledge is on (by its x); [bomb] is a thrown bomb, if any; [darts] are thrown darts.
  void think(double dt, Fighter me, Fighter opponent,
      {List<double> items = const [], Map<double, Ledge> ledgeItems = const {}, Bomb? bomb, List<Dart> darts = const []}) {
    _goalX = null;
    _think(dt, me, opponent, items: items, ledgeItems: ledgeItems, bomb: bomb, darts: darts);
    guardPits(me); // whatever it decided, never into a pit
  }

  void _think(double dt, Fighter me, Fighter opponent,
      {required List<double> items, required Map<double, Ledge> ledgeItems, Bomb? bomb, required List<Dart> darts}) {
    final input = me.input;
    final opponentOnRight = opponent.position.x > me.position.x;
    final distance = (opponent.position.x - me.position.x).abs();
    _roundTime += dt;

    // 0. Its own bomb, or any bomb landing close by, is about to burst: get away (nothing else matters).
    if (bomb != null &&
        (bomb.thrower == me || (bomb.landingX - me.position.x).abs() <= Bomb.blastRadius + dangerMargin)) {
      _flee(me, bomb);
      return;
    }

    // 1. Notice the player starting an attack, and maybe block it a bit later.
    final opponentAttacking = opponent.state == FighterState.attacking;
    if (opponentAttacking && !_sawAttack) {
      _sawAttack = true;
      if (distance <= threatRange && _random.nextDouble() < level.blockChance) _blockIn = level.reactionTime;
    } else if (!opponentAttacking) {
      _sawAttack = false;
    }
    // ...and the same for a dart coming at it: decide once per dart.
    _sawDarts.retainWhere(darts.contains);
    for (final dart in darts) {
      final comingAtMe = dart.thrower != me && dart.dangerous && dart.goingRight == (dart.x < me.position.x);
      if (!comingAtMe || (dart.x - me.position.x).abs() > dartThreatRange || !_sawDarts.add(dart)) continue;
      if (_random.nextDouble() < level.blockChance) _blockIn ??= level.reactionTime;
    }
    if (_blockIn != null) {
      _blockIn = _blockIn! - dt;
      if (_blockIn! <= 0) {
        _blockIn = null;
        _blockLeft = blockHoldTime;
      }
    }
    if (_blockLeft > 0) {
      _blockLeft -= dt;
      input
        ..left = false
        ..right = false
        ..block = true;
      return;
    }
    input.block = false;

    // 2. Every so often, decide what to do next.
    _thinkLeft -= dt;
    if (_thinkLeft <= 0) {
      _thinkLeft = thinkEvery;
      _decide(me, opponent, input, distance, _itemToFetch(me, opponent, items));
    }

    // 3. Keep doing the current plan.
    switch (_plan) {
      case _Plan.wait:
        input.left = input.right = false;
      case _Plan.fetchItem:
        // Walk to the item; picking it up happens by itself on touching it.
        final itemX = _itemToFetch(me, opponent, items);
        if (itemX == null) {
          _plan = _Plan.wait;
          input.left = input.right = false;
        } else {
          travel(me, itemX, ledgeItems[itemX]); // (null: it's on the floor)
        }
      case _Plan.approach:
        // Close enough is only enough from where its attack can actually reach the player.
        final levelOk = _canHitFromHere(me, opponent);
        if (levelOk && distance <= _stopRangeFor(me) && !me.isAirborne) {
          _plan = _Plan.wait; // close enough: stop and attack on the next decision
          input.left = input.right = false;
        } else if (levelOk) {
          travel(me, opponent.position.x, _levelOf(me)); // along its own level (or down, if it's falling)
        } else {
          travel(me, opponent.position.x, _levelOf(opponent)); // climb up (or step down) to the player's level
        }
      case _Plan.backOff:
        input.left = opponentOnRight;
        input.right = !opponentOnRight;
        _planLeft -= dt;
        if (_planLeft <= 0) _plan = _Plan.wait;
    }
  }

  /// Walk away from where [bomb] will land; if the arena edge is in the way,
  /// wait there and jump just before it bursts (the only time the CPU jumps).
  void _flee(Fighter me, Bomb bomb) {
    _plan = _Plan.wait; // decide afresh once the bomb is gone
    _blockIn = null;
    _blockLeft = 0;
    final input = me.input..block = false;
    final spot = bomb.landingX;
    final awayRight = me.position.x > spot || (me.position.x == spot && !bomb.thrower.facingRight);
    final trapped = awayRight ? me.position.x >= me.arena.maxX - edgeMargin : me.position.x <= me.arena.minX + edgeMargin;
    if (!trapped) {
      input.right = awayRight;
      input.left = !awayRight;
      _goalX = awayRight ? me.arena.maxX : me.arena.minX; // (it jumps a pit on the way)
      _jumpBarrierOnTheWay(me, awayRight ? me.arena.maxX : me.arena.minX);
      return;
    }
    input.left = input.right = false;
    if (bomb.fuseLeft <= jumpWhenFuseLeft && bomb.catches(me)) input.jumpPressed = true;
  }

  /// Get to [targetX] on [target] (a ledge, or null for the floor), the
  /// way a player would with the keys. On the same level it just walks.
  /// Otherwise it asks the arena's [LedgeGraph] for the next move: to go
  /// up it follows the shortest chain of jumps, standing just outside the end
  /// of the next ledge (or under it) and jumping, steering onto it; to go
  /// down it walks off the end of its ledge towards the target. In the air it
  /// steers to land where it aimed. (Public so the simulations can move a scripted player the same way.)
  void travel(Fighter me, double targetX, Ledge? target) {
    final input = me.input;
    final x = me.position.x;
    if (me.isAirborne) {
      final aim = _airGoal ?? targetX;
      input.left = aim < x - airSteerSlack;
      input.right = aim > x + airSteerSlack;
      return;
    }
    _airGoal = null;
    final mine = me.standingLedge;
    var goal = targetX;
    final hazards = me.hazards;
    final skipSprings = {
      for (final s in me.arena.springs)
        if (hazards == null || !hazards.springsOn || hazards.wallBetween(x, s.centreX) != null) s, // off, or walled off
    };
    final move = LedgeGraph.of(me.arena).nextMove(mine, target, towardsX: targetX, skipSprings: skipSprings);
    if (move != null && move.isJump) {
      // Up onto the next ledge: from just outside its nearer end (as close as its own ledge allows).
      final step = move.to!;
      final aim = step == target ? targetX : step.centreX;
      final fromLeft = (x - step.left).abs() <= (x - step.right).abs();
      goal = fromLeft ? step.left - ledgeJumpGap : step.right + ledgeJumpGap;
      if (mine != null) goal = goal.clamp(mine.left + ledgeEdgeKeep, mine.right - ledgeEdgeKeep); // don't walk off to get there
      goal = goal.clamp(me.arena.minX, me.arena.maxX);
      if ((x - goal).abs() <= ledgeSpotSize) {
        input.jumpPressed = true; // up, and steer onto the ledge while in the air
        _airGoal = aim.clamp(step.left + ledgeEdgeKeep, step.right - ledgeEdgeKeep);
        input.left = _airGoal! < x;
        input.right = _airGoal! > x;
        return;
      }
    } else if (move != null && move.isSpring) {
      // Onto the spring: it throws the fighter up, and it steers onto the ledge on the way down.
      final spring = move.spring!, step = move.to!;
      goal = spring.centreX;
      if (spring.isOver(x)) {
        final aim = step == target ? targetX : step.centreX;
        _airGoal = aim.clamp(step.left + ledgeEdgeKeep, step.right - ledgeEdgeKeep);
      }
    } else if (move != null) {
      // Down: walk off that end of its ledge.
      goal = move.walkOffLeft! ? mine!.left - ledgeJumpGap : mine!.right + ledgeJumpGap;
    }
    _goalX = goal;
    input.left = goal < x - airSteerSlack;
    input.right = goal > x + airSteerSlack;
    _jumpBarrierOnTheWay(me, goal);
    _punchWallOnTheWay(me, goal);
  }

  /// A breakable wall stands between it and [goalX], and it is right up
  /// against it: punch (it keeps walking into the wall, so it faces it).
  void _punchWallOnTheWay(Fighter me, double goalX) {
    final wall = me.hazards?.wallBetween(me.position.x, goalX);
    if (wall == null || !me.canAct || me.isAirborne || me.heightAboveFloor >= wall.height) return;
    final half = me.size.x / 2;
    final gap = goalX > me.position.x ? wall.left - (me.position.x + half) : (me.position.x - half) - wall.right;
    if (gap <= 2) me.input.attackPressed = true;
  }

  /// Keep out of the arena's pits, whatever the plan says. On the floor,
  /// walking towards a pit: jump it once close if the goal is past it,
  /// otherwise stop; and never dash into one. In the air, coming down over
  /// a pit with nothing in between: steer to the side it can still reach
  /// (the way it was going, if it can make it), so it lands clear.
  /// (Public so the simulations' scripted players can use it too.)
  void guardPits(Fighter me) {
    final hazards = me.hazards;
    if (hazards == null || !hazards.pitsOn || me.arena.pits.isEmpty) return;
    final input = me.input;
    final x = me.position.x;
    if (me.isAirborne) {
      if (me.arena.groundBelow(x, me.position.y, me.floorY) < me.floorY - 0.001) return; // a ledge will catch it
      for (final pit in me.arena.pits) {
        final toRight = pit.right + pitSafety - x, toLeft = x - (pit.left - pitSafety);
        if (toRight <= 0 || toLeft <= 0) continue; // not over this one
        final up = -me.verticalSpeed, h = me.heightAboveFloor;
        final reach = Fighter.airSpeed * (up + sqrt(max(0.0, up * up + 2 * Fighter.gravity * h))) / Fighter.gravity;
        final wantRight = input.right != input.left ? input.right : toRight < toLeft;
        final goRight = wantRight ? (toRight <= reach || toRight < toLeft) : !(toLeft <= reach || toLeft < toRight);
        input.right = goRight;
        input.left = !goRight;
      }
      return;
    }
    if (me.heightAboveFloor > 0.001) return; // on a ledge
    final dir = input.right == input.left ? 0 : (input.right ? 1 : -1);
    for (final pit in me.arena.pits) {
      if (dir != 0) {
        final edge = dir > 0 ? pit.left - x : x - pit.right; // how far ahead its near edge is
        if (edge >= 0 && edge <= pitJumpDistance) {
          final goal = _goalX;
          final pastIt = goal != null && (dir > 0 ? goal > pit.right : goal < pit.left);
          if (pastIt && me.canAct) {
            input.jumpPressed = true; // over it (it keeps steering, see above)
          } else {
            input.left = input.right = false; // nothing to go there for: stop at the edge
          }
        }
      }
      if (input.dashPressed) {
        final dashRight = input.left == input.right ? me.facingRight : input.right;
        final edge = dashRight ? pit.left - x : x - pit.right;
        if (edge >= -me.size.x && edge <= Fighter.dashSpeed * Fighter.dashTime + pitJumpDistance) input.dashPressed = false;
      }
    }
  }

  /// The ledge [f] stands on or is above (null: the floor).
  static Ledge? _levelOf(Fighter f) {
    final ground = f.arena.groundBelow(f.position.x, f.position.y, f.floorY);
    return f.arena.ledgeUnder(f.position.x, ground, f.floorY);
  }

  /// From where it stands, could its attack reach [other]: a punch across
  /// the height difference, a dart along a clear line, a bomb lobbed level or down?
  static bool _canHitFromHere(Fighter me, Fighter other) {
    if (me.holdsBomb) return canThrowBombAt(me, other);
    if (me.holdsDarts) return canThrowDartAt(me, other);
    return canPunchAcross(me, other);
  }

  /// A bomb only goes to a player on the same height or lower (lobbed up at a ledge it would just fall back).
  static bool canThrowBombAt(Fighter me, Fighter other) =>
      (_levelOf(other)?.height ?? 0) <= (_levelOf(me)?.height ?? 0);

  /// A dart flies level at chest height: only at a player on the same level
  /// (the same ledge, or both on the floor) with no barrier tall enough in the way.
  static bool canThrowDartAt(Fighter me, Fighter other) {
    final mine = _levelOf(me);
    if (mine != _levelOf(other)) return false;
    final dartHeight = (mine?.height ?? 0) + me.size.y * 0.625; // see Dart.thrownBy
    final lo = min(me.position.x, other.position.x), hi = max(me.position.x, other.position.x);
    return !me.solidBarriers.any((b) => b.right > lo && b.left < hi && b.height > dartHeight); // (walls too)
  }

  /// Are the two on levels close enough in height for a punch to connect?
  /// (The attack box is between half and three quarters of the body's height above the feet.)
  static bool canPunchAcross(Fighter me, Fighter other) {
    final d = (_levelOf(other)?.height ?? 0) - (_levelOf(me)?.height ?? 0);
    return d > -me.size.y * 0.5 && d < me.size.y * 0.75;
  }

  /// Walking towards [goalX] with a barrier in between: jump once its body
  /// is [barrierJumpDistance] from the barrier (it keeps steering over it).
  void _jumpBarrierOnTheWay(Fighter me, double goalX) {
    if (me.isAirborne || !me.canAct) return;
    final x = me.position.x, half = me.size.x / 2;
    for (final b in me.arena.barriers) {
      final gap = goalX > x
          ? (b.left >= x && b.left < goalX ? b.left - (x + half) : null)
          : (b.right <= x && b.right > goalX ? (x - half) - b.right : null);
      if (gap != null && gap <= barrierJumpDistance) me.input.jumpPressed = true;
    }
  }

  void _decide(Fighter me, Fighter opponent, PlayerInput input, double distance, double? itemX) {
    if (_plan == _Plan.backOff || !me.canAct) return; // finish what it's doing first
    if (level.alwaysFetchItems && itemX != null) {
      _plan = _Plan.fetchItem; // the demo: every item gets picked up and used
      return;
    }
    if (me.holdsBomb) {
      // Throw from a safe distance, with the player in front and not higher up; otherwise get there.
      final inFront = me.facingRight == opponent.position.x > me.position.x;
      if (!canThrowBombAt(me, opponent)) {
        _plan = _Plan.approach; // climb up to the player's level first (see the approach plan)
      } else if (distance < throwMinDistance) {
        _plan = _Plan.backOff;
        _planLeft = tooCloseBackOffTime;
      } else if (distance > throwMaxDistance) {
        _plan = _Plan.approach;
      } else if (inFront && !_holdingFire) {
        input.attackPressed = true; // throws (then runs from it, see _flee)
        _plan = _Plan.wait;
      }
      return;
    }
    if (me.holdsDarts) {
      // Throw from a distance, with the player in front, on its level, in clear view and not blocking; otherwise get there.
      final inFront = me.facingRight == opponent.position.x > me.position.x;
      if (!canThrowDartAt(me, opponent)) {
        _plan = _Plan.approach; // get to the player's level, or past the barrier (see the approach plan)
      } else if (distance < dartMinDistance) {
        _plan = _Plan.backOff;
        _planLeft = tooCloseBackOffTime;
      } else if (distance > dartMaxDistance) {
        _plan = _Plan.approach;
      } else if (inFront && !opponent.isBlocking && !_holdingFire) {
        input.attackPressed = true; // throws one dart (if the last throw's cooldown is over)
        _plan = _Plan.wait;
      }
      return;
    }
    final keen = _random.nextDouble() < level.aggression;
    final inReach = distance <= attackRangeFor(me) && canPunchAcross(me, opponent);
    if (!keen) {
      _plan = _Plan.wait;
    } else if (!inReach && itemX != null) {
      _plan = _Plan.fetchItem; // an item is closer to it than to the player: go and get it
    } else if (!inReach) {
      _plan = _Plan.approach;
      if (distance > dashDistance && _random.nextDouble() < dashChance) input.dashPressed = true;
    } else if (_holdingFire) {
      _plan = _Plan.wait; // in reach, but too early in the round to attack
    } else {
      input.attackPressed = true;
      _plan = _Plan.wait;
      if (_random.nextDouble() < backOffChance) {
        _plan = _Plan.backOff;
        _planLeft = attackTime + backOffTime;
      }
    }
  }
}
