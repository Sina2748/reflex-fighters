import 'dart:math';
import 'dart:ui';

import 'package:flutter/painting.dart' show EdgeInsets;

import 'controls.dart' show HeldButtons;

// The phone's touch buttons for 1 PLAYER (Part C): plain rules, no drawing. Which finger holds what (by pointer id,
// real multi-touch), the floating stick, the held buttons and the fresh presses, and where everything sits on a
// phone screen of a given size and safe area ([TouchLayout], in Flutter logical pixels: the same finger size on every
// phone). The widget only draws and passes the pointers on; the game reads [held] and [takePresses].

/// What a finger can be on.
enum TouchTarget { stick, attack, jump, block, dash, action, pause }

/// The one button that comes and goes above the stick.
enum TouchAction { none, getIn, drop }

/// Where the touch controls sit on a [screen] with [safe] padding (notches, rounded corners), all in logical pixels.
class TouchLayout {
  TouchLayout(this.screen, this.safe, {Offset? pauseUnder}) {
    final left = safe.left, right = screen.width - safe.right, bottom = screen.height - safe.bottom;
    stickRest = Offset(left + edge + stickBase / 2, bottom - edge - stickBase / 2);
    jump = Offset(right - buttonEdge - jumpSize / 2, bottom - buttonEdge - jumpSize / 2); // JUMP in the corner...
    attack = jump + const Offset(0, -(jumpSize / 2 + gap + attackSize / 2)); // ...ATTACK straight above it, 10 apart
    block = jump + const Offset(-(jumpSize / 2 + gap + 2 + buttonSize / 2), 0);
    dash = jump + const Offset(-dashIn, -dashIn);
    action = stickRest + const Offset(0, -(stickBase / 2 + gap + actionSize / 2)); // 10 above the stick
    final p = pauseUnder ?? pauseSpot(screen);
    pause = Offset(max(left + pauseSize / 2 + 8, p.dx), max(safe.top + pauseSize / 2 + 8, p.dy));
  }

  /// Where PAUSE goes: under the PRISM label, the view point (70, 118) on a [screen] of this size (the 1280 x 720 view
  /// fitted in it and centred, as the game's camera does). Worked out from the size itself, not from the camera: when
  /// the phone turns, the layer is built before the game hears of its new size.
  static Offset pauseSpot(Size screen) {
    final scale = min(screen.width / 1280, screen.height / 720);
    return Offset(screen.width / 2 + (70 - 640) * scale, screen.height / 2 + (118 - 360) * scale);
  }

  // --- Tuning numbers (logical pixels) ---
  static const double stickBase = 136, stickKnob = 60, edge = 14; // the stick: its base, knob, and from the safe edges
  static const double attackSize = 90, jumpSize = attackSize, buttonSize = 74, dashSize = 64; // the right-hand buttons (JUMP as big as ATTACK)
  static const double buttonEdge = 16, gap = 10, dashIn = 87; // from the safe edges; between buttons; DASH further in (from JUMP)
  static const double actionSize = 70, pillHeight = 64, pillWidth = 150; // DROP (round) or GET IN (a pill)
  static const double pauseSize = 50;
  static const double hitMargin = 8; // each button's touch area is this much bigger than its drawing
  static const double stickZoneWidth = 0.4, stickZoneTop = 0.25, backSwipeEdge = 20; // where a finger starts the stick
  static const double deadZone = 0.25; // the stick must be pushed past this much of its reach

  final Size screen;
  final EdgeInsets safe;
  late final Offset stickRest, attack, jump, block, dash, action, pause;

  /// Each right-hand button's centre and drawn radius.
  Map<TouchTarget, (Offset, double)> get buttons => {
        TouchTarget.attack: (attack, attackSize / 2),
        TouchTarget.jump: (jump, jumpSize / 2),
        TouchTarget.block: (block, buttonSize / 2),
        TouchTarget.dash: (dash, dashSize / 2),
      };

  /// The action button's rectangle (GET IN: a pill; DROP: a circle's box).
  Rect actionRect(TouchAction a) => a == TouchAction.getIn
      ? Rect.fromCenter(center: action, width: pillWidth, height: pillHeight)
      : Rect.fromCircle(center: action, radius: actionSize / 2);

  /// The right-hand button under [at] (its touch area: the drawing + [hitMargin]; overlapping: the nearest centre).
  TouchTarget? buttonAt(Offset at) {
    TouchTarget? best;
    var bestD = double.infinity;
    for (final MapEntry(key: t, value: (c, r)) in buttons.entries) {
      final d = (at - c).distance;
      if (d <= r + hitMargin && d < bestD) {
        best = t;
        bestD = d;
      }
    }
    return best;
  }

