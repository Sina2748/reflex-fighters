import 'dart:math';
import 'dart:ui' show Offset, Rect;

import 'arena.dart';
import 'bomb.dart';
import 'controls.dart';
import 'dart.dart';
import 'fighter.dart';
import 'gas.dart';
import 'items.dart';
import 'ledge_graph.dart';
import 'pickup.dart';
import 'scale.dart';
import 'stations.dart';

/// How good a CPU opponent is.
class CpuLevel {
  const CpuLevel({
    required this.reactionTime,
    required this.blockChance,
    required this.attackRange,
    required this.aggression,
    this.alwaysFetchItems = false,
    this.firstAttackDelay = 0,
    this.shoveChance = 0,
    this.noticeChance = 1,
    this.aimError = 60,
    this.jumpAttackChance = 0,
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

  /// 0..1: each time it decides, the chance it shoves (dashes into) a player
  /// who has been blocking a while in dash range; twice as likely with a pit,
  /// a ledge end or a mine right behind them.
  final double shoveChance;

  /// 0..1: the chance it notices the player's mine (decided once per mine,
  /// when it first comes near) or a trail of gasoline (decided once per
  /// trail). A noticed mine is kept out of, and so are noticed gasoline that
  /// will burn within [CpuBrain.gasWarning] and fire, like a spike pit; ones
  /// it didn't notice it walks on as normal (setting the mine off, or burning).
  /// Its own mine and trail it always knows about. Levels made without it always notice.
  final double noticeChance;

  /// How far off its grenade throws can land, either way (pixels): each
  /// throw aims at a spot up to this far from the player, picked at random.
  final double aimError;

  /// 0..1: each time it decides, the chance it jumps at a player who has
  /// been blocking a while on the ground in reach, to punch them from the air.
  /// (A player on a ledge just above it it always jumps at, when keen.)
  final double jumpAttackChance;

  /// Noticing: [noticeFirst] at opponent 1, [noticeStep] more for each
  /// opponent after, up to [noticeMax].
  static const double noticeFirst = 0.3;
  static const double noticeStep = 0.1;
  static const double noticeMax = 0.85;

  /// Opponent 1 in Survival. Every opponent reacts fast enough to block a
  /// punch (reactionTime under [blockLimit]); harder ones block more often.
  static const easy =
      CpuLevel(reactionTime: 0.07, blockChance: 0.3, attackRange: 130 * fighterScale, aggression: 0.5, shoveChance: 0.15, noticeChance: noticeFirst, aimError: 90, jumpAttackChance: 0.05);

  /// The hardest it gets, from opponent [maxOpponent] on.
  static const hardest =
      CpuLevel(reactionTime: 0.04, blockChance: 0.7, attackRange: 140 * fighterScale, aggression: 0.85, shoveChance: 0.4, noticeChance: noticeMax, aimError: 25, jumpAttackChance: 0.25);

  /// The title screen's demo: blocks a lot and fast, attacks rarely, grabs
  /// every item and waits a moment before attacking, so a round lasts long
  /// enough to show off the moves and the items (about 6-10 s on average:
  /// aggression went from 0.35 to 0.45 when the walls and pits came, and to
  /// 0.75 when items started dropping more often and all over the world, Task 4.5).
  static const demo = CpuLevel(
    reactionTime: 0.06,
    blockChance: 0.8,
    attackRange: 135 * fighterScale,
    aggression: 0.75,
    alwaysFetchItems: true,
    firstAttackDelay: 1.5,
    shoveChance: 0.15,
    noticeChance: 0.6,
    aimError: 60,
    jumpAttackChance: 0.1,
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
      shoveChance: steps(easy.shoveChance, hardest.shoveChance, maxOpponent),
      noticeChance: min(noticeMax, noticeFirst + noticeStep * (max(n, 1) - 1)),
      aimError: steps(easy.aimError, hardest.aimError, maxOpponent),
      jumpAttackChance: steps(easy.jumpAttackChance, hardest.jumpAttackChance, maxOpponent),
    );
  }
}

/// What the CPU is doing between decisions.
enum _Plan { wait, approach, backOff, fetchItem, useStation }

/// Ways out of a missile's path (see CpuBrain._dodgeMissiles).
enum _Dodge { stay, left, right, jump, jumpLeft, jumpRight }

/// Controls a fighter by "pressing keys": it only writes into the fighter's
/// [PlayerInput], exactly like the keyboard does for a human. It never changes
/// the fighter's state, timers or position, so it follows the same rules.
class CpuBrain {
  CpuBrain(this.level, {Random? random}) : _random = random ?? Random();

  // --- Tuning numbers ---
  static const double thinkEvery = 0.2; // seconds between decisions (on average: each gap is 70-130% of it, so two CPUs never decide in step)
  static const double thinkJitter = 0.3; // (each gap is thinkEvery times 1 +- this)

  // --- Not repeating itself, not mirroring (Task 6.5) ---
  static const int maxRepeats = 3; // the same move (a jump the same way, a dash, an attack, a block) at most this many times in a row...
  static const double reactionDelayMin = 0.05; // reacting to the player's moves: an extra random delay from this...
  static const double reactionDelayMax = 0.25; // ...up to this for the weakest level (the hardest: just the minimum)
  static const double standJitter = 0.1; // how close it stops varies by up to this part, each decision
  static const double routeTie = 40; // two take-off spots within this many px of each other: it picks either
  static const double repeatHopRoom = 300; // a hop to the side instead of a repeat: only where nothing dangerous is this close that way
  static const double underReach = 800; // the player on another level this close across: it keeps climbing even when not keen (Task 8.8)
  static const double stuckTime = 1.5; // travelling somewhere, its distance there by route hasn't shrunk for this long: it changes plan (Task 8.8)...
  static const double stuckRethink = 2.5; // ...going another way, or else waiting a little way off, this long...
  static const double stuckBackOff = 200; // ...(this far to the side of where it was going)
  static const int stuckJumps = 3; // never the same jump from the same spot more than this many times in a row...
  static const double stuckSpot = 40; // ...(the same spot: within this much)
  static const double takeoffWaitMax = 0.2; // at a take-off spot it waits a random moment up to this before jumping (never in step with the other)
  static const double threatRange = 160 * fighterScale; // the player's attack counts as "in reach" this close (120)
  static const double blockHoldTime = 0.4; // how long it holds the shield up
  static const double backOffChance = 0.4; // chance to step back after attacking
  static const double backOffTime = 0.35; // seconds of walking away (after the attack ends)
  static const double dashDistance = 450; // only dashes in from further than this
  static const double dashChance = 0.25; // chance to dash in when it decides to approach from far
  static const double shoveRange = Fighter.bodyWidth + 150; // shoves from this close (centre to centre): the dash reaches them early
  static const double shoveBlockTime = 0.4; // the player has held the shield this long: worth a shove
  static const double throwMinDistance = 220; // throws a grenade when the player is this far (closer, it would be in its own blast)...
  static const double throwMaxDistance = 650; // ...up to this far (people can throw up to Bomb.maxDistance, 1000; from further the CPU misses too often and rounds drag)
  static const double jumpAttackAbove = 140; // jumps to punch a player standing on a ledge up to this much higher (a punch from the ground reaches ~90)...
  static const double jumpAttackRange = 140; // ...or blocking on its own level, from this close (centre to centre)
  static const double sawRunRange = 40; // runs its chainsaw when the player is within its cutting reach plus this much
  static const double sawKeepAway = 200;
  static const double sawHoldLimit = 5; // held a chainsaw this long without catching the player: it throws it away (no endless chases) // keeps at least this far from a player holding a chainsaw (on its level)
  static const double bombHoldLimit = 2; // held a grenade this long with no good throw: it throws the best safe one anyway
  static const double selfBlastMargin = 20; // never aims where its own body would be this close to the blast circle
  static const double tooCloseBackOffTime = 0.3; // seconds it steps back when too close to throw
  static const double dangerMargin = 60; // runs from where a grenade will land (or the player's aiming cross) this much further than the blast reaches
  static const double edgeMargin = 20; // this close to an arena edge counts as trapped
  static const double jumpWhenLandingIn = 0.3; // trapped: jumps this long before the grenade lands
  static const double dartMaxDistance = 520; // throws darts with the player up to this far (a dart lands ~590 px from the thrower); no minimum: point-blank too...
  static const double dartCloseRange = 100; // ...but within its punch reach plus this, only when keen (like a punch)
  static const double dartThreatRange = 300; // notices an incoming dart this close
  static const double barrierJumpDistance = 140; // jumps a barrier in its way once its body is this close to it
  static const double ledgeJumpGap = 30; // to reach an item on a ledge, jumps from this far outside the ledge's end...
  static const double ledgeSpotSize = 12; // ...give or take this much
  static const double blockJumpGap = Fighter.bodyWidth / 2 + ledgeSpotSize + 6; // onto a floor block: from clear of its end (48)
  static const double airSteerSlack = 4; // in the air, stops steering this close above where it wants to land
  static const double ledgeEdgeKeep = 8; // jumping from a ledge (or landing on one), stays this far inside its ends
  static const double pitJumpDistance = 60; // walking towards a pit, jumps once this close to its edge
  static const double windGuard = 120; // a fan's wind pushing it towards a pit or the sea this close: it walks against it
  static const double pitSafety = 4;
  static const double boardMargin = 0.1; // jumps onto a waiting lift or ferry only if it waits this much longer than the jump takes...
  static const double exitTime = 0.15; // ...and gets off one waiting at the other end with this long left
  static const double stepOffMargin = 10; // ...stepping off it if that lands this much short of the furthest a step off carries
  static const double rideSlack = 15; // riding, it keeps within this much of the platform's middle // in the air, aims to come down at least this far outside a pit
  static const double dashGuard = Fighter.dashSpeed * Fighter.dashTime + 30; // never dashes with a pit or mine closer ahead than this (a dash carries ~215 px)
  static const double fanTroubleDistance = Fighter.fanPush; // a fan swing is extra tempting with trouble this close behind the player
  static const double mineMinDistance = 150; // sets a mine down when the player walks towards it from this far...
  static const double mineMaxDistance = 400; // ...up to this far
  static const double mineHoldLimit = 4; // ...or after holding it this long anyway, so it never stands there for ever
  static const double mineGiveUpTime = mineHoldLimit + 1.5; // still can't set the next one down after this long: it throws the rest away
  static const double mineRetreatTime = 0.55; // then it backs away this long, out of its own blast before the player sets it off
  static const double jetOvershoot = 40; // flying up to a ledge, stops thrusting this far above its top
  static const double mineNoticeDistance = 150; // decides whether it notices the player's mine when it comes this close to its blast circle
  static const double gasWarning = 1; // keeps out of noticed gasoline this long before it lights (and out of fire)
  static const double gasJumpWidth = 200; // jumps over gasoline or fire no wider than this (a jump carries ~280 px); waits at a wider one
  static const double gasMaxDistance = 450; // starts pouring with the player this close, on its level...
  static const double gasHoldLimit = 4; // ...or after holding the can this long anyway

  // --- Stations (see stations.dart) ---
  static const double stationReach = 300; // uses a station this close (walking, on its own level)...
  static const double stationOpponentKeep = 200; // ...when the player isn't this close to it...
  static const double stationChance = 0.08; // ...now and then (each decision)...
  static const double stationChanceFar = 0.3; // ...more often with the player far away (out of a quick walk)
  static const double farAway = 500;
  static const double stationSpot = 8; // stands this close to the booth's middle to get in
  static const double missileLookAhead = 0.6; // looks this far ahead along a missile's flight: within its blast of that path, it dodges (a shield can't stop one)
  static const double missileLookStep = 0.05; // (checked every this many seconds of the flight ahead)
  static const double dodgeSwitchMargin = 20; // dodging a missile, it changes its way out only for one this much better (px)
  static const double dodgeLookAhead = 0.8; // its ways out are judged over this long (a jump is in the air ~0.7 s)
  static const double missileJumpLead = 0.3; // over one coming level it jumps only this long before it would hit
  static const double missileLevelSlope = 0.5; // a missile is "coming level" when it climbs or dives slower than this part of its speed
  static const double dodgeHold = 0.25; // ...and keeps dodging this long after the missile's path stops threatening it (a steered missile flickers)
  static const double missileRunRange = 900; // runs from an enemy missile coming its way from this close (long before the last-moment dodge)...
  static const double droneRunRange = 550; // ...and from an enemy quadcopter this close...
  static const double runClearMargin = 120; // ...until it is this much further off than that
  static const double runNoticeMin = 0.15, runNoticeMax = 0.45; // like a person, it notices one only this long after it came close
  static const double runNoticeSlow = 0.7; // ...or, when it isn't paying attention, this long
  static const double droneStandRange = 170; // a quadcopter this close and low enough to punch: it stands and punches it instead
  static const double runReloadLeft = 0.8; // a quadcopter reloading for longer than this can't shoot: it doesn't run from that one
  static const double runWallRoom = 90; // a wall or the world's edge this close ahead: cornered, no more running that way
  static const double runStuckTime = 0.3, runRest = 1.5; // cornered or stuck this long: it gets on with the fight for this long before running again
  static const double stationThreatBonus = 0.5; // notices a station's missile or a drone's dart at its block chance plus this (they are easy to see coming)
  static const double droneDartJumpRange = 110; // a drone's dart it won't block, this close: it jumps over it
  static const double missileDeadband = 0.08; // steering: within this many radians of the aim it flies straight
  static const double missileLeadShare = 0.5, missileLeadMax = 0.6; // it leads a moving player by where they will be in half the flight time left, at most this many seconds on
  static const double missileLaunchRange = 1800; // launches a missile with the player this close across (about 5 s of flight)
  static const double stationRushChance = 0.25; // about 1 round in 4 (in an arena with a station) it heads for one at the start...
  static const double stationRushWindow = 1.5; // ...deciding within this many seconds of "FIGHT!"
  static const double stationGiveUp = 8; // walking to a station this long without getting in: it gives up
  static const double strikeCallRange = 60; // calls its air strike once the bullseye is this close to where it wants it (Task 10.4)...
  static const double strikeLead = 0.6; // ...leading a moving target by where it will be this many seconds on...
  static const double strikeLeadMax = 300; // ...but never more than this far ahead...
  static const double strikeVelocityEase = 0.15; // ...(each enemy's speed, smoothed this much a frame)
  static const double strikeNoticeMin = 0.4, strikeNoticeMax = 0.9; // a marked air strike is noticed this long after the call (random in between)...
  static const double strikeMisjudgeChance = 0.3; // ...and misjudged this often (decided once per strike, like noticing a mine): only the bullseye's spread counts, no blast, no cover
  static const double strikeCoverStep = 30; // looking for somewhere a marked air strike can't reach: every this many pixels...
  static const double strikeCoverReach = 900; // ...up to this far either way on its own level
  static const double strikeHoldMargin = 120; // safe, but within this much of where a strike could reach: it stays put until it's over
  static const double dronePunchRange = 40; // punches a drone this close past its fist's reach (and low enough to reach)
  static const double droneKeepAway = 250; // flies its quadcopter this far to the side of the player...
  static const double droneAimHeight = 0.87; // ...its darts at this part of the player's height (the head: over the fist's reach)...
  static const double droneBob = 35; // ...bobbing up and down this much...
  static const double droneBobSpeed = 2.2; // ...this fast (radians per second), so it isn't a sitting target
  static const double droneSlack = 15; // close enough to where it wants to be (pixels)
  static const double droneSameHeight = 20; // it fires once its darts fly within this of that height
  static const double droneFireRange = 700; // ...and the player is this close across
  static const double droneStuckTime = 0.3; // pushing sideways this long without moving (a ledge or wall in the way): it climbs over
  static const double droneKeepOff = 40; // it stops this far short of an enemy quadcopter at its height (it explodes on contact)
  static const double droneLookAhead = 0.25; // it looks this many seconds ahead for a ledge, wall or booth it would crash into (Task 10.7)

