import 'dart:math';

import 'controls.dart';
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

  static const easy = CpuLevel(reactionTime: 0.35, blockChance: 0.3, attackRange: 130, aggression: 0.5);
}

/// What the CPU is doing between decisions.
enum _Plan { wait, approach, backOff }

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

  /// Time an attack takes from button press to being able to move again.
  static const double attackTime = Fighter.windupTime + Fighter.activeTime + Fighter.recoveryTime;

  final CpuLevel level;
  final Random _random;

  _Plan _plan = _Plan.wait;
  double _planLeft = 0;
  double _thinkLeft = 0;
  double? _blockIn; // counting down to raising the shield
  double _blockLeft = 0; // shield is up while this is above 0
  bool _sawAttack = false; // already reacted to the player's current attack

  /// Forget everything (new round). The fighter's own reset clears its keys.
  void reset() {
    _plan = _Plan.wait;
    _planLeft = 0;
    _thinkLeft = 0;
    _blockIn = null;
    _blockLeft = 0;
    _sawAttack = false;
  }

  /// Called every frame of the fight, before the fighters move.
  void think(double dt, Fighter me, Fighter opponent) {
    final input = me.input;
    final opponentOnRight = opponent.position.x > me.position.x;
    final distance = (opponent.position.x - me.position.x).abs();

    // 1. Notice the player starting an attack, and maybe block it a bit later.
    final opponentAttacking = opponent.state == FighterState.attacking;
    if (opponentAttacking && !_sawAttack) {
      _sawAttack = true;
      if (distance <= threatRange && _random.nextDouble() < level.blockChance) _blockIn = level.reactionTime;
    } else if (!opponentAttacking) {
      _sawAttack = false;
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
      _decide(me, input, distance);
    }

    // 3. Keep doing the current plan.
    switch (_plan) {
      case _Plan.wait:
        input.left = input.right = false;
      case _Plan.approach:
        if (distance <= level.attackRange) {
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

  void _decide(Fighter me, PlayerInput input, double distance) {
    if (_plan == _Plan.backOff || !me.canAct) return; // finish what it's doing first
    final keen = _random.nextDouble() < level.aggression;
    if (!keen) {
      _plan = _Plan.wait;
    } else if (distance > level.attackRange) {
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
