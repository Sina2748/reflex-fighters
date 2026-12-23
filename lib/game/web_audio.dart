import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:web/web.dart' as web;

import 'music.dart' show MusicHandle;
import 'sound_backend.dart';

// Task 7.7b: every sound on the web goes through ONE shared AudioContext (the
// browser's sound engine). audioplayers made a new AudioContext for every
// sound played and never closed it, so after a while the browser ran out of
// them and dropped sounds. Here each sound is a throwaway "buffer source"
// node: the browser frees it when the sound ends, and any number can overlap.

/// On the web: the shared Web Audio engine.
SoundBackend createSoundBackend() => WebAudioBackend();

class WebAudioBackend implements SoundBackend {
  web.AudioContext? _context;
  web.GainNode? _master; // the volume knob every sound effect goes through
  web.GainNode? _musicMaster; // the music's own volume knob (Task 7.8)

  /// Bytes read before the first key press (decoding waits for the AudioContext).
  final Map<String, ByteData> _waiting = {};

  /// Decoded sounds, ready to play.
  final Map<String, web.AudioBuffer> _buffers = {};

  /// The AudioContext, made on the first key press (browsers only allow sound after one).
  web.AudioContext? get context => _context;

  @override
  void unlock() {
    if (_context == null) {
      try {
        final ctx = _context = web.AudioContext();
        _master = ctx.createGain()..connect(ctx.destination);
        _musicMaster = ctx.createGain()..connect(ctx.destination);
      } catch (e) {
        debugPrint('No Web Audio in this browser: $e');
        return;
      }
      final waiting = Map.of(_waiting);
      _waiting.clear();
      waiting.forEach(_decode);
    }
    _wake();
  }

  /// Browsers start the AudioContext "suspended"; hiding the tab or changing the
  /// audio device can suspend or interrupt it again. Ask it to carry on.
  void _wake() {
    final ctx = _context;
    if (ctx == null || ctx.state == 'running' || ctx.state == 'closed') return;
    try {
      unawaited(ctx.resume().toDart.catchError((Object e) {
        debugPrint('Could not resume the sound: $e');
        return null;
      }));
    } catch (e) {
      debugPrint('Could not resume the sound: $e');
    }
  }

  @override
  Future<void> load(List<String> files) async {
    for (final file in files) {
      if (_buffers.containsKey(file)) continue;
      final ByteData bytes;
      try {
        bytes = await rootBundle.load('assets/audio/$file');
      } catch (e) {
        debugPrint('Could not load $file: $e');
        continue;
      }
      if (_context == null) {
        _waiting[file] = bytes; // decoded on the first key press
      } else {
        await _decode(file, bytes);
      }
    }
  }

  Future<void> _decode(String file, ByteData bytes) async {
    final ctx = _context;
    if (ctx == null) return;
    try {
      // (decodeAudioData takes the bytes over, so it gets its own copy.)
      final copy = Uint8List.fromList(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
      _buffers[file] = await ctx.decodeAudioData(copy.buffer.toJS).toDart;
    } catch (e) {
      debugPrint('Could not decode $file, skipping it: $e');
    }
  }

  /// Start [file] at [volume]: buffer source -> its own volume -> the master knob.
  web.AudioBufferSourceNode? _start(String file, double volume, {bool loop = false}) => _startOn(_master, file, volume, loop: loop)?.$1;

  /// Start [file] through its own volume into [master], [from] seconds in: the source and its volume node.
  (web.AudioBufferSourceNode, web.GainNode)? _startOn(web.GainNode? master, String file, double volume, {bool loop = false, double from = 0}) {
    final ctx = _context;
    final buffer = _buffers[file];
    if (ctx == null || master == null || buffer == null) return null;
    _wake();
    final gain = ctx.createGain()..connect(master);
    gain.gain.value = volume;
    final source = ctx.createBufferSource()
      ..buffer = buffer
      ..loop = loop
      ..connect(gain);
    source.onended = ((web.Event _) => gain.disconnect()).toJS;
    final length = buffer.duration;
    source.start(0, from > 0 && length > 0 ? from % length : 0);
    return (source, gain);
  }

  @override
  Future<MusicHandle?> startMusic(String file, double volume, double from) async {
    final started = _startOn(_musicMaster, file, volume, loop: true, from: from);
    if (started == null) return null; // (not decoded yet: the music asks again when it starts next)
    return _WebMusic(_context!, started.$1, started.$2);
  }

  /// Task 11.1: an arena song, loaded and decoded when its arena comes up (not at start-up: it is big). The decoding
  /// happens off the game's thread; only the copy of the bytes is on it.
  @override
  Future<bool> loadMusic(String file) async {
    if (_buffers.containsKey(file)) return true;
    if (_context == null) return false; // (before the first key press: no music plays yet anyway)
    final ByteData bytes;
    try {
      bytes = await rootBundle.load('assets/audio/$file');
    } catch (e) {
      debugPrint('Could not load $file: $e');
      return false;
    }
    await _decode(file, bytes);
    return _buffers.containsKey(file);
  }

  @override
  void dropMusic(String file) => _buffers.remove(file); // (a source still playing keeps its own hold on it)

  @override
  Future<void> play(String file, double volume) async {
    _start(file, volume);
  }

  @override
  Future<LoopStop> loop(String file, double volume) async {
    final source = _start(file, volume, loop: true);
    return () {
      if (source == null) return;
      try {
        source
          ..stop()
          ..disconnect();
      } catch (e) {
        debugPrint('Could not stop $file: $e');
      }
    };
  }

  /// No pools: every decoded sound is ready to start at once, as often as needed.
  @override
  Future<BackendPool> Function(String file, int size)? get makePool => null;
}

/// A music track: a looping source through its own volume node into the music knob.
class _WebMusic implements MusicHandle {
  _WebMusic(this._ctx, this._source, this._gain);
  final web.AudioContext _ctx;
  final web.AudioBufferSourceNode _source;
  final web.GainNode _gain;

  @override
  void setVolume(double volume) {
    try {
      // A tiny glide (20 ms) so a change each frame doesn't click.
      _gain.gain.setTargetAtTime(volume, _ctx.currentTime, 0.02);
    } catch (_) {
      _gain.gain.value = volume;
    }
  }

  @override
  void stop() {
    try {
      _source
        ..stop()
        ..disconnect();
    } catch (e) {
      debugPrint('Could not stop the music: $e');
    }
  }
}