  // --- Swapping items: throwing away what it holds for something better close by ---
  static const double swapReach = 250; // a better item this close (centre to centre, height counts too)...
  static const double swapFightRange = 300; // ...and the player further than this (not fighting right now)...
  static const double swapEvery = 4; // ...and not within this many seconds of the last swap: it throws its item away

  /// How much it wants each item: it only swaps for one worth more than what it holds.
  /// (A mine pack, a gas can or a jetpack get thrown away to go and get a stick or a bomb.)
  static const Map<ItemKind, int> itemValue = {
    ItemKind.stick: 3,
    ItemKind.bomb: 3,
    ItemKind.darts: 3,
    ItemKind.fan: 2,
    ItemKind.jetpack: 1,
    ItemKind.mine: 1,
    ItemKind.gasCan: 1,
    ItemKind.saw: 4,
  };

  /// Time an attack takes from button press to being able to move again.
  static const double attackTime = Fighter.windupTime + Fighter.activeTime + Fighter.recoveryTime;

  /// How good it is. The match changes this at the start of each Survival round.
  CpuLevel level;
  final Random _random;

  _Plan _plan = _Plan.wait;
  double _planLeft = 0;
  double _thinkLeft = 0;
  final _moves = <String>[]; // its last moves, as they really started (newest last; see [maxRepeats])
  double? _takeoffWait; // at a take-off spot: seconds left before it jumps (see [travel])
  double _dt = 0; // this frame's length (for [travel])
  FighterState? _lastState; // its fighter's state last frame...
  bool _lastAirborne = false; // ...and whether it was in the air (to see which moves really started)
  double _standScale = 1; // its stopping distance this decision (see [standJitter])
  FighterState? _opponentLastState; // the player's state last frame (a move they just started: see [_reactionDelay])
  int _airPushed = 0; // in this jump, [guardPits] pushed it out from over a danger (1: to the right, -1: left)
  final _sidePick = <Ledge, bool>{}; // a take-off side it picked at random for a ledge (two about as good)
  double? _blockIn; // counting down to raising the shield
  double _blockLeft = 0; // shield is up while this is above 0
  bool _sawAttack = false; // already reacted to the player's current attack
  final _sawDarts = <Dart>{}; // incoming darts it already decided about
  double? _airGoal; // where it aimed to land when it jumped onto a ledge
  double? _stepOffGoal; // stepping off a lift or ferry's end towards here (it carries on once past the end)
  LevelMove? _rideMove; // the lift or ferry ride it got on for (null: none)

  /// The arena checks: make this move (a ride) instead of finding the way, so that move itself is tested.
  LevelMove? onlyMove;

  /// It has stood on a lift or ferry since it was made (the checks: the ride really happened).
  bool rodeOnce = false;
  double? _goalX; // where it is walking to this frame (null: nowhere in particular)
  // The stuck detector (Task 8.8): where it is travelling to, the best progress there so far (moves left by route, then
  // the distance to the next spot), how long since that last got better, how long it is still going another way, and
  // the same jump from the same spot in a row.
  Ledge? _stuckTo;
  bool _stuckToSet = false;
  int _bestLeft = 1 << 30; // the fewest moves left (by route) so far...
  double _bestDist = double.infinity; // ...and, with that many left, the closest it has been to where it walks to...
  double? _distGoal; // ...(that spot)
  double _noProgress = 0;
  double _stuckLeft = 0;
  bool _stuckRides = true;
  double? _jumpSpotX;
  Object? _jumpFor;
  int _jumpsHere = 0;
  double? _backOffFrom; // stuck: the spot a little way off where it waits (see [_checkStuck])
  List<Mine> _mines = const []; // mines on the ground (the player's armed ones are avoided like pits)
  List<GasTrail> _trails = const []; // gasoline on the ground
  final _gasNoticed = <GasTrail, bool>{}; // for each trail: did it notice it? (decided once)
  final _minesNoticed = <Mine, bool>{}; // for each of the player's mines it has come near: did it notice it? (decided once)
  double _gasHeld = 0; // seconds it has been holding a full gas can
  double _mineHeld = 0; // seconds it has been holding its next mine (from the pick-up, or since the last one went down)
  int _minesLeftSeen = 0; // mines left in its pack last frame (one fewer: one went down)
  double _sinceSwap = double.infinity; // seconds since it last threw its item away
  double? _swapTarget; // the better item it threw its own away for (fetched first)
  Map<double, ItemKind> _itemKinds = const {}; // what kind each item lying around is, by its x
  double _playerBlocking = 0; // seconds the player has been holding the shield up
  bool _burnJet = false; // keeps attack held to burn off a jetpack it has no use for
  double _roundTime = 0; // seconds of fighting this round (for [CpuLevel.firstAttackDelay])
  double? _holdGoal; // winding a grenade throw up: let go of attack once it has been held this long
  double _bombHeld = 0; // seconds it has been holding a grenade (this one of the pickup)
  List<Fighter> _enemies = const []; // every enemy still in the round (this frame)
  int _bombsLeftSeen = 0;
  double _sawSeenFor = 0;
  double _sawHeld = 0; // seconds it has been holding a chainsaw // seconds the player has been holding a chainsaw near it (it reacts after its reaction time)
  /// What it is doing right now, in a few words (the Test Lab's "CPU thoughts"), e.g. "dodge missile", "block dart", "chase".
  String thought = 'wait';
  bool _blockingDart = false; // (its block is against a dart: for [thought])
  String? _thoughtNow; // set by whatever took over this frame (a dodge, a block, a punch...); otherwise the plan says

  StationState? _stationGoal; // the station it is walking to, to get in
  double _stationGoalFor = 0; // seconds it has been on its way to it
  double _stationAim = 0; // how far off it aims with the station it is in (picked when it decides to use one)
  bool? _rushStation; // this round it heads for a station at the start (decided once, only in an arena with one; null: not yet)
  double? _stationTapIn; // inside a drone or air strike station: seconds until its next press of attack (its reaction time)
  final _enemyMotion = <Fighter, (double, double)>{}; // inside an air strike station: each enemy's last x and smoothed speed (to lead them)
  final _strikeNotice = <AirStrike, (double, bool)>{}; // each marked air strike: when it notices it (seconds after the call) and whether it misjudges it
  final _missileSeenFor = <Missile, double>{}; // missiles threatening it, and for how long (it reacts after its reaction time)
  _Dodge _dodgeMove = _Dodge.stay; // its way out of a missile's path right now...
  double _dodgeLeft = 0; // ...kept up this much longer
  final _missileLastAngle = <Missile, double>{}; // each missile's heading last frame (how fast it is turning: see [_missileHitAhead])
  final _jumpDarts = <Object>{}; // drone darts it decided not to block: it jumps over them instead
  double _droneClock = 0; // flying its quadcopter: the clock its bobbing goes by...
  double _droneStuckFor = 0; // ...and how long it has pushed sideways without moving
  bool _jumpAttack = false; // it jumped to punch the player from the air (presses attack when the punch would land)

  /// Not attacking yet: too early in the round (see [CpuLevel.firstAttackDelay]).
  bool get _holdingFire => _roundTime < level.firstAttackDelay;

  /// Forget everything (new round). The fighter's own reset clears its keys.
  void reset() {
    _roundTime = 0;
    _plan = _Plan.wait;
    _planLeft = 0;
    _thinkLeft = _random.nextDouble() * thinkEvery; // (out of step with the other CPU from the first decision)
    // (its memory of its last moves carries on into the next round)
    _sidePick.clear();
    _blockIn = null;
    _blockLeft = 0;
    _sawAttack = false;
    _sawDarts.clear();
    _airGoal = null;
    _rideMove = null;
    _stepOffGoal = null;
    _forgetStuck();
    _stuckToSet = false;
    _stuckLeft = 0;
    _mineHeld = 0;
    _minesLeftSeen = 0;
    _sinceSwap = double.infinity;
    _swapTarget = null;
    _holdGoal = null;
    _bombHeld = 0;
    _sawSeenFor = 0;
    _sawHeld = 0;
    _jumpAttack = false;
    _stationGoal = null;
    _rushStation = null;
    _stationTapIn = null;
    _missileSeenFor.clear();
    _dodgeMove = _Dodge.stay;
    _dodgeLeft = 0;
    _missileLastAngle.clear();
    _jumpDarts.clear();
    _droneClock = _droneStuckFor = 0;
    _gasHeld = 0;
    _gasNoticed.clear();
    _minesNoticed.clear();
  }

  /// Distance at which it attacks: further with a stick or a fan, because they reach further.
  double attackRangeFor(Fighter me) =>
      level.attackRange +
      (me.holdsStick
          ? Fighter.stickReach - Fighter.attackReach
          : me.holdsFan
              ? Fighter.fanReach - Fighter.attackReach
              : 0);

  /// Is the player close enough, on its level, for its chainsaw to be worth running?
  static bool _sawInReach(Fighter me, Fighter opponent) =>
      (opponent.position.x - me.position.x).abs() <= me.size.x + Fighter.sawReach + sawRunRange && canPunchAcross(me, opponent);

  /// Distance at which it stops walking in: throwing distance with a bomb or
  /// darts, mine distance with a mine, attack range otherwise.
  double _stopRangeFor(Fighter me) => me.holdsSaw
      ? me.size.x + Fighter.sawReach / 2 // (walks right into its chainsaw's reach)
      : me.holdsBomb
      ? throwMaxDistance
      : me.holdsDarts
          ? dartMaxDistance
          : me.holdsMine
              ? mineMaxDistance
              : me.holdsGasCan
                  ? gasMaxDistance
                  : attackRangeFor(me);

