import 'dart:math';
import 'dart:ui';

import 'follow_camera.dart';

// Task 9.1: a more dramatic camera. Everything that moves the view on top of the follow camera lives here, with
// all its numbers: the shake ("trauma"), the kick in the direction of a force, zoom punches, the KO slow motion,
// the final 10 seconds' creep-in, and the white flash and dark screen edge. Task 10.3: blasts (grenade, mine,
// air strike, missile, a booth breaking, gas catching fire) shake much harder and longer than punches.
// Only rules and numbers (no drawing, no game objects), so the tests can drive it with plain values.

/// Where the SCREEN SHAKE setting is kept in the browser's storage.
const String shakeSettingKey = 'rf_shake';

/// The SCREEN SHAKE setting (saved as [shakeSettingKey]): FULL, LOW (half trauma, no tilt, no zoom punches, no blast hit
/// stop) or OFF (no shake, kick, zoom punch, white flash, controller rumble or blast hit stop; the KO slow motion and
/// the blasts' shockwave ring stay).
enum ShakeLevel {
  off,
  low,
  full;

  String get label => name.toUpperCase();

  /// How much of each event's trauma (and rumble) gets through.
  double get factor => switch (this) { off => 0, low => 0.5, full => 1 };
}

/// What happened, for [CameraFx.event]: each its own trauma (see [CameraFx.traumaFor]).
enum CameraEvent {
  hit, // a punch or stick hit
  koHit, // ...that knocked them out (added on top of [hit])
  block,
  shove,
  dashIntoWall,
  wallHit,
  wallBreak,
  blast, // a grenade or mine blast that caught someone (or [blastMiss])
  blastMiss,
  airStrikeBlast,
  droneBlast, // a quadcopter crashing (Task 10.9: a small blast)
  missileBlast,
  boothBreak,
  highLanding, // landing from a fall of more than [CameraFx.highFall]
  spring,
  fireCatches,
  splash, // the sea or lava
}

class CameraFx {
  // --- Shake (trauma) ---
  static const double traumaDrain = 1.5; // trauma drains this much a second...
  static const double blastDrain = 1.0; // ...a blast's more slowly (its own pool, [blastTrauma]): a big boom shakes ~1 s
  static const double maxShake = 40; // the shake at trauma 1, in screen pixels (world pixels at zoom 1)...
  static const double maxTilt = 2.5 * pi / 180; // ...and its tilt (2.5 degrees)
  static const double shakeHz = 18; // how fast the shake moves (smooth waves, not a new random spot each frame)
  static const double blastReach = 1600; // a blast this far from the middle of the view shakes nothing (less on the way)...
  static const double onScreenShare = 0.5; // ...but one on screen shakes at least this much of its full amount
  static const double demoShare = 0.6; // the title's demo: this much of everything
  static const double sawRumble = 0.12; // a chainsaw cutting keeps the trauma at least this high

  /// Each event's trauma (added, capped at 1).
  static double traumaFor(CameraEvent e) => switch (e) {
        CameraEvent.hit => 0.35,
        CameraEvent.koHit => 0.25,
        CameraEvent.block => 0.12,
        CameraEvent.shove => 0.2,
        CameraEvent.dashIntoWall => 0.15,
        CameraEvent.wallHit => 0.15,
        CameraEvent.wallBreak => 0.45,
        CameraEvent.blast => 0.9,
        CameraEvent.blastMiss => 0.6,
        CameraEvent.airStrikeBlast => 0.85,
        CameraEvent.droneBlast => 0.45,
        CameraEvent.missileBlast => 1.0,
        CameraEvent.boothBreak => 0.9,
        CameraEvent.highLanding => 0.15,
        CameraEvent.spring => 0.1,
        CameraEvent.fireCatches => 0.4,
        CameraEvent.splash => 0.2,
      };

  static const double highFall = 300; // a landing from higher than this shakes

  /// The explosions: their trauma goes in the slower-draining pool ([blastTrauma]).
  static bool isBlast(CameraEvent e) => switch (e) {
        CameraEvent.blast || CameraEvent.blastMiss || CameraEvent.airStrikeBlast || CameraEvent.droneBlast || CameraEvent.missileBlast || CameraEvent.boothBreak || CameraEvent.fireCatches => true,
        _ => false,
      };

  // --- Hit stop on blasts (FULL only, not the demo; a knockout's own hit stop, MatchController.hitStopTime, stays) ---
  static const double blastCatchStop = 0.07; // a blast that catches a fighter freezes the game this long...
  static const double blastStop = 0.04; // ...any other on-screen blast this long

