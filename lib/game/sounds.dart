import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show AssetManifest, rootBundle;

/// Plays a sound file from assets/audio/ at a volume from 0 to 1.
typedef SoundPlayer = Future<void> Function(String file, double volume);

/// Says whether an optional sound file is in assets/audio/.
typedef SoundExists = Future<bool> Function(String file);

/// Preloads the files without playing them.
typedef SoundLoader = Future<void> Function(List<String> files);

/// All sound effects in one place.
///
/// Browsers only allow sound after the player has pressed a key, so nothing
/// plays until [unlock] is called (on Space/Enter on the title screen).
/// A sound that fails to load or play is skipped: the game keeps going.
class Sounds {
  Sounds({SoundPlayer? player, SoundLoader? loader, SoundExists? exists})
      : _player = player ?? ((file, volume) => FlameAudio.play(file, volume: volume)),
        _loader = loader ?? FlameAudio.audioCache.loadAll,
        _exists = exists ?? _inAssets;

  static const double volume = 0.8;
  static const double quietVolume = 0.35; // the dash sound standing in for a jump

  static const String hit = 'hit.wav';
  static const String block = 'block.wav';
  static const String dash = 'dash.wav';
  static const String start = 'start.wav';
  static const String win = 'win.wav';
  static const List<String> all = [hit, block, dash, start, win];

  /// Optional: if this file is added to assets/audio/ it is used for jumps,
  /// otherwise the dash sound plays quietly instead.
  static const String jump = 'jump.wav';

  final SoundPlayer _player;
  final SoundLoader _loader;
  final SoundExists _exists;
  bool _hasJumpSound = false;

  /// Looks the file up in the app's asset list (no failed download if it is missing).
  static Future<bool> _inAssets(String file) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest.listAssets().contains('assets/audio/$file');
  }

  bool muted = false;
  bool unlocked = false;

  /// Load every file now, so the first time a sound plays it isn't late.
  Future<void> preload() async {
    try {
      await _loader(all);
    } catch (e) {
      debugPrint('Could not preload sounds: $e');
    }
    try {
      if (await _exists(jump)) {
        await _loader([jump]);
        _hasJumpSound = true;
      }
    } catch (e) {
      debugPrint('No jump sound, using the dash sound: $e');
    }
  }

  /// The jump sound, or the dash sound played quietly if there is no jump.wav.
  void playJump() => _hasJumpSound ? play(jump) : play(dash, volume: quietVolume);

  /// The player has pressed a key: sounds may play from now on.
  void unlock() => unlocked = true;

  void toggleMute() => muted = !muted;

  void play(String file, {double volume = Sounds.volume}) {
    if (muted || !unlocked) return;
    try {
      // Playing happens in the background; catch errors that show up later too.
      unawaited(_player(file, volume).catchError((Object e) => debugPrint('Could not play $file: $e')));
    } catch (e) {
      debugPrint('Could not play $file: $e');
    }
  }
}
