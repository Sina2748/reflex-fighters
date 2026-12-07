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
  static const double quietVolume = 0.35; // the dash sound standing in for a jump, a crumple or a throw

  static const String hit = 'hit.wav';
  static const String block = 'block.wav';
  static const String dash = 'dash.wav';
  static const String start = 'start.wav';
  static const String win = 'win.wav';
  static const List<String> all = [hit, block, dash, start, win];

  /// Optional sounds: each one is used if the file is added to assets/audio/,
  /// otherwise a stand-in plays (see [playJump], [playPickup], [playCrumple], [playBurst], [playDart]).
  static const String jump = 'jump.wav';
  static const String pickup = 'pickup.wav';
  static const String crumple = 'crumple.wav';
  static const String burst = 'burst.wav';
  static const String dart = 'dart.wav';
  static const List<String> optional = [jump, pickup, crumple, burst, dart];

  final SoundPlayer _player;
  final SoundLoader _loader;
  final SoundExists _exists;
  final Set<String> _present = {}; // optional files that were found and loaded

  /// Looks the file up in the app's asset list (no failed download if it is missing).
  static Future<bool> _inAssets(String file) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest.listAssets().contains('assets/audio/$file');
  }

  /// The player's SOUND setting (M key, or the menu).
  bool muted = false;
  bool unlocked = false;

  /// Quiet for a while without touching [muted]: the title screen's demo is silent.
  bool silenced = false;

  /// Load every file now, so the first time a sound plays it isn't late.
  Future<void> preload() async {
    try {
      await _loader(all);
    } catch (e) {
      debugPrint('Could not preload sounds: $e');
    }
    for (final file in optional) {
      try {
        if (await _exists(file)) {
          await _loader([file]);
          _present.add(file);
        }
      } catch (e) {
        debugPrint('No $file, using a stand-in sound: $e');
      }
    }
  }

  /// [file] if it was found, otherwise [standIn] at [standInVolume].
  void _playOptional(String file, String standIn, double standInVolume) =>
      _present.contains(file) ? play(file) : play(standIn, volume: standInVolume);

  /// The jump sound, or the dash sound played quietly if there is no jump.wav.
  void playJump() => _playOptional(jump, dash, quietVolume);

  /// Picking up the stick: pickup.wav, or the block sound.
  void playPickup() => _playOptional(pickup, block, volume);

  /// The stick crumpling: crumple.wav, or the dash sound played quietly.
  void playCrumple() => _playOptional(crumple, dash, quietVolume);

  /// Throwing a bomb: the dash sound, played quietly.
  void playThrow() => play(dash, volume: quietVolume);

  /// A dash shoving the other fighter: a soft paper thump (the block sound, quietly).
  void playThump() => play(block, volume: quietVolume);

  /// A bomb bursting: burst.wav, or the hit sound.
  void playBurst() => _playOptional(burst, hit, volume);

  /// Throwing a dart: dart.wav, or the dash sound played quietly.
  void playDart() => _playOptional(dart, dash, quietVolume);

  /// The player has pressed a key: sounds may play from now on.
  void unlock() => unlocked = true;

  void toggleMute() => muted = !muted;

  void play(String file, {double volume = Sounds.volume}) {
    if (muted || silenced || !unlocked) return;
    try {
      // Playing happens in the background; catch errors that show up later too.
      unawaited(_player(file, volume).catchError((Object e) => debugPrint('Could not play $file: $e')));
    } catch (e) {
      debugPrint('Could not play $file: $e');
    }
  }
}
