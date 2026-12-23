import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;

import 'leaderboard.dart' show ScoreStore;

// Task 7.8: background music, one track for the menus and one for the fights.
// Task 11.1: and a song for each arena theme that has one (music_fight_<theme id>): during a match the arena's song
// plays instead of the fight music, once it is loaded.
//
// The game says every frame which track the screen wants (and whether the
// match is paused); this works out each track's volume from that and tells
// the sound engine. All the fades happen here, frame by frame, so tests can
// check them without real audio.

/// Where the MUSIC setting is kept in browser storage (the board window's staff reset writes it too).
const String musicSettingKey = 'rf_music';

/// Where the title demo's music on/off (M on the title) is kept in browser storage ('on' / 'off').
const String demoMusicKey = 'rf_demo_music';

/// The two music tracks (files in assets/audio/, seamless loops).
enum MusicTrack {
  menu('music_menu'),
  fight('music_fight');

  const MusicTrack(this.name);

  /// The file name without its extension (.mp3, else .wav).
  final String name;
}

/// The MUSIC setting: off, or how loud the music sits under the effects.
enum MusicLevel {
  off(0, 'OFF'),
  low(0.25, 'LOW'),
  medium(0.45, 'MEDIUM'),
  high(0.7, 'HIGH');

  const MusicLevel(this.factor, this.label);
  final double factor;
  final String label;
}

/// One music track playing in the sound engine.
abstract class MusicHandle {
  /// 0 to 1 (already multiplied by the MUSIC level and every fade).
  void setVolume(double volume);

  /// Stop it for good.
  void stop();
}

/// Starts [file] looping at [volume], [from] seconds in (wrapped round its length); null if it can't (no file, no
/// audio, not loaded yet).
typedef MusicStarter = Future<MusicHandle?> Function(String file, double volume, double from);

/// Loads (and decodes) an arena song: true once it is ready to start at once, false if it can't be.
typedef MusicLoader = Future<bool> Function(String file);

/// Drops a loaded arena song (its decoded sound takes a lot of memory).
typedef MusicDropper = void Function(String file);

/// The file name (without its extension) of the song for the arena theme [themeId].
String songName(String themeId) => '${MusicTrack.fight.name}_$themeId';

/// The menu songs (music_menu_01 to _03): song [demoSongNumber] (01) is the title demo's (looping); each time the menu
/// music starts, one of the others (02 or 03), never the same one twice in a row. The old single menu track
/// ([MusicTrack.menu]) only plays in the menus if neither of those can.
const int menuSongCount = 3;

/// The menu song the title's CPU vs CPU demo plays.
const int demoSongNumber = 1;

/// The file name (without its extension) of menu song [n] (1 to [menuSongCount]).
String menuSongName(int n) => '${MusicTrack.menu.name}_${n.toString().padLeft(2, '0')}';

class Music {
  Music({MusicStarter? starter, MusicLoader? loader, MusicDropper? dropper, Random? random})
      : _starter = starter, // ignore: prefer_initializing_formals
        _loader = loader, // ignore: prefer_initializing_formals
        _dropper = dropper, // ignore: prefer_initializing_formals
        _random = random ?? Random();

  // --- Tuning numbers ---
  static const double fadeTime = 0.8; // the crossfade between the menu and fight music (and any fade in or out)
  static const double dimFactor = 0.3; // paused, "Still there?" or the controls box: the fight music this loud
  static const double dimTime = 0.3; // ...reached over this long, and back
  static const double duckFactor = 0.4; // while a win, round won, run over or record sound plays
  static const double duckBackTime = 0.3; // ...then back up over this long
  static const double previewTime = 5; // the Test Lab sound board plays a track this long, then fades it out
  static const int maxSongs = 3; // arena songs kept decoded (or being loaded) at once: each takes 15-70 MB
  static const double demoMusicBoost = 2; // the title demo's song this many times the MUSIC level (its effects are at 40%)...
  static const double maxVolume = 1; // ...but never past the file's own level (no clipping)
  static const String storeKey = musicSettingKey;

  final MusicStarter? _starter;
  final MusicLoader? _loader;
  final MusicDropper? _dropper;
  final Random _random;

  // --- The MUSIC setting ---

  MusicLevel _level = MusicLevel.low;
  MusicLevel _lastOn = MusicLevel.low; // what M un-mutes back to
  ScoreStore? _store;

