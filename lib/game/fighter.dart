import 'dart:ui';

import 'package:flame/components.dart';

import 'controls.dart';

/// What a fighter is doing at this moment.
enum FighterState { idle, walking, blocking, attacking, dashing, stunned, defeated }

/// The three stages of an attack:
/// windup (getting ready), active (the hit can land), recovery (open to a
/// counter-hit). Short windup + long recovery means attacks are fast but
/// missing one is risky.
enum AttackPhase { windup, active, recovery }

/// One fighter. In Phase 1 it is just a coloured box.
class Fighter extends PositionComponent {
  Fighter({
    required this.color,
    required this.input,
    required this.facingRight,
    required Vector2 startPosition,
  })  : _start = startPosition.clone(),
        _startFacingRight = facingRight,
        super(position: startPosition, size: Vector2(80, 160), anchor: Anchor.bottomCenter);

  // --- Tuning numbers (change these to change how the game feels) ---
  static const double walkSpeed = 260; // pixels per second
  static const double dashSpeed = 1100;
  static const double dashTime = 0.14; // seconds
  static const double dashCooldown = 0.6;
  static const double windupTime = 0.10;
  static const double activeTime = 0.08;
  static const double recoveryTime = 0.28;
  static const double attackReach = 70; // how far the fist reaches past the body
  static const double blockedStunTime = 0.45; // attacker is stunned when blocked
  static const double minX = 60;
  static const double maxX = 1220;
  static const double hitFlashTime = 0.15; // body flashes white when hit

  final Color color;
  final PlayerInput input;
  final Vector2 _start;
  final bool _startFacingRight;
  bool facingRight;

  FighterState state = FighterState.idle;
  AttackPhase? attackPhase;
  double _stateTimer = 0;
  double _dashCooldownLeft = 0;
  double _flashLeft = 0;

  /// Set to true by the game once this attack has hit or been blocked, so
  /// one attack can only connect once.
  bool attackResolved = false;

  /// Called when this fighter starts a dash (the game plays a sound).
  void Function()? onDash;

  bool get isAttackActive => state == FighterState.attacking && attackPhase == AttackPhase.active;
  bool get isBlocking => state == FighterState.blocking;
  bool get canAct => state == FighterState.idle || state == FighterState.walking || state == FighterState.blocking;

  /// Body rectangle in world coordinates.
  Rect get body => Rect.fromLTWH(position.x - size.x / 2, position.y - size.y, size.x, size.y);

  /// The area the attack covers while active.
  Rect get attackBox {
    final top = position.y - size.y * 0.75;
    final h = size.y * 0.25;
    return facingRight
        ? Rect.fromLTWH(position.x + size.x / 2, top, attackReach, h)
        : Rect.fromLTWH(position.x - size.x / 2 - attackReach, top, attackReach, h);
  }

  /// Put the fighter back at the start of a round.
  void reset() {
    position.setFrom(_start);
    facingRight = _startFacingRight;
    state = FighterState.idle;
    attackPhase = null;
    _stateTimer = 0;
    _dashCooldownLeft = 0;
    attackResolved = false;
    _flashLeft = 0;
    input.clear();
  }

  /// Flash the body white for a moment (only a visual effect).
  void flash() => _flashLeft = hitFlashTime;

  /// Called when an attack from the other fighter lands.
  void takeHit() {
    state = FighterState.defeated;
    attackPhase = null;
  }

  /// Called on the attacker when the other fighter blocks the attack.
  void getBlocked() {
    state = FighterState.stunned;
    attackPhase = null;
    _stateTimer = blockedStunTime;
    position.x += facingRight ? -40 : 40; // knocked back a little
  }