  /// The nearest item on the floor (at [items]) that is closer to it than to
  /// the player, if its hands are free. Null if there's none worth fetching.
  /// The item it just threw its own away for comes first.
  double? _itemToFetch(Fighter me, Fighter opponent, List<double> items) {
    if (me.holdsItem) return null;
    if (_swapTarget != null && items.contains(_swapTarget)) return _swapTarget;
    _swapTarget = null;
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
  /// [mines] are the mines on the ground. [itemKinds] says what kind each
  /// item is (by its x), to decide whether to swap its own for it.
  /// [opponent] is the enemy it goes for (the nearest one); [enemies] every enemy still in the round, whose threats it
  /// avoids too (Task 10.0; default: just [opponent]).
  void think(double dt, Fighter me, Fighter opponent,
      {List<Fighter>? enemies,
      List<double> items = const [],
      Map<double, ItemKind> itemKinds = const {},
      Map<double, Ledge> ledgeItems = const {},
      Bomb? bomb,
      List<Bomb> bombs = const [],
      List<Dart> darts = const [],
      List<Mine> mines = const [],
      List<GasTrail> trails = const [],
      Stations? stations}) {
    _goalX = null;
    _dt = dt;
    _enemies = enemies ?? [opponent];
    final started = _moveStarted(me); // (before this frame's keys change: last frame's keys say which way a jump went)
    if (started != null) _record(started);
    me.input.down = false; // held only to get into a station
    _noticeMines(me, mines);
    _noticeGas(me, trails);
    me.input.attack = false; // held only while it flies a jetpack (see [travel])
    _itemKinds = itemKinds;
    _sinceSwap += dt;
    if (me.minesLeft < _minesLeftSeen) _mineHeld = 0; // one went down: the next one has its own time
    _minesLeftSeen = me.minesLeft;
    _mineHeld = me.holdsMine ? _mineHeld + dt : 0;
    _gasHeld = me.holdsGasCan ? _gasHeld + dt : 0;
    if (me.bombsLeft < _bombsLeftSeen) _bombHeld = 0; // one thrown: the next one has its own time
    _bombsLeftSeen = me.bombsLeft;
    _bombHeld = me.holdsBomb ? _bombHeld + dt : 0;
    _sawHeld = me.holdsSaw ? _sawHeld + dt : 0;
    _playerBlocking = opponent.isBlocking ? _playerBlocking + dt : 0;
    final inside = stations?.stateOf(me);
    if (inside != null) {
      _driveStation(me, opponent, inside, stations!, dt); // inside a station: its keys drive it, nothing else
      thought = 'in ${inside.station.kind.name} station';
      return;
    }
    _stations = stations;
    _thoughtNow = null;
    if ((stations?.missiles.any((m) => !identical(m.sender, me)) ?? false) && _runFromStationThreats(dt, me)) {
      // (running from a missile: it is faster than one, so it keeps going; the dodge below is for when it can't)
    } else if (_dodgeMissiles(dt, me, stations)) {
      // (top priority, every frame: a missile's path; nothing else this frame)
    } else {
      _think(dt, me, opponent, items: items, ledgeItems: ledgeItems, bombs: [?bomb, ...bombs], darts: darts);
    }
    _keepOffDrones(me, stations);
    thought = _thoughtNow ??
        (me.input.block
            ? 'block'
            : switch (_plan) {
                _Plan.wait => 'wait',
                _Plan.approach => opponent.inStation != null ? 'go break booth' : 'chase',
                _Plan.backOff => 'back off',
                _Plan.fetchItem => 'fetch item',
                _Plan.useStation => 'go to station',
              });
    if (!me.holdsJetpack) _burnJet = false;
    if (_burnJet) me.input.attack = true; // (decided every 0.2 s, held every frame)
    if (me.holdsSaw && _sawInReach(me, opponent)) me.input.attack = true; // runs the chainsaw only when it can cut (saves fuel)
    guardPits(me); // whatever it decided, never into a pit or onto the player's mine
    guardSpikes(me); // ...and never into a spike wall
    if (_noRepeats(dt, me, opponent)) {
      // (it did something else instead of a 4th repeat: still never into a pit, a mine or a spike wall)
      guardPits(me);
      guardSpikes(me);
    }
  }

  /// Its next decision after the player starts a move (not its blocks: those
  /// keep its reaction time, so every opponent can still block a
  /// point-blank punch) comes after its reaction time plus a small random delay (between [reactionDelayMin] and, for the
  /// weakest level, [reactionDelayMax]; the hardest, and the demo, which
  /// blocks even more: just the minimum), so it never moves in step with them.
  double _reactionDelay() {
    final hardness = ((level.blockChance - CpuLevel.easy.blockChance) / (CpuLevel.hardest.blockChance - CpuLevel.easy.blockChance)).clamp(0.0, 1.0);
    final most = reactionDelayMax - (reactionDelayMax - reactionDelayMin) * hardness;
    return level.reactionTime + reactionDelayMin + _random.nextDouble() * (most - reactionDelayMin);
  }

  /// The move it is about to start this frame (a jump, which way; a dash;
  /// an attack or a throw; a block), or null. (Named as [_moveStarted] names them.)
  static String? _moveNow(Fighter me) {
    final input = me.input;
    final dir = input.left ? 'L' : (input.right ? 'R' : '-');
    if (input.jumpPressed && !me.isAirborne && me.canAct) return 'jump$dir';
    if (input.dashPressed && me.canAct) return 'dash';
    if (input.attackPressed && (me.canAct || me.isAirborne)) return me.holdsDarts || me.holdsBomb ? 'throw' : 'attack';
    if (input.block && !me.isBlocking && me.canAct) return 'block';
    return null;
  }

  /// The move [me] really started since last frame (its state changed to it), or null.
  String? _moveStarted(Fighter me) {
    final was = _lastState, wasAir = _lastAirborne;
    _lastState = me.state;
    _lastAirborne = me.isAirborne;
    if (was == null || me.state == was) return null;
    final dir = me.input.left ? 'L' : (me.input.right ? 'R' : '-');
    return switch (me.state) {
      FighterState.jumping when !wasAir && (me.verticalSpeed + Fighter.jumpSpeed).abs() < 60 => 'jump$dir', // (a jump, not a spring)
      FighterState.dashing => 'dash',
      FighterState.attacking => 'attack',
      FighterState.throwing => 'throw',
      FighterState.blocking => 'block',
      _ => null,
    };
  }

  /// Never the same move more than [maxRepeats] times in a row: a 4th
  /// becomes a short pause ([repeatPause], a little random) or, for a
  /// block, a step back, so it never looks stuck in a loop. (A dodge or a
  /// flight from danger is never held back.)
  bool _noRepeats(double dt, Fighter me, Fighter opponent) {
    final input = me.input;
    final emergency = const {'dodge missile', 'flee grenade', 'punch drone', 'jump dart'}.contains(_thoughtNow);
    final move = _moveNow(me);
    if (move == null) return false;
    final n = _moves.length;
    final repeat = n >= maxRepeats && _moves.sublist(n - maxRepeats).every((m) => m == move);
    if (repeat && !emergency) {
      // A 4th time in a row: something else instead, a real move of its own (so it never looks stuck in a loop).
      input
        ..jumpPressed = false
        ..dashPressed = false
        ..attackPressed = false;
      // A hop straight up (a move of its own, and it goes nowhere: never into a pit or a spike wall); a 4th
      // straight hop in a row becomes a hop to the side with nothing dangerous near it (or nothing at all).
      input
        ..block = false
        ..left = false
        ..right = false;
      if (move != 'jump-') {
        input.jumpPressed = true;
        thought = 'no repeat: hop';
      } else {
        final x = me.position.x;
        bool clear(bool right) {
          final lo = right ? x : x - repeatHopRoom, hi = right ? x + repeatHopRoom : x;
          if (right ? x + repeatHopRoom > me.arena.maxX : x - repeatHopRoom < me.arena.minX) return false;
          return !me.arena.pits.any((p) => p.right > lo && p.left < hi) &&
              !me.arena.sea.any((w) => w.right > lo && w.left < hi) &&
              !me.arena.spikeWalls.any((w) => w.right > lo && w.left < hi);
        }
        final right = clear(true) ? true : (clear(false) ? false : null);
        if (right != null) {
          input
            ..jumpPressed = true
            ..right = right
            ..left = !right;
          thought = 'no repeat: side hop';
        } else {
          thought = 'no repeat: wait';
        }
      }
      _plan = _Plan.wait;
      return true;
    }
    return false;
  }

  void _record(String move) {
    _moves.add(move);
    if (_moves.length > maxRepeats + 1) _moves.removeAt(0);
  }

  static const double spikeKeep = 14; // the CPU never walks, jumps or flies closer than this to a spike wall

  /// Whatever it decided: never move sideways into a spike wall (walking,
  /// in a jump or flying a jetpack). Above one (its feet over the top) is
  /// fine, and so is under a raised one (its head below its bottom).
  /// (Public so the simulations' scripted players can use it too.)
  void guardSpikes(Fighter me) {
    final walls = me.hazards?.standingSpikeWalls ?? me.arena.spikeWalls;
    if (walls.isEmpty) return;
    final input = me.input;
    final body = me.body;
    for (final w in walls) {
      final r = w.rect(me.floorY);
      if (body.bottom <= r.top - 2) continue; // above it
      if (w.raised && body.top >= r.bottom + 2) continue; // under it
      if (input.right && body.right <= r.left && r.left - body.right < spikeKeep) input.right = false;
      if (input.left && body.left >= r.right && body.left - r.right < spikeKeep) input.left = false;
      if (me.isAirborne && body.bottom > r.top - 2) {
        // Drifting towards it in the air with nothing held: steer away.
        final gapRight = r.left - body.right, gapLeft = body.left - r.right;
        if (gapRight >= 0 && gapRight < spikeKeep && !input.left) input.left = true;
        if (gapLeft >= 0 && gapLeft < spikeKeep && !input.right) input.right = true;
      }
    }
  }

  Stations? _stations; // the arena's stations this frame (null: none)

  /// Inside a station: steer the missile at the player with up / down (give
  /// or take its aim error) to explode near them, drive the drone at them and
  /// tap attack once level with them (at its reaction time), or turn the
  /// air strike's bullseye onto them (leading a moving one a little) and call it (never where it would reach its own booth).
  void _driveStation(Fighter me, Fighter opponent, StationState s, Stations stations, double dt) {
    final input = me.input
      ..left = false
      ..right = false
      ..up = false
      ..down = false
      ..stick = null
      ..block = false;
    _plan = _Plan.wait;
    _stationGoal = null;
    final target = opponent.body.center;
    bool tap() {
      // A press of attack every reaction time (not every frame).
      _stationTapIn ??= level.reactionTime;
      _stationTapIn = _stationTapIn! - dt;
      if (_stationTapIn! > 0) return false;
      _stationTapIn = null;
      return true;
    }

    switch (s.station.kind) {
      case StationKind.missile:
        final m = s.missile;
        if (m == null) {
          // Launch one (a press of attack, at its reaction time) once it can and the player is in range.
          final inRange = (opponent.position.x - s.station.x).abs() <= missileLaunchRange && opponent.state != FighterState.defeated;
          if (s.missileReady && inRange) input.attackPressed = true;
          return;
        }
        // Point it at the player (give or take its aim error) with the stick, as a player would (Task 10.9: the stick
        // sets where it heads), a little ahead of a moving one: where they will be in part of its flight time.
        final (lastX, vx) = _enemyMotion[opponent] ?? (opponent.position.x, 0.0);
        final now = dt > 0 ? (opponent.position.x - lastX) / dt : 0.0;
        final speed = vx + (now - vx) * strikeVelocityEase;
        _enemyMotion[opponent] = (opponent.position.x, speed);
        final flight = (target - m.centre).distance / Missile.speed;
        final lead = (speed * min(missileLeadMax, flight * missileLeadShare)).clamp(-strikeLeadMax, strikeLeadMax).toDouble();
        final want = atan2(target.dy - m.y, target.dx + lead + _stationAim - m.x);
        final diff = (want - m.angle + pi) % (2 * pi) - pi; // -pi..pi
        if (diff.abs() > missileDeadband) input.stick = Offset(cos(want), sin(want));
      case StationKind.quadcopter:
        // Fly to the player's head height, [droneKeepAway] to the side (bobbing a little), face them, and fire in its
        // bursts at its reaction time (waiting out each reload); stuck against something on the way: up and over it.
        // Out of darts (Task 10.7): straight into them, it explodes on contact. Never into a ledge, wall or booth.
        final r = s.drone;
        if (r == null || opponent.state == FighterState.defeated) return; // (broken: it pops out by itself)
        _droneClock += dt;
        final world = opponent.arena;
        var side = r.x >= opponent.position.x ? 1.0 : -1.0;
        final edge = opponent.position.x + side * droneKeepAway;
        if (edge > world.maxX || edge < world.minX) side = -side;
        final shotY = opponent.position.y - opponent.size.y * droneAimHeight;
        final kamikaze = r.dartsLeft <= 0;
        // (Always somewhere it can get to: it flies right up to the walls now, but never into them, so it can't sit pushing
        // against one; a player in a corner is chased into it.)
        final reachLo = Drone.width / 2 + Drone.edgeGap, reachHi = world.width - Drone.width / 2 - Drone.edgeGap;
        final wantX = (kamikaze ? opponent.position.x : opponent.position.x + side * droneKeepAway).clamp(reachLo, reachHi).toDouble();
        final wantY = kamikaze ? opponent.body.center.dy + Drone.height / 2 : shotY + Drone.height / 2 + droneBob * sin(_droneClock * droneBobSpeed);
        // (where it would drift to a stop: so it lets go in time)
        final stopX = r.x + r.vx * r.vx.abs() / (2 * Drone.drag), stopY = r.y + r.vy * r.vy.abs() / (2 * Drone.drag);
        final ex = wantX - stopX;
        var ey = wantY - stopY;
        _droneStuckFor = ex.abs() > droneSlack && r.vx.abs() < 5 ? _droneStuckFor + dt : 0;
        if (_droneStuckFor > droneStuckTime) ey = -Drone.climbSpeed; // (up and over)
        final facing = r.facingRight == (opponent.position.x > r.x);
        var stickX = ex.abs() > droneSlack ? (ex / 120).clamp(-1.0, 1.0) : 0.0;
        if (stickX != 0 && stickX.abs() <= Drone.stickDeadZone) stickX = Drone.stickDeadZone * 1.5 * stickX.sign;
        if (stickX == 0 && !facing) stickX = Drone.stickDeadZone * 1.5 * (opponent.position.x > r.x ? 1 : -1); // (a nudge to turn round)
        var stickY = ey.abs() > droneSlack ? (ey / 120).clamp(-1.0, 1.0) : 0.0;
        if (kamikaze) {
          final go = Offset(opponent.body.center.dx - r.x, opponent.body.center.dy - (r.y - Drone.height / 2));
          if (go.distance > 1) (stickX, stickY) = (go.dx / go.distance, go.dy / go.distance); // (full speed at them)
        }
        // Looking a quarter of a second ahead: about to touch a ledge, wall or booth? Sideways: stop and climb; up into
        // one from below: out to its nearer end.
        final obstacles = stations.droneObstacles(me.floorY);
        Rect? ahead(double ax, double ay) {
          final shifted = r.body.shift(Offset(ax, ay));
          for (final o in obstacles) {
            if (shifted.overlaps(o)) return o;
          }
          return null;
        }
        const look = droneLookAhead;
        final nextX = (r.vx + stickX * Drone.flySpeed) / 2 * look, nextY = (r.vy + stickY * Drone.climbSpeed) / 2 * look;
        if (ahead(nextX, 0) != null) {
          stickX = 0;
          stickY = -1;
        }
        final above = ahead(0, nextY);
        if (above != null && nextY < 0) {
          stickY = 0;
          stickX = r.x < above.center.dx ? -1 : 1;
        }
        if (stickX != 0 || stickY != 0) input.stick = Offset(stickX, stickY);
        if (kamikaze) {
          _stationTapIn = null;
          return; // (no darts: nothing to fire)
        }
        final level = (r.y - Drone.height / 2 - shotY).abs() <= droneSameHeight;
        if (level && facing && r.reloadLeft <= 0 && (opponent.position.x - r.x).abs() <= droneFireRange) {
          if (tap()) input.attackPressed = true;
        } else {
          _stationTapIn = null;
        }
      case StationKind.airStrike:
        // Pick who to strike (one who can't easily get away first, see [_strikeAim]), move the bullseye there (give or
        // take its aim error; up onto ledges too), then call it (at its reaction time).
        final want = _strikeAim(me, s, stations, dt);
        if (want == null) return; // (nobody left to strike)
        final off = want - Offset(s.targetX, s.targetY), d = off.distance;
        if (d > strikeCallRange / 2) input.stick = off / d; // (any way, like a controller's stick; on a moving target it keeps following)
        if (d > 2 * strikeCallRange) {
          _stationTapIn = null; // (well off: its reaction time starts again once it's back on)
        } else if (d <= strikeCallRange && tap()) {
          input.attackPressed = true;
        }
    }
  }

  /// Task 10.4: where to put the air strike's bullseye (null: nowhere it can reach right now). It prefers an enemy who
  /// can't easily get away: one inside a booth (its blasts break it: a KO), one stunned, pouring gasoline or aiming a
  /// grenade, or one on a ledge with nothing over it to hide under; otherwise the nearest, led by where they will be
  /// [strikeLead] seconds on. Each give or take its aim error; it would rather not pick one whose strike could reach its own booth.
  Offset? _strikeAim(Fighter me, StationState s, Stations stations, double dt) {
    final enemies = [for (final e in _enemies) if (!e.isOut && e.state != FighterState.defeated) e];
    for (final e in enemies) {
      final (last, vx) = _enemyMotion[e] ?? (e.position.x, 0.0);
      final now = dt > 0 ? (e.position.x - last) / dt : 0.0;
      _enemyMotion[e] = (e.position.x, vx + (now - vx) * strikeVelocityEase);
    }
    final floorY = me.floorY;
    final candidates = <Offset>[
      for (final e in enemies)
        if (e.inStation case final st?) st.rect(floorY).center, // (in a booth: the booth)
      for (final e in enemies)
        if (e.inStation == null && (e.state == FighterState.stunned || e.isPouring || e.isWindingUp)) e.body.center,
      for (final e in enemies)
        if (e.inStation == null && !e.isAirborne && e.standingLedge != null && stations.strikeCouldReach(e.body.center, e.body, floorY, body: true)) e.body.center,
      for (final e in enemies)
        if (e.inStation == null) e.body.center + Offset(((_enemyMotion[e]?.$2 ?? 0) * strikeLead).clamp(-strikeLeadMax, strikeLeadMax).toDouble(), 0),
    ];
    // (Its own booth can take the blasts, and it is still inside until it calls: it would rather not, so it skips a target
    // whose strike could reach it while there is another; with none, it strikes anyway, popping out as it calls.)
    final booth = s.station.rect(floorY);
    Offset? fallback;
    for (final c in candidates) {
      final want = stations.clampTarget(s, c + Offset(_stationAim, 0), floorY: floorY);
      if (!stations.strikeCouldReach(want, booth, floorY)) return want;
      fallback ??= want;
    }
    return fallback;
  }

  /// Where the middle line of [a]'s band crosses height [y] (x).
  static double _bandMiddleAt(AirStrike a, double y) => a.target.dx + (y - a.target.dy) * a.direction.dx / a.direction.dy;

  /// Task 10.4: a marked air strike (its warning, or its missiles falling) could catch [me] where it stands (its
  /// zone: [Stations.airStrikeSpread] either side of the bullseye, a blast round each landing, and [dangerMargin]): it
  /// walks to the nearest spot on its own level the strike can't reach (out of the zone, or under a ledge that takes
  /// the missiles), or, with none, runs away from the bullseye. Never stands still inside it. True if it is dodging.
  /// Like a person, it notices someone else's strike only [strikeNoticeMin]-[strikeNoticeMax] s after the call, and
  /// misjudges one in [strikeMisjudgeChance]: then only the bullseye's spread counts (it runs the short way out of
  /// that, even if the blasts still reach; it doesn't think of cover). Its own it knows at once.
  bool _dodgeAirStrike(Fighter me) {
    final stations = _stations;
    if (stations == null) return false;
    // (Every strike until its last missile has landed: its band only fades out after that.)
    final all = {for (final a in stations.airStrikes) if (!a.landed) a, for (final m in stations.strikeMissiles) m.strike};
    _strikeNotice.removeWhere((a, _) => !all.contains(a));
    for (final a in all) {
      _strikeNotice.putIfAbsent(
          a,
          () => identical(a.caller, me)
              ? (0.0, false) // (its own: it knows at once, and where)
              : (strikeNoticeMin + (strikeNoticeMax - strikeNoticeMin) * _random.nextDouble(), _random.nextDouble() < strikeMisjudgeChance));
    }
    final strikes = [for (final a in all) if (a.age >= _strikeNotice[a]!.$1) a];
    if (strikes.isEmpty || me.isAirborne) return false;
    final floorY = me.floorY;
    bool safeAt(double x) {
      final body = me.body.shift(Offset(x - me.position.x, 0));
      return !strikes.any((a) => _strikeNotice[a]!.$2
          ? (x - _bandMiddleAt(a, body.center.dy)).abs() <= Stations.airStrikeSpread / cos(Stations.airStrikeAngle * pi / 180) // (misjudged: just the band)
          : stations.strikeCouldReach(a.target, body, floorY, fromLeft: a.fromLeft, margin: dangerMargin, body: true));
    }

    if (safeAt(me.position.x)) {
      // Safe, but right next to someone else's: stay put until it's over (walking on, it would wander back into it).
      // (Its own it knows well enough to keep clear of while it gets on with the fight.)
      if (strikes.every((a) => identical(a.caller, me)) || (safeAt(me.position.x - strikeHoldMargin) && safeAt(me.position.x + strikeHoldMargin))) return false;
      me.input
        ..left = false
        ..right = false
        ..block = false;
      _plan = _Plan.wait;
      _thoughtNow = 'wait out air strike';
      return true;
    }
    final ledge = me.standingLedge;
    final lo = ledge == null ? me.arena.minX + edgeMargin : ledge.left + ledgeEdgeKeep;
    final hi = ledge == null ? me.arena.maxX - edgeMargin : ledge.right - ledgeEdgeKeep;
    double? goal;
    for (var d = strikeCoverStep; d <= strikeCoverReach && goal == null; d += strikeCoverStep) {
      for (final x in [me.position.x - d, me.position.x + d]) {
        if (x < lo || x > hi || me.hazards?.wallBetween(me.position.x, x, feetHeight: me.heightAboveFloor) != null) continue;
        if (me.arena.seaUnder(x) != null && ledge == null) continue;
        if (safeAt(x)) {
          goal = x;
          break;
        }
      }
    }
    _plan = _Plan.wait; // decide afresh once it's over
    _blockIn = null;
    _blockLeft = 0;
    final strike = strikes.first;
    if (goal == null) {
      _flee(me, _bandMiddleAt(strike, me.body.center.dy), awayIfLevel: me.position.x >= _bandMiddleAt(strike, me.body.center.dy), catchesMe: true, landingIn: strike.warningLeft);
      _thoughtNow = 'flee air strike';
      return true;
    }
    final input = me.input..block = false;
    input
      ..right = goal > me.position.x
      ..left = goal < me.position.x;
    _goalX = goal;
    _jumpBarrierOnTheWay(me, goal);
    _thoughtNow = 'cover from air strike';
    return true;
  }

  /// Task 10.7: an enemy quadcopter blows up on touching it: it never walks (or dashes) into one hanging at its height
  /// just ahead; it stops short (it can still punch one low enough, see [_droneInReach]).
  void _keepOffDrones(Fighter me, Stations? stations) {
    if (stations == null) return;
    final input = me.input;
    for (final d in stations.drones) {
      if (identical(d.sender, me)) continue;
      final b = d.body, body = me.body;
      if (b.bottom < body.top - 4 || b.top > body.bottom) continue; // (not at its height)
      final gap = b.center.dx - body.center.dx;
      if (gap.abs() > (b.width + body.width) / 2 + droneKeepOff) continue;
      if (gap > 0) input.right = false;
      if (gap < 0) input.left = false;
      if ((gap > 0) == me.facingRight) input.dashPressed = false;
    }
  }

  /// A ready station it could walk to now: on its own level, under
  /// [stationReach] away with nothing in between it can't get past, and the
  /// player not right next to it. Null: none.
  StationState? _stationToUse(Fighter me, Fighter opponent) {
    final stations = _stations;
    if (stations == null || stations.all.isEmpty || me.isAirborne) return null;
    final mine = me.standingLedge;
    for (final s in stations.all) {
      final st = s.station;
      if (!s.ready || (st.x - me.position.x).abs() > stationReach) continue;
      final sameLevel = mine == null ? st.height == 0 : s.supports.contains(mine);
      if (!sameLevel) continue;
      if (me.hazards?.wallBetween(me.position.x, st.x, feetHeight: me.heightAboveFloor) != null) continue;
      if (me.arena.spikeWalls.any((w) => w.reachesDownTo(me.heightAboveFloor) && w.right > min(me.position.x, st.x) && w.left < max(me.position.x, st.x))) continue;
      if (mine == null && me.arena.sea.any((w) => w.right > min(me.position.x, st.x) && w.left < max(me.position.x, st.x))) continue;
      final playerNear = (opponent.position.x - st.x).abs() < stationOpponentKeep && (opponent.position.y - st.surfaceY(me.floorY)).abs() < 1;
      if (playerNear) continue;
      return s;
    }
    return null;
  }

  /// Walking to [_stationGoal] to get in: there, it holds S / Down. If the
  /// station is on another level it goes there first. Gives up if it is
  /// taken or broken, or after [stationGiveUp].
  void _goToStation(Fighter me, double dt) {
    final s = _stationGoal;
    final input = me.input;
    _stationGoalFor += dt;
    if (s == null || !s.ready || _stationGoalFor > stationGiveUp) {
      _plan = _Plan.wait;
      _stationGoal = null;
      input.left = input.right = false;
      return;
    }
    final onItsLevel = !me.isAirborne && (me.standingLedge == null ? s.station.height == 0 : s.supports.contains(me.standingLedge));
    if (!onItsLevel) {
      travel(me, s.station.x, s.supports.firstOrNull); // up (or down) to it first
      return;
    }
    final dx = s.station.x - me.position.x;
    if (dx.abs() > stationSpot) {
      input
        ..right = dx > 0
        ..left = dx < 0;
      _goalX = s.station.x;
    } else {
      input.left = input.right = false;
      input.down = true; // held 0.2 s: in
    }
  }

  /// Walk to [s] and hold S / Down there (see [_goToStation]).
  void _goForStation(StationState s) {
    _plan = _Plan.useStation;
    _stationGoal = s;
    _stationGoalFor = 0;
    _stationAim = (2 * _random.nextDouble() - 1) * level.aimError;
    _enemyMotion.clear();
  }

  /// The nearest ready station it has a way to get to (on any level), or null.
  StationState? _stationToRushTo(Fighter me) {
    final stations = _stations;
    if (stations == null) return null;
    final graph = LedgeGraph.of(me.arena, gone: me.goneLedges);
    final mine = graph.levelAt(me.standingLedge, me.position.x);
    StationState? best;
    for (final s in stations.all) {
      if (!s.ready) continue;
      final to = graph.levelAt(s.supports.firstOrNull, s.station.x);
      if (to != mine && graph.route(mine, to, rides: false) == null) continue;
      if (best == null || (s.station.x - me.position.x).abs() < (best.station.x - me.position.x).abs()) best = s;
    }
    return best;
  }

  // (See [_runFromStationThreats].)
  final _runNotice = <dynamic, double>{}; // each missile / quadcopter that came close: seconds until it notices it
  Object? _runningFrom;
  double _runRestLeft = 0, _runStuckFor = 0, _runLastX = 0;

  /// An enemy's missile coming its way, or an enemy's quadcopter close by: run away from it, early (both are slower
  /// than a walking fighter). It notices most of them ([CpuLevel.noticeChance] plus [stationThreatBonus]) a moment
  /// late, and the rest later still ([runNoticeSlow]). Cornered (a wall, the world's edge) it stops running and fights
  /// on for [runRest] s: the last-moment dodge ([_dodgeMissiles]), blocking darts and punching the quadcopter all
  /// still work. True if it is running.
  bool _runFromStationThreats(double dt, Fighter me) {
    final stations = _stations;
    if (stations == null) return false;
    _runRestLeft = max(0, _runRestLeft - dt);
    final here = me.body.center;
    final near = <(Object, Offset, double)>[];
    for (final m in stations.missiles) {
      if (identical(m.sender, me)) continue;
      final to = here - m.centre;
      final coming = to.dx * m.velocity.dx + to.dy * m.velocity.dy > 0;
      if (coming && to.distance < missileRunRange + (identical(m, _runningFrom) ? runClearMargin : 0)) near.add((m, m.centre, to.distance));
    }
    for (final d in stations.drones) {
      if (identical(d.sender, me) || d.gone) continue;
      if (d.reloadLeft > runReloadLeft) continue; // (reloading: its chance to get to the booth, or to punch it)
      final at = d.body.center, gap = (here - at).distance;
      if (gap < droneRunRange + (identical(d, _runningFrom) ? runClearMargin : 0)) near.add((d, at, gap));
    }
    _runNotice.removeWhere((o, _) => !stations.missiles.contains(o) && !stations.drones.contains(o));
    (Object, Offset, double)? worst;
    for (final n in near) {
      final left = _runNotice[n.$1] = (_runNotice[n.$1] ??
              (_random.nextDouble() < min(1.0, level.noticeChance + stationThreatBonus)
                  ? runNoticeMin + (runNoticeMax - runNoticeMin) * _random.nextDouble()
                  : runNoticeSlow)) -
          dt;
      if (left <= 0 && (worst == null || n.$3 < worst.$3)) worst = n;
    }
    if (worst == null || _runRestLeft > 0 || !(me.canAct || me.isAirborne)) {
      _runningFrom = null;
      _runStuckFor = 0;
      return false;
    }
    final (threat, at, gap) = worst;
    if (me.isAirborne && !identical(threat, _runningFrom)) return false; // (jumping over it: finish that first)
    if (threat is Drone && gap < droneStandRange && at.dy > me.position.y - me.size.y) {
      _runningFrom = null;
      return false; // (low and close: its fist is quicker)
    }
    final x = me.position.x, right = x == at.dx ? !me.facingRight : x > at.dx;
    final ahead = x + (right ? 1 : -1) * (me.size.x / 2 + runWallRoom + (threat is Missile ? Missile.blastRadius : 0)); // (a missile flying into the edge must not catch it there)
    final cornered = ahead < me.arena.minX || ahead > me.arena.maxX;
    _runStuckFor = (identical(threat, _runningFrom) && (x - _runLastX).abs() < 30 * dt) ? _runStuckFor + dt : 0;
    _runLastX = x;
    _runningFrom = threat;
    if (cornered || _runStuckFor > runStuckTime) {
      _runRestLeft = runRest;
      _runningFrom = null;
      return false;
    }
    _flee(me, at.dx, awayIfLevel: right, catchesMe: false, landingIn: double.infinity);
    _thoughtNow = threat is Missile ? 'run from missile' : 'run from drone';
    return true;
  }

  /// A quadcopter (not its own) close in front, low enough for its fist: punch it.
  bool _droneInReach(Fighter me) {
    final stations = _stations;
    if (stations == null) return false;
    for (final r in stations.drones) {
      if (r.sender == me) continue;
      final dx = r.x - me.position.x;
      if (dx.abs() > me.size.x / 2 + Drone.width / 2 + Fighter.attackReach + dronePunchRange - 20) continue;
      if ((dx > 0) != me.facingRight) continue;
      final top = me.position.y - me.size.y * 0.75, bottom = me.position.y - me.size.y * 0.5; // (the fist's height: see Fighter.attackBox)
      if (r.hitBox.bottom < top || r.hitBox.top > bottom) continue; // flying too high (or too low) to punch
      return true;
    }
    return false;
  }

  void _think(double dt, Fighter me, Fighter opponent,
      {required List<double> items, required Map<double, Ledge> ledgeItems, List<Bomb> bombs = const [], required List<Dart> darts}) {
    final input = me.input;
    final opponentOnRight = opponent.position.x > me.position.x;
    final distance = (opponent.position.x - me.position.x).abs();
    _roundTime += dt;

    // Winding its own grenade throw up: stand still and let go once it has held long enough.
    if (me.isWindingUp) {
      input
        ..left = false
        ..right = false
        ..attack = me.throwHold < min(_holdGoal ?? 0, Bomb.fullHoldTime) - 1e-6; // (lets go on the way out, never later than the far end)
      return;
    }
    _holdGoal = null;

    // 0. A grenade in the air coming down near it (its own too): get away from where it will land (nothing else matters).
    // (Task 9.0: it doesn't know where one will really come down, only its zone, as the player sees it: the whole zone
    // and the blast round it is dangerous; it gets out by the nearer end.)
    for (final b in bombs) {
      final near = b.zoneNear, far = b.zoneFar;
      if (b.landed || near == null || far == null) continue;
      if (_zoneInSea(me, near, far)) continue; // (the whole zone over the sea: it would just fizzle)
      // (The zone and the blast round it, and a margin too, so it doesn't stop right at the edge.)
      if (Bomb.zoneCatches(near, far, me.body, margin: dangerMargin)) {
        _flee(me, _zoneMiddle(me, near, far), awayIfLevel: !b.goingRight, catchesMe: Bomb.zoneCatches(near, far, me.body), landingIn: b.timeToLand);
        _thoughtNow = 'flee grenade';
        return;
      }
    }
    // ...and an air strike marked (or falling) anywhere its missiles could reach it (Task 10.4): to the nearest spot on
    // its level they can't (out of the zone, or under a ledge that covers it); none: away from the bullseye.
    if (_dodgeAirStrike(me)) return;
    // ...and a player holding a chainsaw on its level, its blade towards it: keep 200 px away (after its
    // reaction time; never blocking it). One whose blade points away can be punched from behind.
    // (Any enemy's chainsaw: the first one close enough, or else the one it goes for, as with a single opponent.)
    final sawFoe = _enemies.firstWhere((e) => e.holdsSaw && canPunchAcross(me, e) && (e.position.x - me.position.x).abs() < sawKeepAway + 60,
        orElse: () => opponent);
    final sawDistance = (sawFoe.position.x - me.position.x).abs();
    final sawPointsAtMe = sawFoe.facingRight == (me.position.x > sawFoe.position.x);
    if (sawFoe.holdsSaw && canPunchAcross(me, sawFoe) && sawDistance < sawKeepAway + 60) {
      _sawSeenFor += dt;
    } else {
      _sawSeenFor = 0;
    }
    if (_sawSeenFor >= level.reactionTime && sawDistance < sawKeepAway && sawPointsAtMe) {
      final close = sawDistance <= me.size.x + Fighter.sawReach + 10;
      _flee(me, sawFoe.position.x, awayIfLevel: sawFoe.facingRight, catchesMe: close, landingIn: 0); // (trapped: it jumps)
      return;
    }

    // ...and the player winding one up: keep out of their aiming cross. While
    // they still hold, the cross keeps moving away from them (faster than it can
    // walk), so it steps towards them and lets it pass over; once it is at full
    // distance, it just gets out of the way.
    for (final aimer in _enemies) { // (any enemy winding one up; with one opponent, just them)
      if (!aimer.isWindingUp) continue;
      final aim = Bomb.preview(aimer, aimer.throwHold); // (its zone, as on screen: Task 9.0)
      final near = aim.shortLanding, far = aim.longLanding;
      if (!_zoneInSea(me, near, far) && Bomb.zoneCatches(near, far, me.body, margin: dangerMargin)) { // (while they aim: the zone, its blast and a margin)
        final growing = Bomb.aimGrowing(aimer.throwHold); // (the aim slides out and back: Task 10.2)
        final towardsThem = me.position.x + (aimer.position.x > me.position.x ? -1 : 1); // a "spot" just behind it
        _flee(me, growing ? towardsThem : _zoneMiddle(me, near, far),
            awayIfLevel: !aimer.facingRight, catchesMe: false, landingIn: double.infinity);
        return;
      }
    }

    // 1. Notice the player starting an attack, and maybe block it a bit later.
    final opponentAttacking = opponent.state == FighterState.attacking;
    if (opponentAttacking && !_sawAttack) {
      _sawAttack = true;
      if (distance <= threatRange && _canReachMe(opponent, me) && _random.nextDouble() < level.blockChance) _blockIn = level.reactionTime;
    } else if (!opponentAttacking) {
      _sawAttack = false;
    }
    // ...and the same for a dart coming at it: decide once per dart.
    _sawDarts.retainWhere(darts.contains);
    for (final dart in darts) {
      final comingAtMe = dart.thrower != me &&
          dart.dangerous &&
          dart.goingRight == (dart.x < me.position.x) &&
          (dart.box.bottom > me.body.top && dart.box.top < me.body.bottom); // (not one flying under or over it)
      if (!comingAtMe || (dart.x - me.position.x).abs() > dartThreatRange || !_sawDarts.add(dart)) continue;
      final fromDrone = dart.drone != null; // (a drone's darts are easy to see coming: see [stationThreatBonus])
      if (_random.nextDouble() < (fromDrone ? min(1.0, level.blockChance + stationThreatBonus) : level.blockChance)) {
        _blockIn ??= level.reactionTime;
        _blockingDart = true;
      } else if (fromDrone) {
        _jumpDarts.add(dart); // it won't block this one: it jumps over it when it gets close (out of its line)
      } else {
        _thoughtNow = 'missed dart';
      }
    }
    _jumpDarts.removeWhere((d) => !darts.contains(d));
    for (final d in darts) {
      if (!_jumpDarts.contains(d) || _blockIn != null || _blockLeft > 0) continue;
      if ((d.x - me.position.x).abs() < droneDartJumpRange && !me.isAirborne && me.canAct) {
        input.jumpPressed = true;
        _jumpDarts.remove(d);
        _thoughtNow = 'jump dart';
        break;
      }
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
      input.block = true;
      _thoughtNow = _blockingDart ? 'block dart' : 'block';
      if (_blockLeft <= 0) _blockingDart = false;
      if (!me.isAirborne) {
        input
          ..left = false
          ..right = false;
        return;
      }
      // Blocking in the air: it keeps steering where it was going (at half speed, see Fighter.airBlockSteer).
    } else {
      input.block = false;
    }

    // 1b. Jumped at the player to punch them from the air: steer to keep in
    // reach and press attack the moment the punch would land.
    if (_jumpAttack) {
      if (!me.isAirborne && me.state != FighterState.jumping) {
        if (me.canAct) _jumpAttack = false; // landed (or never got off the ground): back to normal
      } else {
        _stepJumpAttack(me, opponent, distance);
        return;
      }
    }

    // A drone (not its own) right in front: punch it now, whatever the plan (drones are quick; one hit breaks it).
    if (me.canAct && !me.isAirborne && !_holdingFire && _droneInReach(me)) {
      _thoughtNow = 'punch drone';
      input.attackPressed = true;
      input.left = input.right = false;
      _plan = _Plan.wait;
      return;
    }

    // An enemy's missile or quadcopter close by: run from it, before anything else it had in mind.
    if (_runFromStationThreats(dt, me)) return;

    // The player just started a move: its next decision comes after a small random delay (never in step with them).
    final theirMove = _opponentLastState != null && opponent.state != _opponentLastState &&
        const {FighterState.attacking, FighterState.jumping, FighterState.dashing, FighterState.blocking, FighterState.throwing}.contains(opponent.state);
    _opponentLastState = opponent.state;
    if (theirMove) _thinkLeft = max(_thinkLeft, _reactionDelay());

    // 2. Every so often, decide what to do next.
    _thinkLeft -= dt;
    if (_thinkLeft <= 0) {
      _thinkLeft = thinkEvery * (1 + thinkJitter * (2 * _random.nextDouble() - 1)); // (never in step with the other)
      _standScale = 1 + standJitter * (2 * _random.nextDouble() - 1);
      _decide(me, opponent, input, distance, _itemToFetch(me, opponent, items), ledgeItems);
    }

    // 3. Keep doing the current plan.
    switch (_plan) {
      case _Plan.wait:
        input.left = input.right = false;
      case _Plan.useStation:
        _goToStation(me, dt);
      case _Plan.fetchItem:
        // Walk to the item; picking it up happens by itself on touching it.
        final itemX = _itemToFetch(me, opponent, items);
        if (itemX == null) {
          if (!input.throwAwayPressed) _plan = _Plan.wait; // (just threw its item away: fetch from the next frame, hands free)
          input.left = input.right = false;
        } else {
          travel(me, itemX, ledgeItems[itemX]); // (null: it's on the floor)
        }
      case _Plan.approach:
        // Close enough is only enough from where its attack can actually reach the player.
        final levelOk = _canHitFromHere(me, opponent);
        if (levelOk && distance <= _stopRangeFor(me) * _standScale && !me.isAirborne) {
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

  /// Where [m] will be over the next [missileLookAhead] (every
  /// [missileLookStep] s) if it keeps turning at [turning] radians a second
  /// (as it is now: a curving missile is followed round); it stops where it
  /// would hit the floor (it explodes there).
  static List<Offset> _missilePath(Missile m, double floorY, double turning, {double ahead = missileLookAhead}) {
    final out = <Offset>[];
    var p = m.centre, a = m.angle;
    for (var t = 0.0; t <= ahead + 1e-9; t += missileLookStep) {
      out.add(p);
      if (p.dy >= floorY - Missile.radius) break;
      a += turning * missileLookStep;
      p += Offset(cos(a), sin(a)) * (Missile.speed * missileLookStep);
    }
    return out;
  }

  /// How close [path] (the missile at each step) comes to the body [body]
  /// moved by [move] at the same moment (time-aligned): the smallest gap, 0 if it touches.
  static double _closest(List<Offset> path, Rect body, Offset Function(double t) move) {
    var best = double.infinity;
    for (var i = 0; i < path.length; i++) {
      best = min(best, _gap(path[i], body.shift(move(i * missileLookStep))));
    }
    return best;
  }

  static double _gap(Offset p, Rect b) {
    final dx = max(0.0, max(b.left - p.dx, p.dx - b.right)), dy = max(0.0, max(b.top - p.dy, p.dy - b.bottom));
    return sqrt(dx * dx + dy * dy);
  }

  /// How safe the body [body] moved by [move] is from the missile flying [path]
  /// (time-aligned): the smallest room to spare, where it only explodes on
  /// touching (its [Missile.radius]), or with its full blast where the path ends on the floor. Below 0: caught.
  static double _clearance(List<Offset> path, Rect body, Offset Function(double t) move, {required bool hitsFloor}) {
    var best = double.infinity;
    for (var i = 0; i < path.length; i++) {
      final g = _gap(path[i], body.shift(move(i * missileLookStep)));
      best = min(best, g - (hitsFloor && i == path.length - 1 ? Missile.blastRadius : Missile.radius));
    }
    return best;
  }

  /// Top priority, every frame (Task 6.5): a station's missile whose path
  /// over the next [missileLookAhead] comes within its blast of the CPU. After
  /// its reaction time (once per missile), it dodges every frame until the
  /// missile has passed or exploded: it tries running either way, jumping
  /// (straight up or either way) and standing still against the missile's
  /// path, and does whichever keeps it furthest from it (running off a
  /// ledge drops it off). Never blocks a missile. True if it is dodging.
  bool _dodgeMissiles(double dt, Fighter me, Stations? stations) {
    final missiles = stations?.missiles ?? const <Missile>[];
    _missileSeenFor.removeWhere((m, _) => !missiles.contains(m));
    _missileLastAngle.removeWhere((m, _) => !missiles.contains(m));
    if (missiles.isEmpty) {
      _dodgeLeft = 0;
      return false;
    }
    final body = me.body;
    List<Offset>? worst;
    Missile? worstMissile;
    var worstGap = double.infinity;
    for (final m in missiles) {
      final last = _missileLastAngle[m];
      _missileLastAngle[m] = m.angle;
      if (m.sender == me) continue;
      final turning = last == null || dt <= 0 ? 0.0 : ((m.angle - last) / dt).clamp(-Missile.turnRate, Missile.turnRate).toDouble();
      final path = _missilePath(m, me.floorY, turning);
      final gap = _closest(path, body, (_) => Offset.zero);
      if (gap >= Missile.blastRadius) continue;
      final seen = _missileSeenFor[m] = (_missileSeenFor[m] ?? 0) + dt;
      if (seen < level.reactionTime) continue; // (it sees it, and reacts after its reaction time)
      if (gap < worstGap) {
        worstGap = gap;
        worst = _missilePath(m, me.floorY, turning, ahead: dodgeLookAhead); // (judged over a jump's length)
        worstMissile = m;
      }
    }
    if (worst == null) {
      // Nothing in its way right now: keep going a moment (a steered missile flickers in and out of its path).
      if (_dodgeLeft <= 0) return false;
      _dodgeLeft -= dt;
      _applyDodge(me, _dodgeMove);
      _thoughtNow = 'dodge missile';
      return true;
    }
    // Try each way out against the missile's path: how close does it come?
    const g = Fighter.gravity, v0 = Fighter.jumpSpeed;
    final onGround = !me.isAirborne && me.canAct;
    final vy = me.verticalSpeed;
    double up(double t, {required bool jump}) {
      if (jump) return -(v0 * t - g * t * t / 2); // a fresh jump
      if (!me.isAirborne) return 0;
      return min(me.heightAboveGround, vy * t + g * t * t / 2); // carrying on as it is in the air (down to the ground)
    }

    final speed = me.isAirborne ? Fighter.airSpeed : Fighter.walkSpeed;
    // Never run on ahead of one coming level (it would only explode where it corners it, at a wall); one coming down: run from it.
    final m = worstMissile!;
    final comingLevel = m.velocity.dy.abs() < Missile.speed * missileLevelSlope;
    final aheadRight = m.velocity.dx > 0;
    final hitsFloor = worst.last.dy >= me.floorY - Missile.radius;
    final options = <_Dodge, Offset Function(double)>{
      _Dodge.stay: (t) => Offset(0, up(t, jump: false)),
      if (!(comingLevel && !aheadRight)) _Dodge.left: (t) => Offset(-speed * t, up(t, jump: false)),
      if (!(comingLevel && aheadRight)) _Dodge.right: (t) => Offset(speed * t, up(t, jump: false)),
      if (onGround) ...{
        _Dodge.jump: (t) => Offset(0, up(t, jump: true)),
        if (!(comingLevel && !aheadRight)) _Dodge.jumpLeft: (t) => Offset(-Fighter.airSpeed * t, up(t, jump: true)),
        if (!(comingLevel && aheadRight)) _Dodge.jumpRight: (t) => Offset(Fighter.airSpeed * t, up(t, jump: true)),
      },
    };
    double score(Offset Function(double) f) => _clearance(worst!, body, f, hitsFloor: hitsFloor);
    var best = options.containsKey(_dodgeMove) ? _dodgeMove : _Dodge.stay;
    var bestScore = score(options[best]!);
    for (final MapEntry(key: move, value: f) in options.entries) {
      // (the world's edges: running into one is no way out)
      final edge = move == _Dodge.left || move == _Dodge.jumpLeft ? me.position.x - me.arena.minX : (move == _Dodge.right || move == _Dodge.jumpRight ? me.arena.maxX - me.position.x : double.infinity);
      if (edge < 60) continue;
      final sc = score(f);
      if (sc > bestScore + dodgeSwitchMargin) {
        best = move;
        bestScore = sc;
      }
    }
    // A jump is only worth it if it clears the missile (too early, it comes down in its way), and against one
    // coming level only at the last moment (earlier, a steered missile is simply steered up after it).
    final jumping = best == _Dodge.jump || best == _Dodge.jumpLeft || best == _Dodge.jumpRight;
    var contact = double.infinity; // seconds until it would touch the body if it stood still
    for (var i = 0; i < worst.length; i++) {
      if (_gap(worst[i], body) < Missile.radius) {
        contact = i * missileLookStep;
        break;
      }
    }
    if (jumping && (bestScore < 0 || (comingLevel && contact > missileJumpLead))) best = _Dodge.stay;
    // Standing still is safe for now (on the ground): nothing to do yet (moving early only gives a steered missile time to follow).
    if (!me.isAirborne && score(options[_Dodge.stay]!) >= 0) best = _Dodge.stay;
    _dodgeMove = best;
    _dodgeLeft = dodgeHold;
    _plan = _Plan.wait;
    _blockIn = null;
    _blockLeft = 0;
    _applyDodge(me, best);
    _thoughtNow = 'dodge missile';
    return true;
  }

  void _applyDodge(Fighter me, _Dodge move) {
    final input = me.input
      ..block = false // (a shield can't stop a missile)
      ..left = move == _Dodge.left || move == _Dodge.jumpLeft
      ..right = move == _Dodge.right || move == _Dodge.jumpRight;
    if ((move == _Dodge.jump || move == _Dodge.jumpLeft || move == _Dodge.jumpRight) && !me.isAirborne && me.canAct) input.jumpPressed = true;
  }

  /// Walk away from [spot] (where a grenade will land, or the player's
  /// aiming cross); standing right on it, go the way [awayIfLevel] says (true:
  /// right). If the arena edge is in the way, wait there and, if the blast
  /// [catchesMe], jump just before it lands ([landingIn] seconds from now).
  void _flee(Fighter me, double spot, {required bool awayIfLevel, required bool catchesMe, required double landingIn}) {
    _plan = _Plan.wait; // decide afresh once the danger is gone
    _blockIn = null;
    _blockLeft = 0;
    final input = me.input..block = false;
    final awayRight = me.position.x > spot || (me.position.x == spot && awayIfLevel);
    final trapped = awayRight ? me.position.x >= me.arena.maxX - edgeMargin : me.position.x <= me.arena.minX + edgeMargin;
    if (!trapped) {
      input.right = awayRight;
      input.left = !awayRight;
      _goalX = awayRight ? me.arena.maxX : me.arena.minX; // (it jumps a pit on the way)
      _jumpBarrierOnTheWay(me, awayRight ? me.arena.maxX : me.arena.minX);
      return;
    }
    input.left = input.right = false;
    if (landingIn <= jumpWhenLandingIn && catchesMe) input.jumpPressed = true;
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
    final targetHeight = target?.height ?? 0;
    if (me.holdsJetpack && target != null && targetHeight > (me.standingLedge?.height ?? 0) + 0.5) {
      // A jetpack and somewhere higher to go: get under it, fly up past its top, then steer onto it.
      final aim = targetX.clamp(target.left + ledgeEdgeKeep + 10, target.right - ledgeEdgeKeep - 10);
      _airGoal = aim;
      _goalX = aim;
      input.left = aim < x - airSteerSlack;
      input.right = aim > x + airSteerSlack;
      final low = me.heightAboveFloor < targetHeight + jetOvershoot;
      input.attack = low && ((aim - x).abs() < 200 || me.isAirborne);
      if (!me.isAirborne && !input.attack) _jumpBarrierOnTheWay(me, aim);
      return;
    }
    if (_jumpFor != null && me.standingLedge == _jumpFor) _jumpsHere = 0; // (that jump got there: it isn't failing)
    if (!_stuckToSet || _stuckTo != target) {
      _stuckTo = target; // (somewhere new to go: start afresh)
      _stuckToSet = true;
      _forgetStuck();
      _stuckLeft = 0;
    }
    if (_stuckLeft > 0) {
      _stuckLeft = max(0, _stuckLeft - _dt);
      if (_stuckLeft == 0) {
        _forgetStuck(); // (tried another way, or waited: now afresh)
        _backOffFrom = null;
      }
    }
    if (me.isAirborne) {
      final aim = _airGoal ?? targetX;
      input.left = aim < x - airSteerSlack;
      input.right = aim > x + airSteerSlack;
      _waitBesideBlock(me, aim);
      return;
    }
    _airGoal = null;
    final graph = LedgeGraph.of(me.arena, gone: me.goneLedges); // (without broken floor blocks)
    final to = graph.levelAt(target, targetX);
    final hazards = me.hazards;
    final standing = me.standingLedge;
    if (standing is PlatformLedge) {
      rodeOnce = true;
      if (hazards != null && standing != target) _rideOn(me, standing, graph, to, targetX, hazards.fanClock);
      return;
    }
    _rideMove = null; // (off any platform)
    _stepOffGoal = null;
    final mine = graph.levelAt(standing, x); // (with sea, the floor is islands: see LedgeGraph.islands)
    var goal = targetX;
    final skipSprings = {
      for (final s in me.arena.springs)
        if (hazards == null || !hazards.springsOn || hazards.wallBetween(x, s.centreX) != null) s, // off, or walled off
    };
    // Which way to head: towards the target, unless the way there starts by walking off this ledge and then goes on
    // up somewhere else: then towards that (Task 8.8: off a low ledge's far end, not back the way it came).
    var towards = targetX;
    if (onlyMove == null && mine != to && !graph.isFloor(mine)) {
      final r = graph.route(mine, to, towardsX: targetX, skipSprings: skipSprings, updrafts: hazards?.fansOn ?? false, rides: hazards != null);
      final next = r != null && r.length >= 2 && r.first.walkOffLeft != null ? r[1].to : null;
      if (next != null) towards = next.centreX;
    }
    // Stuck (see [_checkStuck]): for a while, the way there with rides switched (on if they were off, off if on).
    final rides = hazards != null && (_stuckLeft > 0 ? !_stuckRides : true);
    final move = onlyMove != null && mine != to && graph.levelAt(onlyMove!.to, targetX) != mine
        ? onlyMove
        : graph.nextMove(mine, to, towardsX: towards, skipSprings: skipSprings, updrafts: hazards?.fansOn ?? false, rides: rides);
    if (move != null && move.isRide) {
      // A lift or ferry: wait where it stops, jump on while it waits there, and ride (see [_rideOn]).
      final p = move.platform!, stop = p.ledgeAt(move.boardAtEnd);
      final aim = graph.aimOnto(mine, stop, towardsX: x) ?? stop.centreX;
      goal = _takeOffSpot(graph, mine, stop, aim, me.arena);
      if ((x - goal).abs() <= ledgeSpotSize) {
        goal = x; // there: wait for it
        // Only while it will still be there when the jump comes down onto it.
        final airTime = LedgeGraph.jumpTime(stop.height - (mine?.height ?? 0));
        if (me.canAct && p.waitingAt(move.boardAtEnd, hazards!.fanClock, left: airTime + boardMargin)) {
          input.jumpPressed = true;
          _airGoal = aim;
          _rideMove = move;
          input.left = aim < x;
          input.right = aim > x;
          return;
        }
      }
    } else if (move != null && move.isJump) {
      // Up onto the next ledge: from just outside its nearer end (as close as its own ledge allows).
      final step = move.to!;
      final aim = step == to ? targetX : step.centreX;
      final sides = graph.takeOffSides(mine, step); // (a floor block over one end, or a wall at it: from the other)
      var nearerLeft = (x - step.left).abs() <= (x - step.right).abs();
      if (sides.length == 2 && ((x - step.left).abs() - (x - step.right).abs()).abs() < routeTie) {
        nearerLeft = _sidePick[step] ??= _random.nextBool(); // two about as good: either (picked once for this ledge)
      }
      final fromLeft = sides.contains(nearerLeft) || sides.isEmpty ? nearerLeft : !nearerLeft;
      final gap = step is SolidLedge ? blockJumpGap : ledgeJumpGap; // (a floor block can't be jumped through from below)
      goal = fromLeft ? step.left - gap : step.right + gap;
      if (mine != null) {
        // Don't walk off to get there (on an island: stop well short of the water, see LedgeGraph.islandEdgeKeep).
        final keep = graph.isFloor(mine) ? LedgeGraph.islandEdgeKeep : ledgeEdgeKeep;
        goal = goal.clamp(mine.left + keep, mine.right - keep);
      }
      goal = goal.clamp(me.arena.minX, me.arena.maxX);
      if (_checkStuck(me, graph, mine, to, towards, goal, rides, move)) return;
      if ((x - goal).abs() <= ledgeSpotSize) {
        // At the take-off spot: a moment's random wait first (so two CPUs never jump in step), then up.
        // (Not when moved by the arena checks' simulations, which call this without [think].)
        _takeoffWait ??= _dt > 0 ? _random.nextDouble() * takeoffWaitMax : 0;
        _takeoffWait = _takeoffWait! - _dt;
        if (_takeoffWait! > 0) {
          input.left = input.right = false;
          return;
        }
        _takeoffWait = null;
        if (!_mayJump(me, step, x)) return; // (the same jump from here 3 times already: stuck, see [_checkStuck])
        input.jumpPressed = true; // up, and steer onto the ledge while in the air
        _airGoal = aim.clamp(step.left + ledgeEdgeKeep, step.right - ledgeEdgeKeep);
        input.left = _airGoal! < x;
        input.right = _airGoal! > x;
        return;
      }
      _takeoffWait = null;
    } else if (move != null && move.isSpring) {
      // Onto the spring: it throws the fighter up, and it steers onto the ledge on the way down.
      final spring = move.spring!, step = move.to!;
      goal = spring.centreX;
      if (spring.isOver(x)) {
        final aim = step == to ? targetX : step.centreX;
        _airGoal = aim.clamp(step.left + ledgeEdgeKeep, step.right - ledgeEdgeKeep);
      }
    } else if (move != null && move.isUpdraft) {
      // Into the updraft: it lifts the fighter; it stays over the fan and comes down onto the ledge.
      final fan = move.fan!, step = move.to!;
      goal = fan.x;
      if ((x - fan.x).abs() < Fan.verticalWidth / 2 + 30) {
        _airGoal = fan.x.clamp(step.left + ledgeEdgeKeep, step.right - ledgeEdgeKeep);
      }
    } else if (move != null) {
      // Down: walk off that end of its ledge.
      goal = move.walkOffLeft! ? mine!.left - ledgeJumpGap : mine!.right + ledgeJumpGap;
    }
    if (!(move != null && move.isJump) && _checkStuck(me, graph, mine, to, towards, goal, rides, move)) return;
    _goalX = goal;
    input.left = goal < x - airSteerSlack;
    input.right = goal > x + airSteerSlack;
    _jumpBarrierOnTheWay(me, goal);
    _punchWallOnTheWay(me, goal);
  }

  /// The stuck detector's memory, cleared (somewhere new to go, or a new round).
  void _forgetStuck() {
    _bestLeft = 1 << 30;
    _bestDist = double.infinity;
    _distGoal = null;
    _noProgress = 0;
    _jumpSpotX = null;
    _jumpFor = null;
    _jumpsHere = 0;
  }

  /// May it jump at [what] (a ledge, a barrier) from [x]? Not a [stuckJumps]+1th time in a row from the same spot:
  /// that counts as stuck at once (Task 8.8).
  bool _mayJump(Fighter me, Object what, double x) {
    if (!me.canAct || me.isAirborne) return true; // (the press won't make a jump yet: not counted)
    final same = _jumpFor == what && _jumpSpotX != null && (x - _jumpSpotX!).abs() <= stuckSpot;
    if (same && _jumpsHere >= stuckJumps) {
      _noProgress = stuckTime; // (stuck: [_checkStuck] changes plan on the next frame)
      return false;
    }
    _jumpsHere = same ? _jumpsHere + 1 : 1;
    _jumpFor = what;
    _jumpSpotX = same ? _jumpSpotX : x;
    return true;
  }

  /// The stuck detector (Task 8.8): on the ground, how far it still is from [to] by route (the moves left, then the
  /// distance to where it was walking). When that hasn't got better for [stuckTime] (or the same jump failed
  /// [stuckJumps] times), it goes another way for [stuckRethink] (rides switched); if that way starts the same, it
  /// waits a little way off instead ([stuckBackOff] to the side, no jumping) and lets the player come to it. Returns
  /// true if it took over this frame.
  bool _checkStuck(Fighter me, LedgeGraph graph, Ledge? mine, Ledge? to, double towards, double goal, bool rides, LevelMove? move) {
    if (_dt <= 0) return false; // (moved by the arena checks' simulations: no clock, no detector)
    final x = me.position.x;
    final waitingForRide = move != null && move.isRide && (x - goal).abs() <= ledgeSpotSize + 2;
    final left = mine == to ? 0 : (graph.route(mine, to, towardsX: towards, rides: rides)?.length ?? 99);
    final dist = (x - goal).abs();
    if (left < _bestLeft) {
      _bestLeft = left; // a level nearer: progress, and a new spot to jump from
      _bestDist = dist;
      _distGoal = goal;
      _noProgress = 0;
      _jumpsHere = 0;
      _jumpFor = null;
    } else {
      if (left > _bestLeft) {
        _bestLeft = left; // (knocked or walked back down a level: measured afresh from here, the clock running on)
        _distGoal = null;
      }
      if (left == _bestLeft && (_distGoal == null || (goal - _distGoal!).abs() > stuckSpot)) {
        _distGoal = goal; // (walking somewhere else on this level now: measured from here)
        _bestDist = dist;
        if (left == 0) _noProgress = 0; // (on the target's level, a target that moves (a player running off) is a fresh chase)
      }
      if (left == _bestLeft && dist < _bestDist - 5) {
        _bestDist = dist; // closer than it has been: progress
        _noProgress = 0;
      } else if (!waitingForRide && _stuckLeft <= 0) {
        _noProgress += _dt; // (waiting where a lift or ferry stops, or off to the side after getting stuck, isn't getting stuck)
      }
    }
    if (_noProgress >= stuckTime) {
      _stuckRides = rides; // (next: the other way, rides switched)
      _stuckLeft = stuckRethink;
      _noProgress = 0;
      _jumpsHere = 0;
      _jumpFor = null;
      final from = goal; // (where it was going: it waits to the side of it, away from it)
      var side = x + (x <= from ? -stuckBackOff : stuckBackOff);
      // (Kept on its surface; one too narrow for the keep: its middle.)
      double keepOn(double v, double lo, double hi) => lo <= hi ? v.clamp(lo, hi) : (lo + hi) / 2;
      if (mine != null) side = keepOn(side, mine.left + ledgeEdgeKeep + 20, mine.right - ledgeEdgeKeep - 20);
      if (mine != null && graph.isFloor(mine)) side = keepOn(side, mine.left + LedgeGraph.islandEdgeKeep, mine.right - LedgeGraph.islandEdgeKeep);
      _backOffFrom = side.clamp(me.arena.minX, me.arena.maxX).toDouble();
      _thoughtNow = 'stuck: another way';
    }
    if (_stuckLeft <= 0 || _backOffFrom == null) return false;
    // Going another way: if it starts with the same move as the way that failed, wait a little way off instead.
    final other = graph.nextMove(mine, to, towardsX: towards, rides: !_stuckRides && me.hazards != null);
    final failed = graph.nextMove(mine, to, towardsX: towards, rides: _stuckRides && me.hazards != null);
    if (other != null && failed != null && (other.to != failed.to || other.isRide != failed.isRide)) return false;
    final spot = _backOffFrom!;
    me.input
      ..left = spot < x - ledgeSpotSize
      ..right = spot > x + ledgeSpotSize
      ..jumpPressed = false;
    _thoughtNow = 'stuck: wait off to the side';
    return true;
  }

  /// Jumping onto a floor block from beside it: go straight up until the feet
  /// are above its top, and only then steer over it (sideways too soon, the
  /// head bumps its underside or the body its side).
  void _waitBesideBlock(Fighter me, double aim) {
    final body = me.body, input = me.input;
    for (final b in me.hazards?.intactBlocks ?? me.arena.blocks) {
      final r = b.rect(me.floorY);
      if (body.bottom <= r.top - 1 || body.top > r.bottom + Fighter.bodyHeight) continue; // above it, or well below
      if (input.right && aim > r.left && body.right <= r.left + 0.5 && r.left - body.right < 8) input.right = false;
      if (input.left && aim < r.right && body.left >= r.right - 0.5 && body.left - r.right < 8) input.left = false;
    }
  }

  /// Where to stand on [from] (null: the floor) to jump onto [onto], aiming
  /// at [aim]: right under the spot if [from] reaches under it, otherwise
  /// [from]'s end nearest it (on an island, well short of the water).
  double _takeOffSpot(LedgeGraph graph, Ledge? from, Ledge onto, double aim, ArenaLayout arena) {
    var lo = arena.minX, hi = arena.maxX;
    if (from != null) {
      final keep = graph.isFloor(from) ? LedgeGraph.islandEdgeKeep : ledgeEdgeKeep;
      lo = max(lo, from.left + keep);
      hi = min(hi, from.right - keep);
    }
    if (onto.height > (from?.height ?? 0)) return aim.clamp(lo, hi).toDouble(); // (up: from under it, or as close as it gets)
    return aim < lo ? lo : (aim > hi ? hi : aim); // (level or down: from the end)
  }

  /// Riding [on] (a lift or ferry): keep to its middle while it moves; when it
  /// waits at an end, get off there onto where the ride was for (or, if it
  /// got on some other way, the level from that end nearest the way to [to]):
  /// walk off towards anything lower, or jump from the end onto anything level or higher.
  void _rideOn(Fighter me, PlatformLedge on, LedgeGraph graph, Ledge? to, double targetX, double clock) {
    final input = me.input, x = me.position.x, p = on.platform;
    final ride = _rideMove?.platform == p ? _rideMove : null;
    double goal = on.centreX; // (the middle: the wind and the ends can't push it off)
    // Already past the end, stepping off (the feet hold a little past it, Fighter.edgeGrip): carry on, even if the
    // platform has stopped waiting meanwhile.
    final stepping = _stepOffGoal;
    final pastEnd = x > on.right ? 1 : (x < on.left ? -1 : 0);
    if (stepping != null && pastEnd != 0 && (stepping - on.centreX).sign == pastEnd) {
      _goalX = _airGoal = stepping;
      input.left = stepping < x - airSteerSlack;
      input.right = stepping > x + airSteerSlack;
      return;
    }
    _stepOffGoal = null;
    for (final atEnd in [false, true]) {
      if (!p.waitingAt(atEnd, clock, left: exitTime)) continue;
      if (ride != null && ride.boardAtEnd == atEnd) continue; // (just got on here)
      final stop = p.ledgeAt(atEnd);
      final exit = ride != null ? graph.levelAt(ride.to, targetX) : _bestExit(graph, stop, to, targetX);
      if (exit == null && graph.islands.isNotEmpty) continue;
      final across = (stop.centreX - p.ledgeAt(!atEnd).centreX).sign; // (a ferry: off beyond the end it came to)
      final aim = graph.aimOnto(stop, exit, towardsX: across == 0 ? targetX : stop.centreX + across * stop.width / 2); // (just past its end)
      if (aim == null) continue;
      // Lower and close enough: step off the end and steer there (a jump could catch on a ledge over it).
      final drop = on.height - (exit?.height ?? 0);
      final past = aim > on.right ? aim - on.right : on.left - aim;
      if (drop > 0 && past > 0 && past <= LedgeGraph.stepOffReach(drop) - stepOffMargin) {
        goal = aim;
        _airGoal = aim;
        _stepOffGoal = aim;
        break;
      }
      // Otherwise jump from the end nearest it (or from right under it), steering there.
      final spot = aim.clamp(on.left + ledgeEdgeKeep, on.right - ledgeEdgeKeep).toDouble();
      goal = spot;
      if ((x - spot).abs() <= ledgeSpotSize && me.canAct) {
        input.jumpPressed = true;
        _airGoal = aim;
        goal = aim;
      }
      break;
    }
    _goalX = goal;
    input.left = goal < x - (goal == on.centreX ? rideSlack : airSteerSlack);
    input.right = goal > x + (goal == on.centreX ? rideSlack : airSteerSlack);
  }

  /// Getting off a platform waiting at [stop]: [to] if a jump reaches it from there, otherwise the level a jump reaches
  /// with the shortest way on to [to].
  Ledge? _bestExit(LedgeGraph graph, Ledge stop, Ledge? to, double targetX) {
    if (graph.aimOnto(stop, to, towardsX: targetX) != null) return to;
    Ledge? best;
    var bestLength = 1 << 30;
    for (final l in <Ledge?>[...(graph.islands.isEmpty ? const <Ledge?>[null] : graph.islands), ...graph.arena.ledges]) {
      if (graph.aimOnto(stop, l) == null) continue;
      final length = graph.route(l, to, rides: false)?.length ?? 1000;
      if (length < bestLength) {
        bestLength = length;
        best = l;
      }
    }
    return best;
  }

  /// A breakable wall stands between it and [goalX], and it is right up
  /// against it: punch (it keeps walking into the wall, so it faces it).
  void _punchWallOnTheWay(Fighter me, double goalX) {
    if (!me.canAct || me.isAirborne) return;
    final half = me.size.x / 2;
    final wall = me.hazards?.wallBetween(me.position.x, goalX, breakable: true, feetHeight: me.heightAboveFloor); // (cement: it goes round, see LedgeGraph)
    if (wall != null && me.heightAboveFloor < wall.topHeight) {
      final gap = goalX > me.position.x ? wall.left - (me.position.x + half) : (me.position.x - half) - wall.right;
      if (gap <= 2) me.input.attackPressed = true;
      return;
    }
    // A breakable floor block low enough to bump into, right in front.
    final body = me.body;
    for (final b in me.hazards?.intactBlocks ?? const <SolidLedge>[]) {
      if (b.material.hitsToBreak == null) continue;
      final r = b.rect(me.floorY);
      if (r.bottom <= body.top || r.top >= body.bottom) continue;
      final gap = goalX > me.position.x ? r.left - body.right : body.left - r.right;
      final ahead = goalX > me.position.x ? r.left < goalX : r.right > goalX;
      if (ahead && gap >= -1 && gap <= 2) me.input.attackPressed = true;
    }
  }

  /// Is there trouble right behind [opponent] for a fan swing to blow them
  /// into: a pit's tacks, the end of the ledge they stand on, or a desk fan's
  /// wind blowing the same way?
  bool _troubleBehind(Fighter me, Fighter opponent, {double reach = fanTroubleDistance}) {
    final away = opponent.position.x > me.position.x ? 1.0 : -1.0;
    final x = opponent.position.x;
    final hazards = opponent.hazards;
    final ledge = opponent.standingLedge;
    if (ledge != null && (away > 0 ? ledge.right - x : x - ledge.left) < reach) return true; // off the ledge
    if (hazards != null && ledge == null && !opponent.isAirborne) {
      for (final pit in opponent.arena.pits) {
        if (hazards.pitsOn && (away > 0 ? pit.left - x : x - pit.right).abs() < reach && (pit.centreX - x) * away > 0) return true;
      }
      for (final w in opponent.arena.sea) {
        final edge = away > 0 ? w.left - x : x - w.right; // how far behind them the water starts
        if (hazards.seaOn && edge >= 0 && edge < reach) return true;
      }
    }
    for (final m in _mines) {
      // A mine the player doesn't own, on their floor or ledge, that a push this far would carry them into.
      if (!m.armed || m.owner == opponent || m.ledge != opponent.standingLedge || (m.x - x) * away <= 0) continue;
      if ((m.x - x).abs() - Mine.triggerHalfWidth(opponent) < reach) return true;
    }
    return hazards != null &&
        hazards.blowingFans.any((fan) =>
            !fan.isVertical && (fan.pushesRight ? 1 : -1) == away && opponent.body.overlaps(fan.zone(opponent.floorY)));
  }

  /// Shove now? Both on the same floor or ledge, the player in front within
  /// [shoveRange], the dash ready, and either the player has been blocking
  /// for [shoveBlockTime] or there's trouble right behind them (then twice as
  /// likely). A small chance each decision ([CpuLevel.shoveChance]), so it never spams it.
  bool _wantsToShove(Fighter me, Fighter opponent, double distance) {
    if (!me.canDash || _holdingFire || me.isAirborne || opponent.isAirborne) return false;
    if (me.standingLedge != opponent.standingLedge || distance > shoveRange) return false;
    if (me.facingRight != opponent.position.x > me.position.x) return false; // (it dashes the way it faces)
    if (opponent.state == FighterState.defeated || opponent.isShoved) return false;
    final trouble = _troubleBehind(me, opponent, reach: Fighter.shoveDistance);
    if (!trouble && _playerBlocking < shoveBlockTime) return false;
    return _random.nextDouble() < level.shoveChance * (trouble ? 2 : 1);
  }

  /// Look at the gasoline on the ground: a new trail is noticed (or not)
  /// once, with [CpuLevel.noticeChance]; its own trails always.
  void _noticeGas(Fighter me, List<GasTrail> trails) {
    _trails = trails;
    _gasNoticed.removeWhere((t, _) => !trails.contains(t));
    for (final t in trails) {
      _gasNoticed.putIfAbsent(t, () => t.owner == me || _random.nextDouble() < level.noticeChance);
    }
  }

  /// Look at the mines on the ground: the player's mine is noticed (or not)
  /// once, with [CpuLevel.noticeChance], when it first comes within
  /// [mineNoticeDistance] of the mine's blast circle. Its own mines it never steps on anyway.
  void _noticeMines(Fighter me, List<Mine> mines) {
    _mines = mines;
    _minesNoticed.removeWhere((m, _) => !mines.contains(m));
    for (final m in mines) {
      if (m.owner == me || _minesNoticed.containsKey(m)) continue;
      if ((m.x - me.position.x).abs() <= Mine.triggerHalfWidth(me) + mineNoticeDistance) {
        _minesNoticed[m] = _random.nextDouble() < level.noticeChance;
      }
    }
  }

  /// What to keep its feet off: each pit's tacks (on the floor; Task 10.11: widened by Fighter.footReach each side, as
  /// a foot on them is a KO) and each of the player's mines it noticed (on the floor or a ledge), as the range the
  /// middle of its body must stay out of, and the ledge they lie on (null: the floor).
  /// What to keep out of: (left, right, on which ledge, can it be jumped).
  /// Pits can be jumped; the player's mines (armed or arming) can't: their
  /// trigger circle is wider than a jump.
  /// Noticed gasoline that lights within [gasWarning] (its own trail: any
  /// time after the pour, so it walks off before it lights) and fire count
  /// too, jumpable if no wider than [gasJumpWidth].
  List<(double, double, Ledge?, bool)> _dangers(Fighter me) => [
        // The sea (or lava) is big and obvious: always noticed. Jumped only if narrow.
        if (me.hazards?.seaOn ?? false)
          for (final w in me.arena.sea) (w.left, w.right, null, w.width <= gasJumpWidth),
        if (me.hazards?.pitsOn ?? false)
          for (final pit in me.arena.pits)
            // (A pit under an updraft that blows all the time is safe: the wind floats you over it.
            // Under a down fan that is blowing, or about to, it can't be jumped: wait for the calm.)
            if (!me.hazards!.steadyUpdraftOver(pit.centreX))
              (pit.left - Fighter.footReach, pit.right + Fighter.footReach, null, !me.hazards!.downDraftOver(pit.centreX, me.floorY)),
        for (final m in _mines)
          if (m.owner != me && (_minesNoticed[m] ?? false))
            (m.x - Mine.triggerHalfWidth(me), m.x + Mine.triggerHalfWidth(me), m.ledge, false),
        for (final t in _trails)
          if (_gasNoticed[t] ?? false)
            for (final (left, right, ledge) in t.dangerZones(t.owner == me ? GasTrail.igniteDelay : gasWarning))
              (left, right, ledge, right - left <= gasJumpWidth),
      ];

  /// Keep out of the arena's pits and away from the player's mines, whatever
  /// the plan says. On its floor or ledge, walking towards one: jump a pit
  /// once close if the goal is past it, otherwise stop (always stop at a
  /// mine); standing inside a mine's circle before it arms: walk out the
  /// nearer way; and never dash into one.
  /// In the air, coming down over one with nothing in between: steer to the
  /// side it can still reach (the way it was going, if it can make it), so
  /// it lands clear. (Public so the simulations' scripted players can use it too.)
  void guardPits(Fighter me, {List<Mine>? mines, List<GasTrail>? trails}) {
    if (mines != null) _noticeMines(me, mines);
    if (trails != null) _noticeGas(me, trails);
    final dangers = _dangers(me);
    if (dangers.isEmpty) return;
    final input = me.input;
    final x = me.position.x;
    if (me.isAirborne || me.inCoyoteTime) { // (just walked off an edge, Fighter.coyoteTime: as good as in the air)
      // Where it will come down (null: the floor): under where it is steering, if it aimed somewhere (a ledge, a ferry).
      final probe = _airGoal ?? x;
      final ground = me.arena.groundBelow(probe, me.position.y, me.floorY, moving: me.movingLedges, wallTops: false);
      final below = me.arena.ledgeUnder(probe, ground, me.floorY, moving: me.movingLedges, wallTops: false);
      for (final (left, right, on, _) in dangers) {
        if (on != below) continue;
        final pit = (left: left, right: right);
        final toRight = pit.right + pitSafety - x, toLeft = x - (pit.left - pitSafety);
        // Pushed out past its edge in this jump: never drift back in over it (a chase pulling it back,
        // it would wobble at the edge and come down inside).
        if (_airPushed > 0 && toRight <= 0 && toRight > -pitSafety && input.left) input.left = false;
        if (_airPushed < 0 && toLeft <= 0 && toLeft > -pitSafety && input.right) input.right = false;
        if (toRight <= 0 || toLeft <= 0) continue; // not over this one
        final up = -me.verticalSpeed, h = max(0.0, me.floorY - (below?.height ?? 0) - me.position.y); // above where it lands
        final reach = Fighter.airSpeed * (up + sqrt(max(0.0, up * up + 2 * Fighter.gravity * h))) / Fighter.gravity;
        final wantRight = input.right != input.left ? input.right : toRight < toLeft;
        // (A side that runs into the world's edge, like lava up to the wall, has nowhere to land: never that way.)
        final rightOpen = pit.right + pitSafety <= me.arena.maxX, leftOpen = pit.left - pitSafety >= me.arena.minX;
        final goRight = !rightOpen
            ? false
            : !leftOpen
                ? true
                : wantRight ? (toRight <= reach || toRight < toLeft) : !(toLeft <= reach || toLeft < toRight);
        input.right = goRight;
        input.left = !goRight;
        _airPushed = goRight ? 1 : -1;
      }
      return;
    }
    _airPushed = 0;
    final on = me.standingLedge;
    if (on == null && me.heightAboveFloor > 0.001) return;
    final dir = input.right == input.left ? 0 : (input.right ? 1 : -1);
    for (final (left, right, surface, jumpable) in dangers) {
      if (surface != on) continue;
      final pit = (left: left, right: right);
      if (x > pit.left && x < pit.right) {
        // Inside a mine's circle (it can't be armed yet, or it would have gone off), or on
        // gasoline about to light: get out. (On a pit's tacks it would already be out.)
        // The nearer way out, unless that side is past the world's edge (then the other way).
        var goRight = pit.right - x < x - pit.left;
        if (goRight && pit.right > me.arena.maxX) goRight = false;
        if (!goRight && pit.left < me.arena.minX) goRight = true;
        input
          ..right = goRight
          ..left = !goRight
          ..jumpPressed = false
          ..dashPressed = false;
        continue;
      }
      if (dir != 0) {
        final edge = dir > 0 ? pit.left - x : x - pit.right; // how far ahead its near edge is
        if (edge >= 0 && edge <= pitJumpDistance) {
          final goal = _goalX;
          final pastIt = goal != null && (dir > 0 ? goal > pit.right : goal < pit.left);
          if (jumpable && pastIt && me.canAct) {
            input.jumpPressed = true; // over it (it keeps steering, see above)
          } else {
            input.left = input.right = false; // nothing to go there for: stop at the edge
          }
        }
      }
      if (input.dashPressed) {
        final dashRight = input.left == input.right ? me.facingRight : input.right;
        final edge = dashRight ? pit.left - x : x - pit.right;
        if (edge >= -me.size.x && edge <= dashGuard) input.dashPressed = false;
      }
    }
    // A desk fan's wind pushing it towards trouble close by on its surface (the sea's edge, a pit): walk against it.
    final wind = me.hazards?.windOn(me.body, me.floorY, airborne: false) ?? 0;
    if (wind != 0 && me.canAct && !input.jumpPressed) {
      for (final (left, right, surface, _) in dangers) {
        final ahead = wind > 0 ? left - x : x - right; // how far downwind its near edge is
        if (surface == on && ahead >= 0 && ahead <= windGuard) {
          input
            ..right = wind < 0
            ..left = wind > 0;
          break;
        }
      }
    }
  }

  /// The ledge [f] stands on or is above (null: the floor).
  static Ledge? _levelOf(Fighter f) {
    // (its route map has no wall tops; the feet hold [Fighter.edgeGrip] past an end, as the fighter's own do)
    final ground = f.arena.groundBelow(f.position.x, f.position.y, f.floorY, moving: f.movingLedges, wallTops: false, grip: Fighter.edgeGrip);
    return f.arena.ledgeUnder(f.position.x, ground, f.floorY, moving: f.movingLedges, wallTops: false, grip: Fighter.edgeGrip);
  }

  /// From where it stands, could its attack reach [other]: a punch across
  /// the height difference, a dart along a clear line, a bomb lobbed level or down?
  static bool _canHitFromHere(Fighter me, Fighter other) {
    if (me.holdsBomb) return canThrowBombAt(me, other);
    if (me.holdsDarts) return canThrowDartAt(me, other);
    return canPunchAcross(me, other);
  }

  /// How long to hold attack so the grenade comes down at the player, give
  /// or take its [CpuLevel.aimError] (a spot picked at random each throw). It
  /// tries every hold, one frame apart, with the same flight as the real
  /// throw (Bomb.preview), and keeps the one landing nearest that spot. Null
  /// if none lands near the player's level ([anyLevel]: any level will do),
  /// or the best one would catch it in its own blast, or would fizzle in the sea.
  double? _aimHold(Fighter me, Fighter opponent, {bool anyLevel = false}) {
    final target = opponent.position.x + (2 * _random.nextDouble() - 1) * level.aimError;
    final feetY = opponent.isAirborne ? opponent.floorY - (_levelOf(opponent)?.height ?? 0) : opponent.position.y;
    double? best;
    var bestMiss = double.infinity;
    for (var hold = 0.0; hold <= Bomb.fullHoldTime + 1e-9; hold += Bomb.flightStep) {
      final aim = Bomb.preview(me, hold, zone: false); // (it aims the middle of the zone)
      if (aim.inSea || Bomb.blastAt(aim.landing, me.body, margin: selfBlastMargin)) continue;
      if (!anyLevel && (aim.landing.dy + BombPickup.size / 2 - feetY).abs() > 40) continue; // comes down on another level
      final miss = (aim.landing.dx - target).abs();
      if (miss < bestMiss) {
        best = hold;
        bestMiss = miss;
      }
    }
    return best != null && (anyLevel || bestMiss <= level.aimError + Bomb.blastRadius) ? best : null;
  }

  /// A grenade's zone from [near] to [far] lies wholly over the sea (or lava): it would just fizzle.
  static bool _zoneInSea(Fighter me, Offset near, Offset far) {
    final sea = me.arena.seaUnder;
    final ground = me.floorY - BombPickup.size / 2 - 0.5; // (down on the floor, not on a ledge over the water)
    return near.dy >= ground && far.dy >= ground && sea(near.dx) != null && sea(far.dx) != null && sea((near.dx + far.dx) / 2) != null;
  }

  /// Where to flee from, for a grenade's zone from [near] to [far]: its middle, so it runs out by the nearer end (or,
  /// outside it, straight away from it).
  static double _zoneMiddle(Fighter me, Offset near, Offset far) {
    final lo = min(near.dx, far.dx), hi = max(near.dx, far.dx), x = me.position.x;
    if (x < lo || x > hi) return x < lo ? lo : hi; // (beside it: away from its nearer end)
    return (lo + hi) / 2;
  }

  /// A grenade only goes to a player on the same height or lower (lobbed up at a ledge it would just fall back).
  static bool canThrowBombAt(Fighter me, Fighter other) =>
      (_levelOf(other)?.height ?? 0) <= (_levelOf(me)?.height ?? 0);

  /// A dart flies level at chest height: only at a player on the same level
  /// (the same ledge, or both on the floor) with no barrier tall enough in the way.
  static bool canThrowDartAt(Fighter me, Fighter other) {
    final mine = _levelOf(me);
    if (mine != _levelOf(other)) return false;
    final dartHeight = (mine?.height ?? 0) + me.size.y * 0.625; // see Dart.thrownBy
    final lo = min(me.position.x, other.position.x), hi = max(me.position.x, other.position.x);
    final y = me.floorY - dartHeight;
    return !me.projectileSolids.any((b) {
      final r = b.rect(me.floorY);
      return b.right > lo && b.left < hi && r.top < y && r.bottom > y; // (walls and floor blocks too)
    });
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
    for (final b in me.arena.barriers) { // (not a tree's trunk: it walks through that)
      if (me.heightAboveFloor >= b.topHeight - 0.5) continue; // (up on a ledge over it: nothing to jump, Task 8.8)
      final gap = goalX > x
          ? (b.left >= x && b.left < goalX ? b.left - (x + half) : null)
          : (b.right <= x && b.right > goalX ? (x - half) - b.right : null);
      if (gap != null && gap <= barrierJumpDistance) {
        if (!_mayJump(me, b, x)) return; // (the same jump from here 3 times already: stuck)
        me.input.jumpPressed = true;
        _airGoal = goalX; // (in the air: on over it to where it was walking, not back towards the target, Task 8.8)
      }
    }
  }

  /// Should it throw its item away now, for a better one close by? Only
  /// when not fighting right now (the player more than [swapFightRange] away
  /// and not attacking), never within [swapEvery] s of the last time, and
  /// only for an item worth more ([itemValue]) within [swapReach] that it
  /// would go for (nearer to it than to the player, unless it fetches everything).
  /// Returns where that item lies, or null.
  double? _swapFor(Fighter me, Fighter opponent, double distance, Map<double, Ledge> ledgeItems) {
    final held = me.heldKind;
    if (held == null || !me.canThrowAway || _sinceSwap < swapEvery) return null;
    if (distance <= swapFightRange || opponent.state == FighterState.attacking) return null;
    final heldValue = itemValue[held] ?? 0;
    double? best;
    var bestGap = double.infinity;
    for (final MapEntry(key: x, value: kind) in _itemKinds.entries) {
      if ((itemValue[kind] ?? 0) <= heldValue) continue;
      final dx = x - me.position.x, dy = (ledgeItems[x]?.height ?? 0) - me.heightAboveFloor;
      final gap = sqrt(dx * dx + dy * dy);
      if (gap > swapReach || gap >= bestGap) continue;
      if (!level.alwaysFetchItems && (x - me.position.x).abs() >= (x - opponent.position.x).abs()) continue;
      best = x;
      bestGap = gap;
    }
    return best;
  }

  /// Could [attacker]'s attack reach [me] at the height it is at? (Its hit
  /// box against my body, give or take a little: when one of them is high in
  /// the air or on a ledge, a punch passes under or over.)
  static bool _canReachMe(Fighter attacker, Fighter me) {
    final box = attacker.attackBox.inflate(20);
    return box.bottom > me.body.top && box.top < me.body.bottom;
  }

  /// In the air on a jump attack: steer towards the player until just in
  /// reach, and press attack once the punch, coming out after its wind-up,
  /// would touch their body (or as it starts to come down, close enough).
  void _stepJumpAttack(Fighter me, Fighter opponent, double distance) {
    final input = me.input;
    final towards = opponent.position.x > me.position.x;
    final reach = attackRangeFor(me);
    input
      ..right = towards && distance > reach - 10
      ..left = !towards && distance > reach - 10;
    if (me.airAttackUsed || me.state != FighterState.jumping) return;
    if (_willPunchLand(me, opponent) || (me.verticalSpeed > 0 && distance <= reach && canPunchAcrossInAir(me, opponent))) {
      input.attackPressed = true;
      _jumpAttack = false;
    }
  }

  /// Would a punch started now, in the air, touch [other]'s body when it comes
  /// out (after the wind-up, with the fall in between)?
  static bool _willPunchLand(Fighter me, Fighter other) {
    const t = Fighter.windupTime;
    final dy = me.verticalSpeed * t + Fighter.gravity * t * t / 2;
    return me.attackBox.shift(Offset(0, dy)).overlaps(other.body);
  }

  /// In the air: is the player's body at a height a punch from here can reach?
  static bool canPunchAcrossInAir(Fighter me, Fighter other) {
    final box = me.attackBox;
    return box.bottom > other.body.top && box.top < other.body.bottom;
  }

  /// Should it jump to punch the player from the air? When keen and they
  /// stand on a ledge just above it (out of a ground punch's reach), or now
  /// and then ([CpuLevel.jumpAttackChance]) when they have been blocking a while on its level.
  bool _wantsToJumpAttack(Fighter me, Fighter opponent, double distance, bool keen) {
    if (_holdingFire || me.isAirborne || opponent.isAirborne || me.holdsItem && !me.holdsStick) return false;
    if (opponent.state == FighterState.defeated || distance > jumpAttackRange) return false;
    final above = (_levelOf(opponent)?.height ?? 0) - (_levelOf(me)?.height ?? 0);
    // (Only a jump that really gets its fist up to them: no higher than [jumpAttackAbove], nor than a jump's peak, Task 8.8.)
    if (keen && above > 0 && above <= min(jumpAttackAbove, LedgeGraph.jumpPeak) && !canPunchAcross(me, opponent)) return true;
    return above.abs() < 1 && _playerBlocking >= shoveBlockTime && _random.nextDouble() < level.jumpAttackChance;
  }

  void _decide(Fighter me, Fighter opponent, PlayerInput input, double distance, double? itemX, Map<double, Ledge> ledgeItems) {
    if (_plan == _Plan.backOff || !me.canAct) return; // finish what it's doing first
    if (_droneInReach(me) && !_holdingFire) {
      input.attackPressed = true; // a drone close in front: punch it (one hit breaks it)
      _plan = _Plan.wait;
      return;
    }
    if (_plan == _Plan.useStation && _stationGoal != null) return; // on its way to a station
    // The player inside a station: go and break it (a broken booth knocks them out): no waiting about.
    if (opponent.inStation != null && !_holdingFire) {
      if (distance <= attackRangeFor(me) && canPunchAcross(me, opponent)) {
        input.attackPressed = true; // (the booth takes it: a strike)
        _plan = _Plan.wait;
      } else {
        _plan = _Plan.approach;
      }
      return;
    }
    // Now and then, at the start of a round: straight for the nearest station it can get to.
    final stations = _stations;
    if (_rushStation == null && stations != null && stations.all.isNotEmpty) _rushStation = _random.nextDouble() < stationRushChance;
    if (_rushStation == true) {
      _rushStation = false;
      final rush = _roundTime <= stationRushWindow ? _stationToRushTo(me) : null;
      if (rush != null) {
        _goForStation(rush);
        return;
      }
    }
    final station = _stationToUse(me, opponent);
    if (station != null && !_holdingFire && _random.nextDouble() < (distance > farAway ? stationChanceFar : stationChance)) {
      _goForStation(station);
      return;
    }
    final swapFor = _swapFor(me, opponent, distance, ledgeItems);
    if (swapFor != null) {
      input.throwAwayPressed = true; // bins it (S / Down)...
      _sinceSwap = 0;
      _swapTarget = swapFor;
      _plan = _Plan.fetchItem; // ...and goes for the better one
      return;
    }
    if (itemX != null && itemX == _swapTarget) {
      _plan = _Plan.fetchItem; // still on its way to the item it swapped for
      return;
    }
    if (level.alwaysFetchItems && itemX != null) {
      _plan = _Plan.fetchItem; // the demo: every item gets picked up and used
      return;
    }
    if (me.holdsBomb) {
      // Throw from a safe distance, with the player in front and not higher up; otherwise get there.
      final inFront = me.facingRight == opponent.position.x > me.position.x;
      final fedUp = _bombHeld >= bombHoldLimit && distance >= throwMinDistance && inFront && !_holdingFire;
      final anyHold = fedUp ? _aimHold(me, opponent, anyLevel: true) : null;
      if (anyHold != null) {
        input.attackPressed = true; // held it long enough: the best safe throw, whatever level it comes down on
        _holdGoal = anyHold;
        _plan = _Plan.wait;
      } else if (!canThrowBombAt(me, opponent)) {
        _plan = _Plan.approach; // climb up to the player's level first (see the approach plan)
      } else if (distance < throwMinDistance) {
        _plan = _Plan.backOff;
        _planLeft = tooCloseBackOffTime;
      } else if (distance > throwMaxDistance) {
        _plan = _Plan.approach;
      } else if (inFront && !_holdingFire) {
        final hold = _aimHold(me, opponent);
        if (hold == null) {
          _plan = _Plan.approach; // no throw lands near them from here (a ledge in the way, say): get closer
        } else {
          input.attackPressed = true; // starts winding up; it lets go at [hold] (see [_think]), then runs from it (see [_flee])
          _holdGoal = hold;
          _plan = _Plan.wait;
        }
      }
      return;
    }
    if (me.holdsDarts) {
      // Throw at any distance (point-blank too), with the player in front, on its level, in clear view and not blocking; otherwise get there.
      final inFront = me.facingRight == opponent.position.x > me.position.x;
      if (!canThrowDartAt(me, opponent)) {
        _plan = _Plan.approach; // get to the player's level, or past the barrier (see the approach plan)
      } else if (distance > dartMaxDistance) {
        _plan = _Plan.approach;
      } else if (inFront && !opponent.isBlocking && !_holdingFire) {
        // Throws one dart, at any distance, point-blank too (if the last throw's cooldown is over). Up close
        // (punching range) only when keen, like a punch: at its aggression, each decision.
        if (distance > attackRangeFor(me) + dartCloseRange || _random.nextDouble() < level.aggression) input.attackPressed = true;
        _plan = _Plan.wait;
      } else if (opponent.isBlocking && !_holdingFire && distance <= attackRangeFor(me) && _random.nextDouble() < level.shoveChance) {
        input.dashPressed = true; // up close against a shield: shove them instead (a dart would only bounce)
        _plan = _Plan.wait;
      }
      return;
    }
    if (me.holdsMine) {
      // Set the next one down in the player's way: when they walk towards it from 150-400 px (or it has held it
      // long enough), then back away; the next one goes down further back, so the 3 end up spaced out between them.
      final comingAtMe = opponent.position.x > me.position.x ? opponent.input.left : opponent.input.right;
      final sameLevel = canPunchAcross(me, opponent);
      if (!sameLevel && _mineHeld < mineHoldLimit) {
        _plan = _Plan.approach;
      } else if (distance < mineMinDistance && _mineHeld < mineHoldLimit) {
        _plan = _Plan.backOff;
        _planLeft = tooCloseBackOffTime;
      } else if (distance > mineMaxDistance && _mineHeld < mineHoldLimit) {
        _plan = _Plan.approach;
      } else if (!me.canSetMineHere && _mineHeld >= mineGiveUpTime && me.canThrowAway) {
        input.throwAwayPressed = true; // it has tried long enough (backed against a wall by its own mine, say): bin the rest
        _sinceSwap = 0;
        _plan = _Plan.wait;
      } else if (!me.canSetMineHere) {
        _plan = _Plan.backOff; // over the sea, or right by one of its own: it can't go down here, move on first
        _planLeft = tooCloseBackOffTime;
      } else if (comingAtMe || _mineHeld >= mineHoldLimit) {
        input.attackPressed = true; // sets it down at its feet...
        _plan = _Plan.backOff; // ...and backs away, out of its own blast
        _planLeft = mineRetreatTime;
      } else {
        _plan = _Plan.wait;
      }
      return;
    }
    if (me.holdsSaw) {
      if (_sawHeld >= sawHoldLimit && me.canThrowAway) {
        input.throwAwayPressed = true; // it can't catch them: bin it rather than chase for ever
        _plan = _Plan.wait;
        return;
      }
      _plan = _Plan.approach; // a chainsaw: walk at them (it runs the saw once they are close, see [think])
      return;
    }
    if (me.isPouring) {
      // Pouring: keep walking away from the player, so they have to come across the trail.
      _plan = _Plan.backOff;
      _planLeft = me.pourLeft;
      return;
    }
    if (me.holdsGasCan) {
      // Pour with the player close on its level (or after holding it long enough), backing away as it pours.
      final sameLevel = canPunchAcross(me, opponent);
      if ((!sameLevel || distance > gasMaxDistance) && _gasHeld < gasHoldLimit) {
        _plan = _Plan.approach;
      } else {
        input.attackPressed = true; // starts pouring (see the pouring plan above)
        _plan = _Plan.backOff;
        _planLeft = GasTrail.pourTime;
      }
      return;
    }
    if (me.holdsJetpack) {
      _plan = _Plan.approach; // travel flies it up if the player is higher...
      final higher = (_levelOf(opponent)?.height ?? 0) > (me.standingLedge?.height ?? 0) + 0.5;
      _burnJet = !higher; // ...otherwise it burns the fuel off (it can't punch until the pack is gone)
      return;
    }
    final keenNow = _random.nextDouble() < level.aggression;
    if (_wantsToJumpAttack(me, opponent, distance, keenNow)) {
      input.jumpPressed = true; // up at them; the punch comes in the air (see [_stepJumpAttack])
      _jumpAttack = true;
      _plan = _Plan.wait;
      return;
    }
    if (_wantsToShove(me, opponent, distance)) {
      input.dashPressed = true; // dashes the way it faces, into the player: a shove
      _plan = _Plan.wait;
      return;
    }
    final keen = _random.nextDouble() < level.aggression ||
        (me.holdsFan && distance <= attackRangeFor(me) && _troubleBehind(me, opponent)); // a fan and a pit behind them: go
    final inReach = distance <= attackRangeFor(me) && canPunchAcross(me, opponent);
    // (Not keen: it waits. But not standing about under a player up on another level, nor stopping half way up a climb
    // to them: it climbs on, Task 8.8.)
    final otherLevel = _levelOf(me) != _levelOf(opponent);
    final climbOn = otherLevel && itemX == null && distance < underReach;
    if (!keen && !climbOn) {
      _plan = _Plan.wait;
    } else if (!inReach && itemX != null) {
      _plan = _Plan.fetchItem; // an item is closer to it than to the player: go and get it
    } else if (!inReach) {
      _plan = _Plan.approach;
      // (A dash to close in only on its own level: on the way up it would carry it off a ledge, Task 8.8.)
      if (distance > dashDistance && _levelOf(me) == _levelOf(opponent) && _random.nextDouble() < dashChance) input.dashPressed = true;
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
