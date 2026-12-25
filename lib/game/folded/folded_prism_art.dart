import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import '../arena.dart';
import '../art_style.dart';
import '../fighter.dart';
import '../fighter_art.dart';
import '../scale.dart';
import 'folded_dance.dart';
import 'folded_items.dart';
import 'folded_ko.dart';
import 'folded_parts.dart';
import 'folded_poses.dart';
import 'folded_skeleton.dart';

// "Folded Light" Prism (Tasks 7.0 and 7.1, docs/art/design-language.md): a
// paper puppet on a skeleton, posed by springs between key poses. Every move
// has its own pose except the knockout (still the old fade). Drawing only: it
// reads the Fighter and never changes it (hitboxes, timings and rules are untouched).

/// Which poses the Test Lab can freeze Prism in, to look at them.
enum FreezePose {
  off('off'),
  guard('guard'),
  coil('coil'),
  strike('strike'),
  block('block'),
  walk('walk'),
  jumpTop('jump top'),
  dash('dash'),
  charge('charge'),
  shoved('shoved'),
  skid('skid'),
  hurt('hurt'),
  grenadeWindup('grenade wind-up'),
  stickWindup('stick wind-up'),
  sawHold('chainsaw hold'),
  jetpack('jetpack'),
  pour('pour');

  const FreezePose(this.label);
  final String label;
}

/// The switches for the new art (the Test Lab changes them).
abstract final class FoldedArt {
  /// true: the fighters are drawn in the folded style; false: the classic shapes. The same switch as the items
  /// and hazards ([ArtStyle.folded]): on everywhere, prod included.
  static bool get useFoldedArt => ArtStyle.folded;
  static set useFoldedArt(bool on) => ArtStyle.folded = on;

  /// The switch's starting value for a build environment: the folded art in every one.
  static bool defaultFor(String env) => ArtStyle.defaultFor(env);

  /// Not [FreezePose.off]: Prism holds this pose whatever it is doing (walk animates on the spot).
  static FreezePose freezePose = FreezePose.off;

  /// The budget an art uses until it is given its own group's ([useParticleBudget]): the match's fighters, How to
  /// Play's demos, the JOIN cards and the spotlight each have their own in the game.
  static final ParticleBudget sharedBudget = ParticleBudget();

  /// Particles alive now in [sharedBudget].
  static int get particlesNow => sharedBudget.now;

  /// Forget every art's particles in [sharedBudget] (the tests, between fighters).
  static void resetParticles() => sharedBudget.clear();
}

/// One group's particle budget (Task 7.2: the fighters drawn together share one): scraps, confetti, dust, smoke,
/// sparks and stars of every art in it stay under FoldedPrismArt.maxParticles together. Each art notes its own count
/// every frame it is updated; an art no longer updated (its screen closed) is forgotten by [clear], which its owner
/// calls when the screen closes or a round starts (an art still running notes itself again on its next frame).
class ParticleBudget {
  final Set<FoldedPrismArt> _busy = {};

  /// Particles alive now, the whole group together.
  int get now => _busy.fold(0, (n, a) => n + a.particleCount);

  /// The arts in it with particles alive (the tests).
  int get arts => _busy.length;

  /// Everyone else's particles (not [art]'s).
  int othersOf(FoldedPrismArt art) => _busy.fold(0, (n, a) => identical(a, art) ? n : n + a.particleCount);

  void _note(FoldedPrismArt art) => art.particleCount > 0 ? _busy.add(art) : _busy.remove(art);

  /// Forget every art's particles (they note themselves again on their next frame, if still running).
  void clear() => _busy.clear();
}

/// Give [art] (a fighter's art: the switch, or the folded art itself) the particle budget [budget].
void useParticleBudget(FighterArt art, ParticleBudget budget) {
  if (art is FoldedSwitchArt) art.folded.budget = budget;
  if (art is FoldedPrismArt) art.budget = budget;
}

/// Prism's art with the live switch: the folded art or the classic one
/// ([FoldedArt.useFoldedArt]). Both keep running, so switching is seamless.
class FoldedSwitchArt extends FighterArt {
  /// Prism: the classic triangles or the folded Prism.
  FoldedSwitchArt()
      : classic = PrismArt(),
        folded = FoldedPrismArt();

  /// Ember: the classic rounded Ember or the folded Ember.
  FoldedSwitchArt.ember()
      : classic = EmberArt(),
        folded = FoldedPrismArt.ember();

  /// Moss (Task 10.1): the classic triangles in its green, or the folded Moss.
  FoldedSwitchArt.moss()
      : classic = PrismArt(),
        folded = FoldedPrismArt.moss();

  /// Violet (Task 10.1): the classic rounded body in its purple, or the folded Violet.
  FoldedSwitchArt.violet()
      : classic = EmberArt(),
        folded = FoldedPrismArt.violet();

  final FighterArt classic;
  final FoldedPrismArt folded;

  FighterArt get _shown => FoldedArt.useFoldedArt ? folded : classic;

  @override
  void update(double dt, Fighter f) {
    classic.update(dt, f);
    folded.update(dt, f);
  }

  @override
  void render(Canvas canvas, Fighter f) => _shown.render(canvas, f);

  @override
  void crumpleStick() {
    classic.crumpleStick();
    folded.crumpleStick();
  }

  @override
  void impact({bool landed = false, Offset? at}) => folded.impact(landed: landed, at: at);

  /// Test Lab: play [effect] on this fighter in place, and rebuild it 2 s later (drawing only).
  void previewKo(KoEffect effect) => folded.previewKo(effect);

  @override
  void blocked() => folded.blocked();

  @override
  void shoveLanded() => folded.shoveLanded();

  @override
  set roundOver(bool v) {
    super.roundOver = v;
    folded.roundOver = v;
  }

  @override
  void drawBody(Canvas canvas, ArtColors colors, double drift) => classic.drawBody(canvas, colors, drift);

  @override
  void drawFist(Canvas canvas, Offset tip, ArtColors colors, double drift) => classic.drawFist(canvas, tip, colors, drift);
}

/// One part placed for this frame: where its local space sits.
class _Placed {
  late FoldedPart part;
  double x = 0, y = 0, angle = 0, stretch = 1; // angle in degrees (canvas turn), stretch along the bone
  bool frontArm = false;
  bool lower = false; // a leg or the belt: the lower half when a saw cuts the fighter in two
}

class _Smear {
  _Smear(this.fist, this.shoulder);
  final Offset fist, shoulder;
  double age = 0;
}

class _Star {
  _Star(this.at);
  final Offset at; // figure space, the floor at 0 (before the figure scale)
  double age = 0;
}

class _Ghost {
  _Ghost(this.x, this.outline);
  final double x; // world x when it was left behind
  final Path outline; // the figure's outline then (figure space, lifted)
  double age = 0;
}

/// A puff of paper dust: a pale hexagon that drifts, grows and fades (`puff` in the reference). World pixels.
class _Dust {
  double x = 0, y = 0, vx = 0, vy = 0, r = 0, age = 0, life = 0, opacity = 1;
  Color color = const Color(0xFFEDE7DA);
}

enum _ThrowKind { grenade, dart, mine }

/// Prism in the folded style.
class FoldedPrismArt extends FighterArt {
  FoldedPrismArt({FoldedPalette palette = FoldedPalette.prism, bool ember = false, HeadStyle? head})
      : body = FoldedBody.of(palette, ember: ember, style: head),
        breathOffset = switch (head ?? (ember ? HeadStyle.crest : HeadStyle.band)) {
          HeadStyle.band => 0,
          HeadStyle.crest => 2 * breathLoop / (2 * pi),
          HeadStyle.leaves => 1 * breathLoop / (2 * pi), // (each on its own beat)
          HeadStyle.hood => 3 * breathLoop / (2 * pi),
        } {
    for (var i = 0; i < _placed.length; i++) {
      _placed[i] = _Placed();
    }
  }

  /// Ember (Task 7.2): the same skeleton, parts, poses and motion as Prism; only the look differs.
  FoldedPrismArt.ember() : this(palette: FoldedPalette.ember, ember: true);

  /// Moss and Violet (Task 10.1): the same build, gi, belt, skirt and motion; their own colours and heads.
  FoldedPrismArt.moss() : this(palette: FoldedPalette.moss, head: HeadStyle.leaves);
  FoldedPrismArt.violet() : this(palette: FoldedPalette.violet, head: HeadStyle.hood);

  final FoldedBody body;

  /// Ember breathes on a different beat to Prism (the reference's +2 radians).
  final double breathOffset;
  final PoseSpring spring = PoseSpring(guardPose);
  final FlapSpring flap = FlapSpring();
  final WalkCycle walk = WalkCycle();

  static const double smearLife = 0.09; // seconds the pale punch smear lasts
  static const double starLife = 0.14; // the impact star
  static const double starAhead = 8; // drawn this far in front of the fist
  static const double ghostAlpha = 0.3; // dash afterimages: flat white folded silhouettes

  /// The whole figure is drawn this much bigger, around the feet, so it stands
  /// [Fighter.bodyHeight] tall like its hitbox and the classic figure (the
  /// skeleton alone is [skeletonHeight] units from the floor to the top of the head).
  static const double skeletonHeight = 152.5;
  static const double figureScale = 160 / skeletonHeight;

  static const double shieldFadeTime = 0.08; // seconds for the block shield to fold out (and away)
  static const double shieldOpacity = 0.4; // the shield's paper, as the guide asks
  static const double shieldFlashTime = 0.18; // it lights up this long when it stops a hit
  static const double shieldGap = 4; // between the front forearm and the shield's back edge (figure units)

  static const double skidTime = 0.2; // the skid pose after a dash (from act())
  static const double throwHoldTime = 0.2; // a dart flick and a mine crouch are held this long in the drawing (the game's throw is 0.1 s)
  static const double punchMaxStretch = 1.3; // the punch arm (ground and air) stretches at most this much...
  static const double stickMaxStretch = 2; // ...the stick arm this much...
  static const double maxLunge = 20; // ...and the body lunges forward up to this far (skeleton units) to cover the rest
  static const double lungeReturn = 14; // how fast the lunge springs back after the hit (per second, of what is left)
  static const double shoveDustEvery = 0.02; // a dust puff at the heels this often while being shoved
  static const int maxParticles = 120; // scraps, confetti, dust, smoke, sparks and stars, both fighters together

  // Knockouts (Task 7.2).
  static const double koHitStop = 0.06; // the drawing freezes this long at the knockout
  static const double rebuildTime = 0.35; // scraps fly back into the fighter
  static const double rebuildDrop = 0.2; // scraps still in the air when the round starts drop straight down first
  static const double koLandBy = 4; // every scrap has landed by then
  static const double cutTopple = 500; // a cut half topples over faster and faster (degrees per second, per second)
  static const double previewTime = 2; // Test Lab preview: rebuilt after this long
  static const int confettiCount = 16;
  static const Color _smokeColor = Color(0xFFD9D0BE); // grey-cream
  static const Color _sparkColor = Color(0xFFFF9A3C);
  static const Color _ashColor = Color(0xFF2A211C);
  static const double dustLife = 0.45; // (+ up to 0.2 more each)

  final Random _random = Random(7); // (the dust's scatter; a fixed start, so the tests repeat)
  double? _lastX;
  final List<_Smear> _smears = [];
  final List<_Star> _stars = [];
  final List<_Ghost> _ghosts = [];
  final List<_Dust> _dust = [];
  double _sinceGhost = FighterArt.afterimageEvery;
  double _shieldShown = 0; // 0 to 1: how far the shield has folded out
  double _shieldFlashLeft = 0;