  // --- Kick (the force's direction) ---
  static const double punchKick = 14; // a hit or shove pushes the view this far (screen pixels)...
  static const double blastKick = 50; // ...a blast this far, away from its centre...
  static const double kickBack = 0.25; // ...and it springs back over this long

  // --- Zoom punches ---
  static const double blastPunch = 0.08; // a big blast: 8% closer...
  static const double koPunch = 0.06; // ...a knockout hit 6%...
  static const double punchIn = 0.06; // ...in over this long...
  static const double punchOut = 0.35; // ...and back over this long
  static const double keepInView = 24; // the punches, the creep-in and the slow motion keep both fighters (and a station's shot) this far inside the view

  // --- KO slow motion (the round's deciding knockout) ---
  static const double slowSpeed = 0.3; // the game runs at 30%...
  static const double slowTime = 0.45; // ...for this long (real time)...
  static const double slowRamp = 0.2; // ...then back to full speed over this long
  static const double slowZoom = 0.06; // the view eases 6% closer...
  static const double slowPull = 0.2; // ...and this much of the way towards the knockout...
  static const double slowCamIn = 0.35; // ...in over this long (real time; gently, not a jump)...
  static const double slowCamOut = 0.45; // ...and back out over this long once the slow motion ends

  /// The real time the slow motion adds to the round's end (the game's time runs slower meanwhile): about 0.39 s.
  static const double slowExtra = slowTime * (1 - slowSpeed) + slowRamp * (1 - slowSpeed) / 2;

  /// Off only for tests that time animations after a knockout in game seconds.
  static bool slowMotionOn = true;

  // --- Flash and dark edge ---
  static const double flashPeak = 0.35; // the white flash at its brightest (opacity): a blast that caught someone...
  static const double blastFlash = 0.2; // ...any other on-screen blast...
  static const double koFlash = 0.25; // ...a round's deciding knockout...
  static const double flashTime = 0.08; // ...gone after this long
  static const double vignettePeak = 0.6; // the dark screen edge at its darkest...
  static const double vignetteIn = 0.04; // ...in this fast...
  static const double vignetteOut = 0.4; // ...out over this long
  // --- The shockwave ring (every blast; drawn whatever SCREEN SHAKE says: it isn't motion) ---
  static const double ringScale = 2.5; // it grows to this many times the blast's radius...
  static const double ringTime = 0.25; // ...in this long, fading out

  // --- The final 10 seconds ---
  static const double finalTime = 10; // from here on...
  static const double finalCreep = 0.06; // ...the view creeps in, 6% closer by 0 s...
  static const double finalVignette = 0.22; // ...with a faint dark edge...
  static const int ticks = 5; // ...and a tick at each of the last 5 seconds
  static const double timerPulse = 0.25; // the timer grows by this much at each second, easing back over it

  /// The SCREEN SHAKE setting.
  ShakeLevel level = ShakeLevel.full;

  /// The title's demo is playing (it gets [demoShare] of everything).
  bool demo = false;

  /// 0..1: how shaken the view is now by punches, landings...; events add to it and it drains at [traumaDrain].
  double trauma = 0;

  /// 0..1: the blasts' shake ([isBlast]); it drains more slowly, at [blastDrain]. The view shakes by [shake].
  double blastTrauma = 0;

  /// Both together (at most 1): what the shake and the tilt follow.
  double get shake => min(1, trauma + blastTrauma);

  double _time = 0; // the shake's own clock (smooth waves)
  final double _phase; // where in its waves the shake starts (different each game)
  Offset _kick = Offset.zero; // screen pixels, springing back
  double _punchPeak = 0, _punchAge = double.infinity;
  double _flashAge = double.infinity, _vignetteAge = double.infinity, _flashPeak = flashPeak;
  double _slowAge = double.infinity; // real seconds since the slow motion started
  Offset? _slowSpot;

  CameraFx({Random? random}) : _phase = (random ?? Random()).nextDouble() * 100;

  double get _share => level.factor * (demo ? demoShare : 1);

  /// [e] happened: its trauma ([traumaFor]). At [at] (a blast's centre) with the view's middle at [viewCentre]:
  /// less the further it is, nothing from [blastReach] away; [onScreen]: at least [onScreenShare] of it.
  void event(CameraEvent e, {Offset? at, Offset? viewCentre, bool onScreen = false}) =>
      addTrauma(traumaFor(e), at: at, viewCentre: viewCentre, onScreen: onScreen, blast: isBlast(e), cap: pileCap(e));

  /// Events that come in quick runs (an air strike's 8 blasts in about 2 s): each shakes as much as ever, but they
  /// never pile up past one's own trauma (null: capped only at 1, as before). Their kicks likewise stop adding up past
  /// [blastKick] (see [kick]).
  static double? pileCap(CameraEvent e) => e == CameraEvent.airStrikeBlast ? traumaFor(e) : null;