  MusicLevel get level => _level;
  set level(MusicLevel value) {
    if (value == _level) return;
    _level = value;
    if (value != MusicLevel.off) _lastOn = value;
    _store?.write(storeKey, value.name);
  }

  /// The level M brings back.
  MusicLevel get lastOn => _lastOn;

  // --- The title demo's music (M on the title) ---

  bool _demoOn = true;

  /// The title demo's music is on (M on the title turns it off and on; only the demo's: the MUSIC setting still rules
  /// over it, and the menus and fights don't follow this).
  bool get demoMusicOn => _demoOn;
  set demoMusicOn(bool value) {
    if (value == _demoOn) return;
    _demoOn = value;
    _store?.write(demoMusicKey, value ? 'on' : 'off');
  }

  /// M on the title: the demo's music off, or back on.
  void toggleDemoMusic() => demoMusicOn = !_demoOn;

  /// The menu's MUSIC line: OFF -> LOW -> MEDIUM -> HIGH -> OFF ([step] 1), or back the other way.
  void stepLevel(int step) => level = MusicLevel.values[(_level.index + step) % MusicLevel.values.length];

  /// Remember the setting in [store] (under [storeKey]) and read it from there now.
  void useStore(ScoreStore store) {
    _store = store;
    readSetting();
  }

  /// Read the setting again (the board window's staff reset may have put it back to LOW).
  void readSetting() {
    _demoOn = _store?.read(demoMusicKey) != 'off';
    final saved = _store?.read(storeKey);
    final found = MusicLevel.values.where((l) => l.name == saved).firstOrNull;
    if (found == null) return;
    _level = found;
    if (found != MusicLevel.off) _lastOn = found;
  }

  /// The booth reset (Shift+R three times on the board): LOW again, and the title demo's music back on.
  static void resetSetting(ScoreStore store) {
    store.write(storeKey, MusicLevel.low.name);
    store.write(demoMusicKey, 'on');
  }

  // --- State ---

  /// The player has pressed a key: music may play from now on.
  bool unlocked = false;

  /// The files found for each track (with their extension), set when the sounds are preloaded (and loaded then).
  final Map<MusicTrack, String> found = {};

  /// The arena songs found (theme id -> file, with its extension), set when the sounds are preloaded: only looked
  /// for in the asset list then, loaded when an arena with that theme comes up (see [prepare]).
  final Map<String, String> songs = {};

  /// The menu songs found (song number 1-3 -> file, with its extension), set when the sounds are preloaded: only looked
  /// for in the asset list then, each loaded when it is about to play (like the arena songs).
  final Map<int, String> menuSongs = {};

  String? _menuNow; // the menu song playing (or picked) since the menu music last started
  String? _menuNext; // the one the menu music starts with next time (loaded meanwhile)
  MusicTrack? _lastWanted; // what the screen wanted last frame (the menu music "starts" when it changes to the menu)

  /// The menu song picked for the menus now (null: none, the old menu track stands in).
  String? get menuSongNow => _menuNow;

  final Map<String, _Track> _tracks = {}; // by file
  final Set<String> _ready = {}; // arena songs loaded and decoded
  final Set<String> _loading = {};
  final Set<String> _failed = {}; // a song that would not load: the fight music stands in for it
  final Map<String, int> _used = {}; // when each song was last wanted (a count of frames), to drop the oldest
  int _frame = 0;
  String? _want; // the file playing (or fading in) now
  double _dim = 1;
  double _duck = 1;
  double _duckLeft = 0;
  String? _preview;
  double _previewLeft = 0;

  /// Lower the music for [seconds] (a big moment's sound is playing), then bring it back.
  void duck(double seconds) => _duckLeft = max(_duckLeft, seconds);

  /// The Test Lab sound board: play [track] for [previewTime], then fade it out.
  void preview(MusicTrack track) {
    final file = found[track];
    if (file != null) _previewFile(file);
  }

  /// The Test Lab sound board: play the song of the theme [themeId] for [previewTime] (once it is loaded).
  void previewSong(String themeId) {
    final file = songs[themeId];
    if (file == null) return preview(MusicTrack.fight); // (missing: the fight music stands in, as in a match)
    _load(file);
    _previewFile(file);
  }

  void _previewFile(String file) {
    _preview = file;
    _previewLeft = previewTime;
  }