  // The knockout (Task 7.2).
  KoEffect? _koEffect;
  KoEffect? _pendingPreview;
  bool _koPreview = false;
  double _koT = 0;
  double? _rebuildT; // the rebuild's clock (null: not rebuilding)
  bool _rebuildDropping = false;
  double _freezeLeft = 0; // the hit-stop: the drawing waits this long
  bool _freezeFresh = false; // the hit-stop starts this frame: pose once more first (the strike), then hold
  Offset _koFeet = Offset.zero; // where the feet were at the knockout (world)
  final List<Scrap> _scraps = [];
  final List<KoBit> _confetti = [], _bubbles = [];
  final List<Offset> _groupMiddle = [Offset.zero, Offset.zero], _groupAt = [Offset.zero, Offset.zero], _groupV = [Offset.zero, Offset.zero];
  final List<double> _groupTurn = [0, 0], _groupSpin = [0, 0];
  final List<double> _groupLow = [0, 0]; // each half's lowest point last frame (the ground is looked for below it)
  final List<bool> _groupLanded = [false, false];
  final Float64List _koMatrix = Float64List(16);
  final Path _koPath = Path();
  final Paint _scrapShadow = Paint()..color = const Color(0x59000000);
  final Paint _scrapShadowLayer = Paint()..imageFilter = ImageFilter.blur(sigmaX: 3, sigmaY: 3);
  final Paint _burnPaint = Paint(), _bitPaint = Paint(), _layer = Paint();
  final Paint _bubblePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  static const ColorFilter _soggyFilter = ColorFilter.matrix([0.72, 0, 0, 0, 0, 0, 0.72, 0, 0, 0, 0, 0, 0.78, 0, 0, 0, 0, 0, 1, 0]);

  // What the fighter was doing last frame (to see moves start and end).
  FighterState? _prevState;
  bool _prevAirborne = false;
  int _prevDarts = 0, _prevMines = 0;
  double _skidLeft = 0, _landLagLeft = 0, _sinceShoveDust = 0;
  double _throwAge = double.infinity; // seconds since the last dart or mine throw started
  // The held item (Task 7.1b): which, how it is held, and how far it is turned from the forearm (degrees).
  HeldItem _held = HeldItem.none;
  Grip? _grip;
  double _itemTurn = 0;
  final Paint _pip = Paint(), _drip = Paint();
  double _liftCarry = 0; // running: keeps the body level while both feet are off the floor (see [_lift])
  double _lunge = 0; // the strike's lunge: the whole body shifted forward (skeleton units), the back foot kept planted
  double _strikeFront = 0; // while a hit is out: the attack box front (skeleton x); 0 otherwise
  bool _charged = false; // this dash has shoved someone: the shoulder charge
  bool _dizzy = false; // stunned by a blocked punch: the little stars circle the head
  _ThrowKind _throwKind = _ThrowKind.grenade;
  double _airLean = 0; // the lean from steering in the air (degrees, forward positive)
  // The winner's dance (see folded_dance.dart): this frame's moment of it, and its lift, sway and turn of the whole figure.
  final DanceFrame _dance = DanceFrame();
  double _danceRise = 0, _danceSway = 0, _danceTurn = 0;
  bool _danceRising = false, _danceStepping = false;

  // Made once and reused every frame (no Paints, shaders or matrices made per frame).
  final List<_Placed?> _placed = List<_Placed?>.filled(32, null);
  int _count = 0;
  final Path _outline = Path(), _armOutline = Path(), _effects = Path(), _creases = Path();
  final Float64List _matrix = Float64List(16);
  final FoldedPose _target = FoldedPose.copy(guardPose); // this frame's target, when it's built from parts
  final Paint _flash = Paint()..color = const Color(0xFFFFFFFF);
  final Paint _shadow = Paint()
    ..color = const Color(0x59000000) // 35% black
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  final Paint _armShadow = Paint()
    ..color = const Color(0x4D000000) // 30% black
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
  final Paint _ghost = Paint();
  final Paint _smear = Paint();
  final Paint _star = Paint();
  final Paint _fade = Paint();
  final Paint _shieldLayer = Paint();
  final Paint _fuelBack = Paint()..color = const Color(0xFF3A3328).withValues(alpha: 0.6);
  final Paint _fuelFill = Paint()..color = fuelGreen;
  final Paint _dustPaint = Paint();
  final Paint _speedLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  static const Color _dustColor = Color(0xFFEDE7DA); // pale paper
  static const Color _footDust = Color(0xFFF3E7C9); // cream (footfalls)
  static const Color _dizzyColor = Color(0xFFFFF1B8); // the little stars round a stunned head

  // (The classic per-character hooks: this art draws everything itself in [render].)
  @override
  void drawBody(Canvas canvas, ArtColors colors, double drift) {}
  @override
  void drawFist(Canvas canvas, Offset tip, ArtColors colors, double drift) {}

  /// The pose being drawn now (after the springs).
  FoldedPose get pose => spring.current;

  @override
  void blocked() => _shieldFlashLeft = shieldFlashTime;

  /// How far the shield is folded out (0 to 1), and how lit up it is by a blocked hit (0 to 1).
  double get shieldShown => _shieldShown;
  double get shieldFlash => _shieldFlashLeft / shieldFlashTime;

  /// How far the figure is moved down so it stands on the floor (see FoldedJoints.groundLift), level while running.
  double _lift(FoldedJoints j) => j.groundLift + _liftCarry;

  /// The bounds of the figure's outline drawn last (feet space, before [figureScale]; for the tests).
  Rect get outlineBounds => _outline.getBounds();

  /// How far the body lunges forward at a strike now (skeleton units).
  double get lunge => _lunge;

  /// The dance's lift, sway and turn of the whole figure this frame (all 0 when not dancing; for the tests).
  (double rise, double sway, double turn) get danceShift => (_danceRise, _danceSway, _danceTurn);

  /// Dust puffs and impact stars alive now (never more than [maxParticles]).
  int get particleCount => _dust.length + _stars.length + _scraps.length + _confetti.length + _bubbles.length;

  /// The knockout effect playing now (null: none).
  KoEffect? get koEffect => _koEffect;

  /// The scraps of the knockout now (world pixels).
  List<Scrap> get scraps => List.unmodifiable(_scraps);

  /// The body part [s] came from (the tests).
  FoldedPart partOf(Scrap s) => _placed[s.part]!.part;

  /// Rebuilding after a knockout (the scraps flying back).
  bool get rebuilding => _rebuildT != null;

  /// Test Lab: play [effect] in place (the fighter isn't knocked out), and rebuild it after [previewTime].
  void previewKo(KoEffect effect) => _pendingPreview = effect;

  int get _othersParticles => budget.othersOf(this);

  /// The group this art's particles count against (see [ParticleBudget]).
  ParticleBudget budget = FoldedArt.sharedBudget;
  bool get _full => particleCount + _othersParticles >= maxParticles;

  @override
  void impact({bool landed = false, Offset? at}) {
    if (landed) {
      _freezeLeft = max(_freezeLeft, koHitStop); // the knockout's hit-stop (the winner's drawing too)...
      _freezeFresh = true; // ...after this frame's pose (see [update])
    }
    if (at != null) return _addStar(at / figureScale); // right where it touched (the stick meeting them)
    final p = spring.current, j = FoldedJoints(p), tip = j.fistTip(p);
    // Just past the fist; if the fist falls short of the attack box front, the star is at the box front.
    _addStar(Offset(max(tip.dx + _lunge + starAhead, _strikeFront), tip.dy + _lift(j)));
  }

  @override
  void shoveLanded() {
    _charged = true;
    // A small white star where the shoulder meets them: the body's front, at chest height.
    final front = Fighter.bodyWidth / 2 / fighterScale;
    _addStar(Offset((front + 4) / figureScale, -100 / figureScale));
  }

  // --- The chainsaw's handle (feet space): both fists hold it, and it never moves (its blade is the hit zone) ---

  /// The saw drawing's own (0, 0), in feet space: where FighterArt draws the held saw (see drawHeldSawAtRest).
  static Offset get _sawOrigin {
    final front = Fighter.bodyWidth / 2 / fighterScale, fistY = -Fighter.bodyHeight * 0.625 / fighterScale;
    return Offset(front + FighterArt.restReach + FighterArt.sawOffset.dx - sawCentre.dx, fistY + FighterArt.sawOffset.dy - sawCentre.dy);
  }

  /// Where the front and back fists grip the loop handle on top of the saw, in the saw drawing's own units...
  static const Offset _gripFrontLocal = Offset(-13, -16), _gripBackLocal = Offset(-22, -16);

  /// ...the middle of the handle (the saw turns about it)...
  static const Offset _sawPivotLocal = Offset(-17.5, -16);

  /// ...and the blade's far tip.
  static const Offset _sawTipLocal = Offset(sawBladeEnd, 0);

  /// Where the fists grip the handle while the saw runs, level, exactly where it cuts (feet space).
  static Offset get sawGripFront => _sawOrigin + _gripFrontLocal;
  static Offset get sawGripBack => _sawOrigin + _gripBackLocal;

  /// Carried (not running): the handle's middle at the upper chest (feet space, standing in guard), the saw
  /// angled up so its tip is higher than the head, like carrying a real chainsaw.
  static const Offset sawCarryPivot = Offset(24, -124);
  static const double sawCarryAngle = -52; // degrees, as canvas.rotate (negative: tip up)
  static const double sawRaiseTime = 0.2; // seconds to swing back up when it stops
  static const double sawCarryBob = 0.4; // how much of the body's up and down it follows (held in the arms)

  /// 0: carried (angled up), 1: level where it cuts. It swings down over the start-up (Fighter.sawStartup).
  double _sawLevel = 0;
  Offset _sawPivot = Offset.zero; // where the handle's middle is now (feet space)
  double _sawAngle = 0; // and how the saw is turned about it (degrees)

  /// How far down the saw has swung (0: carried, 1: level where it cuts).
  double get sawLevel => _sawLevel;

  /// A point of the held saw's drawing (its own units), where it is drawn now (feet space).
  Offset sawPoint(Offset local) => _sawPivot + turned(local - _sawPivotLocal, _sawAngle);

  /// The two grips and the blade's tip, where they are drawn now (feet space).
  Offset get sawGripFrontNow => sawPoint(_gripFrontLocal);
  Offset get sawGripBackNow => sawPoint(_gripBackLocal);
  Offset get sawTipNow => sawPoint(_sawTipLocal);

  // --- Each frame: pick the pose to aim for, and spring towards it ---

