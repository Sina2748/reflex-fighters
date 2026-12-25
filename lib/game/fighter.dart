import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import 'arena.dart';
import 'controls.dart';
import 'fighter_art.dart';
import 'hazards.dart';
import 'pickup.dart' show ItemKind;
import 'scale.dart';

/// What a fighter is doing at this moment.
///
/// [jumping] means "in the air and not attacking". Being in the air is
/// tracked separately by [Fighter.isAirborne], because a fighter can also
/// attack, be stunned or be defeated while in the air.
/// [throwing] is the short moment of throwing a paper bomb or a dart.
enum FighterState { idle, walking, blocking, attacking, dashing, stunned, defeated, jumping, throwing }

/// The three stages of an attack:
/// windup (getting ready), active (the hit can land), recovery (open to a
/// counter-hit). Short windup + long recovery means attacks are fast but
/// missing one is risky.
enum AttackPhase { windup, active, recovery }

/// What knocked a fighter out (for the stats: how rounds end).
/// The winner's dances after a round's deciding knockout (drawing only, see [Fighter.dance]): a hop-hop with fists
/// pumping up, a side shuffle with the arms swinging (a little paper jig), and a spin on one foot ending in a pose.
enum DanceMove {
  hop(1.3),
  shuffle(1.5),
  spin(1.4);

  const DanceMove(this.length);

  /// How long it lasts (seconds); then back to the guard.
  final double length;
}

enum KoCause { punch, stick, dart, bomb, mine, pit, fire, sea, saw, spikes, missile, drone, booth, airStrike }

/// One fighter: its rules (moving, attacking, blocking, getting hit).
/// How it looks is up to its [art]. (The game hides it on the title and menu screens.)
class Fighter extends PositionComponent with HasVisibility {
  Fighter({
    required this.color,
    required this.input,
    required this.facingRight,
    required Vector2 startPosition,
    FighterArt? art,
    this.arena = ArenaLayout.empty,
  })  : art = art ?? PrismArt(),
        _start = startPosition.clone(),
        _startFacingRight = facingRight,
        super(position: startPosition, size: Vector2(bodyWidth, bodyHeight), anchor: Anchor.bottomCenter);

  // --- Tuning numbers (change these to change how the game feels) ---
  // Sizes and distances are the first version's numbers times fighterScale (see scale.dart).
  static const double bodyWidth = 80 * fighterScale; // 60 at 0.75
  static const double bodyHeight = 160 * fighterScale; // 120 at 0.75
  static const double walkSpeed = 440; // pixels per second
  static const double dashSpeed = 1430;
  static const double dashTime = 0.14; // seconds
  static const double dashCooldown = 0.6;

  // --- The shove: dashing into the other fighter pushes them back ---
  static const double shoveDistance = 250; // they slide this far away (a bit more than the dash's own ~200)...
  static const double shoveTime = 0.17; // ...over this long (about 25 px a frame, never a jump)...
  static const double shoveRecovery = 0.1; // ...then this long before they can act again
  static const double windupTime = 0.10;
  static const double activeTime = 0.08;
  static const double recoveryTime = 0.28;
  static const double attackReach = 70 * fighterScale; // how far the fist reaches past the body (52.5)
  static const double blockedStunTime = 0.45; // attacker is stunned when blocked...
  static const double blockedKnockBack = 40 * fighterScale; // ...and knocked back this far (30)...
  static const double knockBackTime = 0.12; // ...sliding there over this long, not in one jump
  /// The edges of [ArenaLayout.empty] (the 1280 wide floor most tests use).
  /// A fighter keeps to its own arena's [ArenaLayout.minX] and [ArenaLayout.maxX].
  static const double minX = 60;
  static const double maxX = 1220;
  static const double hitFlashTime = 0.15; // body flashes white when hit
  // Jump: both numbers shrink together, so the time in the air stays ~0.70 s and only the height shrinks.
  static const double jumpSpeed = 1490 * fighterScale; // pixels per second upwards at take-off
  static const double gravity = 4250 * fighterScale; // pixels per second, per second: ~0.70 s in the air, ~195 px high
  static const double airSpeed = 400; // steering left/right in the air: ~280 px across in one jump
  // Edge grip (Task 8.2): surfaces hold a fighter a little past their ends, so nobody drops off sooner than they expect.
  static const double edgeGrip = 18; // standing: still on a surface while the body's middle is within this past its end (not a pit's: see [footReach])
  static const double footReach = 18; // each foot is about this far from the body's middle (the drawn guard stance: front ~15, back ~20); a pit's tacks under either foot is a KO
  // (ledges, branches, floor blocks, wall tops, lifts and ferries; and the floor at the sea, lava or tacks' edge)
  static const double coyoteTime = 0.10; // walked off an edge: a jump still works this long, and the fall starts after it
  static const double landingGrip = 12; // falling onto a surface: lands with the middle up to this far past its end
  static const double maxFallSpeed = 2300; // falls never get faster than this (38 px a frame); only a fall from jetpack height gets there

  // --- In the air: attack, block and pick up (Task 5.9) ---
  static const double landingLag = 0.15; // landing while an air attack is winding up or recovering: can't act this long
  static const double airBlockSteer = 0.5; // blocking in the air, you steer at half the air speed

  // --- The rolled-paper stick (see pickup.dart) ---
  static const int stickUsesPerPickup = 2; // swings before it crumples (3 until the stick balance pass: it decided half the rounds on some arenas)
  static const double stickReach = 160 * fighterScale; // instead of attackReach (120; it was 130 x fighterScale = 97.5 before Task 5.10)
  static const double stickWindupTime = 0.14; // a bit slower than a punch...
  static const double stickActiveTime = 0.10;
  static const double stickRecoveryTime = 0.30;
  // Task 8.4: the stick's hit zone is the drawn stick: while it is out it lies level, its far end [stickReach] past the
  // body, its middle this high above the feet (where the folded art draws it), as long and thick as the drawing.
  static const double stickHitHeight = 82;
  static const double stickHitLength = stickLength * fighterScale; // 82.5
  static const double stickHitThickness = stickThickness * fighterScale; // 10.5
  static const double stickBlockPush = 60 * fighterScale; // a blocked swing pushes the blocker back (no stun for the swinger)...
  static const double stickPushTime = 0.15; // ...sliding there over this long

  /// Overlapping the other fighter or a barrier more than this frame's own
  /// move (after landing on top of them): slides off at most this fast, not in one jump.
  static const double unstickSpeed = 720; // pixels per second (12 a frame)

  // --- The paper grenade (see pickup.dart and bomb.dart; the code calls it a bomb) ---
  static const double throwTime = 0.12; // seconds of throwing, when the thrower can't act
  static const double windupWalkFactor = 0.5; // winding a throw up (attack held), you walk at half speed, for as long as you like

  // --- The paper hand fan (see pickup.dart): swings like a punch, blows instead of knocking out ---
  static const int fanUsesPerPickup = 2; // swings before it crumples
  static const double fanReach = 90; // how far a swing reaches past the body
  static const double fanHeightMargin = 30; // its wind covers the whole body height and this much above the head and below the feet
  static const double fanPush = 260; // a hit blows the other fighter back this far...
  static const double fanAirPush = 340; // ...further if they are in the air...
  static const double fanPushTime = 0.25; // ...sliding there over this long, unable to act
  static const double fanBlockPush = fanPush / 3; // a blocked swing still pushes the blocker back this far

  // --- The paper jetpack: hold attack to fly ---
  static const double jetFuelTime = 1.8; // seconds of thrust in a pack
  static const double jetClimbSpeed = 900; // it climbs at up to this speed (pixels per second)...
  static const double jetLift = gravity + 3000; // ...pushing up harder than gravity pulls down, so it gets there fast

  // --- The paper chainsaw (see pickup.dart): hold attack to run it ---
  /// The held chainsaw's blade, its teeth included, exactly where it is drawn
  /// (FighterArt draws it there: the fist's rest spot plus the saw's own
  /// shape, see drawPaperSaw), in the drawing's units from the feet, facing
  /// right, before fighterScale. Its cutting zone is this and nothing else (Task 6.5).
  static const double sawBladeLength = 45; // the blade, teeth included, in game pixels: the same held and lying on the floor
  static const double _sawBladeStartArt = 52; // where it starts: just in front of the body (9 px past it), in the drawing's units from the feet
  static const double sawTipArt = _sawBladeStartArt + sawBladeLength / fighterScale; // its tip, in the same units (112)
  static const Rect sawBladeArt = Rect.fromLTRB(_sawBladeStartArt, -110, sawTipArt, -94);
  static const double sawReach = sawTipArt * fighterScale - bodyWidth / 2; // the tip is this far past the body's front (54): just more than a punch (52.5), less than the stick (120)
  static const double sawStartup = 0.15; // seconds after it starts before it cuts (the teeth get going)
  static const double sawFuelTime = 2; // seconds of running in a full saw (in total: letting go saves the rest; 3 at first, too strong)
  static const double sawSpeedFactor = 0.6; // while it runs, the holder walks at 60% speed (and can't jump, dash or block)

  // --- The paper gas can (see pickup.dart and gas.dart): attack starts a pour ---
  static const double pourTime = 2; // seconds it pours after one press (see GasTrail.pourTime)