  /// For the sound board: "music_menu_01  music_menu_01.mp3  FOUND", or "missing".
  String describeMenuSong(int n) {
    final file = menuSongs[n], what = n == demoSongNumber ? ' (title demo)' : ' (menus)';
    if (file == null) return '${menuSongName(n)}$what  missing';
    final state = _failed.contains(file) ? ', would not load' : _ready.contains(file) ? ', loaded' : '';
    return '${menuSongName(n)}$what  $file  FOUND$state';
  }

  /// The Test Lab sound board: play menu song [n] for [previewTime] (once it is loaded).
  void previewMenuSong(int n) {
    final file = menuSongs[n];
    if (file == null) return preview(MusicTrack.menu); // (missing: the old menu track stands in)
    _load(file);
    _previewFile(file);
  }

  /// For the sound board: "music_menu  music_menu.mp3  FOUND", or "missing (silent)".
  String describe(MusicTrack t) => found[t] != null ? '${t.name}  ${found[t]}  FOUND' : '${t.name}  missing (silent)';

  /// For the sound board: "music_fight_japan  music_fight_japan.mp3  FOUND", or "missing (plays the fight music)".
  String describeSong(String themeId) {
    final file = songs[themeId];
    if (file == null) return '${songName(themeId)}  missing (plays the fight music)';
    final state = _failed.contains(file) ? ', would not load' : _ready.contains(file) ? ', loaded' : '';
    return '${songName(themeId)}  $file  FOUND$state';
  }

  /// [t]'s volume now (0 to 1, all fades and the level included).
  double volumeOf(MusicTrack t) => found[t] == null ? 0 : volumeOfFile(found[t]!);

  /// Is [t] playing (or starting) in the engine?
  bool isPlaying(MusicTrack t) => found[t] != null && isFilePlaying(found[t]!);

  /// The volume of the track or song in [file] now.
  double volumeOfFile(String file) => _tracks[file] == null ? 0 : _volume(_tracks[file]!);

  /// Is the track or song in [file] playing (or starting) in the engine?
  bool isFilePlaying(String file) => _tracks[file]?.playing ?? false;

  /// The song for [themeId], loaded and ready to start at once?
  bool songReady(String themeId) => _ready.contains(songs[themeId]);

  /// The arena songs decoded or being decoded now.
  Set<String> get songsHeld => {..._ready, ..._loading};

  /// How far into [file] it is (or will carry on from), in seconds.
  double positionOf(String file) => _tracks[file]?.position ?? 0;

  double _volume(_Track t) => _levelFor(t) * t.fade * _dim * _duck;

  /// The MUSIC level for [t]: the title demo's song gets [demoMusicBoost] (capped at [maxVolume]), so it stays the main
  /// sound over the demo's effects even on LOW; everything else plays at the level as set.
  double _levelFor(_Track t) => identical(_tracks[demoSong], t) ? min(maxVolume, _level.factor * demoMusicBoost) : _level.factor;

  /// The title demo's song's volume at full fade for the MUSIC level [l] (see [demoMusicBoost]).
  static double demoMusicVolume(MusicLevel l) => min(maxVolume, l.factor * demoMusicBoost);

  /// A new match: the arena songs start from the beginning again (within a match they carry on where they were).
  void newMatch() {
    for (final e in _tracks.entries) {
      if (_isSong(e.key)) e.value.position = 0; // (one still fading out from the last match counts from 0: it is going)
    }
  }

  bool _isSong(String file) => songs.containsValue(file);

  /// An arena song or a menu song: loaded on demand (and dropped again), not at the start.
  bool _onDemand(String file) => _isSong(file) || menuSongs.containsValue(file);

  /// The title demo's song (music_menu_01), if found.
  String? get demoSong => menuSongs[demoSongNumber];

  /// The menu songs that can still play in the menus (found, not failed to load, and not the demo's).
  List<String> get _menuChoices => [
        for (final e in menuSongs.entries)
          if (e.key != demoSongNumber && !_failed.contains(e.value)) e.value,
      ];

  /// A random menu song other than [not] (any, if it is the only one left); null if none can play.
  String? _pickMenu(String? not) {
    final choices = _menuChoices;
    if (choices.isEmpty) return null;
    final others = choices.where((f) => f != not).toList();
    final from = others.isEmpty ? choices : others;
    return from[_random.nextInt(from.length)];
  }

