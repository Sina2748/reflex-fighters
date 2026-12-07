// The store the game saves scores in: the browser's localStorage on the web,
// memory anywhere else (the tests run outside a browser).
export 'browser_store_stub.dart' if (dart.library.js_interop) 'browser_store_web.dart';