  // --- The paper mines (see pickup.dart and items.dart) ---
  static const int minesPerPack = 3; // mines in a pack picked up from the floor (one set down per attack press)
  static const double mineWidth = 40 * fighterScale; // a mine lying flat is this wide (Mine.width)
  static const double mineSpacing = 120; // never set one down this close to one of your own (they'd stack in one spot)
  static const double mineRefusedTime = 0.3; // a mine that can't go down here (sea, too close to your own): a little shake this long...
  static const double mineShake = 4; // ...this far each way...
  static const double mineShakeSpeed = 60; // ...this fast

  // --- The paper darts (see pickup.dart and dart.dart) ---
  static const int dartsPerBundle = 3; // darts in a bundle picked up from the floor
  static const double dartThrowTime = 0.10; // seconds of throwing one dart (can't act)
  static const double dartCooldown = 0.25; // then this long before the next dart can be thrown

  // --- The paper grenades (see bomb.dart) ---
  static const int grenadesPerPickup = 3; // grenades in one pickup, each its own hold-and-release throw
  static const double grenadeReload = 0.4; // after a throw, this long before the next one can be wound up

  final Color color;
  final FighterArt art;

  /// The barriers and ledges this fighter moves around (bombs and darts it
  /// throws use it too). Changed only between matches, see [moveToArena].
  ArenaLayout arena;

  /// What the arena's walls, springs, fans and pits are doing (the match sets
  /// this; without it, as in most tests, there are no hazards).
  Hazards? hazards;

  /// This round ended with the fighter on the tacks of a pit.
  bool fellInPit = false;

  /// This round ended with the fighter in the sea (or lava).
  bool fellInSea = false;

  /// Seconds left of the little shake after a mine couldn't be set down (0: none).
  double mineRefusedLeft = 0;

  /// How far the body is drawn sunk into the sea after falling in (drawing only: the game sinks it). Lava only since
  /// the sea float: in the sea it floats instead ([floats]).
  double sunk = 0;

  /// Knocked out into the sea or lava: it floats on its back, bobbing, until the round ends (on lava it scorches and
  /// burns away, see [inLava]). Drawing only: the game advances [floatT] and the sea draws it between its wave rows
  /// (see [renderFloating]).
  bool floats = false;

  /// Seconds since it fell into the sea (see [floatPlacement]).
  double floatT = 0;

  /// The stretch of sea it fell into (it drifts out of the shallows into it).
  Sea? floatSea;

  /// What knocked this fighter out this round (null: still standing).
  KoCause? koCause;

  /// Who knocked this fighter out this round, when the match knows (a punch, a dart, a blast's thrower...; null:
  /// still standing, a hazard, or nobody in particular). Task 10.0: for more than two fighters.
  Fighter? koBy;

  /// Knocked out and out of the round: not drawn after the KO, can't be hit, doesn't take or block items, isn't
  /// aimed at and the camera stops framing it (Task 10.0; 2 PLAYERS ends the round at the first KO, so never there).
  bool isOut = false;
  final PlayerInput input;
  final Vector2 _start;
  double _startHeight = 0; // how high above the floor it starts each round (on a ledge), see [moveToArena]
  final bool _startFacingRight;
  bool facingRight;

  FighterState state = FighterState.idle;
  AttackPhase? attackPhase;
  double _stateTimer = 0;
  double _dashCooldownLeft = 0;
  double _flashLeft = 0;
  bool _airborne = false;
  double _verticalSpeed = 0; // pixels per second, negative = going up
  double _slideSpeed = 0; // a knock-back or push still sliding the fighter sideways (pixels per second, + = right)...
  double _slideLeft = 0; // ...for this many more seconds

  /// Swings left with the stick (0 = no stick, so attack is a punch).
  int stickUses = 0;
  bool _swingingStick = false; // the current attack is a stick swing

  /// Grenades left from the pickup (0 = none). The hand holds one until all are thrown.
  int bombsLeft = 0;

  /// Holding a paper grenade (hold attack to wind up, let go to throw).
  bool get holdsBomb => bombsLeft > 0;

  /// (For tests and the Test Lab: true gives a full pickup, false empties the hand of grenades.)
  set holdsBomb(bool v) => bombsLeft = v ? grenadesPerPickup : 0;

  double _bombReloadLeft = 0; // seconds till the next grenade can be wound up

  /// The next grenade can't be wound up yet (just threw one: [grenadeReload]).
  bool get grenadeReloading => holdsBomb && _bombReloadLeft > 1e-9;

  /// Set when a throw starts; the match takes the grenade from here and sets it flying.
  bool threwBomb = false;

  /// How long attack was held for the last throw (the match throws it that far, see Bomb.distanceFor).
  double lastThrowHold = 0;

  double? _windup; // seconds attack has been held while winding a grenade throw up (null: not winding up)

  /// Winding a grenade throw up (attack held): walking at half speed, no jumping, blocking or dashing.
  bool get isWindingUp => _windup != null;

  /// Seconds attack has been held for this throw so far (0 when not winding up).
  double get throwHold => _windup ?? 0;

  /// Darts left in the bundle (0 = none, so attack is a punch).
  int dartsLeft = 0;

  /// Set when a dart is thrown; the match takes it from here and sets it flying.
  bool threwDart = false;

  /// Swings left with the paper fan (0 = no fan).
  int fanUses = 0;
  bool _swingingFan = false; // the current attack is a fan swing

  /// Seconds of jetpack fuel left (0 = no jetpack).
  double jetFuel = 0;

  /// The jetpack is firing this frame (attack held).
  bool thrusting = false;

  /// Mines left in the pack (0 = none, so attack is a punch).
  int minesLeft = 0;

  /// Holding a pack with at least one mine left (attack sets one down).
  bool get holdsMine => minesLeft > 0;

  /// Set when a mine is set down; the match takes it from here.
  bool placedMine = false;

  /// Where this fighter's own mines lie on the ground (the middle of each,
  /// on its surface). The match keeps this up to date; a new mine can't go
  /// down within [mineSpacing] of one. (As many as you like: the arena holds
  /// at most MatchController.maxMinesInArena, the oldest fizzling out.)
  List<Offset> ownMines = const [];

  /// Can a mine be set down right here? Not on the floor over the sea or lava (it would only sink; on a ledge, lift,
  /// ferry, wall or block top above the water it lies there as anywhere), and not within [mineSpacing] of one of your own.
  bool get canSetMineHere {
    final x = mineSpotX; // (where it would really go, not the feet: they can be past a ledge's end)
    if (standingLedge == null && hazards?.seaUnder(x) != null) return false;
    final here = Offset(x, position.y);
    return !ownMines.any((m) => (m - here).distance < mineSpacing);
  }

  /// Where a mine set down now would lie (its middle): at the feet, but kept wholly on the surface stood on. The feet
  /// hold [edgeGrip] past a ledge's end (or a wall's or block's top, a lift's or ferry's ends where it is now), so
  /// there it goes at the very end; on the floor, wholly on the dry ground (not over the sea or lava) and off a pit.
  double get mineSpotX {
    const half = mineWidth / 2;
    double keep(double x, double lo, double hi) => lo <= hi ? x.clamp(lo, hi).toDouble() : (lo + hi) / 2;
    var x = position.x;
    final ledge = standingLedge;
    if (ledge != null) return keep(x, ledge.left + half, ledge.right - half);
    final h = hazards;
    if (h == null || h.seaOn) {
      for (final (a, b) in arena.solidFloor) {
        if (x >= a - edgeGrip && x <= b + edgeGrip) {
          x = keep(x, a + half, b - half);
          break;
        }
      }
    }
    if (h == null || h.pitsOn) {
      for (final p in arena.pits) {
        if (x > p.left - half && x < p.right + half) x = x < p.centreX ? p.left - half : p.right + half;
      }
    }
    return x;
  }

  /// Seconds of chainsaw fuel left (0 = no chainsaw).
  double sawFuel = 0;

  double _sawRun = -1; // seconds the chainsaw has been running (negative: off)

  /// Holding a chainsaw with fuel left.
  bool get holdsSaw => sawFuel > 0;

  /// The chainsaw is running (attack held).
  bool get sawRunning => _sawRun >= 0;

  /// The chainsaw has been running long enough to cut ([sawStartup]).
  bool get sawCutting => _sawRun >= sawStartup;

  /// Called when the chainsaw starts running.
  void Function()? onSawStart;

  /// Called when the chainsaw runs out of fuel (it sputters and is gone).
  void Function()? onSawEmpty;

  /// Where the running chainsaw cuts:
  /// exactly the drawn blade ([sawBladeArt]), at the body's height, the way it faces.
  Rect get sawBox {
    const r = sawBladeArt, s = fighterScale;
    final top = position.y + r.top * s, bottom = position.y + r.bottom * s;
    return facingRight
        ? Rect.fromLTRB(position.x + r.left * s, top, position.x + r.right * s, bottom)
        : Rect.fromLTRB(position.x - r.right * s, top, position.x - r.left * s, bottom);
  }

  /// Holding a full paper gas can (attack starts pouring).
  bool holdsGasCan = false;

  /// Seconds of pouring left (0: not pouring). While pouring you can move,
  /// dash, jump and block, but not punch or pick anything up.
  double pourLeft = 0;

  /// Set when a pour starts; the match takes it from here and starts a trail.
  bool startedPour = false;

  /// This round ended with the fighter's feet in fire.
  bool fellInFire = false;

  /// Called when the gas can is empty (it fades away; hands free again).
  void Function()? onGasCanEmpty;

  /// Pouring gasoline from the can right now.
  bool get isPouring => pourLeft > 0;

  /// Seconds since a paper fan last blew this fighter back (to tell a fan push into a pit).
  double sinceBlown = double.infinity;
  double _dartCooldownLeft = 0;

