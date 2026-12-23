import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show AssetManifest, rootBundle;

import 'arena_themes.dart';
import 'leaderboard.dart' show ScoreStore;
import 'music.dart';
import 'sound_backend.dart';
import 'sound_list.dart';

export 'music.dart' show Music, MusicDropper, MusicHandle, MusicLevel, MusicLoader, MusicTrack, demoMusicKey, demoSongNumber, menuSongCount, menuSongName, musicSettingKey, songName;
export 'sound_backend.dart' show SoundBackend;
export 'sound_list.dart' show Sfx, ShippedSound, soundSettingKey;

/// Plays a sound file from assets/audio/ once, at a volume from 0 to 1.
typedef SoundPlayer = Future<void> Function(String file, double volume);

/// Says whether a sound file is in assets/audio/.
typedef SoundExists = Future<bool> Function(String file);

/// Preloads the files without playing them.
typedef SoundLoader = Future<void> Function(List<String> files);

/// A small set of players kept ready for one file: starts it at a volume with no delay.
typedef SoundPool = Future<void> Function(double volume);

/// Makes a [SoundPool] of [size] players for [file].
typedef PoolMaker = Future<SoundPool> Function(String file, int size);

/// Starts [file] repeating at a volume; the returned function stops it.
typedef LoopStarter = Future<void Function()> Function(String file, double volume);

/// The SOUND setting: off, or a master volume that multiplies every sound's own.
enum SoundLevel {
  off(0, 'OFF'),
  low(0.35, 'LOW'),
  medium(0.65, 'MEDIUM'),
  high(1, 'HIGH');

  const SoundLevel(this.factor, this.label);
  final double factor;
  final String label;
}

/// All sound effects in one place (Task 7.7: see sound_list.dart for every moment).
///
/// Browsers only allow sound after the player has pressed a key, so nothing
/// plays until [unlock]. A sound that fails to load or play is skipped: the
/// game keeps going. The player, loader, file check, pools, loops and clock
/// can all be handed in, so tests run with no real audio.
///
/// The real sound comes from ONE engine made here (Task 7.7b): on the web the
/// shared Web Audio engine (web_audio.dart), elsewhere flame_audio.
class Sounds {
  Sounds({
    SoundPlayer? player,
    SoundLoader? loader,
    SoundExists? exists,
    PoolMaker? pools,
    LoopStarter? looper,
    double Function()? clock,
    Random? random,
    void Function(String line)? log,
    SoundBackend Function()? backend,
    MusicStarter? musicPlayer,
    MusicLoader? musicLoader,
    MusicDropper? musicDropper,
  })  : _exists = exists ?? _inAssets,
        _clock = clock ?? _stopwatchClock(),
        _random = random ?? Random(),
        _log = log ?? debugPrint,
        logSkips = log != null {
    // The real engine only when a test hasn't handed in its own player (then no pools, and its own loops).
    final engine = _engine = player == null ? (backend ?? createSoundBackend)() : null;
    _player = player ?? engine!.play;
    _loader = loader ?? engine?.load ?? ((_) async {});
    _pools = pools ?? engine?.makePool;
    _looper = looper ?? engine?.loop ?? _fakeLoop(player!);
    // Task 7.8: the music, through the same engine (a test hands in its own, or gets none).
    music = Music(starter: musicPlayer ?? engine?.startMusic, loader: musicLoader ?? engine?.loadMusic, dropper: musicDropper ?? engine?.dropMusic);
  }

  // --- Tuning numbers ---
  static const int poolSize = 3; // players kept ready for each file of a pooled sound
  static const duckingSounds = {Sfx.win, Sfx.roundWin, Sfx.record}; // the music is lowered under these (never in the title's demo)
  static const double demoSfxShare = 0.4; // the title's demo: its effects this loud (its music is the main sound, see Music.demoMusicBoost)

  bool _demoMix = false;

  /// The title's CPU vs CPU demo is playing: its effects at [demoSfxShare] (the menu clicks and the sound board as
  /// ever), nothing ducks the music. Off as soon as anything else is on screen (a real match: everything at full).
  bool get demoMix => _demoMix;
  set demoMix(bool value) {
    if (value == _demoMix) return;
    _demoMix = value;
    _stopGameLoops(); // (a chainsaw or fire carries on at the new volume from next frame)
  }

  /// The effects' share now: [demoSfxShare] in the demo, else all of it.
  double get _mix => _demoMix ? demoSfxShare : 1;
  static const int maxVoices = 16; // at most this many sounds at once (a loop counts as one)
  static const double previewLoopTime = 2; // the Test Lab sound board plays a loop this long
  static const String storeKey = soundSettingKey; // the SOUND setting in browser storage