  /// The menu music starts: the song picked for it ([_menuNext], else a random one), never the one played last; and
  /// the next time's is picked now (another one), to be loaded meanwhile.
  void _startMenu() {
    final last = _menuNow;
    final next = _menuNext;
    _menuNow = next != null && next != last && _menuChoices.contains(next) ? next : _pickMenu(last);
    _menuNext = _pickMenu(_menuNow);
  }

  /// The file the menus play now: the picked menu song once it is loaded (nothing while it loads: it is loaded ahead,
  /// so that is rare); if it won't load, another; with none left (or none found), the old menu track.
  String? _menuFile() {
    for (var tries = 0; tries <= menuSongCount; tries++) {
      final f = _menuNow;
      if (f == null) return found[MusicTrack.menu];
      _load(f);
      if (_ready.contains(f)) return f;
      if (!_failed.contains(f)) return null; // (still loading: a moment's quiet)
      _menuNow = _pickMenu(f); // (it wouldn't load: another one)
      if (_menuNext == _menuNow || _menuNext == null || _failed.contains(_menuNext)) _menuNext = _pickMenu(_menuNow);
    }
    return found[MusicTrack.menu];
  }

  /// Start loading the song for [themeId] (an arena coming up), unless it is loaded, loading or missing.
  void prepare(String? themeId) {
    final file = themeId == null ? null : songs[themeId];
    if (file != null) _load(file);
  }

  void _load(String file) {
    _used[file] = _frame;
    final loader = _loader;
    // (Not before the first key or click: the browser can't decode music yet, and the engine would say it failed,
    // which would count for good. The title's demo song and the next menu song were asked for that early.)
    if (!unlocked || loader == null || _ready.contains(file) || _loading.contains(file) || _failed.contains(file)) return;
    if (!_makeRoom()) return; // (every song held is playing or fading: tried again later)
    _loading.add(file);
    try {
      unawaited(loader(file).then((ok) {
        if (!_loading.remove(file)) return; // dropped meanwhile
        if (ok) {
          _ready.add(file);
        } else {
          _failed.add(file);
        }
      }).catchError((Object e) {
        _loading.remove(file);
        _failed.add(file);
        debugPrint('Could not load the music $file: $e');
      }));
    } catch (e) {
      _loading.remove(file);
      _failed.add(file);
      debugPrint('Could not load the music $file: $e');
    }
  }

  /// Room for one more song in [maxSongs]: drop the one wanted longest ago that isn't playing, fading or wanted now.
  bool _makeRoom() {
    while (_ready.length + _loading.length >= maxSongs) {
      final free = _ready.where((f) => f != _want && f != _preview && !(_tracks[f]?.playing ?? false) && (_tracks[f]?.fade ?? 0) <= 0).toList()
        ..sort((a, b) => (_used[a] ?? -1).compareTo(_used[b] ?? -1));
      if (free.isEmpty) return false;
      final drop = free.first;
      _ready.remove(drop);
      try {
        _dropper?.call(drop);
      } catch (e) {
        debugPrint('Could not drop the music $drop: $e');
      }
    }
    return true;
  }