  @override
  void update(double dt, Fighter f) {
    super.update(dt, f); // the shared clock, landing squash, knockout fade and stick crumple
    // Task 8.4: while the stick is out it is drawn exactly where it hits (Fighter.stickBox), level, from its first frame.
    // (Through a knockout's hit-stop too: the round is over by then, but the stick stays where it hit.)
    final out = _held == HeldItem.stick && f.isStickSwing && f.attackPhase == AttackPhase.active &&
        (!_settling(f) || _freezeLeft > 0) && FoldedArt.freezePose == FreezePose.off;
    if (out && (_freezeLeft <= 0 || _freezeFresh)) _stickOutFor = _stickOut ? _stickOutFor + dt : 0;
    _stickOut = out;
    // The frame a hit lands still poses (the arm snaps to the strike), then the drawing holds still: the hit-stop shows
    // the blow, not the wind-up before it (Task 8.4: a knockout looked like a miss).
    if (_freezeLeft > 0 && _freezeFresh) {
      _freezeFresh = false;
    } else if (_freezeLeft > 0) {
      _freezeLeft = max(0, _freezeLeft - dt); // the hit-stop: the drawing holds still
      return;
    }
    // Knockouts: the effect starts as the fighter goes down; the rebuild as it is back up (the next round).
    if (_pendingPreview != null) {
      _startKo(f, _pendingPreview!, preview: true);
      _pendingPreview = null;
    } else if (_prevState != null && _prevState != FighterState.defeated && f.state == FighterState.defeated) {
      _startKo(f, koEffectFor(f.koCause));
    } else if (_koEffect != null && _rebuildT == null && (_koPreview ? _koT >= previewTime : f.state != FighterState.defeated)) {
      _startRebuild(f);
    }

    final x = f.position.x;
    var moved = _lastX == null ? 0.0 : x - _lastX!;
    final newRound = moved.abs() > 150; // put back at the start of a round: not a step
    if (newRound) moved = 0;
    _lastX = x;
    final forward = moved / fighterScale * (f.facingRight ? 1 : -1);
    final inAir = f.isAirborne;

    _watchMoves(dt, f, inAir, forward, newRound);

    _danceRise = _danceSway = _danceTurn = 0;
    _danceRising = _danceStepping = false;
    final front = f.size.x / 2 / fighterScale;
    double? reach; // the punch's stretch is set so the fist reaches here (feet space)
    final freeze = FoldedArt.freezePose;
    final settling = _settling(f);
    final (FoldedPose to, Springiness s) = freeze != FreezePose.off
        ? _frozen(freeze, dt, f)
        : _koEffect == KoEffect.soggy && _rebuildT == null
            ? (f.floats && f.floatT >= Fighter.floatSinkTime ? floatPose : soggyPose, hurtSpring) // soaked: the head and arms hang (in the sea: floating, limbs spread)
            : settling
            ? _settlePose(f, inAir)
            : _poseFor(f, forward, inAir);
    if (freeze == FreezePose.strike) reach = front + Fighter.attackReach / fighterScale;
    double? boxFront; // (feet space) the attack box front, when the fist itself doesn't go all the way
    if (freeze == FreezePose.off && !settling && f.state == FighterState.attacking && f.attackPhase == AttackPhase.active) {
      if (f.isStickSwing) {
        // The stick is level along the forearm at the hit, gripped at its lower third: the fist goes to where the
        // stick's far end lands on the attack box front (the arm moves to the stick's reach, never the other way).
        boxFront = front + Fighter.stickReach / fighterScale;
        reach = boxFront - stickBeyondGrip + figureScale * fistTipLength / 2;
      } else if (f.isFanSwing) {
        reach = front + Fighter.attackReach / fighterScale; // (the open fan is drawn by itself, out to its box)
      } else {
        reach = front + fullReach(f);
      }
    }
    if (reach != null) reach /= figureScale; // the skeleton is drawn bigger, so it reaches less far in its own units
    spring.aim(to, s.$1, s.$2);
    spring.step(dt);
    if (reach != null) {
      // The hit is out (only about 5 frames): the lean and the arm snap straight and level to the strike (the smear
      // covers the jump), stretches a little (at most [punchMaxStretch], [stickMaxStretch] for the stick), and the body lunges
      // forward to cover the rest, so the fist (or the stick's end) is at the attack box front: the true reach.
      final stick = f.isStickSwing || freeze == FreezePose.stickWindup;
      spring
        ..force(FoldedPose.iLean, to.lean) // (the shoulder pushed forward at once)
        ..force(FoldedPose.iUaF, to.uaF)
        ..force(FoldedPose.iFaF, to.faF)
        ..force(FoldedPose.iExt, extToReach(spring.current, reach, maxStretch: stick ? stickMaxStretch : punchMaxStretch));
      final p = spring.current;
      _lunge = (reach - FoldedJoints(p).fistTip(p).dx).clamp(0.0, maxLunge);
      _strikeFront = boxFront != null ? boxFront / figureScale : reach;
    } else {
      _lunge *= max(0.0, 1 - (settling ? 2 * lungeReturn : lungeReturn) * dt); // (quicker once the round is over)
      if (_lunge < 0.05) _lunge = 0;
      if (f.state != FighterState.attacking || settling) _strikeFront = 0;
    }
    if (_lunge > 0 && !inAir) _plantFeet();
    // A run has moments with both feet off the floor: the body stays level then, rather than dropping until the
    // lower foot touches (that would bob it up and down a lot). It eases back once the run stops.
    final running = (freeze == FreezePose.walk || (freeze == FreezePose.off && !settling && f.state == FighterState.walking && !inAir)) && walk.run != null;
    final drop = FoldedJoints(spring.current).groundLift;
    _liftCarry = running ? -max(0.0, drop) : _liftCarry * max(0.0, 1 - 20 * dt);
    final sawHold = freeze == FreezePose.sawHold || (freeze == FreezePose.off && f.holdsSaw && f.state != FighterState.defeated);
    if (sawHold) _gripSaw(dt, f, freeze == FreezePose.sawHold);
    _holdItem(dt, f, settling);
    flap.step(dt,
        leanSpeed: spring.leanSpeed,
        walking: freeze == FreezePose.walk || (freeze == FreezePose.off && f.state == FighterState.walking) || _danceStepping,
        rising: (f.isAirborne && f.verticalSpeed < 0) || _danceRising);

    // The pale smear from the shoulder to the fist while a punch strikes.
    for (final m in _smears) {
      m.age += dt;
    }
    _smears.removeWhere((m) => m.age >= smearLife);
    if (reach != null) {
      final p = spring.current, j = FoldedJoints(p), lift = Offset(0, _lift(j));
      final tip = j.fistTip(p);
      // (It reaches the attack box front even if the fist falls short.)
      _smears.add(_Smear(Offset(max(tip.dx + _lunge, reach), tip.dy) + lift, j.shoulderF + Offset(_lunge, 0) + lift));
    }
    for (final st in _stars) {
      st.age += dt;
    }
    _stars.removeWhere((st) => st.age >= starLife);
    for (final d in _dust) {
      d.age += dt;
      d.x += d.vx * dt;
      d.y += d.vy * dt;
      final drag = max(0.0, 1 - 4 * dt); // they slow down as they drift
      d.vx *= drag;
      d.vy *= drag;
    }
    _dust.removeWhere((d) => d.age >= d.life);

    // The block shield folds out while blocking (or frozen in the block pose), and lights up when it stops a hit.
    final shielding = freeze == FreezePose.block || (freeze == FreezePose.off && !settling && f.isBlocking);
    _shieldShown = (_shieldShown + (shielding ? dt : -dt) / shieldFadeTime).clamp(0.0, 1.0);
    if (_shieldFlashLeft > 0) _shieldFlashLeft = max(0, _shieldFlashLeft - dt);

    // Dash afterimages (the classic timings): a flat white folded silhouette every few frames.
    for (final g in _ghosts) {
      g.age += dt;
    }
    _ghosts.removeWhere((g) => g.age >= FighterArt.afterimageLife);
    if ((f.state == FighterState.dashing && !settling) || freeze == FreezePose.dash) {
      _sinceGhost += dt;
      if (_sinceGhost >= FighterArt.afterimageEvery) {
        _sinceGhost = 0;
        _ghosts.add(_Ghost(x, Path.from(_outline)..shift(Offset(0, _lift(FoldedJoints(spring.current))))));
        if (_ghosts.length > FighterArt.afterimageCount) _ghosts.removeAt(0);
      }
    } else {
      _sinceGhost = FighterArt.afterimageEvery;
    }
    _updateKo(dt, f);
    budget._note(this);
  }

  /// The round is over and this fighter is still up: the match no longer steps it, so its state is stuck where
  /// the round ended (a punch held out, a block, a dash). The drawing eases back to the guard instead.
  bool _settling(Fighter f) => roundOver && f.state != FighterState.defeated;

  /// Back to the breathing guard (or the jump's pose while still falling), on a firm spring: settled in about 0.2 s.
  (FoldedPose, Springiness) _settlePose(Fighter f, bool inAir) {
    _dizzy = false;
    final move = f.dance;
    if (move != null && !inAir) {
      // The round's winner dances (the held item stays in its hand, carried; the free hand dances).
      danceAt(move, f.danceT, _dance);
      _danceRise = _dance.rise;
      _danceSway = _dance.sway;
      _danceTurn = _dance.turn;
      _danceRising = _dance.rising;
      _danceStepping = _dance.stepping;
      final carried = _withCarry(_dance.pose, f);
      final g = gripFor(heldItemOf(f), f);
      if (g != null && g.front && !identical(carried, _dance.pose)) {
        // The front hand holds the item: the free back hand does the front hand's move (the fist pumps, the pose).
        carried.v[FoldedPose.iUaB] = _dance.pose.uaF;
        carried.v[FoldedPose.iFaB] = _dance.pose.faF;
      }
      return (carried, danceSpring);
    }
    if (!inAir) return (idlePose(clock + breathOffset), settleSpring);
    final v = (f.verticalSpeed / Fighter.jumpSpeed).clamp(-1.0, 1.0);
    lerpPose(_target, jumpPose, v < 0 ? jumpRisePose : jumpFallPose, v.abs());
    return (_target, settleSpring);
  }

  /// Moves starting and ending (dust, the skid after a dash, which thing was thrown, the landing lag).
  void _watchMoves(double dt, Fighter f, bool inAir, double forward, bool newRound) {
    final state = f.state, prev = _prevState;
    if (_skidLeft > 0) _skidLeft -= dt;
    _throwAge += dt;
    if (_landLagLeft > 0) _landLagLeft -= dt;
    if (newRound || prev == null) {
      _skidLeft = _landLagLeft = _lunge = _strikeFront = 0;
      _throwAge = double.infinity;
      _charged = _dizzy = false;
    } else {
      // Jumping off and landing: dust.
      if (inAir && !_prevAirborne && f.verticalSpeed < 0) _puff(f, 0, 5, 0);
      if (!inAir && _prevAirborne) {
        _puff(f, 0, 7, 0);
        // Landed while an air attack was winding up or recovering: the short landing lag (a crouch).
        if (prev == FighterState.attacking && state == FighterState.stunned) _landLagLeft = Fighter.landingLag;
      }
      // A dash: dust where it starts; when it ends (not by a shove), the skid, with dust in front.
      if (state == FighterState.dashing && prev != FighterState.dashing) {
        _charged = false;
        _puff(f, -6, 4, -1);
      }
      if (prev == FighterState.dashing && state != FighterState.dashing && !f.isShoved) {
        _skidLeft = skidTime;
        if (!inAir) _puff(f, 10, 5, 1);
      }
      // Stunned: by a blocked punch (dizzy, unless it's a shove, a fan or the landing lag).
      if (state == FighterState.stunned && prev != FighterState.stunned) {
        _dizzy = !f.isShoved && f.sinceBlown > Fighter.fanPushTime && _landLagLeft <= 0;
      }
      if (state != FighterState.stunned) _dizzy = false;
      // A throw: which thing went (a dart and a mine both take dartThrowTime).
      if (state == FighterState.throwing && prev != FighterState.throwing) {
        _throwKind = f.minesLeft < _prevMines
            ? _ThrowKind.mine
            : f.dartsLeft < _prevDarts
                ? _ThrowKind.dart
                : f.throwDuration == Fighter.throwTime
                    ? _ThrowKind.grenade
                    : _ThrowKind.dart;
        _throwAge = 0;
      }
    }
    // Being shoved: dust at the heels as they slide.
    if (f.isShoved && f.sinceShoved < Fighter.shoveTime && !inAir) {
      _sinceShoveDust += dt;
      if (_sinceShoveDust >= shoveDustEvery) {
        _sinceShoveDust = 0;
        _puff(f, -10, 1, -1);
      }
    } else {
      _sinceShoveDust = shoveDustEvery;
    }
    // Steering in the air leans the body a little (towards where it's going).
    final speed = dt > 0 ? forward * fighterScale / dt / Fighter.airSpeed : 0.0;
    final want = inAir ? speed.clamp(-1.0, 1.0) * 8 : 0.0;
    _airLean += (want - _airLean) * min(1.0, dt * 10);

    _prevState = state;
    _prevAirborne = inAir;
    _prevDarts = f.dartsLeft;
    _prevMines = f.minesLeft;
  }

  FoldedPose _walkOnTheSpot(double dt) {
    walk.style = WalkStyle.run;
    walk.advance(Fighter.walkSpeed / fighterScale * dt);
    return walk.pose;
  }

  static final FoldedPose _sawHoldPose = FoldedPose.copy(guardPose);