  late final SoundBackend? _engine;
  late final SoundPlayer _player;
  late final SoundLoader _loader;
  final SoundExists _exists;
  late final PoolMaker? _pools;
  late final LoopStarter _looper;
  final double Function() _clock;
  final Random _random;

  /// Where a skipped sound is told, one line each (the console, unless a test hands in its own).
  final void Function(String line) _log;

  /// Tell each skipped sound (and why) in [_log]? Off by default (on when a test hands in its own log); the Test Lab's
  /// "Log skipped sounds" turns it on for debugging (QA only, not saved).
  bool logSkips;

  /// The files found for each sound (with their extension), after [preload].
  final Map<Sfx, List<String>> _found = {};
  final Map<String, SoundPool> _pool = {};
  final Map<Sfx, double> _lastAt = {};
  final Map<Sfx, int> _lastVariant = {};
  final List<(double, double)> _voices = []; // (ends, volume) of the one-shot sounds playing
  final Map<Sfx, _Loop> _loops = {};
  final Map<Sfx, double> _previewUntil = {};

  static Future<AssetManifest>? _manifest;

  /// Looks the file up in the app's asset list (no failed download if it is missing).
  static Future<bool> _inAssets(String file) async {
    final manifest = await (_manifest ??= AssetManifest.loadFromAssetBundle(rootBundle));
    return manifest.listAssets().contains('assets/audio/$file');
  }

  /// With a test's player: a loop "plays" once through it and stops quietly.
  static LoopStarter _fakeLoop(SoundPlayer player) => (file, volume) async {
        await player(file, volume);
        return () {};
      };

  static double Function() _stopwatchClock() {
    final w = Stopwatch()..start();
    return () => w.elapsedMicroseconds / 1e6;
  }

  // --- The SOUND setting ---

  SoundLevel _level = SoundLevel.high;
  SoundLevel _lastOn = SoundLevel.high; // what M un-mutes back to
  ScoreStore? _store;

  SoundLevel get level => _level;
  set level(SoundLevel value) {
    if (value == _level) return;
    _level = value;
    if (value != SoundLevel.off) _lastOn = value;
    stopLoops(); // (they start again next frame at the new volume)
    _store?.write(storeKey, value.name);
  }

  /// Sound is off (M, or the menu's SOUND: OFF).
  bool get muted => _level == SoundLevel.off;

  /// The background music (Task 7.8): its own MUSIC setting, played through the same engine.
  late final Music music;

  /// M: everything off (effects and music), or both back on at their last levels.
  void toggleMute() {
    final anyOn = !muted || music.level != MusicLevel.off;
    level = anyOn ? SoundLevel.off : _lastOn;
    music.level = anyOn ? MusicLevel.off : music.lastOn;
  }

  /// The menu's SOUND line: OFF -> LOW -> MEDIUM -> HIGH -> OFF ([step] 1), or back the other way.
  void stepLevel(int step) => level = SoundLevel.values[(_level.index + step) % SoundLevel.values.length];

  /// Remember the setting in [store] (under [storeKey]) and read it from there now.
  void useStore(ScoreStore store) {
    _store = store;
    music.useStore(store);
    readSetting();
  }

  /// Read the setting again (the board window's staff reset may have put it back to HIGH).
  void readSetting() {
    music.readSetting();
    final saved = _store?.read(storeKey);
    final found = SoundLevel.values.where((l) => l.name == saved).firstOrNull;
    if (found == null || found == _level) return;
    _level = found;
    if (found != SoundLevel.off) _lastOn = found;
    stopLoops();
  }

  /// The booth reset (Shift+R three times on the board): HIGH again.
  static void resetSetting(ScoreStore store) {
    store.write(storeKey, SoundLevel.high.name);
    Music.resetSetting(store); // (and the music back to LOW)
  }

  bool unlocked = false;

  /// Quiet for a while without touching the setting (nothing in the game uses it now: the title's demo has sound).
  bool _silenced = false;
  bool get silenced => _silenced;
  set silenced(bool value) {
    _silenced = value;
    if (value) _stopGameLoops();
  }

  /// The player has pressed a key: sounds may play from now on.
  void unlock() {
    unlocked = true;
    music.unlocked = true;
    _engine?.unlock(); // (on the web: makes or wakes the one AudioContext)
  }

  bool get _canPlay => unlocked && !muted;

  void _skipped(Sfx s, String why) {
    if (logSkips) _log('[sound] skipped ${s.name}: $why');
  }

  /// How long [file] plays, in seconds (from sound_list.dart; [defaultSoundLength] if it isn't listed).
  static double lengthOf(String file) => soundLengths[file] ?? defaultSoundLength;

