// Watching the page being hidden and shown again (a hidden tab, a sleeping laptop): the browser stops the game's frames
// meanwhile, so the game is told when it comes back (see FighterGame.pageVisibilityChanged).
export 'page_visibility_stub.dart' if (dart.library.js_interop) 'page_visibility_web.dart';
