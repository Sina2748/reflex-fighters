import 'dart:js_interop';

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
