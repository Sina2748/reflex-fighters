import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Ask the browser for full screen, then for the screen to stay landscape. Must run inside a tap (a user gesture).
/// Every refusal or missing feature is swallowed: the game just carries on as it is.
void requestFullscreenLandscape() {
  try {
    final root = web.document.documentElement;
    if (root == null || web.document.fullscreenElement != null) return;
    root.requestFullscreen().toDart.then((_) {
      try {
        web.window.screen.orientation.lock('landscape').toDart.catchError((Object _) => null);
      } catch (_) {}
    }).catchError((Object _) {});
  } catch (_) {}
}