  /// How long the current throw lasts (a bomb's throw is a bit longer than a dart's).
  double throwDuration = throwTime;

  /// Set to true by the game once this attack has hit or been blocked, so
  /// one attack can only connect once.
  bool attackResolved = false;

  /// Called when this fighter starts a dash (the game plays a sound).
  void Function()? onDash;

  /// Called when this fighter's dash shoves [shoved] (the game plays a thump and flashes them).
  void Function(Fighter shoved)? onShove;

  /// This jump's one air attack is used (a punch, swing, dart or grenade
  /// wind-up started in the air). Landing, a spring or an updraft gives it back.
  bool airAttackUsed = false;

  bool _airAttack = false; // the current attack was started in the air
  bool _wasInUpdraft = false; // an updraft was lifting this fighter last frame

  /// The current attack is an air attack (started in the air).
  bool get isAirAttack => state == FighterState.attacking && _airAttack;

  /// This round ended with the fighter knocked out by an air attack (for the stats).
  bool koByAirAttack = false;

  /// This dash has already shoved someone (one shove per dash).
  bool _shovedThisDash = false;

  /// Seconds since this fighter was last shoved (to tell a shove into a pit).
  double sinceShoved = double.infinity;

  /// Still being shoved, or in the short recovery after it: can't act or pick anything up.
  bool get isShoved => sinceShoved < shoveTime + shoveRecovery;

  /// The dash's cooldown is over (a dash can start once it can act).
  bool get canDash => _dashCooldownLeft == 0;

  /// Called when this fighter jumps (the game plays a sound).
  void Function()? onJump;

  /// The x of the nearest thing coming at this fighter right now (a dart, a
  /// drone's dart, a drone, a missile; not its own), or null: none. The match
  /// sets it. While blocking, the fighter faces it (see [step]), so a shield
  /// can stop a drone's dart from behind; humans and the CPU alike.
  double? Function()? incomingThreatX;

  /// The x of the nearest station shot in the air (a quadcopter or a guided missile, not its own), or null: none. The
  /// match sets it (Task 10.10). While one flies the fighter faces it instead of its enemy (see [step]), blocking too
  /// when nothing nearer comes at it.
  double? Function()? stationShotX;

  /// Called when the stick is used up or knocked away (the game plays a sound).
  void Function()? onStickBreak;

  /// Called when a spring throws this fighter up.
  void Function()? onSpring;

  /// Called when this fighter touches a spike wall ("POP!", like a pit).
  void Function()? onSpikes;

  /// Called when this fighter lands on the tacks of a pit ("POP!").
  void Function()? onPit;

  /// Called when this fighter falls into the sea or lava ("SPLASH!").
  void Function()? onSea;

  /// Called when setting a mine down is refused (over the sea, too close to your own, or 3 already down).
  void Function()? onMineRefused;

  /// Called when the paper fan is used up (it crumples like the stick).
  void Function()? onFanBreak;

  /// Called when the jetpack runs out of fuel (it falls off).
  void Function()? onJetpackEmpty;

  /// Called when the held item is thrown away (S / Down), with what it was.
  void Function(ItemKind kind)? onThrowAway;

  /// Called when a punch (or a stick or fan swing) starts, landing or not (the game plays a swish).
  void Function()? onSwing;

  /// Called when this fighter lands on the floor, a ledge or a lift after a jump or fall of more than [landSoundDrop].
  void Function()? onLand;

  /// How far the last landing that called [onLand] fell (from the highest point since leaving the ground).
  double lastFallDrop = 0;

  /// Called once in a dash when it runs into a barrier or a wall (Task 9.1: the camera bumps).
  void Function()? onDashIntoWall;

  bool _dashBumped = false; // this dash already ran into something

  /// Called once when this fighter is knocked out, with what did it.
  void Function(KoCause cause)? onKo;

  /// A landing after a drop this big (or more) calls [onLand] (smaller ones are just steps).
  static const double landSoundDrop = 40;

  double _airTop = double.infinity; // the highest the feet have been since leaving the ground (for [onLand])

  /// Holding a stick: either swings left, or the last swing is still going.
  bool get holdsStick => stickUses > 0 || _swingingStick;

  /// The current attack is a stick swing (longer reach, slower, pushes a blocker back).
  bool get isStickSwing => state == FighterState.attacking && _swingingStick;

  /// Holding a paper fan: either swings left, or the last swing is still going.
  bool get holdsFan => fanUses > 0 || _swingingFan;

  /// The current attack is a fan swing (blows the other back instead of knocking them out).
  bool get isFanSwing => state == FighterState.attacking && _swingingFan;

  /// Wearing a jetpack with fuel left.
  bool get holdsJetpack => jetFuel > 0;

  /// Holding any item (a fighter holds at most one).
  bool get holdsItem =>
      holdsStick || holdsBomb || holdsDarts || holdsFan || holdsJetpack || holdsMine || holdsGasCan || isPouring || holdsSaw;

  /// Holding at least one dart (attack throws one).
  bool get holdsDarts => dartsLeft > 0;

  /// Can pick an item up: not knocked out, hands free (on the ground or in the air), not inside a station.
  bool get canPickUp => state != FighterState.defeated && !holdsItem && !isShoved && inStation == null;

  // --- Stations (rules in stations.dart) ---
  static const double stationPopSpeed = 450; // leaving a station, the fighter pops up out of it (a ~30 px hop)

  /// The station this fighter is inside (null: none). Inside, it stands still
  /// in the booth; the keys drive the station instead (the match does that).
  Station? inStation;

  /// Could it get into a station now? On the ground, free to act, and not
  /// busy with an item (winding a throw up, pouring, a running chainsaw).
  bool get canEnterStation =>
      inStation == null && !_airborne && canAct && !isWindingUp && !isPouring && !sawRunning && !thrusting && !isShoved;

  /// Get into [s]: stand in its booth (held items stay in the hand, unused).
  void enterStation(Station s) {
    inStation = s;
    position.setValues(s.x, s.surfaceY(floorY));
    state = FighterState.idle;
    attackPhase = null;
    _windup = null;
    _sawRun = -1;
    thrusting = false;
    _slideLeft = 0;
    _airborne = false;
    _airTop = double.infinity;
    _verticalSpeed = 0;
    input.clear();
  }

  /// Out of the station: it pops up out of the booth. [stun]: it can't act this long (the booth broke under it).
  void leaveStation({double stun = 0}) {
    if (inStation == null) return;
    inStation = null;
    if (state == FighterState.defeated) return;
    _airborne = true;
    _verticalSpeed = -stationPopSpeed;
    airAttackUsed = true; // (no attack from the pop)
    attackPhase = null;
    state = stun > 0 ? FighterState.stunned : FighterState.jumping;
    _stateTimer = stun;
  }

  /// Inside a station: it stands still in the booth; only the timers run.
  void _stepInStation(double dt) {
    _dashCooldownLeft = (_dashCooldownLeft - dt).clamp(0, dashCooldown);
    if (_dartCooldownLeft > 0) _dartCooldownLeft -= dt;
    if (_bombReloadLeft > 0) _bombReloadLeft -= dt;
    sinceBlown += dt;
    sinceShoved += dt;
    if (state != FighterState.defeated) state = FighterState.idle;
    input.attackPressed = input.dashPressed = input.jumpPressed = input.throwAwayPressed = false;
  }

  /// Timings and reach of the current attack (a punch, or a stick swing).
  double get attackWindupTime => _swingingStick ? stickWindupTime : windupTime;
  double get attackActiveTime => _swingingStick ? stickActiveTime : activeTime;
  double get attackRecoveryTime => _swingingStick ? stickRecoveryTime : recoveryTime;
  double get currentReach => _swingingStick ? stickReach : (_swingingFan ? fanReach : attackReach);

  /// In the air (from take-off until the feet touch the floor again).
  bool get isAirborne => _airborne;

  /// The main menu's stage only (a picture, never a match): shown in the air rising or falling at [verticalSpeed]
  /// (negative: going up), or back on the floor. Nothing else changes.
  void stageAir(bool inAir, {double verticalSpeed = 0}) {
    _airborne = inAir;
    _verticalSpeed = inAir ? verticalSpeed : 0;
  }

  /// Up/down speed in pixels per second (negative = going up).
  double get verticalSpeed => _verticalSpeed;

  /// The floor line: where the fighter started the round.
  double get floorY => _start.y;

  /// How far the feet are above the floor (0 on the floor, the ledge's height on a ledge).
  double get heightAboveFloor => floorY - position.y;

  /// The ledge this fighter is standing on (null on the floor or in the air): the middle over it, or within
  /// [edgeGrip] past its end, or just walked off it ([coyoteTime]).
  Ledge? get standingLedge {
    if (_airborne) return null;
    final on = _surfaceUnderFeet();
    if (on != null || position.y >= floorY) return on;
    // Not in the air and above the floor: just walked off the surface stood on (coyote time), or about to be
    // found off it when it next moves (see [fall]): still on it till then.
    final last = _coyoteLeft > 0 ? _coyoteLedge : _lastStood;
    return last != null && !goneLedges.contains(last) ? last : null;
  }

  Ledge? _surfaceUnderFeet() =>
      arena.ledgeUnder(position.x, position.y, floorY, moving: movingLedges, gone: goneLedges, grip: edgeGrip);

  /// How far the feet are above whatever is below them: a ledge or the floor (the game draws the shadow there).
  double get heightAboveGround =>
      arena.groundBelow(position.x, position.y, floorY, moving: movingLedges, gone: goneLedges, grip: edgeGrip) - position.y;

