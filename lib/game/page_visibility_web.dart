import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Calls [onChange] with false when the page is hidden (another tab, a minimised window, a sleeping laptop) and with
/// true when it is shown again (the document's visibilitychange event).
void watchPageVisibility(void Function(bool visible) onChange) {
  try {
    web.document.addEventListener('visibilitychange', ((web.Event _) => onChange(!web.document.hidden)).toJS);
  } catch (_) {
    // No such event here: the game just runs as before.
  }
}