  // --- Loading ---

  /// The file names to try for [name], best first: the new .mp3, then a .wav.
  static List<String> _candidates(String name) => ['$name.mp3', '$name.wav'];

  /// Find and load every sound's files now, so the first time one plays it isn't late; make the pools.
  Future<void> preload() async {
    try {
      await _loader(ShippedSound.all);
    } catch (e) {
      debugPrint('Could not preload the stand-in sounds: $e');
    }
    final found = <String>{};
    for (final s in Sfx.values) {
      final files = <String>[];
      for (final name in s.files) {
        for (final file in _candidates(name)) {
          bool there;
          try {
            there = await _exists(file);
          } catch (e) {
            there = false;
          }
          if (there) {
            files.add(file);
            break;
          }
        }
      }
      if (files.isNotEmpty) _found[s] = files;
      found.addAll(files);
    }
    try {
      if (found.isNotEmpty) await _loader(found.toList());
    } catch (e) {
      debugPrint('Could not preload sounds: $e');
    }
    final makePool = _pools;
    if (makePool != null) {
      for (final s in Sfx.values.where((s) => s.pooled)) {
        for (final file in _found[s] ?? const <String>[]) {
          try {
            _pool[file] = await makePool(file, poolSize);
          } catch (e) {
            debugPrint('No sound pool for $file, playing it the plain way: $e');
          }
        }
      }
    }
    // The music last, so the effects are ready first. A missing track is simply silent.
    for (final t in MusicTrack.values) {
      for (final file in _candidates(t.name)) {
        bool there;
        try {
          there = await _exists(file);
        } catch (e) {
          there = false;
        }
        if (!there) continue;
        try {
          await _loader([file]);
          music.found[t] = file;
        } catch (e) {
          debugPrint('Could not preload the music $file: $e');
        }
        break;
      }
    }
    // The menu songs (music_menu_01 to _03): only looked for in the asset list here; each is loaded just before it
    // plays (the next one while a fight or the title is on).
    for (var n = 1; n <= menuSongCount; n++) {
      for (final file in _candidates(menuSongName(n))) {
        bool there;
        try {
          there = await _exists(file);
        } catch (e) {
          there = false;
        }
        if (!there) continue;
        music.menuSongs[n] = file;
        break;
      }
    }
    // Task 11.1: the arena songs, one per theme that has a music_fight_<theme id> file. Only looked for in the asset
    // list here (no 404s for the missing ones); each is loaded when an arena with that theme comes up.
    for (final theme in ArenaThemes.all) {
      for (final file in _candidates(songName(theme.id))) {
        bool there;
        try {
          there = await _exists(file);
        } catch (e) {
          there = false;
        }
        if (!there) continue;
        music.songs[theme.id] = file;
        break;
      }
    }
  }

  /// Is one of [s]'s own files there (not its stand-in)?
  bool hasFile(Sfx s) => _found[s]?.isNotEmpty ?? false;

  /// For the Test Lab sound board: "punch  punch_1.mp3, punch_2.mp3  FOUND", or what stands in.
  String describe(Sfx s) {
    final files = _found[s];
    if (files != null && files.isNotEmpty) return '${s.name}  ${files.join(', ')}  FOUND';
    final stand = s.standIn.silent ? 'silent' : s.standIn.file;
    return '${s.name}  ${s.files.join(', ')}  stand-in ($stand)';
  }

  // --- Playing ---

  /// Play [s] once: one of its files (never the same variant twice in a row),
  /// or its stand-in. Not within its [Sfx.minGap] of the last time, not past
  /// [maxVoices] unless it is louder than a sound already playing or it is a
  /// [Sfx.mustPlay] one. With [force] (a menu click, the Test Lab sound board)
  /// it plays even while [silenced], and a loop plays for [previewLoopTime].
  void play(Sfx s, {bool force = false}) {
    if (!unlocked) return _skipped(s, 'not unlocked');
    if (muted) return _skipped(s, 'muted');
    if (silenced && !force) return _skipped(s, 'silenced');
    if (s.loop) {
      if (!force) return; // (loops play through setLoops)
      _previewUntil[s] = _clock() + previewLoopTime; // a loop played once: the sound board's 2 s
      return;
    }
    final now = _clock();
    final last = _lastAt[s];
    if (last != null && now - last < s.minGap - 1e-9) return _skipped(s, 'minGap');
    final (file, volume) = _choose(s);
    if (file == null) return;
    final v = volume * _level.factor * (force ? 1 : _mix);
    if (!_takeVoice(now, now + lengthOf(file), v, must: s.mustPlay)) return _skipped(s, 'voices full');
    _lastAt[s] = now;
    _fire(file, v);
    if (duckingSounds.contains(s) && !_demoMix) music.duck(lengthOf(file)); // the music steps back for the big moment (not in the demo)
  }