  // Coyote time (Task 8.2): just walked off [_coyoteLedge], still at its height for [_coyoteLeft] more seconds.
  Ledge? _lastStood; // the surface stood on last frame
  Ledge? _takeOff; // the surface the current jump started from (it lands back on it within [edgeGrip], see [fall])
  Ledge? _coyoteLedge;
  double _coyoteLeft = 0;

  /// Walked off an edge a moment ago and can still jump as if standing (tests).
  bool get inCoyoteTime => !_airborne && _coyoteLeft > 0;

  /// May walking off [last] give coyote time? Only walking off it on your own: not shoved, knocked back,
  /// blown or pushed by the wind, and not when it broke or a lift went away under the feet.
  bool _coyoteAllowed(Ledge? last) {
    if (last == null || goneLedges.contains(last)) return false;
    if ((position.y - last.top(floorY)).abs() > 0.001) return false; // (a lift moved away: you fall at once)
    if (isSliding || isShoved || sinceBlown < fanPushTime + 0.05 || state != FighterState.walking) return false;
    final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    if (dir == 0 || (dir > 0) != (position.x > last.centreX)) return false; // walking off that end, not pushed off it
    return (hazards?.windOn(body, floorY, airborne: false) ?? 0) == 0;
  }

  /// The lifts and ferries where they are right now (none without hazards).
  List<PlatformLedge> get movingLedges => hazards?.platformLedges ?? const [];

  /// The floor blocks broken right now (nothing stands on them).
  Set<Ledge> get goneLedges => hazards?.goneLedges ?? const {};

  /// The lift or ferry this fighter stood on at the end of the last frame (it carries them; null: none).
  PlatformLedge? riding;

  bool get isAttackActive => state == FighterState.attacking && attackPhase == AttackPhase.active;
  bool get isBlocking => state == FighterState.blocking;
  bool get isFlashing => _flashLeft > 0;

  /// Seconds left in the current timed state (attack phase, dash or stun).
  double get stateTimeLeft => _stateTimer;
  bool get canAct => state == FighterState.idle || state == FighterState.walking || state == FighterState.blocking;

  /// What stops a body, a dart or a bomb: the barriers, and the walls still standing.
  List<Solid> get solidBarriers => hazards?.solids ?? [...arena.fixedSolids, ...arena.blocks];

  /// What stops a dart or a grenade: the barriers, walls still standing, whole tree trunks, spike walls and floor blocks.
  List<Solid> get projectileSolids => hazards?.projectileSolids ?? [...arena.fixedProjectileSolids, ...arena.blocks];

  /// Body rectangle in world coordinates.
  Rect get body => Rect.fromLTWH(position.x - size.x / 2, position.y - size.y, size.x, size.y);

  /// The area the attack covers while active (longer with a stick). A fan's
  /// wind is a taller box over the whole body and [fanReach] past it: it
  /// also catches someone touching or overlapping you (even slipping a little
  /// behind you as the bodies push apart), or standing a step above or below.
  /// The stick while it is out: exactly the drawn stick (level, from [stickHitLength] short of the tip to the tip at
  /// [stickReach] past the body, [stickHitThickness] thick around [stickHitHeight]). Only this knocks a fighter out.
  Rect get stickBox {
    final front = facingRight ? position.x + size.x / 2 + stickReach : position.x - size.x / 2 - stickReach;
    final y = position.y - stickHitHeight;
    return Rect.fromLTRB(facingRight ? front - stickHitLength : front, y - stickHitThickness / 2,
        facingRight ? front : front + stickHitLength, y + stickHitThickness / 2);
  }

  /// Everything the stick sweeps through to get there, from the body's front to the tip at the stick's height: what a
  /// wall, floor block, booth or drone right in front takes the swing from (the swing comes through there).
  Rect get stickSweep {
    final box = stickBox, frontX = facingRight ? position.x + size.x / 2 : position.x - size.x / 2;
    return facingRight ? Rect.fromLTRB(frontX, box.top, box.right, box.bottom) : Rect.fromLTRB(box.left, box.top, frontX, box.bottom);
  }

  Rect get attackBox {
    if (_swingingFan) {
      final top = position.y - size.y - fanHeightMargin;
      final h = size.y + 2 * fanHeightMargin;
      final w = size.x + fanReach;
      return facingRight
          ? Rect.fromLTWH(position.x - size.x / 2, top, w, h)
          : Rect.fromLTWH(position.x + size.x / 2 - w, top, w, h);
    }
    if (_swingingStick) return stickBox;
    final top = position.y - size.y * 0.75;
    final h = size.y * 0.25;
    final reach = currentReach;
    return facingRight
        ? Rect.fromLTWH(position.x + size.x / 2, top, reach, h)
        : Rect.fromLTWH(position.x - size.x / 2 - reach, top, reach, h);
  }

  /// Put the fighter back at the start of a round.
  // --- The winner's dance (drawing only: it never moves the fighter or its hit box; MatchController starts it) ---

  /// The dance being danced now (null: none), and how far into it ([danceT], seconds).
  DanceMove? dance;
  double danceT = 0;

  /// The last dance this fighter danced: the next is always another one.
  DanceMove? lastDance;

  /// Dancing right now.
  bool get dancing => dance != null;

  /// Start [move] (the match picks it).
  void startDance(DanceMove move) {
    dance = move;
    danceT = 0;
    lastDance = move;
  }

  /// The dance's clock: [dt] on; at its end, back to the guard.
  void stepDance(double dt) {
    final d = dance;
    if (d == null) return;
    danceT += dt;
    if (danceT >= d.length) dance = null;
  }

  void reset() {
    dance = null; // (a dance never carries into the next round)
    koBy = null;
    isOut = false;
    position.setValues(_start.x, _start.y - _startHeight); // (starting up on a ledge, it stands on it; with no ledge there it drops)
    facingRight = _startFacingRight;
    state = FighterState.idle;
    attackPhase = null;
    _stateTimer = 0;
    _dashCooldownLeft = 0;
    attackResolved = false;
    _flashLeft = 0;
    _airborne = false;
    _airTop = double.infinity;
    _verticalSpeed = 0;
    _slideSpeed = _slideLeft = 0;
    _lastStood = null;
    _takeOff = null;
    _endCoyote();
    stickUses = 0;
    _swingingStick = false;
    bombsLeft = 0;
    _bombReloadLeft = 0;
    threwBomb = false;
    lastThrowHold = 0;
    _windup = null;
    dartsLeft = 0;
    threwDart = false;
    _dartCooldownLeft = 0;
    fanUses = 0;
    _swingingFan = false;
    jetFuel = 0;
    thrusting = false;
    minesLeft = 0;
    placedMine = false;
    ownMines = const [];
    holdsGasCan = false;
    pourLeft = 0;
    startedPour = false;
    sawFuel = 0;
    _sawRun = -1;
    fellInFire = false;
    sinceBlown = double.infinity;
    sinceShoved = double.infinity;
    _shovedThisDash = false;
    fellInPit = false;
    fellInSea = false;
    riding = null;
    airAttackUsed = false;
    _airAttack = false;
    _wasInUpdraft = false;
    koByAirAttack = false;
    mineRefusedLeft = 0;
    sunk = 0;
    floats = false;
    floatT = 0;
    floatSea = null;
    koCause = null;
    inStation = null;
    input.clear();
  }

  /// A new arena (between matches only): its layout, and where this fighter
  /// starts each round there (also its floor line). Back at the start, fresh.
  void moveToArena(ArenaLayout layout, Vector2 start, {double startHeight = 0}) {
    arena = layout;
    _start.setFrom(start);
    _startHeight = startHeight;
    reset();
  }

  /// Picked up a stick from the floor.
  void pickUpStick() => stickUses = stickUsesPerPickup;

  /// Picked up a paper bomb from the floor.
  void pickUpBomb() {
    bombsLeft = grenadesPerPickup;
    _bombReloadLeft = 0;
  }

  /// Picked up a bundle of darts from the floor.
  void pickUpDarts() => dartsLeft = dartsPerBundle;

  /// Picked up a paper fan.
  void pickUpFan() => fanUses = fanUsesPerPickup;

  /// Picked up a jetpack (full of fuel).
  void pickUpJetpack() => jetFuel = jetFuelTime;

  /// Picked up a pack of paper mines.
  void pickUpMine() => minesLeft = minesPerPack;

  /// Picked up a paper chainsaw (full of fuel).
  void pickUpSaw() => sawFuel = sawFuelTime;

  /// Picked up a paper gas can (full).
  void pickUpGasCan() => holdsGasCan = true;

  /// The can stops pouring early (its trail was lit by a bomb): it is empty now.
  void emptyGasCan() {
    if (!isPouring) return;
    pourLeft = 0;
    onGasCanEmpty?.call();
  }

  /// What is in the hand right now (null: nothing). A gas can that is
  /// pouring counts too (it can't be thrown away, see [canThrowAway]).
  ItemKind? get heldKind => holdsStick
      ? ItemKind.stick
      : holdsBomb
          ? ItemKind.bomb
          : holdsDarts
              ? ItemKind.darts
              : holdsFan
                  ? ItemKind.fan
                  : holdsJetpack
                      ? ItemKind.jetpack
                      : holdsMine
                          ? ItemKind.mine
                          : holdsGasCan || isPouring
                              ? ItemKind.gasCan
                              : holdsSaw
                                  ? ItemKind.saw
                                  : null;

