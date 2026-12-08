import 'dart:convert';

import 'arena_gen.dart';
import 'arenas.dart';
import 'fighter.dart';
import 'leaderboard.dart';
import 'match.dart';

/// The Test Lab's arena browser (QA and dev only): a generated arena, fully
/// zoomed out, with CPU vs CPU playing in it. Left/Right change the theme,
/// Up/Down the seed, Enter keeps it (as Dart code, see [ArenaCode]). It
/// counts how the rounds go, so the good arenas are easy to spot. Only
/// rules here; the Test Lab moves the match and the game draws it.
class ArenaBrowser {
  ArenaBrowser({ScoreStore? store}) : _store = store ?? MemoryScoreStore();

  // --- Tuning numbers ---
  static const String keptKey = 'rf_kept_arenas'; // where kept arenas are saved (localStorage on the web)

  final ScoreStore _store;

  /// The browser is showing.
  bool open = false;

  /// Which theme (in [ArenaThemes.generated]) and the arena on show.
  int themeIndex = 0;
  Arena? arena;

  ArenaTheme get theme => ArenaThemes.generated[themeIndex];

  // --- How the rounds go in the arena on show ---
  int rounds = 0;
  int timeOuts = 0;
  double fightTime = 0;
  final endings = <String, int>{};
  double _roundTime = 0;
  MatchPhase? _lastPhase;

  /// Start counting afresh (a new arena).
  void resetStats() {
    rounds = timeOuts = 0;
    fightTime = _roundTime = 0;
    endings.clear();
    _lastPhase = null;
  }

  /// The arena for the current theme from [seed] on (the first seed that passes the checks).
  Arena generate(int seed) => arena = ArenaGenerator.make(theme, seed);

  /// The next arena for the current theme (the next seed that passes).
  Arena nextSeed() => generate((arena?.seed ?? -1) + 1);

  /// The arena before (the previous seed that passes), or the same one if there is none.
  Arena previousSeed() {
    final before = ArenaGenerator.makeBefore(theme, arena?.seed ?? 0);
    if (before != null) arena = before;
    return arena!;
  }

  /// The next (+1) or previous (-1) theme, from its first seed.
  Arena changeTheme(int step) {
    themeIndex = (themeIndex + step) % ArenaThemes.generated.length;
    return generate(0);
  }

  /// Runs every frame of game time while open: counts the rounds of [match].
  void update(MatchController match, double dt) {
    if (match.phase == MatchPhase.fighting) _roundTime += dt;
    if (_lastPhase == MatchPhase.fighting && match.phase == MatchPhase.roundOver) {
      rounds++;
      fightTime += _roundTime;
      String ending;
      if (match.roundTimeLeft <= 0) {
        timeOuts++;
        ending = 'time-out';
      } else {
        final down = [match.p1, match.p2].where((f) => f.state == FighterState.defeated);
        ending = down.isEmpty ? 'time-out' : (down.first.koCause?.name ?? 'punch');
      }
      endings[ending] = (endings[ending] ?? 0) + 1;
    }
    if (match.phase != MatchPhase.fighting) _roundTime = 0;
    _lastPhase = match.phase;
  }

  /// "Paper Dungeon  seed 7  2000 x 1350" for the top of the screen.
  String get title {
    final a = arena;
    return a == null ? '' : '${a.name}  seed ${a.seed}  ${a.width.round()} x ${a.height.round()}';
  }

  /// "rounds 6  average 8.2 s  time-outs 0%  |  stick 50%  pit 17% ..." (live, from the CPU vs CPU play).
  String get statsLine {
    if (rounds == 0) return 'rounds 0 (watching the first round...)';
    final ends = (endings.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        .map((e) => '${e.key} ${(100 * e.value / rounds).round()}%')
        .join('  ');
    return 'rounds $rounds  average ${(fightTime / rounds).toStringAsFixed(1)} s  '
        'time-outs ${(100 * timeOuts / rounds).round()}%   |   $ends';
  }

  // --- Kept arenas ---

  /// The arenas kept so far, as Dart code.
  List<String> get kept {
    try {
      final raw = _store.read(keptKey);
      return raw == null ? [] : [for (final s in jsonDecode(raw) as List) s as String];
    } catch (_) {
      return []; // unreadable: start a new list
    }
  }

  /// How many arenas are kept (remembered, so drawing it doesn't read the store every frame).
  int get keptCount => _keptCount ??= kept.length;
  int? _keptCount;

  /// Keep the arena on show: returns its Dart code (the Test Lab prints it) and saves it with the others.
  String? keep() {
    final a = arena;
    if (a == null) return null;
    final code = ArenaCode.of(a);
    final all = [...kept.where((k) => k != code), code];
    _store.write(keptKey, jsonEncode(all));
    _keptCount = all.length;
    return code;
  }

  /// Every kept arena, ready to paste into Arenas.all.
  String get keptCode => kept.join(',\n');

  /// Forget the kept arenas.
  void clearKept() {
    _store.write(keptKey, '[]');
    _keptCount = 0;
  }
}