  /// How much of a blast at [at] reaches a view centred at [viewCentre]: less the further it is ([blastReach]), but at
  /// least [onScreenShare] if it is [onScreen].
  static double distanceShare(Offset at, Offset viewCentre, {bool onScreen = false}) {
    final k = (1 - (at - viewCentre).distance / blastReach).clamp(0.0, 1.0);
    return onScreen ? max(onScreenShare, k) : k;
  }

  /// Add [amount] of trauma (times the setting and the demo's share; less far from the view, see [event]); capped at 1.
  /// [blast]: to the slower pool, [blastTrauma].
  /// [cap]: added only up to this much (times the setting and the demo's share; what's already there stays).
  void addTrauma(double amount, {Offset? at, Offset? viewCentre, bool onScreen = false, bool blast = false, double? cap}) {
    var a = amount * _share;
    if (at != null && viewCentre != null) a *= distanceShare(at, viewCentre, onScreen: onScreen);
    final top = cap == null ? 1.0 : min(1.0, cap * _share);
    if (blast) {
      blastTrauma = max(blastTrauma, min(top, blastTrauma + a));
    } else {
      trauma = max(trauma, min(top, trauma + a));
    }
  }

  /// The hit stop for a blast ([caught]: it caught a fighter; else one on screen): FULL only, never in the demo.
  double blastHitStop({required bool caught}) => level != ShakeLevel.full || demo ? 0 : (caught ? blastCatchStop : blastStop);

  /// Keep the trauma at least [floor] (a running chainsaw cutting: a constant light rumble).
  void holdTrauma(double floor) => trauma = max(trauma, floor * _share);

  /// The view pushed [size] screen pixels along [direction] (any length; zero does nothing), springing back.
  /// [cap]: the kick left over plus this one stays within this many pixels (an air strike's run of blasts).
  void kick(Offset direction, double size, {double? cap}) {
    final d = direction.distance;
    if (d < 1e-9 || level == ShakeLevel.off) return;
    _kick += direction / d * size * (demo ? demoShare : 1) * (level == ShakeLevel.low ? 0.5 : 1);
    if (cap != null && _kick.distance > cap) _kick = _kick / _kick.distance * cap;
  }

  /// A quick zoom in of [amount] (0.04 = 4%) that eases back. Not on LOW or OFF.
  void punch(double amount) {
    if (level != ShakeLevel.full) return;
    final now = punchNow;
    _punchPeak = max(now, amount * (demo ? demoShare : 1));
    _punchAge = 0;
  }

  /// The white flash (at [peak]) and the dark screen edge (a blast on screen, a round's deciding knockout). The flash
  /// only with SCREEN SHAKE on; the edge always.
  void flash({double peak = koFlash}) {
    if (level != ShakeLevel.off) {
      _flashPeak = flashAlpha > 0 ? max(peak, _flashPeak) : peak; // (two at once: the brighter)
      _flashAge = 0;
    }
    _vignetteAge = 0;
  }

  /// The round's deciding knockout at [spot]: the slow motion starts (see [timeScale]).
  void slowMotion(Offset spot) {
    if (!slowMotionOn) return;
    _slowAge = 0;
    _slowSpot = spot;
  }

  /// Stop everything at once (the demo stopped, a menu): no shake, kick, punch, flash or slow motion left.
  void clear() {
    trauma = blastTrauma = 0;
    _kick = Offset.zero;
    _punchAge = _flashAge = _vignetteAge = _slowAge = double.infinity;
    _slowSpot = null;
  }

  /// Move on [dt] seconds of game time (0 when paused: everything holds) and [realDt] of real time (the slow motion
  /// runs on real time, so it lasts the same whatever it slows down).
  void update(double dt, {double? realDt}) {
    _slowAge += realDt ?? dt;
    if (dt <= 0) return;
    _time += dt;
    trauma = max(0, trauma - traumaDrain * dt);
    blastTrauma = max(0, blastTrauma - blastDrain * dt);
    _kick *= exp(-3 * dt / kickBack); // (95% of the way back after [kickBack])
    _punchAge += dt;
    _flashAge += dt;
    _vignetteAge += dt;
  }

  // --- What it shows now ---

  /// How much of the game's time runs this frame: [slowSpeed] during the slow motion, easing back over [slowRamp].
  double get timeScale {
    if (_slowAge < slowTime) return slowSpeed;
    if (_slowAge < slowTime + slowRamp) return slowSpeed + (1 - slowSpeed) * (_slowAge - slowTime) / slowRamp;
    return 1;
  }

