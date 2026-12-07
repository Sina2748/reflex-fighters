import 'package:web/web.dart' as web;

import 'leaderboard.dart';

/// The browser's localStorage. Two windows of the same site on one computer
/// share it, which is how the second-screen board sees the game's scores.
/// Storage can be blocked (private windows, browser settings): then reads
/// give null and writes are dropped, and the game carries on in memory.
class LocalStorageStore implements ScoreStore {
  @override
  String? read(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  @override
  void write(String key, String value) {
    try {
      web.window.localStorage.setItem(key, value);
    } catch (_) {
      // Blocked or full: nothing saved, nothing broken.
    }
  }
}

ScoreStore createBrowserStore() => LocalStorageStore();
