import 'dart:math';

import 'bomb.dart';
import 'controls.dart';
import 'dart.dart';
import 'fighter.dart';

/// How good a CPU opponent is.
class CpuLevel {
  const CpuLevel({
    required this.reactionTime,
    required this.blockChance,
    required this.attackRange,
    required this.aggression,
  });

  /// Seconds between seeing the player's attack start and raising the shield.
  final double reactionTime;

  /// 0..1: chance it tries to block when the player starts an attack in reach.
  final double blockChance;

  /// Distance between the two fighters' centres at which it attacks.
  /// (An attack can land up to 150 apart: half a body + reach + half a body.)
  final double attackRange;

  /// 0..1: each time it decides, the chance it walks in or attacks instead of waiting.
  final double aggression;

  /// Opponent 1 in Survival. Every opponent reacts fast enough to block a
  /// punch (reactionTime under [blockLimit]); harder ones block more often.
  static const easy = CpuLevel(reactionTime: 0.07, blockChance: 0.3, attackRange: 130, aggression: 0.5);

  /// The hardest it gets, from opponent [maxOpponent] on.
  static const hardest =
      CpuLevel(reactionTime: 0.04, blockChance: 0.7, attackRange: 140, aggression: 0.85);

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
  static const double threatRange = 160; // the player's attack counts as "in reach" this close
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

  /// Forget everything (new round). The fighter's own reset clears its keys.
  void reset() {
    _plan = _Plan.wait;
    _planLeft = 0;
    _thinkLeft = 0;
    _blockIn = null;
    _blockLeft = 0;
    _sawAttack = false;
    _sawDarts.clear();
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
      if (mine >= (x - opponent.position.x).abs()) continue; // the player would get there first
      if (best == null || mine < (best - me.position.x).abs()) best = x;
    }
    return best;
  }

  /// Called every frame of the fight, before the fighters move. [items] are
  /// where items lie on the floor; [bomb] is a thrown bomb, if any; [darts]
  /// are thrown darts.
  void think(double dt, Fighter me, Fighter opponent,
      {List<double> items = const [], Bomb? bomb, List<Dart> darts = const []}) {
    final input = me.input;
    final opponentOnRight = opponent.position.x > me.position.x;
    final distance = (opponent.position.x - me.position.x).abs();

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
          input.left = itemX < me.position.x;
          input.right = itemX > me.position.x;
        }
      case _Plan.approach:
        if (distance <= _stopRangeFor(me)) {
          _plan = _Plan.wait; // close enough: stop and attack on the next decision
          input.left = input.right = false;
        } else {
          input.left = !opponentOnRight;
          input.right = opponentOnRight;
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
    final trapped = awayRight ? me.position.x >= Fighter.maxX - edgeMargin : me.position.x <= Fighter.minX + edgeMargin;
    if (!trapped) {
      input.right = awayRight;
      input.left = !awayRight;
      return;
    }
    input.left = input.right = false;
    if (bomb.fuseLeft <= jumpWhenFuseLeft && bomb.catches(me)) input.jumpPressed = true;
  }

  void _decide(Fighter me, Fighter opponent, PlayerInput input, double distance, double? itemX) {
    if (_plan == _Plan.backOff || !me.canAct) return; // finish what it's doing first
    if (me.holdsBomb) {
      // Throw from a safe distance, with the player in front; otherwise get to that distance.
      final inFront = me.facingRight == opponent.position.x > me.position.x;
      if (distance < throwMinDistance) {
        _plan = _Plan.backOff;
        _planLeft = tooCloseBackOffTime;
      } else if (distance > throwMaxDistance) {
        _plan = _Plan.approach;
      } else if (inFront) {
        input.attackPressed = true; // throws (then runs from it, see _flee)
        _plan = _Plan.wait;
      }
      return;
    }
    if (me.holdsDarts) {
      // Throw from a distance, with the player in front and not blocking; otherwise get to that distance.
      final inFront = me.facingRight == opponent.position.x > me.position.x;
      if (distance < dartMinDistance) {
        _plan = _Plan.backOff;
        _planLeft = tooCloseBackOffTime;
      } else if (distance > dartMaxDistance) {
        _plan = _Plan.approach;
      } else if (inFront && !opponent.isBlocking) {
        input.attackPressed = true; // throws one dart (if the last throw's cooldown is over)
        _plan = _Plan.wait;
      }
      return;
    }
    final keen = _random.nextDouble() < level.aggression;
    if (!keen) {
      _plan = _Plan.wait;
    } else if (distance > attackRangeFor(me) && itemX != null) {
      _plan = _Plan.fetchItem; // an item is closer to it than to the player: go and get it
    } else if (distance > attackRangeFor(me)) {
      _plan = _Plan.approach;
      if (distance > dashDistance && _random.nextDouble() < dashChance) input.dashPressed = true;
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