  /// Can the held item be thrown away now? Something in the hand, and not
  /// while attacking, pouring, stunned (or being shoved) or knocked out. In the air is fine.
  bool get canThrowAway =>
      holdsItem &&
      !isPouring &&
      state != FighterState.attacking &&
      state != FighterState.stunned &&
      state != FighterState.defeated &&
      !isShoved;

  /// S / Down: the held item is gone for good (nothing is left on the floor;
  /// the game only shows it crumpling away). A bomb doesn't go off; mines
  /// already set down stay, only the ones left in the pack go. Hands free at
  /// once. The item's spawner sees nobody holds it and starts its "later" wait.
  void throwAway() {
    if (!canThrowAway) return;
    final kind = heldKind!;
    _windup = null; // (a throw being wound up is cancelled)
    stickUses = 0;
    _swingingStick = false;
    bombsLeft = 0; // (all the grenades left go)
    dartsLeft = 0;
    fanUses = 0;
    _swingingFan = false;
    jetFuel = 0;
    thrusting = false;
    minesLeft = 0;
    holdsGasCan = false;
    sawFuel = 0;
    _sawRun = -1;
    onThrowAway?.call(kind);
  }

  /// The match is over: whatever is in the hand is gone, quietly (no
  /// crumple, no throw; a pour stops). Nothing from the fight shows behind the results.
  void emptyHands() {
    _windup = null;
    stickUses = 0;
    _swingingStick = false;
    bombsLeft = 0; // (all the grenades left go)
    dartsLeft = 0;
    fanUses = 0;
    _swingingFan = false;
    jetFuel = 0;
    thrusting = false;
    minesLeft = 0;
    holdsGasCan = false;
    pourLeft = 0;
    sawFuel = 0;
    _sawRun = -1;
  }

  /// The stick is gone (used up or knocked away).
  void _loseStick() {
    final had = holdsStick;
    stickUses = 0;
    _swingingStick = false;
    if (had) onStickBreak?.call();
  }

  /// Flash the body white for a moment (only a visual effect).
  void flash() => _flashLeft = hitFlashTime;

  /// Called when an attack from the other fighter (or a hazard, see [cause]) lands.
  void takeHit({KoCause cause = KoCause.punch, Fighter? by}) {
    if (koCause == null) koBy = by;
    koCause ??= cause;
    final first = state != FighterState.defeated;
    state = FighterState.defeated;
    if (first) onKo?.call(koCause!);
    attackPhase = null;
    _loseStick(); // the stick is knocked away
    bombsLeft = 0; // grenades not yet thrown just disappear (no burst), even mid wind-up
    _windup = null;
    dartsLeft = 0; // so do darts not yet thrown
    fanUses = 0; // the fan, the jetpack and a mine in hand are lost too
    _swingingFan = false;
    jetFuel = 0;
    thrusting = false;
    minesLeft = 0; // (mines already set down stay)
    holdsGasCan = false; // a full can is lost; a pour stops (what's poured stays)
    pourLeft = 0;
    sawFuel = 0; // so is a chainsaw
    _sawRun = -1;
  }

  /// Called on the blocker when a stick (or fan) swing hits the shield:
  /// pushed back (a short slide, see [step]).
  void pushedBackBy(Fighter attacker) => attacker.isFanSwing
      ? _slide((attacker.position.x < position.x ? 1 : -1) * fanBlockPush, fanPushTime)
      : _slide((attacker.position.x < position.x ? 1 : -1) * stickBlockPush, stickPushTime);

  /// Called when a paper fan swing lands: blown back (further in the air),
  /// sliding over [fanPushTime] and unable to act until it ends. No KO.
  void blownBackBy(Fighter attacker) {
    _sawRun = -1;
    final away = attacker.position.x < position.x ? 1 : -1;
    _slide(away * (_airborne ? fanAirPush : fanPush), fanPushTime);
    state = FighterState.stunned;
    attackPhase = null;
    _stateTimer = fanPushTime;
    sinceBlown = 0;
  }

  /// Mid-dash: the moment the bodies touch, on the same floor or ledge (both
  /// on the ground), the other fighter is shoved, shield or not. Once per dash.
  /// Returns true if it shoved [other]. (The dash's one shove is marked by the caller, so one frame's dash can shove
  /// everyone it runs into at once: Task 10.1, with more than two fighters.)
  bool _tryShove(Fighter other) {
    if (_shovedThisDash || _airborne || other.isAirborne || other.state == FighterState.defeated) return false;
    if (standingLedge != other.standingLedge || !body.overlaps(other.body)) return false;
    other.shovedBy(this);
    onShove?.call(other);
    return true;
  }

  /// Called when the other fighter's dash runs into this one: a [shoveDistance]
  /// slide away from them over [shoveTime], then [shoveRecovery] more before it
  /// can act. A blocked shove is still a shove, an attack winding up is
  /// cancelled, held items stay held, and it never knocks anyone out by itself
  /// (only what it pushes them into: tacks, a mine, off a ledge).
  void shovedBy(Fighter shover) {
    _sawRun = -1; // a shove stops the chainsaw
    final away = shover.position.x < position.x ? 1 : -1;
    _slide(away * shoveDistance, shoveTime);
    state = FighterState.stunned;
    attackPhase = null;
    _stateTimer = shoveTime + shoveRecovery;
    sinceShoved = 0;
  }

  /// Called on the attacker when the other fighter blocks the attack.
  void getBlocked() {
    state = FighterState.stunned;
    attackPhase = null;
    _airAttack = false;
    if (_airborne && _verticalSpeed < 0) _verticalSpeed = 0; // blocked in the air: no more rising, it starts to fall
    _stateTimer = blockedStunTime;
    _slide(facingRight ? -blockedKnockBack : blockedKnockBack, knockBackTime); // knocked back a little
  }

  /// Slide [distance] sideways over [time], a bit each frame (barriers, walls and the world's edges still stop it).
  void _slide(double distance, double time) {
    _slideSpeed = distance / time;
    _slideLeft = time;
  }

  /// Is a knock-back or push still sliding the fighter?
  bool get isSliding => _slideLeft > 0;

  /// Runs every frame while the round is being fought.
  /// One frame. [opponent]: the nearest enemy (faced; null: none left); [others]: every other fighter still in the
  /// round, for shoves and not walking through them (default: just [opponent], as with two fighters).
  void step(double dt, Fighter? opponent, {List<Fighter>? others}) {
    final crowd = others ?? [?opponent];
    if (inStation != null) return _stepInStation(dt);
    final startX = position.x;
    _ride();
    _dashCooldownLeft = (_dashCooldownLeft - dt).clamp(0, dashCooldown);
    if (_dartCooldownLeft > 0) _dartCooldownLeft -= dt;
    if (_bombReloadLeft > 0) _bombReloadLeft -= dt;
    sinceBlown += dt;
    sinceShoved += dt;
    if (mineRefusedLeft > 0) mineRefusedLeft = max(0, mineRefusedLeft - dt);
    if (input.throwAwayPressed) {
      input.throwAwayPressed = false; // used (or ignored) at once
      throwAway(); // (does nothing if it can't: see [canThrowAway])
    }
    _stepWindup(dt);
    if (pourLeft > 0) {
      pourLeft -= dt;
      if (pourLeft <= 0) {
        pourLeft = 0;
        onGasCanEmpty?.call(); // the can is empty: it fades away
      }
    }
    _thrust(dt);
    _stepSaw(dt);
    _rideVerticalWind();
    fall(dt); // gravity works in every state, so a fighter hit in the air falls down

    switch (state) {
      case FighterState.defeated:
        return;
      case FighterState.jumping:
        _stepAir(dt);
      case FighterState.throwing:
        _stateTimer -= dt;
        if (_stateTimer <= 0) state = FighterState.idle;
      case FighterState.stunned:
        _stateTimer -= dt;
        if (_stateTimer <= 0) state = FighterState.idle;
      case FighterState.attacking:
        if (_airborne) _steerInAir(dt, airSpeed); // an air attack keeps the jump's arc
        _stepAttack(dt, opponent);
      case FighterState.dashing:
        _stateTimer -= dt;
        position.x += (facingRight ? 1 : -1) * dashSpeed * dt;
        var shoved = false;
        for (final other in crowd) {
          if (_tryShove(other)) shoved = true; // (everyone it runs into this frame)
        }
        if (shoved) _shovedThisDash = true;
        if (_stateTimer <= 0) state = FighterState.idle;
      case FighterState.idle:
      case FighterState.walking:
      case FighterState.blocking:
        if (_airborne) {
          // In the air without having jumped (walked off a ledge, or a dash or stun ended mid-fall): like a jump.
          _stepAir(dt);
        } else {
          _stepFree(dt);
        }
    }

    // A knock-back or push slides on (exactly its distance in all), and a fan's wind pushes (harder in the air).
    if (_slideLeft > 0) {
      final t = min(dt, _slideLeft);
      position.x += _slideSpeed * t;
      _slideLeft -= t;
    }
    position.x += (hazards?.windOn(body, floorY, airborne: _airborne) ?? 0) * dt;

    // Never leave the arena (the walls), walk through the opponent or through a barrier.
    position.x = position.x.clamp(arena.minX, arena.maxX);
    for (final other in crowd) {
      _pushApart(other, startX, dt);
    }
    _stayOutOfBarriers(startX, dt);
    // Just landed near a ledge's end and carried on past its grip by this frame's step sideways: nothing under it now,
    // so it drops at once (not standing on nothing for a frame; no coyote time: it didn't walk off).
    if (!_airborne && _coyoteLeft <= 0 && position.y < floorY - 0.001 && standingLedge == null) {
      _airborne = true;
      _verticalSpeed = 0;
    }

    // Always face the opponent, unless mid-attack or mid-dash, or walking
    // into a breakable wall (then face it, to punch it down). While blocking,
    // face the nearest thing coming at you instead (a dart from behind, a drone).
    // While a quadcopter or missile flies (Task 10.10), face it, not the pilot in the booth.
    final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    final intoWall = dir != 0 && !_airborne && _wallAhead(dir > 0);
    final shotX = stationShotX?.call();
    final threatX = isBlocking ? (incomingThreatX?.call() ?? shotX) : null;
    if (sawRunning) {
      if (dir != 0) facingRight = dir > 0; // a running chainsaw points the way you walk (so it can be got round)
    } else if (threatX != null) {
      facingRight = threatX > position.x; // the shield towards what's coming
    } else if (canAct || state == FighterState.jumping) {
      if (intoWall) {
        facingRight = dir > 0;
      } else if (shotX != null) {
        if ((shotX - position.x).abs() > 0.5) facingRight = shotX > position.x;
      } else if (opponent != null) {
        facingRight = opponent.position.x > position.x;
      }
    }

    _touchHazards(dt);
    final on = standingLedge;
    riding = on is PlatformLedge && _coyoteLeft <= 0 ? on : null; // (just walked off one: it doesn't carry you)

    // "Just pressed" signals only last one frame.
    input.attackPressed = false;
    input.dashPressed = false;
    input.jumpPressed = false;
    input.throwAwayPressed = false;
  }

