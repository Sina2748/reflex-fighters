import 'dart:math' show min;
import 'dart:ui' show Offset;

import 'controls.dart' show HeldButtons;
import 'gamepad_stub.dart' if (dart.library.js_interop) 'gamepad_web.dart' show readGamepads;
import 'menu.dart' show GameMode;
import 'screens.dart' show FlowKey;

// Task 8.0: play with a game controller (a DualShock 4, an Xbox pad: anything the
// browser gives the "standard" button layout).
//
// The browser sends no "button went down" events we can rely on, so the game
// reads every controller once per frame ([Gamepads.update]) and compares with
// the frame before. All the rules live here, in plain Dart, so the tests can
// drive them with made-up controller snapshots; gamepad_web.dart only reads
// the real ones (gamepad_stub.dart gives none outside a browser).

/// Pushing the stick up past the dead zone jumps (like W). Set to false if people jump by accident.
const bool stickJumps = true;

/// In 2 PLAYERS with just one controller: it plays this player (1 Prism, 2 Ember); the other keeps the keys.
const int oneControllerPlays = 1;

/// One controller as read this frame.
class PadSnapshot {
  const PadSnapshot({required this.index, this.buttons = const [], this.axes = const [], this.id = ''});

  /// What the browser calls it (Gamepad.id), e.g. "Wireless Controller (STANDARD GAMEPAD Vendor: 054c ...)".
  final String id;

  /// The browser's slot number for it (the lowest connected one is the first controller).
  final int index;

  /// Each button: pressed or not (the "standard" layout's numbers, see [PadButton]).
  final List<bool> buttons;

  /// The sticks, -1 to 1: 0 the left stick's left/right, 1 its up/down (up is negative).
  final List<double> axes;

  bool button(int i) => i >= 0 && i < buttons.length && buttons[i];
  double axis(int i) => i >= 0 && i < axes.length ? axes[i] : 0;
}

/// Which buttons a pad has printed on it: the labels its chips show (Task 8.1 tidy).
enum PadStyle {
  playStation,
  xbox,
  nintendo;

  /// From a pad's id: "Xbox" or "XInput" is Xbox; "Nintendo", "Switch", "Joy-Con", "Pro Controller" or
  /// Nintendo's vendor number (057e) is Nintendo; anything else (PlayStation, unknown) shows PlayStation labels.
  static PadStyle fromId(String id) {
    final s = id.toLowerCase();
    if (s.contains('xbox') || s.contains('xinput')) return xbox;
    if (s.contains('nintendo') || s.contains('switch') || s.contains('joy-con') || s.contains('pro controller') || s.contains('057e')) {
      return nintendo;
    }
    return playStation;
  }
}

/// The "standard" layout's button numbers (DualShock names; Xbox: A, B, X, Y...).
abstract final class PadButton {
  static const cross = 0;
  static const circle = 1;
  static const square = 2;
  static const triangle = 3;
  static const l1 = 4;
  static const r1 = 5;
  static const share = 8;
  static const options = 9;
  static const dpadUp = 12;
  static const dpadDown = 13;
  static const dpadLeft = 14;
  static const dpadRight = 15;
  static const touchpad = 17;
}

/// What the controller's buttons mean, in a match and on the menus.
enum PadAction {
  left, // D-pad or stick
  right,
  up,
  down, // also "throw the item away" (just pressed) and "get into a station" (held)
  jump, // Cross, D-pad up, or the stick up (if [stickJumps])
  attack, // Square
  block, // Triangle or R1
  dash, // Circle or L1
  choose, // Cross or Square (menus)
  back, // Circle or Options (menus)
  pause, // Options (in a match)
  controls, // Share or the touchpad click
  music, // Triangle (Y on Xbox) alone, on the title: the demo's music off / on (it does nothing else there)
}

/// One controller this frame: what it holds, what just went down, and the menu repeats.
class PadFrame {
  PadFrame(this.index, this.held, this.pressed, this.repeated, {required this.anyPress, this.stick});

  /// The left stick past the dead zone, as a direction (x right, y down), or null.
  final Offset? stick;

  final int index;
  final Set<PadAction> held;

  /// Went down this frame (nothing on the frame a controller first shows up: that press only wakes it up).
  final Set<PadAction> pressed;

  /// Directions held long enough on a menu to repeat this frame.
  final Set<PadAction> repeated;

  /// Any button at all went down this frame (or the stick crossed the dead zone): resets the idle timers.
  final bool anyPress;
}

class Gamepads {
  Gamepads({List<PadSnapshot> Function()? reader}) : _reader = reader ?? readGamepads;

