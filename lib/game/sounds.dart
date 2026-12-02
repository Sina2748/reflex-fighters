import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart' show debugPrint;

/// Plays a sound file from assets/audio/.
typedef SoundPlayer = Future<void> Function(String file);

/// Preloads the files without playing them.
typedef SoundLoader = Future<void> Function(List<String> files);

/// All sound effects in one place.
///
/// Browsers only allow sound after the player has pressed a key, so nothing
/// plays until [unlock] is called (on Space/Enter on the title screen).
/// A sound that fails to load or play is skipped: the game keeps going.
class Sounds {
  Sounds({SoundPlayer? player, SoundLoader? loader})
      : _player = player ?? ((file) => FlameAudio.play(file, volume: volume)),
        _loader = loader ?? FlameAudio.audioCache.loadAll;

  static const double volume = 0.8;

  static const String hit = 'hit.wav';
  static const String block = 'block.wav';
  static const String dash = 'dash.wav';
  static const String start = 'start.wav';
  static const String win = 'win.wav';
  static const List<String> all = [hit, block, dash, start, win];

  final SoundPlayer _player;
  final SoundLoader _loader;

  bool muted = false;
  bool unlocked = false;

  /// Load every file now, so the first time a sound plays it isn't late.
  Future<void> preload() async {
    try {
      await _loader(all);
    } catch (e) {
      debugPrint('Could not preload sounds: $e');
    }
  }

  /// The player has pressed a key: sounds may play from now on.
  void unlock() => unlocked = true;

  void toggleMute() => muted = !muted;

  void play(String file) {
    if (muted || !unlocked) return;
    try {
      // Playing happens in the background; catch errors that show up later too.
      unawaited(_player(file).catchError((Object e) => debugPrint('Could not play $file: $e')));
    } catch (e) {
      debugPrint('Could not play $file: $e');
    }
  }
}