  (FoldedPose, Springiness) _frozen(FreezePose freeze, double dt, Fighter f) => switch (freeze) {
        FreezePose.guard => (_withCarry(guardPose, f), idleSpring),
        FreezePose.coil => (coilPose, coilSpring),
        FreezePose.strike => (strikePose, strikeSpring),
        FreezePose.block => (blockPose, blockSpring),
        FreezePose.walk => (_withCarry(_walkOnTheSpot(dt), f), runSpring),
        FreezePose.jumpTop => (jumpPose, jumpSpring),
        FreezePose.dash => (dashPose, dashSpring),
        FreezePose.charge => (chargePose, dashSpring),
        FreezePose.shoved => (shovedPose, shovedSpring),
        FreezePose.skid => (skidPose, skidSpring),
        FreezePose.hurt => (hurtPose, dizzySpring),
        FreezePose.grenadeWindup => (grenadeWindupPose, coilSpring),
        FreezePose.stickWindup => (stickWindupPose, coilSpring),
        FreezePose.sawHold => (_sawHoldPose, idleSpring),
        FreezePose.jetpack => (jetpackPose(clock), jumpSpring),
        FreezePose.pour => (_withPour(guardPose), idleSpring),
        FreezePose.off => (guardPose, idleSpring),
      };

  /// The pose to aim for (and its spring) for what the fighter is doing now.
  (FoldedPose, Springiness) _poseFor(Fighter f, double forward, bool inAir) {
    if (f.state == FighterState.defeated) return (hurtPose, hurtSpring); // (the knockout: the next task makes it shred)
    switch (f.state) {
      case FighterState.attacking:
        final stick = f.isStickSwing;
        final (FoldedPose p, Springiness s) = switch (f.attackPhase) {
          AttackPhase.windup => stick ? (stickWindupPose, coilSpring) : (coilPose, coilSpring),
          AttackPhase.active => (strikePose, strikeSpring),
          _ => stick ? (stickFollowPose, recoverSpring) : (guardPose, recoverSpring),
        };
        return inAir ? (_tucked(p), s) : (p, s);
      case FighterState.blocking:
        return inAir ? (_tucked(blockPose), blockSpring) : (blockPose, blockSpring);
      case FighterState.dashing:
        return _charged ? (chargePose, dashSpring) : (dashPose, dashSpring);
      case FighterState.stunned:
        if (f.isShoved) return f.sinceShoved < Fighter.shoveTime ? (shovedPose, shovedSpring) : (skidPose, recoverSkidSpring);
        if (f.sinceBlown < Fighter.fanPushTime) return (shovedPose, shovedSpring); // blown back by a fan: the same whip back
        if (_landLagLeft > 0) return (crouchPose, coilSpring);
        // Dizzy after a blocked punch: the hurt pose with a small wobble.
        final w = sin(clock * 2 * pi * 3);
        _target.setFrom(hurtPose);
        _target.v[FoldedPose.iLean] += 5 * w;
        _target.v[FoldedPose.iHead] -= 6 * w;
        return (inAir ? _tucked(_target) : _target, dizzySpring);
      case FighterState.throwing:
        if (_throwKind != _ThrowKind.grenade) return _heldThrow(inAir);
        final p = f.throwDuration > 0 ? 1 - f.stateTimeLeft / f.throwDuration : 1.0; // 0 -> 1
        return p < 0.45 ? (throwWhipPose, strikeSpring) : (followThroughPose, recoverSpring);
      case FighterState.defeated:
      case FighterState.idle:
      case FighterState.walking:
      case FighterState.jumping:
        break;
    }

    // Free to move: standing, walking, in the air.
    final (FoldedPose base, Springiness s) = _freePose(f, forward, inAir);
    if (f.isWindingUp) {
      // Winding a grenade up (walking or standing): the arm back and up over the shoulder.
      _target.setFrom(base);
      _upperBodyFrom(grenadeWindupPose);
      return (_target, coilSpring);
    }
    if (f.isPouring) return (_withPour(base), s);
    return (_withCarry(base, f), s);
  }

  (FoldedPose, Springiness) _freePose(Fighter f, double forward, bool inAir) {
    if (f.inStation != null) return (guardPose, idleSpring); // in a booth: just the guard
    if (_throwKind != _ThrowKind.grenade && _throwAge < throwHoldTime) return _heldThrow(inAir); // (held past the game's throw)
    if (inAir) {
      if (f.holdsJetpack) {
        _target.setFrom(jetpackPose(clock));
      } else {
        // Stretched on take-off, tucked at the top, legs reaching down as it falls.
        final v = (f.verticalSpeed / Fighter.jumpSpeed).clamp(-1.0, 1.0);
        lerpPose(_target, jumpPose, v < 0 ? jumpRisePose : jumpFallPose, v.abs());
      }
      _target.v[FoldedPose.iLean] += _airLean;
      return (_target, jumpSpring);
    }
    // A dash's skid, unless it runs straight on (the run carries on as it is).
    if (_skidLeft > 0 && f.state != FighterState.walking) return (skidPose, skidSpring);
    if (f.state == FighterState.walking) {
      walk.style = f.holdsSaw ? WalkStyle.heavy : WalkStyle.run;
      final before = sin(walk.phase);
      walk.advance(forward);
      if (forward != 0 && sin(walk.phase).sign != before.sign) _puff(f, walk.dir > 0 ? 8 : -8, 2, -walk.dir, size: 0.5, opacity: 0.5, color: _footDust); // a footfall: a little cream dust
      return (walk.pose, walk.run != null ? runSpring : walkSpring);
    }
    return (idlePose(clock + breathOffset), idleSpring);
  }

  /// A dart flick (cocked beside the head, then snapped forward) or a mine crouch, by time since it started:
  /// held for [throwHoldTime] in the drawing, longer than the game's 0.1 s throw.
  (FoldedPose, Springiness) _heldThrow(bool inAir) {
    final (FoldedPose p, Springiness s) = _throwKind == _ThrowKind.mine
        ? (minePlacePose, coilSpring)
        : _throwAge < 0.05
            ? (dartCockPose, flickSpring)
            : (dartFlickPose, flickSpring);
    return inAir && _throwKind == _ThrowKind.dart ? (_tucked(p), s) : (p, s);
  }

  /// During a lunge the whole body is drawn [_lunge] further forward. Both feet stay on one floor line (leg IK):
  /// the back foot where the pose puts it (so it stays planted while the body goes forward), the front foot where
  /// the pose puts it; if a leg can't reach, its foot slides along the floor instead of lifting.
  void _plantFeet() {
    final j = FoldedJoints(spring.current), aim = spring.target; // (from the target's legs, not last frame's)
    const reach = thighLength + shinLength - 1;
    final back = j.hipB + dir(aim.thB, thighLength) + dir(aim.shB, shinLength) - Offset(_lunge, 0);
    final front = j.hipF + dir(aim.thF, thighLength) + dir(aim.shF, shinLength);
    final floorY = min(max(back.dy, front.dy), j.hipB.dy + reach);
    final room = sqrt(max(0.0, reach * reach - (floorY - j.hipB.dy) * (floorY - j.hipB.dy)));
    final (thB, shB) = legIk(j.hipB, Offset(back.dx.clamp(j.hipB.dx - room, j.hipB.dx + room), floorY));
    final (thF, shF) = legIk(j.hipF, Offset(front.dx.clamp(j.hipF.dx - room, j.hipF.dx + room), floorY));
    spring
      ..force(FoldedPose.iThB, thB)
      ..force(FoldedPose.iShB, shB)
      ..force(FoldedPose.iThF, thF)
      ..force(FoldedPose.iShF, shF);
  }

  /// [p] with the legs tucked (air attacks, the air block), in [_target].
  FoldedPose _tucked(FoldedPose p) {
    if (!identical(p, _target)) _target.setFrom(p);
    tuckLegs(_target);
    return _target;
  }

  /// [base] with the front arm pouring (tilted forward and down) and a little more lean, in [_target].
  FoldedPose _withPour(FoldedPose base) {
    if (!identical(base, _target)) _target.setFrom(base);
    _target.v[FoldedPose.iUaF] = pourUpperArm;
    _target.v[FoldedPose.iFaF] = pourForearm;
    _target.v[FoldedPose.iLean] += pourLean;
    return _target;
  }

  /// The lean, head and both arms of [p] into [_target] (the legs stay as they are).
  void _upperBodyFrom(FoldedPose p) {
    for (final i in const [FoldedPose.iExt, FoldedPose.iLean, FoldedPose.iHead, FoldedPose.iUaF, FoldedPose.iFaF, FoldedPose.iUaB, FoldedPose.iFaB]) {
      _target.v[i] = p.v[i];
    }
  }

  /// Both fists onto the chainsaw's handle (IK for the arms; the saw itself never moves), with a little shake while it runs.
  void _gripSaw(double dt, Fighter f, bool frozen) {
    // Carried, it is angled up and moves with the body; running, it swings down over the start-up so it is level,
    // exactly where it cuts, by the time it can; when it stops it swings back up.
    final running = !frozen && f.sawRunning;
    if (!frozen && f.sawCutting) {
      _sawLevel = 1;
    } else if (running) {
      _sawLevel = min(1.0, _sawLevel + dt / Fighter.sawStartup);
    } else {
      _sawLevel = max(0.0, _sawLevel - dt / sawRaiseTime);
    }
    final p = spring.current;
    final j = FoldedJoints(p..ext = 1);
    final lift = Offset(0, _lift(j));
    final guard = FoldedJoints(guardPose), bob = (j.pelvis.dy + lift.dy - guard.pelvis.dy - guard.groundLift) * figureScale;
    final e = _sawLevel * _sawLevel * (3 - 2 * _sawLevel);
    final level = _sawOrigin + _sawPivotLocal;
    _sawPivot = Offset.lerp(sawCarryPivot + Offset(0, bob * sawCarryBob), level, e)!;
    _sawAngle = sawCarryAngle * (1 - e);
    final (uaF, faF) = armIk(j.shoulderF, sawGripFrontNow / figureScale - lift);
    final (uaB, faB) = armIk(j.shoulderB, sawGripBackNow / figureScale - lift);
    spring
      ..force(FoldedPose.iUaF, uaF)
      ..force(FoldedPose.iFaF, faF)
      ..force(FoldedPose.iUaB, uaB)
      ..force(FoldedPose.iFaB, faB)
      ..force(FoldedPose.iExt, 1);
  }

  /// Dust: [n] puffs at [localX] (feet units, forward positive) by the feet, drifting [dir] (forward 1, back -1, 0 up).
  /// [size], [opacity] and [color]: the footfall puffs are smaller, fainter and cream.
  void _puff(Fighter f, double localX, int n, double dir, {double size = 1, double opacity = 1, Color color = _dustColor}) {
    final sign = f.facingRight ? 1.0 : -1.0;
    for (var i = 0; i < n; i++) {
      if (_full && !_dropOldest()) return;
      final d = _Dust()
        ..x = f.position.x + (localX + (_random.nextDouble() - 0.5) * 14) * fighterScale * sign
        ..y = f.position.y - 2 * fighterScale
        ..vx = (dir * 40 + (_random.nextDouble() - 0.5) * 70) * fighterScale * sign
        ..vy = (-20 - _random.nextDouble() * 30) * fighterScale
        ..r = (3 + _random.nextDouble() * 3) * size
        ..life = dustLife + _random.nextDouble() * 0.2
        ..opacity = opacity
        ..color = color;
      _dust.add(d);
    }
  }

  void _addStar(Offset at) {
    if (_full && !_dropOldest()) return;
    _stars.add(_Star(at));
  }

  /// Make room: the oldest dust, star, bubble or confetti goes (never a scrap). False: nothing of ours to drop.
  bool _dropOldest() {
    for (final list in <List<Object>>[_dust, _stars, _bubbles, _confetti]) {
      if (list.isNotEmpty) {
        list.removeAt(0);
        return true;
      }
    }
    return false;
  }

  /// A puff (dust, smoke, a spark) at a world point, drifting at ([vx], [vy]) world pixels a second.
  void _spawnDust(double x, double y, double vx, double vy, {double size = 1, double opacity = 1, double life = dustLife, Color color = _dustColor}) {
    if (_full && !_dropOldest()) return;
    _dust.add(_Dust()
      ..x = x
      ..y = y
      ..vx = vx
      ..vy = vy
      ..r = (3 + _random.nextDouble() * 3) * size
      ..life = life
      ..opacity = opacity
      ..color = color);
  }

