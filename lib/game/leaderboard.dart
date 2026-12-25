import 'dart:convert';

/// Where scores are kept: a tiny key/value store of strings. The game uses
/// the browser's localStorage (see browser_store.dart); tests use [MemoryScoreStore].
/// A store must never throw: a broken or blocked store reads null and forgets writes.
abstract class ScoreStore {
  String? read(String key);
  void write(String key, String value);
}

/// Keeps everything in memory (tests, and the fallback when there is no browser storage).
class MemoryScoreStore implements ScoreStore {
  final values = <String, String>{};

  @override
  String? read(String key) => values[key];

  @override
  void write(String key, String value) => values[key] = value;
}

/// One saved Survival run: who (three letters), how many opponents beaten, when.
class LeaderboardEntry {
  const LeaderboardEntry({required this.initials, required this.beaten, required this.when});

  final String initials;
  final int beaten;
  final DateTime when;

  Map<String, Object> toJson() => {'initials': initials, 'beaten': beaten, 'when': when.toIso8601String()};

  /// Null if it isn't a proper entry (wrong letters, nothing beaten, a bad date).
  static LeaderboardEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final initials = json['initials'], beaten = json['beaten'], when = json['when'];
    if (initials is! String || !RegExp(r'^[A-Z]{3}$').hasMatch(initials)) return null;
    if (beaten is! int || beaten < 1 || when is! String) return null;
    final date = DateTime.tryParse(when);
    return date == null ? null : LeaderboardEntry(initials: initials, beaten: beaten, when: date);
  }

  /// "1.  ABC   7"-style text pieces are drawn by the game; this is just for tests and logs.
  @override
  String toString() => '$initials $beaten';

  @override
  bool operator ==(Object other) =>
      other is LeaderboardEntry && other.initials == initials && other.beaten == beaten && other.when == when;

  @override
  int get hashCode => Object.hash(initials, beaten, when);
}

/// "King of the Booth": the best Survival runs on this computer, highest
/// first; on a tie the older run stays above. Saved in a [ScoreStore].
class Leaderboard {
  Leaderboard(this.store) {
    load();
  }

  static const int size = 10; // runs kept
  static const String storageKey = 'rf_leaderboard';

  final ScoreStore store;
  final entries = <LeaderboardEntry>[];

  /// Would a run that beat [beaten] opponents get on the board? (Never with 0;
  /// on a full board it has to beat the 10th place.)
  bool qualifies(int beaten) => beaten >= 1 && (entries.length < size || beaten > entries.last.beaten);

  /// Put a run on the board (and save). Returns its rank (1 = top), or 0 if it didn't make it.
  int add(LeaderboardEntry entry) {
    entries.add(entry);
    _sort();
    if (entries.length > size) entries.removeRange(size, entries.length);
    save();
    return entries.indexOf(entry) + 1; // 0 when it was the one dropped
  }

  void clear() {
    entries.clear();
    save();
  }

  void _sort() => entries.sort((a, b) => a.beaten != b.beaten ? b.beaten.compareTo(a.beaten) : a.when.compareTo(b.when));

  /// Read the board from the store. Anything broken (bad JSON, blocked
  /// storage) gives an empty board; the game then carries on in memory.
  void load() {
    entries.clear();
    try {
      final text = store.read(storageKey);
      if (text == null) return;
      final list = jsonDecode(text);
      if (list is! List) return;
      for (final item in list) {
        final entry = LeaderboardEntry.fromJson(item);
        if (entry != null) entries.add(entry);
      }
      _sort();
      if (entries.length > size) entries.removeRange(size, entries.length);
    } catch (_) {
      entries.clear();
    }
  }

  /// Catch up with the store before using the board: the second-screen board
  /// may have cleared it (staff reset) since this window loaded it. If the
  /// store can't be read (blocked storage), the board in memory is kept.
  void reload() {
    String? text;
    try {
      text = store.read(storageKey);
    } catch (_) {
      return;
    }
    if (text != null) load();
  }

  void save() {
    try {
      store.write(storageKey, jsonEncode([for (final e in entries) e.toJson()]));
    } catch (_) {
      // Storage blocked or full: the board lives on in memory for this session.
    }
  }
}

