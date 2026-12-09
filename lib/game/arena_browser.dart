import 'dart:convert';
import 'dart:math';

import 'arena_checks.dart';
import 'arena_gen.dart';
import 'arena_playtest.dart';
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
  static const int checkMatches = 20; // before keeping: this many quick CPU vs CPU matches (see ArenaChecks.playProblems)...
  static const double checkBudgetMs = 8; // ...played this many milliseconds a frame, so the game doesn't freeze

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
  int leftWins = 0; // rounds won by the fighter starting on the left (the layouts aren't mirrored)
  int rightWins = 0;
  double fightTime = 0;
  final endings = <String, int>{};
  double _roundTime = 0;
  MatchPhase? _lastPhase;

  // --- The quick check before keeping ---
  PlaytestRun? _check; // running (or finished) for the arena on show
  List<String>? _checkProblems; // what the finished check found (empty: all good)
  String? _justKept; // kept by a check that passed: the Test Lab prints it

  /// A line under the keys: the check's progress, a warning, or what was kept ('' for nothing).
  String notice = '';

  /// Is the quick check still playing?
  bool get checking => _check != null && _checkProblems == null;

  /// Enter: the first press plays [checkMatches] quick matches; if they look
  /// fine the arena is kept straight away. If not, a warning shows and a second
  /// Enter keeps it anyway. Returns the arena's code when it is kept now.
  String? enter() {
    final a = arena;
    if (a == null || checking) return null;
    final found = _checkProblems;
    if (found == null) {
      _check = PlaytestRun(a, matches: checkMatches);
      notice = 'checking: 0/$checkMatches matches...';
      return null;
    }
    notice = found.isEmpty ? 'kept' : 'kept anyway';
    return keep();
  }

  /// The code of an arena the check just kept (once), for the Test Lab to print.
  String? takeKept() {
    final code = _justKept;
    _justKept = null;
    return code;
  }

  /// Play some more of the check: [frames] frames, or as many as fit in [checkBudgetMs].
  void stepCheck({int? frames}) {
    final run = _check;
    if (run == null || _checkProblems != null) return;
    if (frames != null) {
      run.step(frames);
    } else {
      final clock = Stopwatch()..start();
      while (!run.done && clock.elapsedMicroseconds < checkBudgetMs * 1000) {
        run.step(60);
      }
    }
    notice = 'checking: ${run.matchesPlayed}/$checkMatches matches...';
    if (!run.done) return;
    final found = _checkProblems = ArenaChecks.playProblems(run.stats);
    final s = run.stats;
    final line = 'left/right ${(100 * s.winSplit.$1).round()}/${(100 * s.winSplit.$2).round()}%, '
        'average ${s.rounds == 0 ? '-' : s.averageRound.toStringAsFixed(1)} s';
    if (found.isEmpty) {
      _justKept = keep();
      notice = 'check passed ($line): kept';
    } else {
      notice = 'WARNING: ${found.join(', ')}. Enter again keeps it anyway';
    }
  }

  /// Start counting afresh (a new arena).
  void resetStats() {
    _check = null;
    _checkProblems = null;
    notice = '';
    rounds = timeOuts = leftWins = rightWins = 0;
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
    stepCheck();
    if (match.phase == MatchPhase.fighting) _roundTime += dt;
    if (_lastPhase == MatchPhase.fighting && match.phase == MatchPhase.roundOver) {
      rounds++;
      fightTime += _roundTime;
      if (match.lastRoundWinner == 1) leftWins++;
      if (match.lastRoundWinner == 2) rightWins++;
      String ending;
      if (match.roundTimeLeft <= 0) {
        timeOuts++;
        ending = 'time-out';
      } else {
        final down = [match.p1, match.p2].where((f) => f.state == FighterState.defeated);
        ending = down.isEmpty ? 'time-out' : ArenaPlaytest.endingName(down.first.koCause, match.p1.arena);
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
    final won = max(1, leftWins + rightWins);
    return 'rounds $rounds  average ${(fightTime / rounds).toStringAsFixed(1)} s  '
        'left/right wins ${(100 * leftWins / won).round()}/${(100 * rightWins / won).round()}%  '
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
