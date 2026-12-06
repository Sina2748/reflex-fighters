import 'dart:math';
import 'dart:ui';

import 'bomb.dart';
import 'cpu.dart';
import 'dart.dart';
import 'fighter.dart';
import 'menu.dart';
import 'pickup.dart';
import 'streak.dart';
import 'survival.dart';

/// The stages of a match.
enum MatchPhase { title, countdown, fighting, roundOver, matchOver }

/// Keeps score and decides what happens when: title screen, countdown, fight,
/// round end, match end. It has no drawing code, so it is easy to test.
class MatchController {
  MatchController(this.p1, this.p2, {CpuBrain? cpu, this.levelFor = CpuLevel.forOpponent, Random? random})
      : cpu = cpu ?? CpuBrain(CpuLevel.forOpponent(1)),
        stick = StickPickup(random: random),
        bombPickup = BombPickup(random: random),
        dartPickup = DartPickup(random: random);

  static const int roundsToWin = 2; // best of 3
  static const double countdownTime = 2.0;
  static const double roundTime = 30.0;
  static const double roundOverTime = 1.6;

  /// How long the winner screen waits for a key before going back to the title.
  static const double idleReturnTime = 8.0;

  /// "Hit stop": when an attack lands, the whole fight freezes for a moment so
  /// the hit feels heavy. Only delays things; it never changes who wins.
  static const double hitStopTime = 0.08;

  final Fighter p1;
  final Fighter p2;

  /// Plays player 2 in Survival.
  final CpuBrain cpu;

  /// How good Survival opponent n is (tests can swap in their own levels).
  final CpuLevel Function(int opponent) levelFor;

  /// Survival: opponents beaten in this run, and the best run this session.
  final run = SurvivalRun();

  /// The rolled-paper stick that now and then lands on the floor.
  final StickPickup stick;

  /// The paper water bomb that now and then lands on the floor (its own timer).
  final BombPickup bombPickup;

  /// The thrown bomb, flying or lying on the floor until it bursts (null if none).
  Bomb? bomb;

  /// The bundle of paper darts that now and then lands on the floor (its own timer).
  final DartPickup dartPickup;

  /// Thrown darts: flying, or lying on the floor until they fade.
  final darts = <Dart>[];

  /// Every kind of item that lands on the floor.
  List<FloorPickup> get items => [stick, bombPickup, dartPickup];

  /// Where items lie on the floor (or on a ledge) right now.
  List<double> get itemsOnFloor => [for (final item in items) ?item.x];

  /// Where the items lying on top of a ledge are (also in [itemsOnFloor]).
  List<double> get itemsOnLedges => [for (final item in items) if (item.ledge != null) item.x!];

  /// Called when a fighter picks up the stick or a bomb.
  void Function(Fighter picker)? onPickup;

  /// Called when a fighter throws a bomb.
  void Function(Fighter thrower)? onThrow;

  /// Called when a bomb bursts, with the fighters it caught (maybe none).
  void Function(Bomb bomb, List<Fighter> caught)? onBurst;

  /// Called when a fighter throws a dart.
  void Function(Fighter thrower)? onDartThrow;

  /// The mode menu on the title screen, and the mode being played.
  final menu = ModeMenu();
  GameMode mode = GameMode.twoPlayer;

  MatchPhase phase = MatchPhase.title;
  double phaseTimer = countdownTime;
  double roundTimeLeft = roundTime;
  int p1Wins = 0;
  int p2Wins = 0;
  int round = 1;

  /// 1 or 2 for the winner of the last round, 0 for a draw (time ran out).
  int lastRoundWinner = 0;

  /// 1 or 2 once the match is over.
  int matchWinner = 0;

  /// Matches won in a row, and the best run this session.
  final streak = WinStreak();

  /// Seconds of hit stop still to go (0 when the game is running normally).
  double hitStopLeft = 0;

  /// Called when an attack lands, so the game can flash and shake the screen.
  void Function(Fighter defender)? onHit;

  /// Called when an attack is blocked, with the point where fist meets shield.
  void Function(Offset contact)? onBlock;

  /// Called when "FIGHT!" appears at the end of each countdown.
  void Function()? onFight;

  /// Called once when the winner (or run-over) screen appears.
  void Function()? onMatchWon;

  /// Should the winner (or run-over) screen play the win jingle? Always in
  /// 2 PLAYERS; in Survival only for a new best, since the player just lost.
  bool get celebrates => mode == GameMode.twoPlayer || run.isNewBest;

  /// Final score for the winner screen, e.g. "2 - 1" (player 1 first).
  String get score => '$p1Wins - $p2Wins';

