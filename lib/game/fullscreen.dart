// Full screen and landscape on a phone (Part C): asked for when 1 PLAYER is chosen by touch, inside the tap itself.
// Chrome on Android allows it; iPhone Safari doesn't allow it for games, so there the game just carries on. Any error
// is swallowed. Outside a browser it does nothing.
export 'fullscreen_stub.dart' if (dart.library.js_interop) 'fullscreen_web.dart';
