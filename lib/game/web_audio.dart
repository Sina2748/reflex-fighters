import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:web/web.dart' as web;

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
  web.GainNode? _master; // the volume knob every sound goes through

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
  web.AudioBufferSourceNode? _start(String file, double volume, {bool loop = false}) {
    final ctx = _context;
    final master = _master;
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
    source.start();
    return source;
  }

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