  /// Standing on a lift or ferry: carried with it (it has already moved this
  /// frame), exactly as far as it went, so it is always smooth. If that
  /// would push the body into a wall or barrier, the barrier rules hold it back
  /// (see [_stayOutOfBarriers]) and the platform slides on from under the
  /// feet: nobody is ever squashed. Riding up through a ledge is fine (ledges are one-way).
  void _ride() {
    final p = riding;
    if (p == null || _airborne) return;
    position.x += p.dx;
    position.y = p.top(floorY);
  }

  /// Move up or down under gravity while in the air, and land on the floor
  /// or on a ledge (only while falling, if the feet were above its top the
  /// frame before). Standing on a ledge with the body's middle past its end
  /// starts a fall. The match also calls this after a round ends, so nobody is left floating.
  void fall(double dt) {
    if (!_airborne) {
      if (position.y >= floorY) return _stoodOn(null); // on the floor
      final on = _surfaceUnderFeet();
      if (on != null) return _stoodOn(on); // still on the ledge (or within the grip past its end)
      // Off the end: walked off on your own, the fall waits [coyoteTime] (a jump still works till then).
      if (_coyoteLeft <= 0 && _coyoteLedge == null && _coyoteAllowed(_lastStood)) {
        _coyoteLedge = _lastStood;
        _coyoteLeft = coyoteTime;
      }
      if (_coyoteLeft > 0 && !goneLedges.contains(_coyoteLedge)) {
        _coyoteLeft -= dt;
        if (_coyoteLeft > 0) return;
      }
      _airborne = true; // walked (or was pushed) off the end of a ledge
      _verticalSpeed = 0;
      _endCoyote();
    }
    final before = position.y;
    _airTop = min(_airTop, before);
    // The exact formula for constant gravity (the average speed over the frame), so a jump is the
    // same height at any frame rate; a very long fall stops speeding up at [maxFallSpeed].
    final newSpeed = min(_verticalSpeed + gravity * dt, maxFallSpeed);
    position.y += (_verticalSpeed + newSpeed) / 2 * dt;
    _verticalSpeed = newSpeed;
    final top = floorY - arena.ceiling + size.y; // the lowest the feet can be with the head at the top of the world
    if (position.y < top) {
      position.y = top; // (only a jetpack gets that high)
      _verticalSpeed = max(0, _verticalSpeed);
    }
    if (position.y < before) _bumpHead(before); // rising: a floor block or raised wall above stops the head
    var ledge = _verticalSpeed > 0
        ? arena.landingLedge(position.x, before, position.y, floorY, moving: movingLedges, gone: goneLedges, grip: landingGrip)
        : null;
    // Back down on the surface jumped from: it holds the feet as far past its end as standing did ([edgeGrip]), so a hop
    // straight up from the very edge comes down on it again.
    final home = _takeOff;
    if (ledge == null && _verticalSpeed > 0 && home != null && !goneLedges.contains(home) && home.isOver(position.x, grip: edgeGrip)) {
      final top = home.top(floorY);
      final wasAbove = home is PlatformLedge ? max(top, home.lastTop(floorY)) : top;
      if (before <= wasAbove + 0.001 && position.y >= top) ledge = home;
    }
    final ground = ledge?.top(floorY) ?? floorY;
    if (position.y >= ground) {
      position.y = ground;
      _verticalSpeed = 0;
      _airborne = false;
      _endCoyote();
      _takeOff = null;
      if (ground - _airTop > landSoundDrop) {
        lastFallDrop = ground - _airTop;
        onLand?.call();
      }
      _airTop = double.infinity;
      airAttackUsed = false; // a new jump gets its air attack again
      if (isAirAttack) {
        if (attackPhase == AttackPhase.active) {
          _airAttack = false; // landed while the hit is out: it carries on as a ground attack
        } else {
          // Landed while winding up or recovering: the attack is over, and a short landing lag.
          _endAttack();
          state = FighterState.stunned;
          _stateTimer = landingLag;
        }
      }
      if (state == FighterState.jumping) state = FighterState.idle; // landed
    }
  }

  /// Standing on [on] (null: the floor) this frame: no coyote time going.
  void _stoodOn(Ledge? on) {
    _lastStood = on;
    _endCoyote();
  }

  void _endCoyote() {
    _coyoteLeft = 0;
    _coyoteLedge = null;
  }

  /// Rising into a floor block or a raised wall from below (they aren't
  /// one-way like a ledge): the head stops at its underside and the fighter starts to fall.
  void _bumpHead(double feetBefore) {
    final half = size.x / 2;
    final h = hazards;
    final above = <Solid>[
      ...(h?.intactBlocks ?? arena.blocks),
      for (final w in arena.raisedWalls)
        if (h == null || (arena.walls.contains(w) ? h.isStanding(w) : h.isSpikeWallStanding(w))) w,
    ];
    for (final b in above) {
      final r = b.rect(floorY);
      if (position.x + half <= r.left || position.x - half >= r.right) continue;
      final headBefore = feetBefore - size.y, headNow = position.y - size.y;
      if (headBefore >= r.bottom - 0.5 && headNow < r.bottom) {
        position.y = r.bottom + size.y;
        _verticalSpeed = max(0, _verticalSpeed);
      }
    }
  }

  /// Attack held with a jetpack (and free to act, or in a jump): fly. It
  /// takes off from the ground too, burns fuel while it fires, and falls
  /// off when the fuel is gone. Gravity still pulls; steering is as in a jump.
  void _thrust(double dt) {
    thrusting = holdsJetpack && input.attack && (canAct || state == FighterState.jumping);
    if (!thrusting) return;
    if (!_airborne) {
      _airborne = true; // lift off
      _verticalSpeed = 0;
      state = FighterState.jumping;
    }
    _verticalSpeed = max(_verticalSpeed - jetLift * dt, -jetClimbSpeed);
    jetFuel -= dt;
    if (jetFuel <= 0) {
      jetFuel = 0;
      thrusting = false;
      onJetpackEmpty?.call(); // it falls off: hands free again
    }
  }

  /// Attack held with a chainsaw (free to act, or in the air): it runs,
  /// burning fuel; after [sawStartup] it cuts (the match does the cutting).
  /// Starting it in the air uses the jump's air attack. Letting go, being
  /// stunned or shoved stops it at once; when the fuel is gone it sputters
  /// and is gone.
  void _stepSaw(double dt) {
    final canRun = holdsSaw && input.attack && (canAct || state == FighterState.jumping) && !isShoved;
    if (!canRun) {
      _sawRun = -1;
      return;
    }
    if (_sawRun < 0) {
      if (_airborne) {
        if (airAttackUsed) return; // (the jump's air attack is used up)
        airAttackUsed = true;
      }
      _sawRun = 0;
      onSawStart?.call();
    } else {
      _sawRun += dt;
    }
    sawFuel -= dt;
    if (sawFuel <= 0) {
      sawFuel = 0;
      _sawRun = -1;
      onSawEmpty?.call(); // out of fuel: it sputters and is gone
    }
  }

  /// An up fan's wind lifts the fighter (off the ground too, as from a
  /// jump: steering works, nothing else) at [Fan.upSpeed]; a down fan's
  /// pushes a fighter in the air down at least [Fan.downSpeed]. A knocked-out fighter just falls.
  void _rideVerticalWind() {
    if (state == FighterState.defeated) return;
    final v = hazards?.verticalWindOn(body, floorY, airborne: _airborne) ?? 0;
    if (v < 0 && !_wasInUpdraft) airAttackUsed = false; // an updraft launching it gives the air attack back
    _wasInUpdraft = v < 0;
    if (v < 0) {
      if (!_airborne) {
        _airborne = true; // lifted off
        _verticalSpeed = 0;
        if (canAct) state = FighterState.jumping;
      }
      _verticalSpeed = min(_verticalSpeed, v);
    } else if (v > 0 && _airborne) {
      _verticalSpeed = max(_verticalSpeed, v);
    }
  }