  // --- Held items (Task 7.1b) ---

  /// [base] with the holding arm in the held item's carry pose (keeping a little of the run's arm swing), in [_target].
  FoldedPose _withCarry(FoldedPose base, Fighter f) {
    final g = gripFor(heldItemOf(f), f);
    if (g == null || f.isPouring) return base;
    if (_throwKind != _ThrowKind.grenade && _throwAge < throwHoldTime) return base; // (a dart flick or mine crouch shows)
    final (iu, ifo) = g.front ? (FoldedPose.iUaF, FoldedPose.iFaF) : (FoldedPose.iUaB, FoldedPose.iFaB);
    final swingU = (base.v[iu] - guardPose.v[iu]) * 0.25, swingF = (base.v[ifo] - guardPose.v[ifo]) * 0.25;
    if (!identical(base, _target)) _target.setFrom(base);
    _target.v[iu] = g.upper + swingU;
    _target.v[ifo] = g.fore + swingF;
    return _target;
  }

  /// Which item is held, in which hand, and how far it is turned from the forearm. The stick's turn follows the
  /// swing exactly (its end must be on the attack box at the hit); the others ease to where the arm is going.
  void _holdItem(double dt, Fighter f, bool settling) {
    final item = f.state == FighterState.defeated ? HeldItem.none : heldItemOf(f);
    final g = gripFor(item, f);
    final changed = item != _held || !identical(g, _grip);
    _held = item;
    _grip = g;
    if (g == null) return;
    if (item == HeldItem.stick) {
      // (Settling once the round is over, it eases back to rest from where the swing left it, instead of snapping there.)
      _itemTurn = settling && !changed ? lerpAngle(_itemTurn, _stickTurn(f, settling), min(1.0, dt * stickSettleRate)) : _stickTurn(f, settling);
      return;
    }
    final aim = spring.target, fore = g.front ? aim.faF : aim.faB;
    final want = fore - g.axis;
    _itemTurn = changed ? want : lerpAngle(_itemTurn, want, min(1.0, dt * 18));
  }

  /// The stick's turn from the forearm: resting over the shoulder, then (swinging) up and back behind the head in
  /// the wind-up, along the level forearm at the hit, low in front for the follow-through, and back to rest.
  double _stickTurn(Fighter f, bool settling) {
    final rest = stickGrip.turn;
    final windup = stickWindupPose.faF - stickWindupAxis, follow = stickFollowPose.faF - stickFollowAxis;
    if (FoldedArt.freezePose == FreezePose.stickWindup) return windup;
    if (!f.isStickSwing || settling) return rest;
    final left = f.stateTimeLeft;
    switch (f.attackPhase) {
      case AttackPhase.windup:
        return lerpAngle(rest, windup, 1 - left / f.attackWindupTime);
      case AttackPhase.active:
        return 0;
      case AttackPhase.recovery:
        final p = 1 - left / f.attackRecoveryTime; // 0 -> 1
        return p < 0.5 ? lerpAngle(0, follow, p * 2) : lerpAngle(follow, rest, (p - 0.5) * 2);
      case null:
        return rest;
    }
  }

  /// Where the held item's grip is (skeleton space, before the lift and lunge: the middle of the holding fist)
  /// and how its drawing is turned there (degrees, as canvas.rotate), or null: nothing in a hand.
  (Offset, double)? _itemFrame(FoldedJoints j, FoldedPose p) {
    final g = _grip;
    if (g == null) return null;
    final at = g.front ? j.fistCentreF(p) : j.fistCentreB(p);
    return (at, 90 - (g.front ? p.faF : p.faB) + _itemTurn);
  }

  /// A point of the held item's drawing ([local], its own units), in skeleton space before the lift and lunge.
  Offset _itemPoint((Offset, double) frame, Offset local) => frame.$1 + turned((local - _grip!.grip) / figureScale, frame.$2);

  /// Feet space, for the tests: a point of the held item's drawing, and the middle of the fist that holds it.
  (Offset item, Offset fist)? heldPointAndFist(Offset local) {
    final p = spring.current, j = FoldedJoints(p), frame = _itemFrame(j, p);
    if (frame == null) return null;
    final shift = Offset(_lunge, _lift(j));
    return ((_itemPoint(frame, local) + shift) * figureScale, (frame.$1 + shift) * figureScale);
  }

  /// The held item's grip point (its own units), or null.
  Offset? get heldGrip => _grip?.grip;

  /// What the folded art has in the hands now.
  HeldItem get held => _held;

  /// The held stick's far end (feet space), or null.
  Offset? get stickEnd => _held != HeldItem.stick
      ? null
      : _stickOut
          ? stickOutCentre + const Offset(stickLength / 2, 0)
          : heldPointAndFist(const Offset(stickLength / 2, 0))?.$1;

  // --- The stick while it is out (Task 8.4) ---
  static const double stickSettleRate = 8; // after the round ends, the stick turns back to rest this fast (per second)
  static const double swingSmearTime = 0.05; // the pale arc behind the stick lasts this long (3 frames)...
  static const double swingSmearFrom = -100; // ...swept from this angle (degrees, up and back over the shoulder) down to level

  bool _stickOut = false; // drawn locked at Fighter.stickBox this frame
  double _stickOutFor = 0; // seconds it has been out

  /// Is the stick out, drawn exactly at its hit zone?
  bool get stickOut => _stickOut;

  /// The stick's middle while it is out (feet space): level, its far end [Fighter.stickReach] past the body, at
  /// [Fighter.stickHitHeight]: exactly Fighter.stickBox.
  static Offset get stickOutCentre => Offset(
      (Fighter.bodyWidth / 2 + Fighter.stickReach - Fighter.stickHitLength / 2) / fighterScale, -Fighter.stickHitHeight / fighterScale);

  /// The stick out, with its swing smear just after it comes down (feet space, not stretched by a jump).
  void _drawStickOut(Canvas canvas, Fighter f, double alpha) {
    final c = stickOutCentre;
    if (_stickOutFor < swingSmearTime) {
      final grip = c + stickGrip.grip; // the swing comes round the hand
      final outer = stickLength / 2 - stickGrip.grip.dx, inner = 12.0;
      final from = swingSmearFrom * pi / 180;
      final arc = Path()
        ..addArc(Rect.fromCircle(center: grip, radius: outer), from, -from)
        ..arcTo(Rect.fromCircle(center: grip, radius: inner), 0, from, false)
        ..close();
      canvas.drawPath(arc, _smear..color = body.palette.light.withValues(alpha: 0.4 * (1 - _stickOutFor / swingSmearTime) * alpha));
    }
    canvas.save();
    canvas.translate(c.dx, c.dy);
    drawHeldItemShape(canvas, HeldItem.stick, f, alpha: alpha, clock: clock);
    canvas.restore();
  }

  /// The stick is carried over the shoulder, behind the body (not while it swings out in front).
  bool _stickBehind(Fighter f) =>
      _held == HeldItem.stick && !(f.isStickSwing && !_settling(f) && (f.attackPhase == AttackPhase.active || f.attackPhase == AttackPhase.recovery));

  /// Draw the held item in its hand (figure space, lifted).
  void _drawHeld(Canvas canvas, Fighter f, (Offset, double) frame, double alpha) {
    if (_held == HeldItem.fan && f.isFanSwing && _fanOpen(f) > 0.15) return; // (the big open fan is drawn instead)
    canvas.save();
    canvas.translate(frame.$1.dx, frame.$1.dy);
    canvas.rotate(frame.$2 * pi / 180);
    canvas.scale(1 / figureScale); // the item keeps its own size
    canvas.translate(-_grip!.grip.dx, -_grip!.grip.dy);
    drawHeldItemShape(canvas, _held, f, alpha: alpha, clock: clock);
    canvas.restore();
  }

  /// How open a swinging fan is (0..1): it opens over the wind-up and folds back in the recovery.
  double _fanOpen(Fighter f) {
    final left = f.stateTimeLeft;
    return switch (f.attackPhase) {
      AttackPhase.windup => 1 - left / f.attackWindupTime,
      AttackPhase.recovery => left / f.attackRecoveryTime,
      _ => 1.0,
    }.clamp(0.0, 1.0);
  }

  /// The jetpack on the back, leaning with the torso (figure space, lifted), drawn behind the body.
  void _drawJetpack(Canvas canvas, Fighter f, FoldedJoints j, FoldedPose p) {
    final at = j.pelvis + rot(-19, -30, p.lean);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(p.lean * pi / 180);
    canvas.scale(1 / figureScale);
    final flicker = f.thrusting ? 0.6 + 0.4 * sin(clock * 40) : 0.0;
    drawJetpack(canvas, fuel: f.jetFuel / Fighter.jetFuelTime, flame: flicker, white: f.isFlashing);
    canvas.restore();
  }

  /// Darts or mines left, as dots over the head; and the drips from a pouring can's spout (figure space, lifted).
  void _drawHeldExtras(Canvas canvas, Fighter f, FoldedJoints j, FoldedPose p, (Offset, double)? frame) {
    final n = pipsFor(_held, f);
    if (n > 0) {
      final top = j.neck + rot(0, -46, p.lean + p.head);
      _pip.color = _held == HeldItem.darts ? dartPaper : minePaper;
      for (var i = 0; i < n; i++) {
        canvas.drawCircle(top + Offset((i - (n - 1) / 2) * FighterArt.dartPipGap / figureScale, 0), FighterArt.dartPipSize / figureScale, _pip);
      }
    }
    if (_held == HeldItem.gasCan && f.isPouring && frame != null) {
      final spout = _itemPoint(frame, canSpout);
      _drip.color = gasDark.withValues(alpha: 0.85);
      for (var i = 0; i < 3; i++) {
        final fall = ((clock * 3 + i / 3) % 1) * 45 / figureScale; // drops falling straight down from the spout
        canvas.drawCircle(spout + Offset(0, fall), 2.5 / figureScale, _drip);
      }
    }
  }

  // --- Drawing ---

  @override
  void render(Canvas canvas, Fighter f) {
    if (_koEffect != null) return _renderKo(canvas, f);
    _renderFigure(canvas, f);
  }

