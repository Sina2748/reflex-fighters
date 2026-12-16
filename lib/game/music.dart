import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;

import 'leaderboard.dart' show ScoreStore;

// Task 7.8: background music, one track for the menus and one for the fights.
//
// The game says every frame which track the screen wants (and whether the
// match is paused); this works out each track's volume from that and tells
// the sound engine. All the fades happen here, frame by frame, so tests can
// check them without real audio.

/// Where the MUSIC setting is kept in browser storage (the board window's staff reset writes it too).
const String musicSettingKey = 'rf_music';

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

/// Starts [file] looping at [volume]; null if it can't (no file, no audio).
typedef MusicStarter = Future<MusicHandle?> Function(String file, double volume);

class Music {
  Music({MusicStarter? starter}) : _starter = starter; // ignore: prefer_initializing_formals

  // --- Tuning numbers ---
  static const double fadeTime = 0.8; // the crossfade between the menu and fight music (and any fade in or out)
  static const double dimFactor = 0.3; // paused, "Still there?" or the controls box: the fight music this loud
  static const double dimTime = 0.3; // ...reached over this long, and back
  static const double duckFactor = 0.4; // while a win, round won, run over or record sound plays
  static const double duckBackTime = 0.3; // ...then back up over this long
  static const double titleIdleTime = 30; // no key this long on the title: the music fades out
  static const double previewTime = 5; // the Test Lab sound board plays a track this long, then fades it out
  static const String storeKey = musicSettingKey;

  final MusicStarter? _starter;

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

  /// The menu's MUSIC line: OFF -> LOW -> MEDIUM -> HIGH -> OFF ([step] 1), or back the other way.
  void stepLevel(int step) => level = MusicLevel.values[(_level.index + step) % MusicLevel.values.length];

  /// Remember the setting in [store] (under [storeKey]) and read it from there now.
  void useStore(ScoreStore store) {
    _store = store;
    readSetting();
  }

  /// Read the setting again (the board window's staff reset may have put it back to LOW).
  void readSetting() {
    final saved = _store?.read(storeKey);
    final found = MusicLevel.values.where((l) => l.name == saved).firstOrNull;
    if (found == null) return;
    _level = found;
    if (found != MusicLevel.off) _lastOn = found;
  }

  /// The booth reset (Shift+R three times on the board): LOW again.
  static void resetSetting(ScoreStore store) => store.write(storeKey, MusicLevel.low.name);

  // --- State ---

  /// The player has pressed a key: music may play from now on.
  bool unlocked = false;

  /// The files found for each track (with their extension), set when the sounds are preloaded.
  final Map<MusicTrack, String> found = {};

  final Map<MusicTrack, _Track> _tracks = {for (final t in MusicTrack.values) t: _Track()};
  double _dim = 1;
  double _duck = 1;
  double _duckLeft = 0;
  double _idle = 0;
  MusicTrack? _preview;
  double _previewLeft = 0;

  /// A key was pressed: the title's idle fade starts counting again (and brings the music back).
  void noteKey() => _idle = 0;

  /// Lower the music for [seconds] (a big moment's sound is playing), then bring it back.
  void duck(double seconds) => _duckLeft = max(_duckLeft, seconds);

  /// The Test Lab sound board: play [track] for [previewTime], then fade it out.
  void preview(MusicTrack track) {
    _preview = track;
    _previewLeft = previewTime;
  }

  /// For the sound board: "music_menu  music_menu.mp3  FOUND", or "missing (silent)".
  String describe(MusicTrack t) => found[t] != null ? '${t.name}  ${found[t]}  FOUND' : '${t.name}  missing (silent)';

  /// [t]'s volume now (0 to 1, all fades and the level included).
  double volumeOf(MusicTrack t) => _volume(t);

  /// Is [t] playing (or starting) in the engine?
  bool isPlaying(MusicTrack t) => _tracks[t]!.playing;

  double _volume(MusicTrack t) => _level.factor * _tracks[t]!.fade * _dim * _duck;

  /// Every frame: [want] is the track the screen wants (null: none), [dim] the
  /// pause / "Still there?" / controls box, [title] the title screen (where
  /// the music fades out after [titleIdleTime] with no key).
  void update(double dt, {MusicTrack? want, bool dim = false, bool title = false}) {
    _idle += dt;
    if (title && _idle >= titleIdleTime) want = null;
    if (_previewLeft > 0) {
      _previewLeft -= dt;
      want = _previewLeft > 0 ? _preview : (_preview == want ? want : null);
      if (_previewLeft <= 0) _preview = null;
    }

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
    for (final t in MusicTrack.values) {
      final track = _tracks[t]!;
      if (!on || found[t] == null) {
        track.fade = 0; // off at once (M, MUSIC: OFF), or nothing to play
        _stop(track);
        continue;
      }
      final target = want == t ? 1.0 : 0.0;
      track.fade = track.fade < target ? min(target, track.fade + dt / fadeTime) : max(target, track.fade - dt / fadeTime);
      if (track.fade <= 0) {
        _stop(track);
        continue;
      }
      if (!track.playing) _start(t, track);
      track.setVolume(_volume(t));
    }
  }

  void _start(MusicTrack t, _Track track) {
    final starter = _starter;
    final file = found[t];
    if (starter == null || file == null) return;
    track.playing = true;
    final start = ++track.starts;
    final volume = _volume(t);
    try {
      unawaited(starter(file, volume).then((handle) {
        if (!track.playing || track.starts != start) {
          handle?.stop(); // stopped before it had even started
          return;
        }
        if (handle == null) {
          track.playing = false; // not ready yet (still decoding): asked again next frame
          return;
        }
        track.handle = handle;
        handle.setVolume(_volume(t));
      }).catchError((Object e) {
        debugPrint('Could not play the music $file: $e');
      }));
    } catch (e) {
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

  /// Stop both tracks now (no fade).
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

  void setVolume(double v) {
    if ((v - lastVolume).abs() < 1e-4) return;
    lastVolume = v;
    handle?.setVolume(v);
  }
}
