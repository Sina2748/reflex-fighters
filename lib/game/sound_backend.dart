import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart' show debugPrint;

export 'web_audio_stub.dart' if (dart.library.js_interop) 'web_audio.dart' show createSoundBackend;

// Task 7.7b: the engine that actually makes the sound. On the web it is one
// shared Web Audio engine (web_audio.dart); elsewhere it is flame_audio, as
// before. Sounds picks the right one through createSoundBackend().

/// Starts a sound that repeats; the returned function stops it.
typedef LoopStop = void Function();

/// A small set of players kept ready for one file: starts it at a volume with no delay.
typedef BackendPool = Future<void> Function(double volume);

/// What makes the sound: load files, play one once, play one repeating.
abstract class SoundBackend {
  /// The player has pressed a key: the browser lets sound start now.
  void unlock();

  /// Load (and on the web decode) these files from assets/audio/ so they start at once.
  Future<void> load(List<String> files);

  /// Play [file] once at [volume] (0 to 1).
  Future<void> play(String file, double volume);

  /// Play [file] repeating at [volume]; the returned function stops it.
  Future<LoopStop> loop(String file, double volume);

  /// Makes a pool of [size] ready players for [file], or null when this engine needs none.
  Future<BackendPool> Function(String file, int size)? get makePool;
}

/// flame_audio (audioplayers): the engine away from the web.
class FlameAudioBackend implements SoundBackend {
  @override
  void unlock() {}

  @override
  Future<void> load(List<String> files) => FlameAudio.audioCache.loadAll(files);

  @override
  Future<void> play(String file, double volume) => FlameAudio.play(file, volume: volume);

  @override
  Future<LoopStop> loop(String file, double volume) async {
    final p = await FlameAudio.loop(file, volume: volume);
    return () {
      unawaited(p.stop().then((_) => p.dispose()).catchError((Object e) => debugPrint('Could not stop $file: $e')));
    };
  }

  @override
  Future<BackendPool> Function(String file, int size)? get makePool => _pool;

  static Future<BackendPool> _pool(String file, int size) async {
    final pool = await FlameAudio.createPool(file, maxPlayers: size);
    return (volume) async {
      await pool.start(volume: volume);
    };
  }
}