  /// In the air: steer left/right at [airSpeed]. Attack does its one air
  /// attack of the jump ([airAttackUsed]); holding block raises the shield
  /// (steering at half speed). No dashing or jumping again until landing.
  void _stepAir(double dt) {
    if (input.attackPressed && !airAttackUsed && !isPouring && !isWindingUp && _airAction()) return;
    if (input.block && !isWindingUp && !sawRunning) {
      state = FighterState.blocking; // the shield works in the air too, while falling
      _steerInAir(dt, airSpeed * airBlockSteer);
      return;
    }
    state = FighterState.jumping;
    _steerInAir(dt, airSpeed);
  }

  void _steerInAir(double dt, double speed) {
    final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    position.x += dir * speed * dt;
  }

  /// Attack pressed in the air: a punch or stick (or fan) swing straight
  /// forward, a dart, or starting a grenade wind-up. That uses the jump's air
  /// attack. A mine can't be set down in the air (a little shake), a gas can
  /// doesn't pour, and with a jetpack attack is the fly button. Returns true
  /// if it did something (then the state has changed).
  bool _airAction() {
    if (holdsMine) {
      mineRefusedLeft = mineRefusedTime; // not in the air: refused, with a little shake
      onMineRefused?.call();
      return false;
    }
    if (holdsGasCan || holdsJetpack || holdsSaw) return false; // (a chainsaw runs while attack is held, see [_stepSaw])
    if (holdsDarts && _dartCooldownLeft > 0) return false;
    if (grenadeReloading) return false;
    airAttackUsed = true;
    if (holdsBomb) {
      _windup = 0; // wind the throw up in the air; letting go throws from wherever it is then
      return false;
    }
    if (holdsDarts) {
      _startDartThrow();
      return true;
    }
    _startAttack();
    _airAttack = true;
    return true;
  }

  void _startAttack() {
    // With a stick (or a fan), attack swings it (one use per swing, hit or miss).
    _swingingStick = stickUses > 0;
    if (_swingingStick) stickUses--;
    _swingingFan = !_swingingStick && fanUses > 0;
    if (_swingingFan) fanUses--;
    onSwing?.call();
    state = FighterState.attacking;
    attackPhase = AttackPhase.windup;
    _stateTimer = attackWindupTime;
    attackResolved = false;
  }

  /// Winding a grenade throw up: while attack stays held the hold time
  /// grows (the aim slides out and back, see Bomb.distanceFor); letting go
  /// throws at the distance shown. It never throws by itself. Being
  /// stunned (shoved, blown back) stops the wind-up but keeps the grenade.
  void _stepWindup(double dt) {
    final hold = _windup;
    if (hold == null) return;
    if (!holdsBomb || state == FighterState.stunned || state == FighterState.defeated) {
      _windup = null;
      return;
    }
    if (!input.attack) return _startThrow(hold);
    _windup = hold + dt;
  }

  /// Throw the grenade after holding attack [hold] seconds: it leaves the hand
  /// straight away (the match sets it flying), and the thrower is busy for [throwTime].
  void _startThrow(double hold) {
    _windup = null;
    bombsLeft--;
    _bombReloadLeft = grenadeReload;
    threwBomb = true;
    lastThrowHold = hold;
    state = FighterState.throwing;
    _stateTimer = throwDuration = throwTime;
  }

  /// Throw one dart (the match sets it flying). The next one can go after
  /// the throw and [dartCooldown]; after the last one, attack punches again.
  void _startDartThrow() {
    dartsLeft--;
    threwDart = true;
    state = FighterState.throwing;
    _stateTimer = throwDuration = dartThrowTime;
    _dartCooldownLeft = dartThrowTime + dartCooldown;
  }

  /// Set one mine from the pack down at the feet (the match places it).
  /// After the last one, attack punches again.
  void _startMinePlace() {
    minesLeft--;
    placedMine = true;
    state = FighterState.throwing;
    _stateTimer = throwDuration = dartThrowTime;
  }

  /// Start pouring from the gas can (the match starts the trail): the
  /// fighter stays free to move, and the can is busy for [pourTime].
  void _startPour() {
    holdsGasCan = false;
    pourLeft = pourTime;
    startedPour = true;
  }

  /// What attack does: throw the bomb, throw a dart (not before the
  /// cooldown is over), set a mine down, start pouring the gas can, nothing
  /// with a jetpack (holding it flies, see [_thrust]) or while pouring, or
  /// punch / swing the stick or fan.
  void _attack() {
    if (holdsBomb) {
      if (!grenadeReloading) _windup = 0; // start winding the throw up: it goes when attack is let go (not while reloading)
      return;
    }
    if (holdsDarts) {
      if (_dartCooldownLeft <= 0) _startDartThrow();
      return;
    }
    if (holdsMine) {
      // Not over the sea, not with 3 of your own down, not right next to one of them: refused, with a little shake (the mine stays in the pack).
      if (!canSetMineHere) {
        mineRefusedLeft = mineRefusedTime;
        onMineRefused?.call();
        return;
      }
      return _startMinePlace();
    }
    if (holdsGasCan) return _startPour();
    if (holdsJetpack || holdsSaw) return; // (a chainsaw runs while attack is held, see [_stepSaw])
    _startAttack();
  }