  /// The fighter itself (and its dust, unless [dust] is false).
  void _renderFigure(Canvas canvas, Fighter f, {bool dust = true}) {
    final defeat = _koEffect != null ? 0.0 : defeatProgress; // (a knockout effect replaces the old fade)
    if (defeat >= 1) return; // fully faded out
    final p = spring.current, j = FoldedJoints(p), lift = _lift(j);
    _place(j, p);
    final side = f.facingRight ? 1.0 : -1.0;

    canvas.save();
    canvas.translate(f.size.x / 2, f.size.y); // to the feet
    if (!f.facingRight) canvas.scale(-1, 1); // forward is always +x (the light flips too)
    canvas.scale(fighterScale);
    drawGroundShadow(canvas, f, 1 - defeat);
    if (dust) _drawDust(canvas, f, side);
    if (_danceRise != 0 || _danceSway != 0 || _danceTurn != 0) {
      // The winner's dance: the whole figure (and what it holds) hops, sways or spins; its shadow stays on the floor.
      canvas.translate(_danceSway, -_danceRise);
      canvas.scale(cos(2 * pi * _danceTurn), 1); // (a paper figure turning round: edge on half way, then its back)
    }
    final fading = defeat > 0;
    if (fading) canvas.saveLayer(null, _fade..color = Color.fromRGBO(0, 0, 0, 1 - defeat)); // the knockout fade

    // Jump stretch and landing squash, around the feet (as the classic art).
    var stretchY = 1.0, widen = 1.0;
    if (f.isAirborne && f.state != FighterState.defeated) {
      final v = (f.verticalSpeed / Fighter.jumpSpeed).clamp(-1.0, 1.0);
      stretchY = 1 + FighterArt.jumpStretch * max(0.0, -v) - FighterArt.jumpTuck * (1 - v.abs());
    }
    final squash = landSquashLeft;
    if (squash > 0) {
      stretchY *= 1 - FighterArt.landSquash * squash;
      widen = 1 + FighterArt.landSquash * 0.6 * squash;
    }
    canvas.save();
    canvas.scale(widen, stretchY);
    canvas.save();
    canvas.scale(figureScale); // as tall as the hitbox (the held items are drawn outside this, at their usual size)

    // Behind the fighter: dash afterimages and speed lines, the punch smear.
    for (final g in _ghosts) {
      canvas.save();
      canvas.translate((g.x - f.position.x) * side / fighterScale / figureScale, 0);
      canvas.drawPath(g.outline, _ghost..color = Color.fromRGBO(255, 255, 255, ghostAlpha * (1 - g.age / FighterArt.afterimageLife)));
      canvas.restore();
    }
    if (f.state == FighterState.dashing || FoldedArt.freezePose == FreezePose.dash) _drawSpeedLines(canvas);
    if (_smears.length > 1) {
      _effects
        ..reset()
        ..moveTo(_smears.first.shoulder.dx, _smears.first.shoulder.dy);
      for (final m in _smears) {
        _effects.lineTo(m.fist.dx, m.fist.dy);
      }
      _effects.close();
      canvas.drawPath(_effects, _smear..color = body.palette.light.withValues(alpha: 0.45));
    }

    canvas.translate(_lunge, lift); // the lower foot on the floor (and the strike's lunge forward)
    // One soft shadow for the whole fighter, then the parts back to front, the front arm last with its own shadow.
    canvas.save();
    canvas.translate(3, 4);
    canvas.drawPath(_outline, _shadow);
    canvas.restore();
    final flat = f.isFlashing ? _flash : null;
    final frame = _itemFrame(j, p), alpha = 1 - defeat;
    if (f.holdsJetpack) _drawJetpack(canvas, f, j, p);
    final behind = _stickBehind(f);
    final locked = _stickOut; // (the stick out is drawn on its own, exactly where it hits: see [_drawStickOut])
    if (frame != null && behind && !locked) _drawHeld(canvas, f, frame, alpha); // the stick over the shoulder, behind the body
    var armShadowDone = false;
    for (var i = 0; i < _count; i++) {
      final pl = _placed[i]!;
      // The held item just before the fist that holds it, so the fist wraps over it.
      if (frame != null && !behind && !locked && identical(pl.part, _grip!.front ? body.fistF : body.fistB)) _drawHeld(canvas, f, frame, alpha);
      if (pl.frontArm && !armShadowDone) {
        armShadowDone = true;
        canvas.save();
        canvas.translate(2, 3);
        canvas.drawPath(_armOutline, _armShadow);
        canvas.restore();
      }
      canvas.save();
      canvas.translate(pl.x, pl.y);
      canvas.rotate(pl.angle * pi / 180);
      if (pl.stretch != 1) canvas.scale(1, pl.stretch);
      pl.part.draw(canvas, body.crease, flat: flat);
      canvas.restore();
    }
    _drawHeldExtras(canvas, f, j, p, frame);
    if (_shieldShown > 0) _drawShield(canvas, j, p);
    if (_dizzy || FoldedArt.freezePose == FreezePose.hurt) _drawDizzyStars(canvas, j, p);

    // The impact stars.
    canvas.translate(-_lunge, -lift); // (the stars were stored with the lift and lunge in)
    for (final st in _stars) {
      final k = st.age / starLife, r = 8 + k * 26;
      _effects.reset();
      for (var i = 0; i < 8; i++) {
        final a = i * 45 + 15.0;
        final p1 = st.at + rot(0, -r, a), p2 = st.at + rot(3, -r * 0.35, a), p3 = st.at + rot(-3, -r * 0.35, a);
        _effects.addPolygon([p1, p2, p3], true);
      }
      canvas.drawPath(_effects, _star..color = Color.fromRGBO(255, 255, 255, 1 - k));
    }
    canvas.restore(); // (figure scale)

    if (locked) {
      canvas.save();
      canvas.scale(1 / widen, 1 / stretchY); // (exactly the rules' stick: never stretched or squashed with a jump)
      _drawStickOut(canvas, f, alpha);
      canvas.restore();
    }
    // A swinging fan opens wide in front, as big as its wind (feet space, its own size).
    if (_held == HeldItem.fan && f.isFanSwing && _fanOpen(f) > 0.15) {
      drawSwingingFan(canvas, grow: _fanOpen(f), alpha: alpha * 0.9, white: f.isFlashing);
    }
    // A broken stick (or used-up fan) crumples from where it was held.
    if (frame != null && (_held == HeldItem.stick || _held == HeldItem.fan)) {
      stickCrumpleAt = (_itemPoint(frame, _held == HeldItem.stick ? Offset.zero : const Offset(0, -8)) + Offset(_lunge, lift)) * figureScale;
    }
    canvas.restore(); // (squash)

    if (f.holdsSaw) {
      if (_sawLevel >= 1) {
        drawHeldSawAtRest(canvas, f); // level: exactly where it cuts, as always (the fists hold its handle)
      } else {
        _drawCarriedSaw(canvas, f);
      }
    }
    drawStickCrumple(canvas);
    if (fading) canvas.restore();
    canvas.restore();
  }

  /// The chainsaw while carried or swinging down/up (feet space): turned about its handle, its fuel bar over the head.
  void _drawCarriedSaw(Canvas canvas, Fighter f) {
    canvas.save();
    canvas.translate(_sawPivot.dx, _sawPivot.dy);
    canvas.rotate(_sawAngle * pi / 180);
    canvas.translate(-_sawPivotLocal.dx + sawCentre.dx, -_sawPivotLocal.dy + sawCentre.dy); // (drawPaperSaw centres itself on sawCentre)
    drawPaperSaw(canvas, spin: f.sawRunning ? clock : 0, white: f.isFlashing);
    canvas.restore();
    const w = 40.0, top = -186.0; // the fuel bar, as FighterArt draws it
    canvas.drawRect(const Rect.fromLTWH(-w / 2, top, w, 6), _fuelBack);
    canvas.drawRect(Rect.fromLTWH(-w / 2, top, w * f.sawFuel / Fighter.sawFuelTime, 6), _fuelFill);
  }

  // --- Knockouts (Task 7.2) ---

  /// A placed part's own space to world pixels (as [_renderFigure] draws it, without the landing squash).
  Affine _partToWorld(Fighter f, _Placed pl, double lift) {
    final side = f.facingRight ? 1.0 : -1.0, s = fighterScale * figureScale;
    return Affine.translate(Offset(f.position.x, f.position.y)) *
        Affine.scale(side * s, s) *
        Affine.translate(Offset(_lunge, lift)) *
        Affine.translate(Offset(pl.x, pl.y)) *
        Affine.rotate(pl.angle) *
        Affine.scale(1, pl.stretch);
  }

  void _clearKo() {
    _koEffect = null;
    _koPreview = false;
    _rebuildT = null;
    _rebuildDropping = false;
    _scraps.clear();
    _confetti.clear();
    _bubbles.clear();
  }

  /// The knockout starts: every facet of the pose now becomes a scrap in the world (or, for the sea, the figure
  /// stays, droops and sinks). [preview]: the Test Lab's, on a fighter still standing.
  void _startKo(Fighter f, KoEffect effect, {bool preview = false}) {
    _clearKo();
    _koEffect = effect;
    _koPreview = preview;
    _koT = 0;
    _freezeLeft = koHitStop;
    _koFeet = Offset(f.position.x, f.position.y);
    if (effect == KoEffect.soggy) return;
    final p = spring.current, j = FoldedJoints(p);
    _place(j, p);
    final lift = _lift(j);
    // One scrap per facet; when both fighters are already using the budget, one per part (our own dust goes first
    // to make room), and if even that doesn't fit, the last parts are skipped.
    final perFacet = body.facetCount <= maxParticles - _othersParticles - particleCount - confettiCount;
    if (!perFacet) {
      while (maxParticles - _othersParticles - particleCount < _count && _dropOldest()) {}
    }
    final parts = perFacet ? _count : min(_count, max(0, maxParticles - _othersParticles - particleCount));
    for (var i = 0; i < parts; i++) {
      final pl = _placed[i]!, home = _partToWorld(f, pl, lift);
      for (final facets in perFacet ? [for (final fc in pl.part.facets) [fc]] : [pl.part.facets]) {
        _scraps.add(Scrap(facets: facets, part: i, home: home, centre: home.apply(facetMiddle(facets)))..wobble = _random.nextDouble() * 9);
      }
    }
    final side = f.facingRight ? 1.0 : -1.0;
    double rnd() => _random.nextDouble();
    switch (effect) {
      case KoEffect.shred:
        // Away from the hit, each with its own spin: from the front (where the attacker is), or, on a pit's tacks or a
        // spike wall, from underneath: the scraps burst up and outward.
        final below = !preview && (f.koCause == KoCause.pit || f.koCause == KoCause.spikes);
        final hit = below ? Offset(f.position.x, f.position.y + 20) : Offset(f.position.x + side * f.size.x / 2, f.position.y - f.size.y * 0.55);
        for (final s in _scraps) {
          final d = s.centre - hit, dist = max(20.0, d.distance), sp = 260 + rnd() * 260;
          s
            ..vx = d.dx / dist * sp * (below ? 0.8 : 1) + (rnd() - 0.5) * (below ? 160 : 80)
            ..vy = below ? d.dy / dist * sp - 200 - rnd() * 160 : d.dy / dist * sp * 0.6 - 120 - rnd() * 180
            ..spin = (rnd() - 0.5) * 1100;
        }
        _addConfetti(f);
      case KoEffect.blast:
        // Outward from the blast, faster, every way; and a puff of smoke.
        final blast = Offset(f.position.x, f.position.y - f.size.y * 0.45);
        for (final s in _scraps) {
          final d = s.centre - blast, dist = max(12.0, d.distance), sp = 420 + rnd() * 340;
          s
            ..vx = d.dx / dist * sp + (rnd() - 0.5) * 120
            ..vy = d.dy / dist * sp - 160 - rnd() * 120
            ..spin = (rnd() - 0.5) * 1500;
        }
        _addConfetti(f);
        for (var i = 0; i < 10; i++) {
          final a = rnd() * 2 * pi;
          _spawnDust(blast.dx + cos(a) * 14, blast.dy + sin(a) * 20, cos(a) * 70, sin(a) * 50 - 40,
              size: 2.2 + rnd(), opacity: 0.9, life: 0.7 + rnd() * 0.4, color: _smokeColor);
        }
      case KoEffect.burn:
        // From the feet up: each facet starts to burn when the fire reaches its height.
        for (final s in _scraps) {
          s.delay = 0.8 * ((f.position.y - s.centre.dy) / f.size.y).clamp(0.0, 1.0);
        }
      case KoEffect.cut:
        // A clean cut at the waist, by body part (not by a line, so the arms always go with the top whichever way the
        // fighter faces): the legs and the belt are the lower half, the rest the upper. The halves come apart and fall.
        final mid = Offset(f.position.x, f.position.y - f.size.y * 0.5);
        final sums = [Offset.zero, Offset.zero], counts = [0, 0];
        for (final s in _scraps) {
          s.group = _placed[s.part]!.lower ? 1 : 0; // 0: the upper half, 1: the lower
          sums[s.group] += s.centre;
          counts[s.group]++;
        }
        for (final g in [0, 1]) {
          _groupMiddle[g] = counts[g] == 0 ? mid : sums[g] / counts[g].toDouble();
          _groupAt[g] = Offset.zero;
          _groupTurn[g] = 0;
          _groupLanded[g] = false;
          _groupLow[g] = f.position.y - 2;
        }
        _groupV[0] = Offset(-side * 190, -50); // the top half falls back...
        _groupV[1] = Offset(side * 80, -10); // ...the legs topple forward
        _groupSpin[0] = -side * 95;
        _groupSpin[1] = side * 130;
        _addConfetti(f);
      case KoEffect.soggy:
        break;
    }
  }