  // --- Tuning numbers ---
  static const double deadZone = 0.5; // the stick counts as pushed past this (a resting stick drifts a little)
  static const double repeatDelay = 0.4; // a direction held on a menu repeats after this long...
  static const double repeatEvery = 0.12; // ...then this often
  static const double hintTime = 4; // "Controller 1 connected" stays on the main menu this long (counted only while it shows)

  final List<PadSnapshot> Function() _reader;

  /// The controllers this frame, the first one first.
  List<PadFrame> frames = const [];

  /// How many controllers are connected (counted even while they are ignored).
  int connected = 0;

  final Map<int, Set<PadAction>> _before = {}; // each controller's held actions last frame
  final Map<int, Map<PadAction, double>> _repeatLeft = {}; // each controller's held directions: time to the next repeat
  double _hintLeft = 0;

  static const _directions = {PadAction.up, PadAction.down, PadAction.left, PadAction.right};

  /// Read the controllers (once per frame, at the start of the game's update). [ignore]: the Test Lab
  /// panel or the arena builder is open, and the controllers count as not there. [repeat]: on a menu,
  /// held directions repeat. [hintShowing]: the main menu is up, where the "connected" hint shows (its time runs only then).
  void update(double dt, {bool ignore = false, bool repeat = false, bool hintShowing = true}) {
    List<PadSnapshot> all;
    try {
      all = [..._reader()]..sort((a, b) => a.index.compareTo(b.index));
    } catch (_) {
      all = const [];
    }
    if (all.length > connected) _hintLeft = hintTime;
    connected = all.length;
    if (hintShowing) _hintLeft = _hintLeft > dt ? _hintLeft - dt : 0;
    if (connected == 0) _hintLeft = 0;

    _ids
      ..clear()
      ..addAll({for (final p in all) p.index: p.id});
    if (!_ids.containsKey(_lastPressed)) _lastPressed = null;
    final pads = ignore ? const <PadSnapshot>[] : all;
    final seen = <int>{};
    final out = <PadFrame>[];
    for (final pad in pads) {
      seen.add(pad.index);
      final held = actionsOf(pad);
      final before = _before[pad.index];
      final pressed = before == null ? <PadAction>{} : held.difference(before);
      final anyPress = before != null && (pressed.isNotEmpty || _anyNewButton(pad, _rawBefore[pad.index]));
      _before[pad.index] = held;
      _rawBefore[pad.index] = [...pad.buttons];

      final timers = _repeatLeft.putIfAbsent(pad.index, () => {});
      final repeated = <PadAction>{};
      for (final d in _directions) {
        if (!held.contains(d) || !repeat) {
          timers.remove(d);
          continue;
        }
        if (pressed.contains(d) || !timers.containsKey(d)) {
          timers[d] = repeatDelay;
          continue;
        }
        final left = timers[d]! - dt;
        if (left <= 0) {
          repeated.add(d);
          timers[d] = left + repeatEvery;
        } else {
          timers[d] = left;
        }
      }
      final sx = pad.axis(0), sy = pad.axis(1);
      out.add(PadFrame(pad.index, held, pressed, repeated, anyPress: anyPress, stick: sx * sx + sy * sy > deadZone * deadZone ? Offset(sx, sy) : null));
      if (anyPress) _lastPressed = pad.index;
    }
    // Unplugged (or ignored): forgotten, so nothing stays held, and it starts afresh when it comes back.
    _before.removeWhere((i, _) => !seen.contains(i));
    _rawBefore.removeWhere((i, _) => !seen.contains(i));
    _repeatLeft.removeWhere((i, _) => !seen.contains(i));
    frames = out;
  }

  final Map<int, List<bool>> _rawBefore = {};
  final Map<int, String> _ids = {};
  int? _lastPressed; // the pad that pressed something most recently

  /// The labels to show: those of the pad that pressed a button most recently (or the first one connected).
  PadStyle get style {
    final id = _ids[_lastPressed] ?? (_ids.isEmpty ? null : _ids[_ids.keys.reduce(min)]);
    return id == null ? PadStyle.playStation : PadStyle.fromId(id);
  }

  static bool _anyNewButton(PadSnapshot pad, List<bool>? before) {
    for (var i = 0; i < pad.buttons.length; i++) {
      if (pad.buttons[i] && !(before != null && i < before.length && before[i])) return true;
    }
    return false;
  }

