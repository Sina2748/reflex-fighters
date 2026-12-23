import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'music.dart' show MusicHandle;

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

  /// Start [file] looping as music at [volume], [from] seconds in (wrapped round its length), on the music's own
  /// volume knob; null if it can't.
  Future<MusicHandle?> startMusic(String file, double volume, double from);

  /// Load (and on the web decode) the music [file] now (Task 11.1: an arena song, loaded when its arena comes up):
  /// true once it can start at once.
  Future<bool> loadMusic(String file);

  /// Forget the loaded music [file] (its decoded sound takes a lot of memory).
  void dropMusic(String file);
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

  @override
  Future<MusicHandle?> startMusic(String file, double volume, double from) async {
    final player = await FlameAudio.loop(file, volume: volume);
    if (from > 0) {
      try {
        final length = await player.getDuration();
        final ms = (from * 1000).round();
        await player.seek(Duration(milliseconds: length == null || length.inMilliseconds <= 0 ? ms : ms % length.inMilliseconds));
      } catch (e) {
        debugPrint('Could not move $file to $from s: $e');
      }
    }
    return _PlayerMusic(player, file);
  }

  @override
  Future<bool> loadMusic(String file) async {
    await FlameAudio.audioCache.load(file);
    return true;
  }

  @override
  void dropMusic(String file) => unawaited(FlameAudio.audioCache.clear(file).catchError((Object e) => debugPrint('Could not drop $file: $e')));

  static Future<BackendPool> _pool(String file, int size) async {
    final pool = await FlameAudio.createPool(file, maxPlayers: size);
    return (volume) async {
      await pool.start(volume: volume);
    };
  }
}

/// Music through one audioplayers player (away from the web).
class _PlayerMusic implements MusicHandle {
  _PlayerMusic(this._player, this._file);
  final AudioPlayer _player;
  final String _file;

  @override
  void setVolume(double volume) => unawaited(_player.setVolume(volume).catchError((Object e) => debugPrint('Could not set the music volume: $e')));

  @override
  void stop() {
    unawaited(_player.stop().then((_) => _player.dispose()).catchError((Object e) => debugPrint('Could not stop $_file: $e')));
  }
}