  /// 16 bits of confetti in the knocked-out fighter's own colours and those of who knocked them out (Fighter.koBy;
  /// Task 10.1); a knockout by nobody else (their own mine, the sea, a pit...) only their own.
  void _addConfetti(Fighter f) {
    final own = body.palette;
    final byArt = f.koBy?.art;
    final by = identical(f.koBy, f) ? null : (byArt is FoldedSwitchArt ? byArt.folded.body.palette : byArt is FoldedPrismArt ? byArt.body.palette : null);
    final colours = [own.light, own.mid, if (by != null) ...[by.light, by.mid], const Color(0xFFFFFFFF)];
    for (var i = 0; i < confettiCount; i++) {
      if (_full && !_dropOldest()) return;
      final a = (-150 + _random.nextDouble() * 120) * pi / 180;
      _confetti.add(KoBit(
          x: f.position.x,
          y: f.position.y - f.size.y * 0.66,
          vx: cos(a) * (120 + _random.nextDouble() * 180),
          vy: sin(a) * (160 + _random.nextDouble() * 120),
          turn: _random.nextDouble() * 360,
          spin: (_random.nextDouble() - 0.5) * 900,
          color: colours[i % colours.length],
          life: 1.4 + _random.nextDouble() * 0.4));
    }
  }

  /// Where a scrap at [x] coming down from [y] lands: a ledge, a platform, a wall top, the floor, or the top of a
  /// pit's tacks or a spike wall (scraps rest on them).
  double _groundUnder(Fighter f, double x, double y) {
    var ground = f.arena.groundBelow(x, y, f.floorY, moving: f.movingLedges, gone: f.goneLedges);
    if ((f.hazards?.pitsOn ?? true) && f.arena.pits.any((p) => p.isOver(x))) ground = min(ground, f.floorY - Pit.tackHeight);
    for (final w in f.arena.spikeWalls) {
      final r = w.rect(f.floorY);
      if (x >= r.left && x <= r.right && r.top >= y - 0.001) ground = min(ground, r.top);
    }
    return ground;
  }

  /// Is the floor at [x] the sea or lava (a scrap falling there is gone)?
  bool _intoFloorHazard(Fighter f, double x) => (f.hazards?.seaOn ?? true) && f.arena.seaUnder(x) != null;

  /// A scrap in the air: gravity, air drag, a side-to-side flutter as it falls (paper), spin; it lands on whatever
  /// is under it (a pit's tacks and spike walls too) and lies flat, or falls into the sea or lava and is gone.
  void _fall(Scrap s, double dt, Fighter f) {
    final prevY = s.at.dy;
    s.vy += 900 * dt;
    if (s.vy > 220) s.vy = 220 + (s.vy - 220) * pow(0.85, dt * 60);
    s.vx *= pow(0.35, dt);
    final flutter = s.vy > 0 ? sin(_koT * 9 + s.wobble * 7) * 60 : 0.0;
    var x = s.at.dx + (s.vx + flutter) * dt;
    if (x < 0 || x > f.arena.width) {
      x = x.clamp(0.0, f.arena.width);
      s.vx = -s.vx * 0.3;
    }
    s.at = Offset(x, s.at.dy + s.vy * dt);
    s.turn += s.spin * dt;
    s.spin *= pow(0.5, dt);
    final ground = _groundUnder(f, s.at.dx, min(prevY, s.at.dy));
    if (s.at.dy >= ground - 2 || _koT > koLandBy) {
      if (ground >= f.floorY - 0.5 && _intoFloorHazard(f, s.at.dx)) {
        s.gone = true; // into the sea or the lava
        return;
      }
      s
        ..at = Offset(s.at.dx, ground - 2)
        ..landed = true
        ..turn = (s.turn / 180).roundToDouble() * 180; // lying flat
    }
  }

  /// The two halves of a clean cut, each moving as one: it falls to whatever is under its middle (not the first thing
  /// any piece touches) and topples over until it lies flat (turned 90 degrees). Only then has it landed. A half whose
  /// middle comes down in the sea or lava is gone.
  void _stepCut(double dt, Fighter f) {
    for (final g in [0, 1]) {
      if (_groupLanded[g]) continue;
      // Toppling, faster and faster, up to lying flat.
      final flat = _groupSpin[g].sign * 90;
      _groupSpin[g] += _groupSpin[g].sign * cutTopple * dt;
      final turn = _groupTurn[g] + _groupSpin[g] * dt;
      _groupTurn[g] = flat > 0 ? min(flat, turn) : max(flat, turn);
      _groupV[g] = Offset(_groupV[g].dx * pow(0.5, dt).toDouble(), _groupV[g].dy + 900 * dt);
      _groupAt[g] += _groupV[g] * dt;
      final half = _scraps.where((s) => s.group == g);
      var low = -double.infinity;
      for (final s in half) {
        s
          ..at = _groupMiddle[g] + _groupAt[g] + turned(s.centre - _groupMiddle[g], _groupTurn[g])
          ..turn = _groupTurn[g];
        low = max(low, s.at.dy);
      }
      // The ground under its middle (below where it was last frame: a ledge it has fallen past doesn't count).
      final x = _groupMiddle[g].dx + _groupAt[g].dx;
      final ground = _groundUnder(f, x, min(_groupLow[g], low)), touching = low >= ground - 2 || _koT > koLandBy;
      if (touching && ground >= f.floorY - 0.5 && _intoFloorHazard(f, x)) {
        // (Into the sea or lava: the whole half.)
        for (final s in half) {
          s.gone = true;
        }
        _groupLanded[g] = true;
        continue;
      }
      if (touching) {
        // Resting on the ground, still toppling: it lands once it lies flat.
        final up = Offset(0, ground - 2 - low);
        _groupAt[g] += up;
        for (final s in half) {
          s.at += up;
        }
        low = ground - 2;
        _groupV[g] = Offset(_groupV[g].dx * pow(0.02, dt).toDouble(), 0); // (it slides to a stop)
        if (_groupTurn[g] == flat || _koT > koLandBy) {
          _groupLanded[g] = true;
          for (final s in half) {
            s.landed = true;
          }
        }
      }
      _groupLow[g] = low;
    }
  }

  /// Each frame of a knockout effect (and its rebuild).
  void _updateKo(double dt, Fighter f) {
    if (_koEffect == null) return;
    _koT += dt;
    final t = _koT;
    if (_rebuildT != null) {
      _rebuildT = _rebuildT! + dt;
      if (_rebuildDropping) {
        // Scraps still in the air when the round starts drop straight down first.
        final u = min(1.0, _rebuildT! / rebuildDrop);
        for (final s in _scraps.where((s) => !s.landed)) {
          s.at = Offset(s.at.dx, s.dropFrom + (s.dropTo - s.dropFrom) * u);
        }
        if (u >= 1) {
          _rebuildDropping = false;
          _rebuildT = 0;
          for (final s in _scraps) {
            s.landed = true;
          }
        }
      } else if (_rebuildT! >= rebuildTime) {
        _clearKo(); // the fighter is whole again
        return;
      }
    } else {
      switch (_koEffect!) {
        case KoEffect.shred || KoEffect.blast:
          for (final s in _scraps) {
            if (!s.landed) _fall(s, dt, f);
          }
        case KoEffect.cut:
          _stepCut(dt, f);
        case KoEffect.burn:
          for (final s in _scraps) {
            final u = ((t - s.delay) / 0.5).clamp(0.0, 1.0);
            s
              ..burn = u
              ..size = 1 - 0.65 * u; // curling up
            if (u >= 1) {
              s.ash = max(0, s.ash) + dt; // now a little flake of ash, drifting up and fading
              s.at += Offset(sin(t * 6 + s.wobble) * 18, -34) * dt;
              if (s.ash > 1.2) s.gone = true;
            }
          }
          if (t < 1.3 && (t * 8).floor() != ((t - dt) * 8).floor()) {
            // A spark rising from the flames.
            _spawnDust(_koFeet.dx + (_random.nextDouble() - 0.5) * f.size.x, _koFeet.dy - _random.nextDouble() * f.size.y * 0.8,
                (_random.nextDouble() - 0.5) * 30, -140 - _random.nextDouble() * 60,
                size: 0.55, life: 0.6, color: _sparkColor);
          }
        case KoEffect.soggy:
          for (final when in const [0.25, 0.7, 1.15]) {
            if (t >= when && t - dt < when && !(_full && !_dropOldest())) {
              _bubbles.add(KoBit(x: _koFeet.dx + (_random.nextDouble() - 0.5) * 40, y: _koFeet.dy - 6, color: const Color(0xFFFFFFFF), life: 0.9));
            }
          }
      }
    }
    for (final c in _confetti) {
      c
        ..age += dt
        ..vy = min(c.vy + 600 * dt, 260)
        ..vx = c.vx * pow(0.4, dt)
        ..x += (c.vx + (c.vy > 0 ? sin(c.age * 11 + c.turn) * 40 : 0)) * dt
        ..y = min(c.y + c.vy * dt, _groundUnder(f, c.x, c.y) - 1)
        ..turn += c.spin * dt;
    }
    _confetti.removeWhere((c) => c.age >= c.life);
    for (final b in _bubbles) {
      b
        ..age += dt
        ..y -= 40 * dt
        ..x += sin(b.age * 9) * 12 * dt;
    }
    _bubbles.removeWhere((b) => b.age >= b.life);
    _scraps.removeWhere((s) => s.gone);
  }

  /// The next round (or the end of a Test Lab preview): the scraps fly back to where their facets are in the
  /// fighter now, and become it. Scraps still in the air drop straight down first (drawing only: the round isn't kept waiting).
  void _startRebuild(Fighter f) {
    _rebuildT = 0;
    _rebuildDropping = _scraps.any((s) => !s.landed);
    for (final s in _scraps) {
      s.from = null;
      if (!s.landed) {
        s
          ..dropFrom = s.at.dy
          ..dropTo = _groundUnder(f, s.at.dx, s.at.dy) - 2;
      }
    }
  }

  static double _smooth(double u) => u * u * (3 - 2 * u);

  /// A knockout on screen: the scraps or the soaked figure, the confetti and bubbles; during the rebuild the
  /// figure comes back.
  void _renderKo(Canvas canvas, Fighter f) {
    final effect = _koEffect!, t = _koT;
    final back = _rebuildT != null && !_rebuildDropping;
    final e = back ? _smooth((_rebuildT! / rebuildTime).clamp(0.0, 1.0)) : 0.0;
    final p = spring.current, j = FoldedJoints(p), lift = _lift(j);
    _place(j, p); // (the live pose: where the scraps fly back to)

    // The figure: soaked, flattening, or coming back.
    if (effect == KoEffect.soggy && !back && _rebuildT == null) {
      canvas.saveLayer(null, _layer..colorFilter = _soggyFilter);
      if (_koPreview) {
        // (A real sea knockout sinks the whole fighter; the preview sinks the drawing below the floor line.)
        canvas.clipRect(Rect.fromLTRB(-1000, -1000, 1000, f.size.y));
        canvas.translate(0, min(1.0, t / 1.4) * f.size.y * 0.95);
      }
      _renderFigure(canvas, f, dust: false);
      canvas.restore();
      _layer.colorFilter = null;
    } else if (back) {
      canvas.saveLayer(null, _layer..color = Color.fromRGBO(0, 0, 0, e * e));
      _renderFigure(canvas, f, dust: false);
      canvas.restore();
      _layer.color = const Color(0xFF000000);
    }

    canvas.save();
    canvas.translate(f.size.x / 2 - f.position.x, f.size.y - f.position.y); // world pixels
    _drawScraps(canvas, f, lift, back ? e : -1);
    _drawBits(canvas);
    canvas.restore();

    // The dust, smoke and sparks (feet space).
    canvas.save();
    canvas.translate(f.size.x / 2, f.size.y);
    if (!f.facingRight) canvas.scale(-1, 1);
    canvas.scale(fighterScale);
    _drawDust(canvas, f, f.facingRight ? 1 : -1);
    canvas.restore();
  }