  /// Every frame: [want] is the track the screen wants (null: none, the other fades out over [fadeTime]); with the
  /// fight music, [song] is the arena's theme (its song plays instead once loaded, the fight music until then) and
  /// [next] the next arena's theme, if known (its song is loaded meanwhile). [dim]: the pause / "Still there?" /
  /// controls box. [demo]: the title's demo is on (no [want]): its song plays, looping, unless [demoMusicOn] is off.
  void update(double dt, {MusicTrack? want, String? song, String? next, bool dim = false, bool demo = false}) {
    _frame++;
    String? wantFile = want == null ? null : found[want];
    final demoFile = demoSong;
    if (demo && want == null && demoFile != null) {
      _load(demoFile); // (loaded at once: the title is where the game starts; it carries on loading while muted)
      if (_demoOn && _ready.contains(demoFile)) wantFile = demoFile;
    }
    // The menu songs: a new one each time the menu music starts (it keeps playing, looping, while the menus stay).
    if (menuSongs.isNotEmpty) {
      if (want == MusicTrack.menu) {
        if (_lastWanted != MusicTrack.menu || (_menuNow == null && _menuChoices.isNotEmpty)) _startMenu();
        wantFile = _menuFile();
      } else {
        _menuNext ??= _pickMenu(_menuNow);
        final next = _menuNext;
        if (next != null) _load(next); // (the next one loaded ahead, in a fight or on the title)
      }
    }
    _lastWanted = want;
    if (want == MusicTrack.fight && song != null) {
      final file = songs[song];
      if (file != null) {
        _load(file);
        if (_ready.contains(file)) wantFile = file;
        if (_ready.contains(file) || _failed.contains(file)) prepare(next); // (the next arena's, once this one is in)
      }
    }
    if (_previewLeft > 0) {
      _previewLeft -= dt;
      final p = _preview;
      if (_previewLeft > 0 && p != null) {
        _used[p] = _frame;
        wantFile = !_onDemand(p) || _ready.contains(p)
            ? p
            : (_failed.contains(p) ? found[menuSongs.containsValue(p) ? MusicTrack.menu : MusicTrack.fight] : null);
      } else if (p != wantFile) {
        wantFile = null; // (the preview fades out)
      }
      if (_previewLeft <= 0) _preview = null;
    }
    _want = wantFile;
    if (wantFile != null) _tracks.putIfAbsent(wantFile, _Track.new);

    // The pause dim and the duck move smoothly toward where they should be.
    final dimTarget = dim ? dimFactor : 1.0;
    final dimStep = dt * (1 - dimFactor) / dimTime;
    _dim = _dim < dimTarget ? min(dimTarget, _dim + dimStep) : max(dimTarget, _dim - dimStep);
    if (_duckLeft > 0) {
      _duckLeft -= dt;
      _duck = duckFactor;
    } else {
      _duck = min(1, _duck + dt * (1 - duckFactor) / duckBackTime);
    }

    final on = unlocked && _level != MusicLevel.off;
    for (final e in _tracks.entries) {
      final file = e.key, track = e.value;
      final song = _isSong(file);
      if (!on || (_onDemand(file) && !_ready.contains(file))) {
        track.fade = 0; // off at once (M, MUSIC: OFF), or nothing to play (a song dropped)
        _stop(track);
        continue;
      }
      if (song && track.playing && track.handle != null) {
        track.position += dt; // (where it is, to carry on from there next time in this match)
        _used[file] = _frame;
      }
      final target = wantFile == file ? 1.0 : 0.0;
      track.fade = track.fade < target ? min(target, track.fade + dt / fadeTime) : max(target, track.fade - dt / fadeTime);
      if (track.fade <= 0) {
        _stop(track);
        continue;
      }
      if (!track.playing) _start(file, track, from: song ? track.position : 0);
      track.setVolume(_volume(track));
    }
  }

  void _start(String file, _Track track, {double from = 0}) {
    final starter = _starter;
    if (starter == null) return;
    track.playing = true;
    final start = ++track.starts;
    final volume = _volume(track);
    try {
      unawaited(starter(file, volume, from).then((handle) {
        if (!track.playing || track.starts != start) {
          handle?.stop(); // stopped before it had even started
          return;
        }
        if (handle == null) {
          track.playing = false; // not ready yet (still decoding): asked again next frame
          return;
        }
        track.handle = handle;
        handle.setVolume(_volume(track));
      }).catchError((Object e) {
        track.playing = false;
        debugPrint('Could not play the music $file: $e');
      }));
    } catch (e) {
      track.playing = false;
      debugPrint('Could not play the music $file: $e');
    }
  }

  void _stop(_Track track) {
    if (!track.playing) return;
    track.playing = false;
    track.starts++;
    final handle = track.handle;
    track.handle = null;
    track.lastVolume = -1;
    try {
      handle?.stop();
    } catch (e) {
      debugPrint('Could not stop the music: $e');
    }
  }

  /// Stop every track now (no fade).
  void stopAll() {
    for (final track in _tracks.values) {
      track.fade = 0;
      _stop(track);
    }
  }
}

/// One track's state: how far faded in, and its engine handle once started.
class _Track {
  double fade = 0;
  bool playing = false;
  MusicHandle? handle;
  int starts = 0; // counts the starts, so a late one that was stopped meanwhile is stopped too
  double lastVolume = -1;
  double position = 0; // an arena song: seconds played so far in this match (it carries on from here)

  void setVolume(double v) {
    if ((v - lastVolume).abs() < 1e-4) return;
    lastVolume = v;
    handle?.setVolume(v);
  }
}