  /// What to show in the middle of the screen right now ('' for nothing).
  String get banner {
    final survival = mode == GameMode.survival;
    switch (phase) {
      case MatchPhase.title:
        return ''; // the game draws its own title screen
      case MatchPhase.countdown:
        if (phaseTimer <= countdownTime / 2) return 'FIGHT!';
        return survival ? 'OPPONENT ${run.opponent}' : 'ROUND $round';
      case MatchPhase.fighting:
        return '';
      case MatchPhase.roundOver:
        if (survival && lastRoundWinner == 1) return 'KO! NEXT OPPONENT'; // the run goes on
        return lastRoundWinner == 0 ? 'TIME! DRAW' : '${fighterNames[lastRoundWinner]} WINS THE ROUND';
      case MatchPhase.matchOver:
        return survival ? 'RUN OVER' : '${fighterNames[matchWinner]} WINS!';
    }
  }

  void update(double dt) {
    if (hitStopLeft > 0) {
      hitStopLeft -= dt; // frozen: nothing moves and no timers run
      return;
    }
    switch (phase) {
      case MatchPhase.title:
        break; // waits for start()
      case MatchPhase.countdown:
        final wasRoundText = phaseTimer > countdownTime / 2;
        phaseTimer -= dt;
        if (wasRoundText && phaseTimer <= countdownTime / 2) onFight?.call(); // "ROUND n" -> "FIGHT!"
        if (phaseTimer <= 0) phase = MatchPhase.fighting;
      case MatchPhase.fighting:
        _fight(dt);
      case MatchPhase.roundOver:
        // Anyone still in the air (e.g. hit mid-jump) drops to the floor.
        p1.fall(dt);
        p2.fall(dt);
        phaseTimer -= dt;
        if (phaseTimer <= 0) _nextRoundOrEnd();
      case MatchPhase.matchOver:
        // Nobody pressed anything for a while: back to the title screen.
        phaseTimer -= dt;
        if (phaseTimer <= 0) _backToTitle();
    }
  }

  void _fight(double dt) {
    if (mode == GameMode.survival) {
      // The CPU "presses keys" for player 2.
      cpu.think(dt, p2, p1, items: itemsOnFloor, ledgeItems: itemsOnLedges, bomb: bomb, darts: darts);
    }
    p1.step(dt, p2);
    p2.step(dt, p1);
    // Each item on its own timer; a fighter with full hands walks over the others.
    for (final item in items) {
      final others = [for (final other in items) if (other != item) ?other.x];
      final picker = item.update(dt, p1, p2, others: others, inUse: item == bombPickup && bomb != null, arena: p1.arena);
      if (picker != null) onPickup?.call(picker);
    }
    _updateBomb(dt);
    _updateDarts(dt);
    for (final f in [p1, p2]) {
      // Thrown things start moving next frame, so a bomb bursts exactly fuseTime after the throw.
      if (f.threwBomb) {
        f.threwBomb = false;
        bomb = Bomb.thrownBy(f);
        onThrow?.call(f);
      }
      if (f.threwDart) {
        f.threwDart = false;
        darts.add(Dart.thrownBy(f));
        onDartThrow?.call(f);
      }
    }
    _resolveAttack(p1, p2);
    _resolveAttack(p2, p1);

    final p1Down = p1.state == FighterState.defeated;
    final p2Down = p2.state == FighterState.defeated;
    if (p1Down || p2Down) {
      // If both land on the same frame it's a draw.
      _endRound(p1Down && p2Down ? 0 : (p2Down ? 1 : 2));
      return;
    }

    roundTimeLeft -= dt;
    if (roundTimeLeft <= 0) {
      roundTimeLeft = 0;
      _endRound(0);
    }
  }

  /// Move the thrown bomb; when it bursts, everyone it touches is knocked out
  /// (blocking doesn't help, and the thrower can be caught too).
  void _updateBomb(double dt) {
    final b = bomb;
    if (b == null || !b.update(dt)) return;
    bomb = null;
    final caught = [p1, p2].where((f) => f.state != FighterState.defeated && b.catches(f)).toList();
    for (final f in caught) {
      f.takeHit();
    }
    if (caught.isNotEmpty) hitStopLeft = hitStopTime;
    onBurst?.call(b, caught);
  }

  /// Move the darts. A flying dart that touches the other fighter knocks
  /// them out, unless they block facing it: then it bounces off (no stun,
  /// no push). The thrower's own darts never hit them.
  void _updateDarts(double dt) {
    for (final dart in darts) {
      dart.update(dt);
      if (!dart.dangerous) continue;
      final target = dart.thrower == p1 ? p2 : p1;
      if (target.state == FighterState.defeated || !dart.box.overlaps(target.body)) continue;
      final facesDart = target.facingRight != dart.goingRight; // a dart going left comes from the right
      if (target.isBlocking && facesDart) {
        final contact = Offset(dart.goingRight ? target.body.left : target.body.right, dart.y); // where dart meets shield
        dart.bounce(); // (this turns it round, so the contact point comes first)
        onBlock?.call(contact);
      } else {
        dart.done = true; // used up on the hit
        target.takeHit();
        hitStopLeft = hitStopTime;
        onHit?.call(target);
      }
    }
    darts.removeWhere((d) => d.done);
  }