  /// The scraps, with one soft shadow for all of them. [back] >= 0: flying back to the live pose (0 -> 1).
  void _drawScraps(Canvas canvas, Fighter f, double lift, double back) {
    if (_scraps.isEmpty) return;
    Affine where(Scrap s) {
      if (back < 0) return s.now;
      final from = s.from ??= s.now;
      final to = _partToWorld(f, _placed[s.part]!, lift);
      return Affine.translate(Offset(0, -sin(pi * back) * 30)) * from.lerpTo(to, back); // up in an arc, back into place
    }

    var bounds = Rect.zero;
    for (final s in _scraps) {
      final r = Rect.fromCenter(center: s.at, width: 80, height: 80);
      bounds = bounds == Rect.zero ? r : bounds.expandToInclude(r);
    }
    canvas.saveLayer(bounds.inflate(back >= 0 ? 200 : 20), _scrapShadowLayer); // (one blur for the whole group)
    for (final s in _scraps) {
      if (s.ash >= 0 && back < 0) continue;
      canvas.save();
      canvas.translate(3, 4);
      where(s).writeTo(_koMatrix);
      canvas.transform(_koMatrix);
      for (final fc in s.facets) {
        canvas.drawPath(fc.path, _scrapShadow);
      }
      canvas.restore();
    }
    canvas.restore();
    for (final s in _scraps) {
      if (s.ash >= 0 && back < 0) {
        // A flake of ash.
        final k = 1 - (s.ash / 1.2).clamp(0.0, 1.0);
        _koPath
          ..reset()
          ..addPolygon([s.at + const Offset(0, -3), s.at + const Offset(3, 2), s.at + const Offset(-3, 2)], true);
        canvas.drawPath(_koPath, _bitPaint..color = _ashColor.withValues(alpha: 0.8 * k));
        continue;
      }
      canvas.save();
      where(s).writeTo(_koMatrix);
      canvas.transform(_koMatrix);
      final burnt = s.burn * (back < 0 ? 1 : 1 - back);
      for (final fc in s.facets) {
        canvas.drawPath(fc.path, fc.paint);
        if (burnt > 0) canvas.drawPath(fc.path, _burnPaint..color = Color.fromRGBO(28, 18, 12, 0.85 * burnt));
        canvas.drawPath(fc.path, body.crease);
      }
      canvas.restore();
    }
  }

  /// Confetti (little triangles) and bubbles (world pixels).
  void _drawBits(Canvas canvas) {
    for (final c in _confetti) {
      final k = 1 - (c.age / c.life).clamp(0.0, 1.0), a = c.turn * pi / 180;
      Offset at(double r, double da) => Offset(c.x + cos(a + da) * r, c.y + sin(a + da) * r);
      _koPath
        ..reset()
        ..addPolygon([at(5, 0), at(4, 2.3), at(4, 4.1)], true);
      canvas.drawPath(_koPath, _bitPaint..color = c.color.withValues(alpha: k));
    }
    for (final b in _bubbles) {
      final k = 1 - (b.age / b.life).clamp(0.0, 1.0);
      canvas.drawCircle(Offset(b.x, b.y), 3 + b.age * 3, _bubblePaint..color = b.color.withValues(alpha: 0.75 * k));
    }
  }

  /// The dust puffs (feet space: they stay where they were made in the world).
  void _drawDust(Canvas canvas, Fighter f, double side) {
    if (_dust.isEmpty) return;
    for (final d in _dust) {
      final k = d.age / d.life, r = d.r * (1 + 1.5 * k);
      final c = Offset((d.x - f.position.x) * side / fighterScale, (d.y - f.position.y) / fighterScale);
      _effects.reset();
      for (var i = 0; i < 6; i++) {
        final a = i * pi / 3 + d.r; // (each turned a little differently)
        final q = c + Offset(cos(a) * r, sin(a) * r);
        i == 0 ? _effects.moveTo(q.dx, q.dy) : _effects.lineTo(q.dx, q.dy);
      }
      _effects.close();
      canvas.drawPath(_effects, _dustPaint..color = d.color.withValues(alpha: 0.75 * d.opacity * (1 - k)));
    }
  }

  /// Three short speed lines streaming behind a dashing fighter (figure space, the floor at 0).
  void _drawSpeedLines(Canvas canvas) {
    for (var i = 0; i < 3; i++) {
      final y = -50.0 - i * 34, flick = (clock * 9 + i * 0.37) % 1; // each runs backwards and starts again
      final x0 = -34 - flick * 40, len = 26 + 10 * (i % 2);
      canvas.drawLine(Offset(x0, y), Offset(x0 - len, y), _speedLine..color = Color.fromRGBO(255, 255, 255, 0.55 * (1 - flick)));
    }
  }

  /// Stunned by a blocked punch: three small folded paper stars circling the head (figure space, lifted):
  /// pale yellow, with dark creases from the middle to each point.
  void _drawDizzyStars(Canvas canvas, FoldedJoints j, FoldedPose p) {
    final centre = j.neck + rot(0, -32, p.lean + p.head);
    _effects.reset();
    _creases.reset();
    for (var i = 0; i < 3; i++) {
      final a = clock * 2 * pi * 1.4 + i * 2 * pi / 3;
      final c = centre + Offset(cos(a) * 24, sin(a) * 7);
      final r = sin(a) > 0 ? 8.0 : 6.4; // smaller behind the head
      final turn = a * 40;
      for (var k = 0; k < 4; k++) {
        final o = rot(0, -r, k * 90.0 + turn), m1 = rot(2.2, -2.2, k * 90.0 + turn), m2 = rot(-2.2, -2.2, k * 90.0 + turn);
        _effects.addPolygon([c + m2, c + o, c + m1, c], true);
        _creases
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + o.dx, c.dy + o.dy);
      }
    }
    canvas.drawPath(_effects, _star..color = _dizzyColor);
    canvas.drawPath(_creases, body.crease);
  }

  /// The block shield: a pale folded paper hexagon just in front of the
  /// forearms (it follows them as they rise). Its paper is see-through
  /// ([shieldOpacity]), its pale creases stronger so it reads at booth size; a
  /// blocked hit lights it up white for a moment.
  void _drawShield(Canvas canvas, FoldedJoints j, FoldedPose p) {
    final cx = _shieldCentre(j, p), cy = j.pelvis.dy - 10;
    final k = _shieldShown, flash = shieldFlash;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(0.55 + 0.45 * k, k); // folds out from a crease along its middle
    const bounds = Rect.fromLTRB(-shieldHalfWidth - 2, -shieldHalfHeight - 2, shieldHalfWidth + 2, shieldHalfHeight + 2);
    canvas.saveLayer(bounds, _shieldLayer..color = Color.fromRGBO(0, 0, 0, k * (shieldOpacity + (0.9 - shieldOpacity) * flash)));
    for (final facet in body.shield.facets) {
      canvas.drawPath(facet.path, flash > 0.35 ? _flash : facet.paint);
    }
    canvas.restore(); // (the layer)
    final crease = body.shieldCrease; // pale creases: the arenas are mostly dark, so ink ones read as grey glass
    crease.color = crease.color.withValues(alpha: (0.85 + 0.15 * flash) * k);
    canvas.drawPath(body.shield.creases, crease);
    canvas.restore();
  }

  /// The shield's middle (x, skeleton units): just past the front forearm and fist.
  double _shieldCentre(FoldedJoints j, FoldedPose p) => max(max(j.elbowF.dx, j.handF.dx), j.fistTip(p).dx) + shieldGap + shieldHalfWidth;

  /// The shield's back corners (x, skeleton units, fully folded out; for the tests).
  double get shieldBackEdge {
    final p = spring.current;
    return _shieldCentre(FoldedJoints(p), p) - shieldHalfWidth;
  }

  /// Where every part goes this frame (draw order from parts() in the
  /// reference), and the outlines for the two soft shadows.
  void _place(FoldedJoints j, FoldedPose p) {
    _count = 0;
    _outline.reset();
    _armOutline.reset();
    final b = body, fl = flap.value;

    void put(FoldedPart part, Offset at, double angle, {double stretch = 1, bool frontArm = false, bool lower = false}) {
      final pl = _placed[_count++]!
        ..part = part
        ..x = at.dx
        ..y = at.dy
        ..angle = angle
        ..stretch = stretch
        ..lower = lower
        ..frontArm = frontArm;
      final r = angle * pi / 180, c = cos(r), s = sin(r);
      _matrix
        ..[0] = c
        ..[1] = s
        ..[4] = -s * stretch
        ..[5] = c * stretch
        ..[10] = 1
        ..[12] = pl.x
        ..[13] = pl.y
        ..[15] = 1;
      _outline.addPath(part.outline, Offset.zero, matrix4: _matrix);
      if (frontArm) _armOutline.addPath(part.outline, Offset.zero, matrix4: _matrix);
    }

    // Back arm, back leg, front leg (a limb's space turns by minus its angle, a foot's by plus).
    put(b.upperArmB[litSide(p.uaB)]!, j.shoulderB, -p.uaB);
    put(b.forearmB[litSide(p.faB)]!, j.elbowB, -p.faB);
    put(b.fistB, j.handB, -p.faB);
    put(b.thighB[litSide(p.thB)]!, j.hipB, -p.thB, lower: true);
    put(b.shinB[litSide(p.shB)]!, j.kneeB, -p.shB, lower: true);
    put(b.footB, j.ankleB, p.footB, lower: true);
    put(b.thighF[litSide(p.thF)]!, j.hipF, -p.thF, lower: true);
    put(b.shinF[litSide(p.shF)]!, j.kneeF, -p.shF, lower: true);
    put(b.footF, j.ankleF, p.footF, lower: true);
    // Torso, then the belt: the tails and skirt panels trail with the flap.
    put(b.torso, j.pelvis, p.lean);
    final fa = p.lean + fl, ta = p.lean + fl * 2.2;
    put(b.belt.tailLow, j.pelvis, ta, lower: true);
    put(b.belt.tailHigh, j.pelvis, ta * 0.8, lower: true);
    put(b.belt.panelBack, j.pelvis, fa, lower: true);
    put(b.belt.panelMiddle, j.pelvis, fa * 0.7 + p.lean * 0.3, lower: true);
    put(b.belt.panelFront, j.pelvis, fa, lower: true);
    put(b.belt.band, j.pelvis, p.lean, lower: true);
    put(b.belt.knot, j.pelvis, p.lean, lower: true);
    final a = p.lean + p.head;
    final ember = b.emberHead, crown = b.crownHead;
    if (crown != null) {
      // Moss and Violet: what sits behind the head (leaves, hood) lagging a little with the flap; then the head and eye.
      final lag = a + fl * 1.2;
      put(crown.neck, j.neck, a);
      for (final part in crown.behind) {
        put(part, j.neck, lag);
      }
      put(crown.head, j.neck, a);
      put(crown.eye, j.neck, a);
    } else if (ember != null) {
      // Ember: the crest spikes behind the head, lagging with the flap; then the head and the slash eye.
      final crest = a + fl * 1.8;
      put(ember.neck, j.neck, a);
      put(ember.crestHigh, j.neck, crest);
      put(ember.crestLow, j.neck, crest);
      put(ember.head, j.neck, a);
      put(ember.eye, j.neck, a);
    } else {
      // Prism: head, then the headband and its two tails.
      final h = b.head!, tails = a + fl * 2.4;
      put(h.neck, j.neck, a);
      put(h.ear, j.neck, a);
      put(h.head, j.neck, a);
      put(h.eye, j.neck, a);
      put(h.bandTailLow, j.neck, tails);
      put(h.bandTailHigh, j.neck, tails * 0.85);
      put(h.band, j.neck, a);
    }
    // The front arm last, so a punch is never hidden. Its two bones stretch with ext.
    put(b.upperArmF[litSide(p.uaF)]!, j.shoulderF, -p.uaF, stretch: p.ext, frontArm: true);
    put(b.forearmF[litSide(p.faF)]!, j.elbowF, -p.faF, stretch: p.ext, frontArm: true);
    put(b.fistF, j.handF, -p.faF, frontArm: true);
  }
}
