import 'gamepad_stub.dart' if (dart.library.js_interop) 'gamepad_web.dart' show pageHasFocus, playRumble, stopRumble;

// Task 9.1: controller rumble on big moments, only on the pad of the fighter it happens to. All the rules live here in
// plain Dart; gamepad_web.dart talks to the browser (vibrationActuator.playEffect('dual-rumble')), gamepad_stub.dart
// does nothing outside a browser. A pad or browser without it does nothing, and nothing here ever throws.

/// Plays a rumble on the pad in browser slot [pad]: [strong] and [weak] motors 0..1 for [ms] milliseconds.
typedef RumblePlayer = void Function(int pad, double strong, double weak, int ms);

/// Stops any rumble on the pad in slot [pad].
typedef RumbleStopper = void Function(int pad);

/// One kind of rumble: how hard each motor goes and for how long.
class RumbleKind {
  const RumbleKind(this.strong, this.weak, this.seconds);
  final double strong, weak, seconds;
}

class Rumble {
  Rumble({RumblePlayer? player, RumbleStopper? stopper, bool Function()? hasFocus})
      : _player = player ?? playRumble,
        _stopper = stopper ?? stopRumble,
        _hasFocus = hasFocus ?? pageHasFocus;

  // --- Tuning numbers ---
  static const hit = RumbleKind(0.9, 0.6, 0.15); // getting hit
  static const landed = RumbleKind(0.0, 0.45, 0.08); // landing a hit
  static const block = RumbleKind(0.0, 0.35, 0.06); // blocking one
  static const blast = RumbleKind(1.0, 0.8, 0.4); // caught in a blast (one on screen: weaker with distance)
  static const ko = RumbleKind(1.0, 1.0, 0.4); // knocked out
  static const booth = RumbleKind(1.0, 0.8, 0.4); // the booth breaks with you inside
  static const saw = RumbleKind(0.12, 0.35, 0.15); // a chainsaw running in your hands: a light, steady buzz, renewed every [sawEvery]
  static const sawCut = RumbleKind(0.35, 0.6, 0.15); // ...stronger for as long as it cuts something (a wall, a block, a booth, a drone, a fighter)
  static const sawStart = RumbleKind(0.4, 0.5, 0.1); // the kick as it starts up
  static const double sawEvery = 0.1;
  static const double blastReach = 1600; // a blast rumbles less the further it is from a fighter, down to...
  static const double blastMinShare = 0.2; // ...this much for any fighter on screen (the game asks only for those)

  final RumblePlayer _player;
  final RumbleStopper _stopper;
  final bool Function() _hasFocus;

  /// The CONTROLLER RUMBLE setting (saved as [settingKey], ON at first): OFF, no rumble at all; ON, full strength.
  /// (It used to follow SCREEN SHAKE; it is its own setting now.)
  bool enabled = true;

  /// Where the CONTROLLER RUMBLE setting is kept in the browser ('on' or 'off').
  static const String settingKey = 'rf_rumble';

  /// A short buzz to feel the setting just turned ON (on the menu, where rumble is otherwise never allowed).
  static const sample = RumbleKind(0.5, 0.6, 0.18);

  /// Rumbling is allowed now (a round being fought by people; not paused, a menu, the round's end or the demo).
  /// Turning it off stops every pad at once.
  bool get allowed => _allowed;
  set allowed(bool on) {
    if (_allowed && !on) stopAll();
    _allowed = on;
  }

  bool _allowed = false;
  final Map<int, double> _until = {}; // each pad's rumble: when it ends (on [_clock])
  final Map<int, double> _strength = {}; // ...and how strong it is (a weaker one doesn't cut a stronger one short)
  double _clock = 0;
  final Map<int, double> _sawLeft = {}; // each pad's chainsaw buzz: seconds until it is renewed (two saws at once both buzz)
  final Set<int> _sawCutting = {}; // the pads whose chainsaw was cutting at its last renewal

  /// Move the clock on [dt] (real time). The page lost focus: everything stops.
  void update(double dt) {
    _clock += dt;
    _sawLeft.updateAll((_, left) => left - dt);
    _until.removeWhere((_, end) => end <= _clock);
    _strength.removeWhere((pad, _) => !_until.containsKey(pad));
    if (_until.isNotEmpty && !_focused) stopAll();
  }

  bool get _focused {
    try {
      return _hasFocus();
    } catch (_) {
      return true;
    }
  }

  /// [kind] on each of [pads] (the fighter's pads; none for a keyboard player), at [share] of its strength.
  void play(List<int> pads, RumbleKind kind, {double share = 1}) {
    if (!_allowed || pads.isEmpty || !enabled || !_focused) return;
    final k = share.clamp(0.0, 1.0);
    final strong = kind.strong * k, weak = kind.weak * k;
    if (strong <= 0 && weak <= 0) return;
    final power = strong + weak;
    for (final pad in pads) {
      if ((_until[pad] ?? 0) > _clock && (_strength[pad] ?? 0) > power) continue; // a stronger one is still going
      _until[pad] = _clock + kind.seconds;
      _strength[pad] = power;
      try {
        _player(pad, strong, weak, (kind.seconds * 1000).round());
      } catch (_) {}
    }
  }

  /// A blast [distance] away from a fighter on [pads] ([caught]: it caught them, the full [blast]; otherwise weaker
  /// with distance, never under [blastMinShare]).
  void blastNear(List<int> pads, double distance, {bool caught = false}) =>
      play(pads, blast, share: caught ? 1 : (1 - distance / blastReach).clamp(blastMinShare, 1.0) * 0.8);

  /// Call every frame a chainsaw runs in the hands of the fighter on [pads] ([cutting]: it is cutting something now):
  /// the buzz on those pads only, renewed every [sawEvery] (each pad on its own clock), stronger while it cuts (at once
  /// when it starts cutting).
  void sawRunning(List<int> pads, {bool cutting = false}) {
    for (final pad in pads) {
      final startsCutting = cutting && !_sawCutting.contains(pad);
      if ((_sawLeft[pad] ?? 0) > 0 && !startsCutting) continue;
      _sawLeft[pad] = sawEvery;
      cutting ? _sawCutting.add(pad) : _sawCutting.remove(pad);
      play([pad], cutting ? sawCut : saw);
    }
  }

  /// A chainsaw starting up in the hands of the fighter on [pads]: a short kick.
  void sawStarted(List<int> pads) => play(pads, sawStart);

  /// The setting was just turned ON on the menu by the controller in slot [pad]: a short buzz there, even though
  /// rumble is otherwise only allowed in a fight.
  void playSample(int pad) {
    if (!enabled || !_focused) return;
    try {
      _player(pad, sample.strong, sample.weak, (sample.seconds * 1000).round());
    } catch (_) {}
  }

  /// Every pad still rumbling stops.
  void stopAll() {
    for (final pad in [..._until.keys]) {
      try {
        _stopper(pad);
      } catch (_) {}
    }
    _until.clear();
    _strength.clear();
    _sawLeft.clear();
    _sawCutting.clear();
  }

  /// The pads rumbling now (the tests).
  Iterable<int> get rumbling => _until.keys;
}