  void _stepFree(double dt) {
    if (sawRunning) {
      // The chainsaw runs: walk at 60% speed, nothing else (no jump, dash or block). Letting go stops it.
      final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
      position.x += dir * walkSpeed * sawSpeedFactor * dt;
      state = dir == 0 ? FighterState.idle : FighterState.walking;
      return;
    }
    if (isWindingUp) {
      // Winding a grenade throw up: walk at half speed, nothing else (letting go of attack throws, see [_stepWindup]).
      final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
      position.x += dir * walkSpeed * windupWalkFactor * dt;
      state = dir == 0 ? FighterState.idle : FighterState.walking;
      return;
    }
    if (input.attackPressed && !isPouring) return _attack(); // one attack button (it does nothing while pouring: walk on)
    if (input.jumpPressed) {
      final from = standingLedge;
      _takeOff = from != null && from.isOver(position.x, grip: edgeGrip) ? from : null; // (not from coyote time: off the edge already)
      state = FighterState.jumping;
      _airborne = true;
      _endCoyote(); // (a jump in coyote time: from the height of the edge just left)
      _verticalSpeed = -jumpSpeed;
      onJump?.call();
      return;
    }
    if (input.dashPressed && _dashCooldownLeft == 0) {
      final dir = input.left == input.right ? (facingRight ? 1 : -1) : (input.right ? 1 : -1);
      facingRight = dir > 0;
      state = FighterState.dashing;
      _stateTimer = dashTime;
      _shovedThisDash = false;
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

  void _stepAttack(double dt, Fighter? opponent) {
    _stateTimer -= dt;
    if (_stateTimer > 0) return;
    switch (attackPhase!) {
      case AttackPhase.windup:
        // Bodies touching as a fan's wind comes out: it blows at them, even if
        // pushing apart has just slid them round to your back.
        if (_swingingFan && opponent != null && (opponent.position.x - position.x).abs() <= size.x + 1) {
          facingRight = opponent.position.x > position.x;
        }
        attackPhase = AttackPhase.active;
        _stateTimer = attackActiveTime;
      case AttackPhase.active:
        attackPhase = AttackPhase.recovery;
        _stateTimer = attackRecoveryTime;
      case AttackPhase.recovery:
        _endAttack();
    }
  }

  /// The attack is over: back to idle; a stick (or fan) whose last swing it was crumples.
  void _endAttack() {
    attackPhase = null;
    state = FighterState.idle;
    _airAttack = false;
    if (_swingingStick && stickUses == 0) {
      _loseStick(); // that was the last swing: it crumples
    } else {
      _swingingStick = false;
    }
    if (_swingingFan) {
      _swingingFan = false;
      if (fanUses == 0) onFanBreak?.call(); // the last swing: it crumples too
    }
  }

  /// Is a standing breakable wall (or floor block) right against the body on that side?
  bool _wallAhead(bool right) {
    final edge = Rect.fromLTWH(right ? body.right : body.left - 2, body.top, 2, body.height);
    final h = hazards;
    if (h == null) return false;
    return [...h.standingWalls, ...h.intactBlocks].any((w) => edge.overlaps(w.rect(floorY)));
  }

  /// Feet on the floor over the sea (or lava): knocked out, the same for
  /// walking, landing, being shoved or being blown in. Feet on the floor over a pit's tacks: knocked out. Feet on a spring
  /// (and free to act): thrown straight up, steering as in a jump.
  void _touchHazards(double dt) {
    final h = hazards;
    if (h == null || state == FighterState.defeated) return;
    // Touching a spike wall (walking, shoved, knocked or flown into it): knocked out.
    final touch = body.inflate(1);
    for (final w in h.standingSpikeWalls) {
      if (!touch.overlaps(w.rect(floorY))) continue;
      takeHit(cause: KoCause.spikes);
      onSpikes?.call();
      return;
    }
    if (!_airborne) h.groundTime(this, dt);
    final onFloor = !_airborne && position.y >= floorY - 0.001;
    if (!onFloor) {
      if (!_airborne) _trySpring(h, floorY - position.y); // (a spring up on a floor block, ledge, branch or wall)
      return;
    }
    final sea = h.seaUnder(position.x, grip: edgeGrip);
    if (sea != null) { // (only once the middle is more than the grip past dry ground)
      takeHit(cause: KoCause.sea);
      fellInSea = true;
      floats = true; // (it floats on its back, in the sea and on lava: on lava it then scorches and burns away)
      floatSea = sea;
      onSea?.call();
      return;
    }
    if (pitUnderFeet(h)) { // (Task 10.11: either foot on the tacks, no grip)
      takeHit(cause: KoCause.pit);
      fellInPit = true;
      onPit?.call();
      return;
    }
    _trySpring(h, 0);
  }

  /// A pit's tacks under either foot (each [footReach] from the middle of the body; no edge grip), on the floor.
  bool pitUnderFeet(Hazards h) => h.pitUnder(position.x - footReach) != null || h.pitUnder(position.x + footReach) != null;

  /// Standing on a spring (its plate [feetHeight] above the floor) and free
  /// to act: thrown straight up, as high above it as from the floor.
  void _trySpring(Hazards h, double feetHeight) {
    final spring = canAct ? h.springUnder(position.x, feetHeight: feetHeight) : null;
    if (spring != null && h.tryLaunch(this, spring)) {
      state = FighterState.jumping;
      attackPhase = null;
      _airborne = true;
      _verticalSpeed = -Spring.launchSpeed;
      airAttackUsed = false; // a spring launch gives the air attack back
      onSpring?.call();
    }
  }

  /// Move towards [target] (an x): straight there for as far as the
  /// fighter moved this frame (walking or dashing into something just stops
  /// it), and any more than that at [unstickSpeed], so being slid off after
  /// landing on top of something never jumps across in one frame.
  double _towards(double target, double startX, double dt) {
    final budget = (position.x - startX).abs() + unstickSpeed * dt;
    // Measured from where the frame started, so a slide (a shove, a push) already
    // made this frame isn't counted twice: one frame never moves more than the
    // slide plus the small unstick step (it once reached 54 px: shoved while overlapped).
    return target.clamp(startX - budget, startX + budget);
  }

  /// A barrier is solid: a body that ends up inside one goes back to the
  /// side it came from ([startX] is where it was at the start of the frame).
  /// One that comes down on top of it slides off to the nearer side (over a
  /// few frames, see [_towards]).
  void _stayOutOfBarriers(double startX, double dt) {
    if (state != FighterState.dashing) _dashBumped = false;
    for (final b in solidBarriers) {
      if (!body.overlaps(b.rect(floorY))) continue;
      final half = size.x / 2;
      final cameFromASide = startX + half <= b.left || startX - half >= b.right;
      if (cameFromASide && state == FighterState.dashing && !_dashBumped) {
        _dashBumped = true;
        onDashIntoWall?.call();
      }
      final goLeft = cameFromASide ? startX < b.centreX : position.x < b.centreX;
      position.x = _towards(goLeft ? b.left - half : b.right + half, startX, dt);
    }
  }

  /// Bodies don't stay overlapped. While one fighter is in the air, only
  /// that one is moved, so a fighter who lands on top of the other slides off
  /// to the nearest side (the other side if that one is past the arena edge)
  /// over a few frames (see [_towards]); walking into the other just stops.
  /// A jump high enough to clear the other's head can land on the far side.
  void _pushApart(Fighter other, double startX, double dt) {
    if (!body.overlaps(other.body)) return;
    if (!_airborne && other.isAirborne) return; // the one in the air moves
    final minGap = (size.x + other.size.x) / 2;
    final left = other.position.x - minGap;
    final right = other.position.x + minGap;
    final nearestIsLeft = position.x < other.position.x ||
        (position.x == other.position.x && other.position.x - arena.minX > arena.maxX - other.position.x);
    var target = nearestIsLeft ? left : right;
    if (target < arena.minX || target > arena.maxX) target = nearestIsLeft ? right : left; // no room: other side
    position.x = _towards(target.clamp(arena.minX, arena.maxX), startX, dt);
  }

  // --- Drawing: handed to the character's art (see fighter_art.dart) ---
  @override
  void update(double dt) {
    super.update(dt);
    // Counts in real time, so the flash keeps going during the hit stop.
    if (_flashLeft > 0) _flashLeft -= dt;
    art.update(dt, this);
  }

  // --- Floating in the sea after a knockout there (drawing only) ---
  static const double floatSinkTime = 0.3; // under the surface this long...
  static const double floatSinkDepth = 26; // ...this deep...
  static const double floatRiseTime = 0.45; // ...then back up and over onto its back over this long...
  static const double floatDepth = 2; // ...lying with its middle this far under the water line...
  static const double floatBob = 3; // ...bobbing this much up and down...
  static const double floatBobSpeed = 2.4; // ...(radians per second)...
  static const double floatDrift = 4; // ...and drifting this far either way...
  static const double floatDriftSpeed = 0.7; // ...(radians per second)
  static const double floatEdgeKeep = 10; // lying, it keeps this far inside the stretch of water (out of the shallows)

  static const double lavaFloatTime = 1.0; // on lava: it floats this long, scorching (Task 8.11)...
  static const double burnTime = 0.45; // ...then burns away over this long: curling, ash, gone

  /// Lying flat ([floatSinkTime] + [floatRiseTime] after falling in).
  bool get floatingFlat => floats && floatT >= floatSinkTime + floatRiseTime;

  /// Floating on lava (not the sea).
  bool get inLava => floats && (floatSea?.lava ?? false);

  /// On lava: how scorched it is (0 as it falls in, 1 when it starts to burn away).
  double get scorch => inLava ? (floatT / (floatSinkTime + floatRiseTime + lavaFloatTime)).clamp(0.0, 1.0) : 0;

  /// On lava: seconds since it started to burn away (below 0: not yet).
  double get burnT => floatT - (floatSinkTime + floatRiseTime + lavaFloatTime);

  /// On lava: how far it has burned away (0..1).
  double get burned => inLava ? (burnT / burnTime).clamp(0.0, 1.0) : 0;

  /// On lava and burned away: nothing of it is drawn any more (only its flakes, drifting up).
  bool get burnedAway => inLava && burnT >= burnTime;

  /// Floating: where the middle of its body is drawn (world) and how far it is turned (radians: a quarter turn, its
  /// front up, on its back). It sinks a little, comes back up turning over, then bobs and drifts on the waves.
  (Offset, double) get floatPlacement {
    final standing = Offset(position.x, position.y - size.y / 2);
    final surface = floorY + Sea.surfaceDrop;
    final t = floatT;
    final flat = facingRight ? -pi / 2 : pi / 2;
    if (t < floatSinkTime) return (standing + Offset(0, floatSinkDepth * t / floatSinkTime), 0);
    final w = floatSea;
    final half = size.y / 2 + floatEdgeKeep;
    final x = w == null || w.width <= 2 * half ? (w == null ? position.x : (w.left + w.right) / 2) : position.x.clamp(w.left + half, w.right - half).toDouble();
    final lying = Offset(x + floatDrift * sin(t * floatDriftSpeed), surface + floatDepth + floatBob * sin(t * floatBobSpeed));
    final k = ((t - floatSinkTime) / floatRiseTime).clamp(0.0, 1.0), e = k * k * (3 - 2 * k); // (eased)
    final from = standing + const Offset(0, floatSinkDepth);
    return (Offset.lerp(from, lying, e)!, flat * e);
  }

  /// Draw it floating (world coordinates): the sea draws it, between its back and front rows of waves. On lava the
  /// paper scorches (darker towards brown-black, a glowing orange rim round it) and then burns away (it curls up,
  /// blackens and fades; its flakes are drawn by the sea).
  void renderFloating(Canvas canvas) {
    if (burnedAway) return;
    final (centre, angle) = floatPlacement;
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(angle);
    final k = scorch, b = burned;
    if (b > 0) canvas.scale(1 - 0.35 * b, 1 - 0.6 * b); // (curling up as it burns)
    canvas.translate(-size.x / 2, -size.y / 2);
    if (k > 0) {
      // The glow: an orange copy of it, blurred, behind it (its edges glowing), brighter as it scorches.
      final glow = Color.fromRGBO(255, 120, 30, (0.25 + 0.6 * k) * (1 - b));
      canvas.saveLayer(null, Paint()
        ..imageFilter = ImageFilter.blur(sigmaX: 2 + 3 * k, sigmaY: 2 + 3 * k)
        ..colorFilter = ColorFilter.mode(glow, BlendMode.srcIn));
      art.render(canvas, this);
      canvas.restore();
      // Itself, the colours darkened towards brown-black (black as it burns), fading out as it burns away.
      final d = (0.75 * k + 0.25 * b).clamp(0.0, 1.0), keep = 1 - d;
      canvas.saveLayer(null, Paint()
        ..colorFilter = ColorFilter.matrix([keep, 0, 0, 0, 45 * d, 0, keep, 0, 0, 22 * d, 0, 0, keep, 0, 10 * d, 0, 0, 0, 1 - b, 0]));
      art.render(canvas, this);
      canvas.restore();
    } else {
      art.render(canvas, this);
    }
    canvas.restore();
  }

  @override
  void render(Canvas canvas) {
    if (floats) return; // (floating in the sea: the sea draws it, see [renderFloating])
    // (Drawing only: sinking into lava, and the little shake of a refused mine.)
    final shake = mineRefusedLeft > 0 ? sin(mineRefusedLeft * mineShakeSpeed) * mineShake : 0.0;
    if (sunk == 0 && shake == 0) return art.render(canvas, this);
    canvas.save();
    canvas.translate(shake, sunk);
    art.render(canvas, this);
    canvas.restore();
  }
}