  /// The slow motion is on (or easing back).
  bool get slowing => _slowAge < slowTime + slowRamp;

  /// 0..1: how far the slow motion's camera move is in: eases in over [slowCamIn], holds, and eases back out over
  /// [slowCamOut] from the end of [slowTime] (real time).
  double get slowWeight {
    if (_slowSpot == null || _slowAge >= slowTime + slowCamOut) return 0;
    final inW = (_slowAge / slowCamIn).clamp(0.0, 1.0);
    final outW = _slowAge < slowTime ? 1.0 : 1 - (_slowAge - slowTime) / slowCamOut;
    return _ease(min(inW, outW));
  }

  Offset? get slowSpot => slowWeight > 0 ? _slowSpot : null;

  /// The shake's size now: [shake] squared times [maxShake] (screen pixels).
  double get shakeSize => shake * shake * maxShake;

  /// The shake's offset now (screen pixels): smooth waves at about [shakeHz], [shakeSize] at most each way.
  Offset get shakeOffset {
    final s = shakeSize;
    if (s <= 0) return Offset.zero;
    final t = _time * shakeHz * 2 * pi + _phase;
    return Offset(s * (0.6 * sin(t) + 0.4 * sin(1.7 * t + 1.3)), s * (0.6 * sin(1.1 * t + 2.1) + 0.4 * sin(2.3 * t + 0.4)));
  }

  /// The tilt now (radians): FULL only.
  double get tilt {
    final k = shake;
    if (level != ShakeLevel.full || k <= 0) return 0;
    return k * k * maxTilt * sin(_time * shakeHz * 2 * pi * 0.8 + _phase * 2);
  }

  /// The kick now (screen pixels).
  Offset get kickOffset => _kick;

  /// The zoom punch now (0.04 = 4% closer).
  double get punchNow {
    if (_punchAge < punchIn) return _punchPeak * _punchAge / punchIn;
    if (_punchAge < punchIn + punchOut) return _punchPeak * (1 - _ease((_punchAge - punchIn) / punchOut));
    return 0;
  }

  /// The white flash's opacity now.
  double get flashAlpha => _flashAge < flashTime ? _flashPeak * (1 - _flashAge / flashTime) : 0;

  /// The dark edge's strength now (0..1, times [vignettePeak] when drawn), from a flash.
  double get vignetteNow {
    if (_vignetteAge < vignetteIn) return vignettePeak * _vignetteAge / vignetteIn;
    if (_vignetteAge < vignetteIn + vignetteOut) return vignettePeak * (1 - (_vignetteAge - vignetteIn) / vignetteOut);
    return 0;
  }

  /// The final seconds' creep-in for [timeLeft] seconds of the round left: 0 until [finalTime], [finalCreep] at 0.
  static double creepFor(double timeLeft) => timeLeft >= finalTime ? 0 : finalCreep * (1 - timeLeft.clamp(0.0, finalTime) / finalTime);

  /// The timer's size at [timeLeft] in the final seconds: it grows at each whole second and eases back (1 otherwise).
  static double timerScaleFor(double timeLeft) {
    if (timeLeft >= finalTime || timeLeft <= 0) return 1;
    final into = timeLeft.ceil() - timeLeft; // 0 just as a new second shows, nearly 1 just before the next
    return 1 + timerPulse * (1 - _ease((into / 0.5).clamp(0.0, 1.0)));
  }

  /// The timer is in its yellow half of the second (the first half of each of the final seconds).
  static bool timerYellowFor(double timeLeft) => timeLeft < finalTime && timeLeft > 0 && timeLeft.ceil() - timeLeft < 0.5;

  /// The closest the view (centred at [centre]) may zoom while every box in [keep] stays [keepInView] (screen
  /// pixels) inside it; never less than [floor] (the normal view's zoom: the effects only ever add to it).
  static double zoomKeeping(Offset centre, List<Rect> keep, double floor) {
    var z = double.infinity;
    for (final r in keep) {
      final dx = max((r.left - centre.dx).abs(), (r.right - centre.dx).abs());
      final dy = max((r.top - centre.dy).abs(), (r.bottom - centre.dy).abs());
      // (half the view, less the margin, must reach the furthest edge: (view / 2 - keepInView) / z >= d)
      if (dx > 0) z = min(z, (FollowCamera.viewWidth / 2 - keepInView) / dx);
      if (dy > 0) z = min(z, (FollowCamera.viewHeight / 2 - keepInView) / dy);
    }
    return max(floor, z);
  }

  static double _ease(double t) => t * t * (3 - 2 * t); // smooth both ends
}