/// Typing three initials with only Up/Down/Left/Right and one confirm key.
/// Letters start at "AAA". Only rules here; the game draws it.
class InitialsEntry {
  // --- Tuning numbers ---
  static const int length = 3;
  static const double idleSaveTime = 15; // no key this long: save the letters as they are
  static const double keyGuardTime = 0.4; // keys do nothing this long after the screen appears

  final _letters = List<int>.filled(length, 0); // 0 = A ... 25 = Z

  /// Which letter is being changed (0, 1, 2).
  int position = 0;

  /// All three letters are confirmed (or the idle time ran out, or Esc skipped it).
  bool done = false;

  /// Esc on the first letter: done without saving (the run is not added to the board).
  bool skipped = false;

  /// Seconds since the screen appeared, and since the last key.
  double age = 0;
  double idle = 0;

  String get initials => String.fromCharCodes([for (final l in _letters) 65 + l]);

  /// The letter at [i], e.g. "A".
  String letter(int i) => initials[i];

  void update(double dt) {
    age += dt;
    if (done) return;
    idle += dt;
    if (idle >= idleSaveTime) done = true; // nobody there: keep what is there
  }

  /// A key counts only after the short guard, and never once done.
  bool _key() {
    if (done || age < keyGuardTime) return false;
    idle = 0;
    return true;
  }

  /// Up (+1, towards Z) or Down (-1): change the letter, wrapping Z <-> A.
  void change(int step) {
    if (_key()) _letters[position] = (_letters[position] + step) % 26;
  }

  /// Left (-1) or Right (+1): the letter before or after.
  void move(int step) {
    if (_key()) position = (position + step).clamp(0, length - 1);
  }

  /// Esc: back to the letter before (like Left); on the first letter, done
  /// without saving ([skipped]).
  void back() {
    if (!_key()) return;
    if (position == 0) {
      skipped = done = true;
    } else {
      position--;
    }
  }

  /// A click or tap on letter [i]: it becomes the one being changed.
  void select(int i) {
    if (_key()) position = i.clamp(0, length - 1);
  }

  /// The OK button: done with the letters as they are.
  void finish() {
    if (_key()) done = true;
  }

  /// Confirm this letter and go on to the next; after the last one, done.
  void confirm() {
    if (!_key()) return;
    if (position == length - 1) {
      done = true;
    } else {
      position++;
    }
  }
}

/// What the game is doing, for the second-screen board's "NOW PLAYING" line.
class LiveState {
  const LiveState({required this.screen, required this.mode, required this.beaten, required this.updated});

  static const String storageKey = 'rf_live';

  final String screen; // a ScreenFlow screen name, e.g. "playing"
  final String mode; // "twoPlayer" or "survival"
  final int beaten;
  final DateTime updated;

  String toJsonText() =>
      jsonEncode({'screen': screen, 'mode': mode, 'beaten': beaten, 'updated': updated.toIso8601String()});

  /// The live state in [store], or null if there is none or it is broken.
  static LiveState? read(ScoreStore store) {
    try {
      final json = jsonDecode(store.read(storageKey) ?? 'null');
      if (json is! Map) return null;
      final screen = json['screen'], mode = json['mode'], beaten = json['beaten'], updated = json['updated'];
      if (screen is! String || mode is! String || beaten is! int || updated is! String) return null;
      final when = DateTime.tryParse(updated);
      return when == null ? null : LiveState(screen: screen, mode: mode, beaten: beaten, updated: when);
    } catch (_) {
      return null;
    }
  }
}

/// Writes the [LiveState] whenever it changes, and again every [heartbeat]
/// seconds while it doesn't, so the board can tell a game that is still
/// running from one whose window was closed.
class LiveReporter {
  LiveReporter(this.store);

  static const Duration heartbeat = Duration(seconds: 10);

  final ScoreStore store;
  (String, String, int)? _last;
  DateTime? _lastWrite;

  void report({required String screen, required String mode, required int beaten, required DateTime now}) {
    final state = (screen, mode, beaten);
    if (state == _last && _lastWrite != null && now.difference(_lastWrite!) < heartbeat) return;
    _last = state;
    _lastWrite = now;
    try {
      store.write(LiveState.storageKey,
          LiveState(screen: screen, mode: mode, beaten: beaten, updated: now).toJsonText());
    } catch (_) {
      // The board just won't show "NOW PLAYING".
    }
  }
}