  /// What [pad]'s buttons and stick mean now.
  static Set<PadAction> actionsOf(PadSnapshot pad) {
    final x = pad.axis(0), y = pad.axis(1);
    final stickUp = y < -deadZone;
    final up = pad.button(PadButton.dpadUp) || stickUp;
    return {
      if (pad.button(PadButton.dpadLeft) || x < -deadZone) PadAction.left,
      if (pad.button(PadButton.dpadRight) || x > deadZone) PadAction.right,
      if (up) PadAction.up,
      if (pad.button(PadButton.dpadDown) || y > deadZone) PadAction.down,
      if (pad.button(PadButton.cross) || pad.button(PadButton.dpadUp) || (stickJumps && stickUp)) PadAction.jump,
      if (pad.button(PadButton.square)) PadAction.attack,
      if (pad.button(PadButton.triangle) || pad.button(PadButton.r1)) PadAction.block,
      if (pad.button(PadButton.circle) || pad.button(PadButton.l1)) PadAction.dash,
      if (pad.button(PadButton.cross) || pad.button(PadButton.square)) PadAction.choose,
      if (pad.button(PadButton.circle) || pad.button(PadButton.options)) PadAction.back,
      if (pad.button(PadButton.options)) PadAction.pause,
      if (pad.button(PadButton.share) || pad.button(PadButton.touchpad)) PadAction.controls,
      if (pad.button(PadButton.triangle)) PadAction.music,
    };
  }

  /// Any controller pressed something this frame.
  bool get anyPress => frames.any((f) => f.anyPress);

  /// The controllers that drive player [player] (1 or 2) in [mode]: in 2 PLAYERS the first controller is
  /// player 1 and the second player 2 (a lone one plays [oneControllerPlays]); in Survival all of them play 1.
  List<PadFrame> padsFor(int player, GameMode mode) {
    switch (mode) {
      case GameMode.survival:
        return player == 1 ? frames : const [];
      case GameMode.twoPlayer:
        if (frames.length == 1) return player == oneControllerPlays ? frames : const [];
        final i = player - 1;
        return i < frames.length ? [frames[i]] : const [];
      case GameMode.party:
        return const []; // (4 PLAYERS: whichever controller joined a slot drives it, see [framesOf] and party.dart)
    }
  }

  /// The labels the controller in browser slot [index] has printed on it (PlayStation if unknown).
  PadStyle styleOf(int index) => PadStyle.fromId(_ids[index] ?? '');

  /// The controller in browser slot [index] this frame (none if it isn't there).
  List<PadFrame> framesOf(int? index) => index == null ? const [] : [for (final f in frames) if (f.index == index) f];

  /// The held buttons of [pads] together, for a fighter.
  static HeldButtons heldOf(List<PadFrame> pads) {
    bool any(PadAction a) => pads.any((p) => p.held.contains(a));
    return HeldButtons(
      left: any(PadAction.left),
      right: any(PadAction.right),
      block: any(PadAction.block),
      attack: any(PadAction.attack),
      down: any(PadAction.down),
      up: any(PadAction.jump) || any(PadAction.up),
    );
  }

  /// The stick direction of the first of [pads] pushed past the dead zone, or null.
  static Offset? stickOf(List<PadFrame> pads) => pads.map((p) => p.stick).whereType<Offset>().firstOrNull;

  /// What went down this frame on [pads] together.
  static Set<PadAction> pressedOf(List<PadFrame> pads) => {for (final p in pads) ...p.pressed};

  /// The screen keys this frame, from every controller (the menus take any of them).
  /// [inFight]: the match is being played, and only Options (pause) and Share (controls) are for the
  /// screens; other presses still send [FlowKey.other], which only resets the idle timer.
  List<FlowKey> flowKeys({required bool inFight}) {
    final keys = <FlowKey>[];
    for (final f in frames) {
      final before = keys.length;
      final p = f.pressed;
      if (inFight) {
        if (p.contains(PadAction.pause)) keys.add(FlowKey.back);
        if (p.contains(PadAction.controls)) keys.add(FlowKey.controls);
      } else {
        for (final (action, key) in const [
          (PadAction.up, FlowKey.up),
          (PadAction.down, FlowKey.down),
          (PadAction.left, FlowKey.left),
          (PadAction.right, FlowKey.right),
        ]) {
          if (p.contains(action) || f.repeated.contains(action)) keys.add(key);
        }
        if (p.contains(PadAction.choose)) keys.add(FlowKey.choose);
        if (p.contains(PadAction.back)) keys.add(FlowKey.back);
        if (p.contains(PadAction.controls)) keys.add(FlowKey.controls);
      }
      if (keys.length == before && f.anyPress) keys.add(FlowKey.other);
    }
    return keys;
  }

  /// "Controller 1 connected" / "2 controllers connected", for a few seconds after one connects ('' otherwise).
  String get hint => _hintLeft <= 0
      ? ''
      : connected == 1
          ? 'Controller 1 connected'
          : '$connected controllers connected';
}
