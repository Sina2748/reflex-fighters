import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';

/// How rounds went in an arena over a run of demo matches (see [playtest]).
class ArenaPlaytest {
  int rounds = 0, timeOuts = 0, matches = 0;
  double fightTime = 0;
  final endings = <String, int>{}; // how rounds ended: punch, stick, dart, bomb, mine, pit, fire, time-out

  double get averageRound => fightTime / rounds;
  double share(String ending) => (endings[ending] ?? 0) / rounds;

  /// The most common way a round ended, and how often.
  (String, double) get commonest {
    final top = endings.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return (top.key, top.value / rounds);
  }

  String get summary => '$matches matches, $rounds rounds, average ${averageRound.toStringAsFixed(1)} s, '
      'time-outs ${(100 * timeOuts / rounds).round()}%; endings: '
      '${(endings.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key} ${(100 * e.value / rounds).round()}%').join(', ')}';
}

/// Play [matches] demo matches (CPU vs CPU, the demo's level, all hazards on) in [arena].
ArenaPlaytest playtest(Arena arena, {int matches = 30, int seed = 7}) {
  Fighter make(bool right) => Fighter(
      color: const Color(0xFF000000),
      input: PlayerInput(),
      facingRight: right,
      startPosition: Vector2(0, arena.floorY),
      arena: arena.layout);
  final m = MatchController(make(true), make(false),
      random: Random(seed),
      cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 1)),
      p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(seed + 2)));
  m.setArena(arena);
  m.startDemo();
  final stats = ArenaPlaytest();
  var roundTime = 0.0;
  const dt = 1 / 60;
  var frames = 0;
  while (m.demoMatchesPlayed < matches && frames < matches * 4 * 75 * 60) {
    final fighting = m.phase == MatchPhase.fighting;
    m.update(dt);
    frames++;
    if (!fighting) continue;
    roundTime += dt;
    if (m.phase != MatchPhase.roundOver) continue;
    stats
      ..rounds += 1
      ..fightTime += roundTime;
    roundTime = 0;
    final String ending;
    if (m.roundTimeLeft <= 0) {
      stats.timeOuts++;
      ending = 'time-out';
    } else {
      final down = [m.p1, m.p2].firstWhere((f) => f.state == FighterState.defeated);
      ending = down.koCause?.name ?? 'punch';
    }
    stats.endings[ending] = (stats.endings[ending] ?? 0) + 1;
  }
  stats.matches = m.demoMatchesPlayed;
  return stats;
}