  /// Runs every frame while the round is being fought.
  void step(double dt, Fighter opponent) {
    _dashCooldownLeft = (_dashCooldownLeft - dt).clamp(0, dashCooldown);

    switch (state) {
      case FighterState.defeated:
        return;
      case FighterState.stunned:
        _stateTimer -= dt;
        if (_stateTimer <= 0) state = FighterState.idle;
      case FighterState.attacking:
        _stepAttack(dt);
      case FighterState.dashing:
        _stateTimer -= dt;
        position.x += (facingRight ? 1 : -1) * dashSpeed * dt;
        if (_stateTimer <= 0) state = FighterState.idle;
      case FighterState.idle:
      case FighterState.walking:
      case FighterState.blocking:
        _stepFree(dt);
    }

    // Never leave the arena or walk through the opponent.
    position.x = position.x.clamp(minX, maxX);
    _pushApart(opponent);

    // Always face the opponent, unless mid-attack or mid-dash.
    if (canAct) facingRight = opponent.position.x > position.x;

    // "Just pressed" signals only last one frame.
    input.attackPressed = false;
    input.dashPressed = false;
  }

  void _stepFree(double dt) {
    if (input.attackPressed) {
      state = FighterState.attacking;
      attackPhase = AttackPhase.windup;
      _stateTimer = windupTime;
      attackResolved = false;
      return;
    }
    if (input.dashPressed && _dashCooldownLeft == 0) {
      final dir = input.left == input.right ? (facingRight ? 1 : -1) : (input.right ? 1 : -1);
      facingRight = dir > 0;
      state = FighterState.dashing;
      _stateTimer = dashTime;
      _dashCooldownLeft = dashCooldown;
      onDash?.call();
      return;
    }
    if (input.block) {
      state = FighterState.blocking;
      return;
    }
    final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    position.x += dir * walkSpeed * dt;
    state = dir == 0 ? FighterState.idle : FighterState.walking;
  }

  void _stepAttack(double dt) {
    _stateTimer -= dt;
    if (_stateTimer > 0) return;
    switch (attackPhase!) {
      case AttackPhase.windup:
        attackPhase = AttackPhase.active;
        _stateTimer = activeTime;
      case AttackPhase.active:
        attackPhase = AttackPhase.recovery;
        _stateTimer = recoveryTime;
      case AttackPhase.recovery:
        attackPhase = null;
        state = FighterState.idle;
    }
  }

  void _pushApart(Fighter other) {
    final overlap = body.overlaps(other.body);
    if (!overlap) return;
    final minGap = (size.x + other.size.x) / 2;
    if (position.x < other.position.x) {
      position.x = other.position.x - minGap;
    } else {
      position.x = other.position.x + minGap;
    }
    position.x = position.x.clamp(minX, maxX);
  }

  // --- Drawing (plain shapes for now) ---
  @override
  void update(double dt) {
    super.update(dt);
    // Counts in real time, so the flash keeps going during the hit stop.
    if (_flashLeft > 0) _flashLeft -= dt;
  }

  @override
  void render(Canvas canvas) {
    final paint = Paint()..color = _bodyColor();
    canvas.drawRect(size.toRect(), paint);

    // A small "eye" so you can see which way the fighter faces.
    final eyeX = facingRight ? size.x - 22 : 10.0;
    canvas.drawRect(Rect.fromLTWH(eyeX, 24, 12, 12), Paint()..color = const Color(0xFF0E1A2B));

    if (isAttackActive || attackPhase == AttackPhase.windup) {
      final reach = attackPhase == AttackPhase.windup ? attackReach * 0.3 : attackReach;
      final r = facingRight
          ? Rect.fromLTWH(size.x, size.y * 0.25, reach, size.y * 0.25)
          : Rect.fromLTWH(-reach, size.y * 0.25, reach, size.y * 0.25);
      canvas.drawRect(r, Paint()..color = const Color(0xFFFFFFFF));
    }
    if (isBlocking) {
      final x = facingRight ? size.x + 4 : -14.0;
      canvas.drawRect(Rect.fromLTWH(x, 10, 10, size.y - 20), Paint()..color = const Color(0xFFB0BEC5));
    }
  }

  Color _bodyColor() {
    if (_flashLeft > 0) return const Color(0xFFFFFFFF);
    switch (state) {
      case FighterState.defeated:
        return const Color(0xFF455A64);
      case FighterState.stunned:
        return Color.lerp(color, const Color(0xFF000000), 0.45)!;
      case FighterState.dashing:
        return Color.lerp(color, const Color(0xFFFFFFFF), 0.4)!;
      default:
        return color;
    }
  }
}