  void _resolveAttack(Fighter attacker, Fighter defender) {
    if (!attacker.isAttackActive || attacker.attackResolved) return;
    if (!attacker.attackBox.overlaps(defender.body)) return;
    attacker.attackResolved = true;
    final defenderFacesAttacker = defender.facingRight == (attacker.position.x > defender.position.x);
    if (defender.isBlocking && defenderFacesAttacker) {
      // The shield is on the side of the defender's body facing the attacker.
      final box = attacker.attackBox;
      final contact = Offset(attacker.facingRight ? defender.body.left : defender.body.right, box.center.dy);
      if (attacker.isStickSwing) {
        defender.pushedBackBy(attacker); // a stick is stronger: the blocker slides back, the swinger isn't stunned
      } else {
        attacker.getBlocked();
      }
      onBlock?.call(contact);
    } else {
      defender.takeHit();
      hitStopLeft = hitStopTime;
      onHit?.call(defender);
    }
  }

  void _endRound(int winner) {
    lastRoundWinner = winner;
    bomb = null; // a bomb still flying or waiting to burst just goes away
    darts.clear(); // so do darts still in the air
    if (mode == GameMode.survival) {
      if (winner == 1) run.recordWin(); // each CPU opponent is one round
    } else {
      if (winner == 1) p1Wins++;
      if (winner == 2) p2Wins++;
    }
    phase = MatchPhase.roundOver;
    phaseTimer = roundOverTime;
  }

  void _nextRoundOrEnd() {
    if (mode == GameMode.survival) {
      if (lastRoundWinner == 1) {
        round++;
        _startRound(); // the next, harder opponent
      } else {
        // Lost, or a draw / time-out (so nobody can stall at the booth): the run is over.
        run.end();
        matchWinner = lastRoundWinner;
        phase = MatchPhase.matchOver;
        phaseTimer = idleReturnTime;
        onMatchWon?.call();
      }
      return;
    }
    if (p1Wins >= roundsToWin || p2Wins >= roundsToWin) {
      matchWinner = p1Wins > p2Wins ? 1 : 2;
      phase = MatchPhase.matchOver;
      phaseTimer = idleReturnTime;
      if (mode == GameMode.twoPlayer) streak.recordWin(matchWinner); // streaks are a 2 player thing for now
      onMatchWon?.call();
      return;
    }
    round++;
    _startRound();
  }

  void _startRound() {
    hitStopLeft = 0;
    p1.reset();
    p2.reset(); // also lets go of every key, including the CPU's (and drops any stick)
    cpu.reset();
    stick.reset(); // no stick on the floor, and the wait starts again
    bombPickup.reset(); // the same for the bomb...
    bomb = null;
    dartPickup.reset(); // ...and the darts
    darts.clear();
    if (mode == GameMode.survival) cpu.level = levelFor(run.opponent);
    roundTimeLeft = roundTime;
    phase = MatchPhase.countdown;
    phaseTimer = countdownTime;
  }

  /// Call on any key press. On the winner screen it restarts the 8 second
  /// wait, so the screen stays up while someone is still playing.
  void noteInput() {
    if (phase == MatchPhase.matchOver) phaseTimer = idleReturnTime;
  }

  /// Leave the title screen and begin the round 1 countdown in [mode]
  /// (the highlighted menu choice if not given).
  void start([GameMode? mode]) {
    if (phase != MatchPhase.title) return;
    this.mode = mode ?? menu.selected;
    _clearScores();
    _startRound();
  }

  /// Start a fresh match, or a fresh Survival run at opponent 1 (used after the winner screen).
  void restart() {
    _clearScores();
    _startRound();
  }

  void _backToTitle() {
    hitStopLeft = 0;
    streak.end(); // the players have left; the best streak stays
    menu.reset();
    _clearScores();
    p1.reset();
    p2.reset();
    stick.reset();
    bombPickup.reset();
    bomb = null;
    dartPickup.reset();
    darts.clear();
    roundTimeLeft = roundTime;
    phase = MatchPhase.title;
  }

  void _clearScores() {
    p1Wins = p2Wins = 0;
    round = 1;
    matchWinner = 0;
    lastRoundWinner = 0;
    run.start(); // the best run stays
  }
}
