import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import 'arena.dart';
import 'arenas.dart';
import 'controls.dart';
import 'cpu.dart';
import 'fighter.dart';
import 'match.dart';

/// How rounds went in an arena over a run of demo matches (see [playtest]):
/// the arena checks' win check and the simulation tests use it.
class ArenaPlaytest {
  int rounds = 0, timeOuts = 0, matches = 0;

  /// Rounds won by an air attack (a punch or stick swing started in the air).
  int airKos = 0;

  /// Rounds won by the fighter starting on the left (player 1) and on the right (player 2).
  int leftWins = 0, rightWins = 0;

  /// Times the left / right fighter got into a station (a missile, quadcopter or air strike booth).
  int leftStation = 0, rightStation = 0;

  /// How the rounds that someone won were split between the two sides (left, right), 0..1 each.
  (double, double) get winSplit {
    final won = leftWins + rightWins;
    return won == 0 ? (0.5, 0.5) : (leftWins / won, rightWins / won);
  }
  double fightTime = 0;
  final endings = <String, int>{}; // how rounds ended: punch, stick, dart, grenade, mine, pit, fire, sea, lava, time-out

  double get averageRound => fightTime / rounds;

  /// How a round ended, in a word: the KO's cause ('lava' for a fall into a
  /// lava stretch, the one under [x] in [layout]).
  static String endingName(KoCause? cause, ArenaLayout layout, double x) =>
      cause == KoCause.sea && (layout.seaUnder(x)?.lava ?? false)
          ? 'lava'
          : cause == KoCause.bomb
              ? 'grenade' // (the code still calls it a bomb)
              : (cause?.name ?? 'punch');
  double share(String ending) => (endings[ending] ?? 0) / rounds;

  /// The most common way a round ended, and how often.
  (String, double) get commonest {
    final top = endings.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return (top.key, top.value / rounds);
  }

  String get summary => '$matches matches, $rounds rounds, average ${averageRound.toStringAsFixed(1)} s, '
      'left/right wins ${(100 * winSplit.$1).round()}/${(100 * winSplit.$2).round()}%, '
      'time-outs ${(100 * timeOuts / rounds).round()}%, air KOs ${(100 * airKos / rounds).round()}%; endings: '
      '${(endings.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key} ${(100 * e.value / rounds).round()}%').join(', ')}';
}

/// Play [matches] demo matches (CPU vs CPU, the same level on both sides, all hazards on) in [arena].
ArenaPlaytest playtest(Arena arena, {int matches = 30, int dice = 7}) {
  final run = PlaytestRun(arena, matches: matches, dice: dice);
  while (!run.done) {
    run.step(6000);
  }
  return run.stats;
}

/// A [playtest] that can be played a little at a time (the arena builder's
/// quick check runs one over several frames, so the game doesn't freeze).
class PlaytestRun {
  PlaytestRun(Arena arena, {this.matches = 30, int dice = 7}) {
    Fighter make(bool right) => Fighter(
        color: const Color(0xFF000000),
        input: PlayerInput(),
        facingRight: right,
        startPosition: Vector2(0, arena.floorY),
        arena: arena.layout);
    _m = MatchController(make(true), make(false),
        random: Random(dice),
        cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(dice + 1)),
        p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(dice + 2)));
    _m.setArena(arena);
    _m.stations.onEnter = (f, _) => identical(f, _m.p1) ? stats.leftStation++ : stats.rightStation++;
    _m.startDemo();
  }

  // --- Tuning numbers ---
  static const double dt = 1 / 60;
  static const int framesPerMatchAtMost = 4 * 75 * 60; // (a stuck match can't run for ever)

  final int matches;
  final stats = ArenaPlaytest();
  late final MatchController _m;
  double _roundTime = 0;
  int _frames = 0;

  /// Matches finished so far.
  int get matchesPlayed => _m.demoMatchesPlayed;

  bool get done => _m.demoMatchesPlayed >= matches || _frames >= matches * framesPerMatchAtMost;

  /// Play up to [frames] more frames (1/60 s each); stops early when done.
  void step(int frames) {
    final m = _m;
    for (var i = 0; i < frames && !done; i++) {
      final fighting = m.phase == MatchPhase.fighting;
      m.update(dt);
      _frames++;
      if (!fighting) continue;
      _roundTime += dt;
      if (m.phase != MatchPhase.roundOver) continue;
      stats
        ..rounds += 1
        ..fightTime += _roundTime;
      _roundTime = 0;
      final String ending;
      if (m.lastRoundWinner == 1) stats.leftWins++;
      if (m.lastRoundWinner == 2) stats.rightWins++;
      if (m.roundTimeLeft <= 0) {
        stats.timeOuts++;
        ending = 'time-out';
      } else {
        final down = [m.p1, m.p2].firstWhere((f) => f.state == FighterState.defeated);
        ending = ArenaPlaytest.endingName(down.koCause, m.p1.arena, down.position.x);
        if (down.koByAirAttack) stats.airKos++;
      }
      stats.endings[ending] = (stats.endings[ending] ?? 0) + 1;
    }
    stats.matches = m.demoMatchesPlayed;
  }
}