  /// [s]'s file to play now and its volume, or (null, 0) for a silent stand-in.
  (String?, double) _choose(Sfx s) {
    final files = _found[s];
    if (files == null || files.isEmpty) return s.standIn.silent ? (null, 0) : (s.standIn.file, s.standIn.volume);
    var i = 0;
    if (files.length > 1) {
      final last = _lastVariant[s];
      i = _random.nextInt(last == null ? files.length : files.length - 1);
      if (last != null && i >= last) i++; // (skips the last one)
    }
    _lastVariant[s] = i;
    return (files[i], s.volume);
  }

  /// Room for one more sound at [volume], playing until [ends]? Past
  /// [maxVoices], only if it is louder than the quietest one playing, or
  /// always if it [must] play (then it takes a voice on top of the others).
  bool _takeVoice(double now, double ends, double volume, {bool must = false}) {
    _voices.removeWhere((v) => v.$1 <= now);
    final loops = _loops.values.where((l) => l.wanted).length;
    if (must || _voices.length + loops < maxVoices) {
      _voices.add((ends, volume));
      return true;
    }
    if (_voices.isEmpty) return false;
    var quietest = 0;
    for (var i = 1; i < _voices.length; i++) {
      if (_voices[i].$2 < _voices[quietest].$2) quietest = i;
    }
    if (volume <= _voices[quietest].$2) return false; // the new one is the quietest: skipped
    _voices[quietest] = (ends, volume);
    return true;
  }

  /// How many sounds count as playing now (one-shots not yet at their end, and loops).
  int get playingNow {
    final now = _clock();
    return _voices.where((v) => v.$1 > now).length + _loops.values.where((l) => l.wanted).length;
  }

  void _fire(String file, double volume) {
    final pool = _pool[file];
    try {
      final playing = pool != null ? pool(volume) : _player(file, volume);
      // Playing happens in the background; catch errors that show up later too.
      unawaited(playing.catchError((Object e) => debugPrint('Could not play $file: $e')));
    } catch (e) {
      debugPrint('Could not play $file: $e');
    }
  }

  // --- Loops ---

  /// Which loops should play this frame (the game asks every frame: the chainsaw
  /// running, the jetpack thrusting, a fire burning, and only while the match
  /// is being played). Every other loop stops at once. A loop with no file
  /// (its stand-in is silent) plays nothing.
  void setLoops(Set<Sfx> wanted) {
    final now = _clock();
    for (final s in Sfx.values.where((s) => s.loop)) {
      final preview = (_previewUntil[s] ?? -1) > now;
      if (!preview) _previewUntil.remove(s);
      final on = _canPlay && hasFile(s) && (preview || (wanted.contains(s) && !silenced));
      on ? _startLoop(s) : _stopLoop(s);
    }
  }

  /// Is [s] playing (or starting)?
  bool isLooping(Sfx s) => _loops[s]?.wanted ?? false;

  /// Stop every loop now (pause, a screen change, mute, the round over).
  void stopLoops() {
    _previewUntil.clear();
    for (final s in [..._loops.keys]) {
      _stopLoop(s);
    }
  }

  /// Stop the game's loops (not a sound board preview).
  void _stopGameLoops() {
    for (final s in [..._loops.keys]) {
      if (!_previewUntil.containsKey(s)) _stopLoop(s);
    }
  }

  void _startLoop(Sfx s) {
    if (_loops[s]?.wanted ?? false) return;
    final loop = _loops[s] = _Loop();
    final file = _found[s]!.first;
    try {
      unawaited(_looper(file, s.volume * _level.factor * (_previewUntil.containsKey(s) ? 1 : _mix)).then((stop) {
        if (loop.wanted) {
          loop.stop = stop;
        } else {
          stop(); // stopped before it had even started
        }
      }).catchError((Object e) {
        debugPrint('Could not loop $file: $e');
      }));
    } catch (e) {
      debugPrint('Could not loop $file: $e');
    }
  }

  void _stopLoop(Sfx s) {
    final loop = _loops.remove(s);
    if (loop == null) return;
    loop.wanted = false;
    try {
      loop.stop?.call();
    } catch (e) {
      debugPrint('Could not stop ${s.name}: $e');
    }
  }
}

/// A loop playing (or starting: [stop] comes once the player is ready).
class _Loop {
  bool wanted = true;
  void Function()? stop;
}
