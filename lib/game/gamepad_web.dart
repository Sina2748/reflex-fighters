import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'gamepad.dart' show PadSnapshot;

/// The controllers the browser sees now (Task 8.0). The browser lists a controller only after
/// one of its buttons was pressed on the page; the list is read fresh every frame.
List<PadSnapshot> readGamepads() {
  try {
    final slots = web.window.navigator.getGamepads().toDart;
    return [
      for (final pad in slots)
        if (pad != null && pad.connected)
          PadSnapshot(
            index: pad.index,
            buttons: [for (final b in pad.buttons.toDart) b.pressed || b.value > 0.5],
            axes: [for (final a in pad.axes.toDart) a.toDartDouble],
            id: pad.id,
          ),
    ];
  } catch (_) {
    return const []; // no Gamepad API here (or it is blocked): keys only
  }
}

/// The pad in browser slot [pad]'s rumble motors (its vibrationActuator), or null if it has none (Task 9.1).
web.GamepadHapticActuator? _actuator(int pad) {
  for (final p in web.window.navigator.getGamepads().toDart) {
    if (p == null || p.index != pad || !p.connected) continue;
    final a = (p as JSObject).getProperty<JSAny?>('vibrationActuator'.toJS);
    return a == null || a.isUndefinedOrNull ? null : a as web.GamepadHapticActuator;
  }
  return null;
}

/// Rumble the pad in slot [pad] ('dual-rumble': [strong] and [weak] motors 0..1, for [ms] milliseconds). A browser or
/// pad without it does nothing; nothing ever throws.
void playRumble(int pad, double strong, double weak, int ms) {
  try {
    final a = _actuator(pad);
    if (a == null) return;
    a.playEffect('dual-rumble', web.GamepadEffectParameters(duration: ms, strongMagnitude: strong, weakMagnitude: weak)).toDart.ignore();
  } catch (_) {}
}

/// Stop the pad in slot [pad]'s rumble.
void stopRumble(int pad) {
  try {
    _actuator(pad)?.reset().toDart.ignore();
  } catch (_) {}
}

/// The page has the keyboard focus (not another tab or window).
bool pageHasFocus() {
  try {
    return web.document.hasFocus();
  } catch (_) {
    return true;
  }
}
