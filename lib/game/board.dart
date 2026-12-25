import 'leaderboard.dart';
import 'camera_fx.dart' show ShakeLevel, shakeSettingKey;
import 'rumble.dart' show Rumble;
import 'music.dart' show MusicLevel, musicSettingKey;
import 'sound_list.dart' show soundSettingKey;

/// The second-screen board (the game opened with ?board): it re-reads the
/// scores and the live state from the shared store about once a second,
/// makes new entries flash, and lets staff clear the board. Only rules here;
/// board_game.dart draws it.
class BoardView {
  BoardView(this.store) : board = Leaderboard(store) {
    for (final e in board.entries) {
      _known.add(e); // what is already there when the board opens doesn't flash
    }
    live = LiveState.read(store);
  }

  // --- Tuning numbers ---
  static const double refreshEvery = 1.0; // seconds between re-reading the store
  static const Duration staleAfter = Duration(seconds: 30); // an older live state means nobody is playing
  static const Duration flashTime = Duration(seconds: 4); // a new entry flashes this long
  static const int resetPresses = 3; // Shift+R this many times...
  static const Duration resetWindow = Duration(seconds: 2); // ...within this long clears the board

  final ScoreStore store;
  final Leaderboard board;
  LiveState? live;

  final _known = <LeaderboardEntry>{};
  final _flashUntil = <LeaderboardEntry, DateTime>{};
  final _resetPressTimes = <DateTime>[];
  double _sinceRefresh = 0;

  List<LeaderboardEntry> get entries => board.entries;

  /// Runs every frame: re-reads the store once a second.
  void update(double dt, DateTime now) {
    _sinceRefresh += dt;
    if (_sinceRefresh < refreshEvery) return;
    _sinceRefresh = 0;
    refresh(now);
  }

  /// Read the scores and the live state again; any entry not seen before starts flashing.
  void refresh(DateTime now) {
    board.load();
    live = LiveState.read(store);
    for (final e in board.entries) {
      if (_known.add(e)) _flashUntil[e] = now.add(flashTime);
    }
    _flashUntil.removeWhere((_, until) => !until.isAfter(now));
  }

  /// Is [e] new (still flashing) at [now]?
  bool isFlashing(LeaderboardEntry e, DateTime now) => _flashUntil[e]?.isAfter(now) ?? false;

  /// "NOW PLAYING: SURVIVAL - BEATEN 3" during a run, "NOW PLAYING: 2 PLAYERS"
  /// during a 2 player match, '' otherwise (or when the live state is old:
  /// the game window was closed or the game sat still).
  static String nowPlaying(LiveState? live, DateTime now) {
    if (live == null || now.difference(live.updated) > staleAfter) return '';
    const matchScreens = {'playing', 'paused', 'controls', 'stillThere'};
    if (!matchScreens.contains(live.screen)) return '';
    return live.mode == 'survival' ? 'NOW PLAYING: SURVIVAL - BEATEN ${live.beaten}' : 'NOW PLAYING: 2 PLAYERS';
  }

  /// Staff pressed Shift+R. The third press within [resetWindow] clears the board.
  /// Returns true when it did.
  bool staffResetKey(DateTime now) {
    _resetPressTimes
      ..add(now)
      ..removeWhere((t) => now.difference(t) > resetWindow);
    if (_resetPressTimes.length < resetPresses) return false;
    _resetPressTimes.clear();
    board.clear();
    store.write(soundSettingKey, 'high'); // the game's SOUND setting back to HIGH too (it reads it on its next title)
    store.write(musicSettingKey, MusicLevel.low.name); // ...and MUSIC back to LOW
    store.write(shakeSettingKey, ShakeLevel.full.name); // ...and SCREEN SHAKE back to FULL
    store.write(Rumble.settingKey, 'on'); // ...and CONTROLLER RUMBLE back to ON
    _known.clear();
    _flashUntil.clear();
    return true;
  }
}