  /// A finger put down at [at] starts the stick here: the left 40% of the screen, below the top 25%, not right at the
  /// left edge (Safari's "back" swipe).
  bool inStickZone(Offset at) => at.dx < screen.width * stickZoneWidth && at.dy > screen.height * stickZoneTop && at.dx > backSwipeEdge;

  bool onPause(Offset at) => (at - pause).distance <= pauseSize / 2 + hitMargin;
  bool onAction(Offset at, TouchAction a) => a != TouchAction.none && actionRect(a).inflate(hitMargin).contains(at);

  /// Every drawn control's rectangle (the tests: none overlap, all inside the safe area).
  Map<String, Rect> drawnRects(TouchAction a) => {
        'stick': Rect.fromCircle(center: stickRest, radius: stickBase / 2),
        for (final MapEntry(key: t, value: (c, r)) in buttons.entries) t.name: Rect.fromCircle(center: c, radius: r),
        if (a != TouchAction.none) 'action': actionRect(a),
        'pause': Rect.fromCircle(center: pause, radius: pauseSize / 2),
      };
}

/// The touch controls' state: fingers, the stick, held buttons, fresh presses.
class TouchControls {
  final Map<int, TouchTarget> _fingers = {};
  final Set<TouchTarget> _fresh = {};

  /// The stick: where its base is now (it floats to the finger), and how far it is pushed (each -1..1 of its reach).
  Offset? stickCentre;
  Offset stick = Offset.zero;

  /// The action button showing now (set by the game every frame).
  TouchAction action = TouchAction.none;

  /// Something is being touched (held buttons or the stick count as activity: no "Still there?").
  bool get active => _fingers.isNotEmpty;

  bool holds(TouchTarget t) => _fingers.containsValue(t);

  /// A finger down at [at] (pointer [id]): PAUSE and the action button win over the stick's zone; a right-hand button
  /// counts at once (a press on finger down).
  void down(int id, Offset at, TouchLayout l) {
    if (_fingers.containsKey(id)) return;
    TouchTarget? t;
    if (l.onPause(at)) {
      t = TouchTarget.pause;
    } else if (l.onAction(at, action)) {
      t = TouchTarget.action;
    } else if (l.buttonAt(at) case final b?) {
      t = b;
    } else if (l.inStickZone(at) && !holds(TouchTarget.stick)) {
      t = TouchTarget.stick;
      stickCentre = at; // (the base moves under the finger)
      stick = Offset.zero;
    }
    if (t == null) return;
    _fingers[id] = t;
    if (t != TouchTarget.stick) _fresh.add(t);
  }

  /// Finger [id] moved to [at]: the stick follows it; a finger on a right-hand button slides to another (the old one
  /// lets go, the new one is a fresh press) or off them all (let go).
  void move(int id, Offset at, TouchLayout l) {
    final t = _fingers[id];
    if (t == null) return;
    if (t == TouchTarget.stick) {
      final c = stickCentre ?? l.stickRest, v = (at - c) / (TouchLayout.stickBase / 2);
      final d = v.distance;
      stick = d > 1 ? v / d : v;
      return;
    }
    if (t == TouchTarget.pause || t == TouchTarget.action) return;
    final now = l.buttonAt(at);
    if (now == t) return;
    if (now == null) {
      _fingers.remove(id);
    } else {
      _fingers[id] = now;
      _fresh.add(now);
    }
  }

  /// Finger [id] lifted (or was cancelled: a call, a system swipe): it lets go.
  void up(int id) {
    final t = _fingers.remove(id);
    if (t == TouchTarget.stick) {
      stick = Offset.zero;
      stickCentre = null;
    }
  }

  /// Let everything go (the match paused, the page hidden, the screen changed, the phone turned): nothing stays stuck.
  void releaseAll() {
    _fingers.clear();
    _fresh.clear();
    stick = Offset.zero;
    stickCentre = null;
  }

  /// What is held: walking from the stick past the dead zone; up / down from it only inside a station ([inStation]:
  /// it steers any way there); ATTACK and BLOCK held; GET IN held is S held.
  HeldButtons held({required bool inStation}) {
    const dz = TouchLayout.deadZone;
    return HeldButtons(
      left: stick.dx < -dz,
      right: stick.dx > dz,
      up: inStation && stick.dy < -dz,
      down: (inStation && stick.dy > dz) || (holds(TouchTarget.action) && action == TouchAction.getIn),
      attack: holds(TouchTarget.attack),
      block: holds(TouchTarget.block),
    );
  }

  /// The stick for a station's free steering (as a controller's stick), only while it is being pushed.
  Offset get stationStick => stick.distance > TouchLayout.deadZone ? stick : Offset.zero;

  /// The fresh presses since the last call (each counts once): ATTACK, JUMP, DASH, the action button (DROP: one S
  /// press), PAUSE.
  Set<TouchTarget> takePresses() {
    final out = Set.of(_fresh);
    _fresh.clear();
    return out;
  }
}
