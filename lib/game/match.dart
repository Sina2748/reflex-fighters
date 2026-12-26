import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart' show Vector2;

import 'arena.dart';
import 'arenas.dart';
import 'bomb.dart';
import 'cpu.dart';
import 'dart.dart';
import 'fighter.dart';
import 'gas.dart';
import 'hazards.dart';
import 'items.dart';
import 'menu.dart';
import 'pickup.dart';
import 'starts.dart';
import 'stations.dart';
import 'streak.dart';
import 'survival.dart';

/// The stages of a match.
enum MatchPhase { title, countdown, fighting, roundOver, matchOver }

/// Keeps score and decides what happens when: title screen, countdown, fight,
/// round end, match end. It has no drawing code, so it is easy to test.
class MatchController {
  /// [p1] and [p2], and any [more] fighters (Task 10.0: player 3, 4...; nobody plays them as a CPU).
  MatchController(Fighter p1, Fighter p2,
      {List<Fighter> more = const [], CpuBrain? cpu, CpuBrain? p1Cpu, this.levelFor = CpuLevel.forOpponent, Random? random})
      : all = List.unmodifiable([p1, p2, ...more]),
        wins = List.filled(2 + more.length, 0),
        _rng = random ?? Random(),
        _danceRng = Random(random == null ? null : 17), // (its own dice: the fight's draws stay as they were)
        cpu = cpu ?? CpuBrain(CpuLevel.forOpponent(1)),
        p1Cpu = p1Cpu ?? CpuBrain(CpuLevel.forOpponent(1)),
        stick = StickPickup(random: random),
        bombPickup = BombPickup(random: random),
        dartPickup = DartPickup(random: random),
        fanPickup = FanPickup(random: random),
        jetpackPickup = JetpackPickup(random: random),
        minePickup = MinePickup(random: random),
        gasCanPickup = GasCanPickup(random: random),
        sawPickup = SawPickup(random: random),
        hazards = Hazards(p1.arena),
        stations = Stations(p1.arena) {
    for (final f in fighters) {
      f.hazards = hazards; // the fighters (and what they throw) feel the walls, springs, fans and pits
      f.incomingThreatX = () => _incomingThreatX(f);
      f.stationShotX = () => _stationShotX(f);
    }
    stations
      ..hazards = hazards
      ..random = _rng // (an air strike's missiles scatter round its bullseye with the match's dice, Task 10.4)
      ..isCpu = isCpu // (CPUs never get out early)
      ..onBoothKo = (f, _) {
        if (f.state == FighterState.defeated) return;
        f.takeHit(cause: KoCause.booth); // the booth broke with them inside (nobody in particular did it)
        hitStopLeft = hitStopTime;
        onHit?.call(f);
      };
  }

  static const int roundsToWin = 2; // best of 3
  static const int partyRoundsToWin = 3; // 4 PLAYERS: first to 3 (Task 10.1)

  /// Round wins that take the match in the mode being played.
  int get winsNeeded => mode == GameMode.party ? partyRoundsToWin : roundsToWin;
  static const double countdownTime = 2.0;
  static const double roundTime = 60.0; // seconds per round (both modes and the demo)
  static const double roundOverTime = 2.4; // (1.6 until the winner's dance: room for it and a moment of guard after)
  static const double waterRoundOverTime = 3.0; // after a KO in the sea or lava, so the float (or the burn) can be seen (Task 8.11; 2.4 before the dance)

  // The winner's dance (drawing only, see Fighter.dance): after a knockout that ends the round (not a time-out or a
  // draw), the round's winner dances once it stands on something, from [danceDelay] into the round's end (past the
  // hit-stop, and the deciding knockout's slow motion, about 0.27 s of game time), if the whole dance still fits
  // before the next round ([danceSpare] to spare); a different dance from that fighter's last one.
  static const double danceDelay = 0.3;
  static const double danceSpare = 0.1;

  /// The paper hand fan is parked for now: it never drops, and the Test Lab
  /// doesn't offer it. Its rules, drawing and tests stay, ready to switch back on.
  static const bool fanItemOn = false;

  /// How long the winner screen waits for a key before going back to the title.
  static const double idleReturnTime = 8.0;

  /// Test Lab's CPU vs CPU loop: the results show this long before the next match starts.
  static const double loopRestartTime = 3.0;

  /// The title screen's demo: the winner banner shows this long before the next demo match.
  static const double demoRestartTime = 2.0;


  /// "Hit stop": when an attack lands, the whole fight freezes for a moment so
  /// the hit feels heavy. Only delays things; it never changes who wins.
  static const double hitStopTime = 0.08;

  /// Every fighter in the match, in player order (index 0 is player 1). Task 10.0: two or more.
  final List<Fighter> all;

  /// The fighters in this match, in player order (Task 10.1: 4 PLAYERS plays only the slots that joined; 2 PLAYERS,
  /// Survival and the demo play [classicFighters]). All of [all] until told otherwise ([useFighters]).
  List<Fighter> get fighters => _playing;
  late List<Fighter> _playing = all;

  /// The fighters 2 PLAYERS, Survival and the demo use (the game sets Prism and Ember; null: every fighter, as tests do).
  List<Fighter>? classicFighters;

  /// Play with [fs] (some of [all], in player order) from now on: each goes to its start in this arena. Between
  /// matches only.
  void useFighters(List<Fighter> fs) {
    _playing = List.unmodifiable([for (final f in all) if (fs.contains(f)) f]);
    for (final f in all) {
      if (!_playing.contains(f)) f.reset(); // (not playing: let go of everything)
    }
    final a = arena;
    if (a != null) _placeAtStarts(a);
  }

  /// Player 1 and player 2 (2 PLAYERS, Survival and the demo have just these two).
  Fighter get p1 => all[0];
  Fighter get p2 => all[1];

  /// [f]'s player number (1 for player 1...).
  int playerOf(Fighter f) => all.indexOf(f) + 1;

  /// Every other fighter still in the round (not out: see Fighter.isOut), in player order. With two fighters: the
  /// other one.
  List<Fighter> enemiesOf(Fighter f) => [for (final g in fighters) if (!identical(g, f) && !g.isOut) g];

  /// [f]'s nearest enemy still in the round (along the floor; the first in player order on a tie), or null if none is
  /// left. With two fighters: the other one.
  Fighter? nearestEnemy(Fighter f) {
    Fighter? best;
    for (final g in fighters) {
      if (identical(g, f) || g.isOut) continue;
      if (best == null || (g.position.x - f.position.x).abs() < (best.position.x - f.position.x).abs()) best = g;
    }
    return best;
  }

  /// The fighters still in the round (not out).
  List<Fighter> get inRound => [for (final f in fighters) if (!f.isOut) f];

  /// Is [f] played by a CPU (player 1 in the demo or CPU vs CPU, player 2 in Survival...; never players 3 and 4)?
  bool isCpu(Fighter f) => mode != GameMode.party && (identical(f, p1) ? p1IsCpu : identical(f, p2) ? p2IsCpu : false);

  /// Task 10.0: the round ends at the first knockout (2 PLAYERS, Survival, the demo). False: a fighter knocked out is
  /// out for the rest of the round (see Fighter.isOut), and the round ends when one is left (for later modes).
  bool roundEndsAtFirstKo = true;

  /// The arena's breakable walls, springs, fans and pits (see hazards.dart).
  final Hazards hazards;

  /// The arena's stations: who is inside, what they sent out (see stations.dart).
  final Stations stations;

  /// The arena being played (null until one is chosen: then it is whatever
  /// layout the fighters were made with, as in most tests).
  Arena? arena;

  /// Played in every round from now on, whatever the mode (the Test Lab's
  /// "Arena" line and the arena builder's test matches, and tests). Null: the arenas rotate (see [arenasRotate]).
  Arena? pinnedArena;

  /// The game's arenas rotate: each round picks its arena (see [arenaForRound]).
  /// Off in most tests, which keep the layout their fighters were made with.
  bool arenasRotate = false;

  /// The arenas the game loops through, one by one and round again: the game gives it [Arenas.shuffled], a new random
  /// order of the playable ones each time the page opens, kept until it is reloaded (so none repeats until all have
  /// been played). Never a retired one. Unset (tests): [Arenas.playable] in its fixed order; tests may use another list.
  List<Arena> arenas = Arenas.playable;

  /// Where 2 PLAYERS is in [arenas]: each round is in the next one, wrapping
  /// round at the end. It carries on from match to match until the page is
  /// reloaded, so back-to-back matches keep showing new arenas (-1: no round
  /// played yet: the first one is a random arena, and the loop goes on from there).
  int _twoPlayerArena = -1;

  /// Survival: where this run starts in [arenas]. Opponent 1 fights there, and
  /// each next opponent in the next arena. The first run after loading the page
  /// starts in a random arena; every later run starts in the arena after the one
  /// the last run ended in, so the next game is always somewhere new, even
  /// right after losing.
  int _survivalStart = 0;

  /// Survival: the arena the latest run was in (-1: no run yet since loading).
  int _survivalLast = -1;

  /// The dice for where the 2 PLAYERS loop, the first Survival run and the demo start.
  final Random _rng;
  final Random _danceRng;

  /// Seconds since the round ended (the winner's dance waits [danceDelay]), and whether the winner has danced yet.
  double roundOverAge = 0;
  bool _danced = false;

  /// Where the demo is in [arenas]: the first demo match after loading the
  /// page is in a random arena, then each demo match in the next one
  /// (-1: no demo match yet).
  int _demoArena = -1;

  /// Can the arena be pinned now? Only between matches: on the title phase,
  /// with no demo running (never in the middle of a round).
  bool get canChangeArena => phase == MatchPhase.title && !demo;

  /// Turn on the game's arena rotation, starting in the first arena (the game does this once).
  void useArenas() {
    arenasRotate = true;
    _applyArena(arenas.first);
  }

  /// Pin [a] for every round from now on (see [pinnedArena]) and move there
  /// now. Refused (returns false) unless [canChangeArena].
  bool setArena(Arena a) {
    if (!canChangeArena) return false;
    pinnedArena = a;
    _applyArena(a);
    return true;
  }

  /// Back to the arenas rotating (Test Lab "Arena: Normal"); takes effect from the next round.
  void unpinArena() => pinnedArena = null;

  /// The arena for the round about to start (null: stay where it is):
  /// pinned, or by mode when the arenas rotate. Every mode goes through all
  /// of [arenas] in their order (the page's shuffle) and round again, however many there are:
  /// 2 PLAYERS: the first round in a random arena, then each round in the next
  /// one (carrying on across matches).
  /// Survival: opponent 1 in the run's first arena (see [_survivalStart]), then each opponent in the next one
  /// (opponent n in arenas[(start + n - 1) mod the number of arenas]).
  /// The demo: the first round in a random arena, then each round in the next one (across its matches too).
  /// Called once at the start of each round.
  Arena? arenaForRound() {
    if (pinnedArena != null) return pinnedArena;
    if (!arenasRotate) return null;
    final all = arenas;
    if (demo) {
      // Every demo round (like 2 PLAYERS): a random arena the very first time, then the next one.
      _demoArena = _demoArena < 0 ? _rng.nextInt(all.length) : (_demoArena + 1) % all.length;
      return all[max(0, _demoArena) % all.length]; // (a position from a longer list wraps)
    }
    if (mode == GameMode.survival) {
      _survivalLast = (_survivalStart + survivalPlace - 1) % all.length; // (wraps, whatever the list's length)
      return all[_survivalLast];
    }
    // 2 PLAYERS: the very first round a random arena, then every round the next one.
    _twoPlayerArena = _twoPlayerArena < 0 ? _rng.nextInt(all.length) : (_twoPlayerArena + 1) % all.length; // (wraps)
    return all[_twoPlayerArena];
  }

  /// The arena the next round (or the next Survival opponent) will be in, if it is known now, without moving on to it
  /// (Task 11.1: its song is loaded during this round). Null in the demo, when the arenas don't rotate, or before the
  /// first 2 PLAYERS round.
  Arena? get upcomingArena {
    if (pinnedArena != null) return pinnedArena;
    if (!arenasRotate || demo) return null;
    final all = arenas;
    if (mode == GameMode.survival) return all[(_survivalStart + survivalPlace) % all.length];
    return _twoPlayerArena < 0 ? null : all[(_twoPlayerArena + 1) % all.length];
  }

  /// The arena's name (and its country's flag) shows all through a round's countdown, under "ROUND n" / "FIGHT!",
  /// then stays, smaller and higher, for this long into the fight...
  static const double arenaNameTime = 2.0;

  /// ...and fades out over this long (about 4.5 s in all; the countdown itself is still [countdownTime]).
  static const double arenaNameFadeTime = 0.5;

  /// The title demo: its name shows only in the first this-long of the countdown, as before (its corner says the rest).
  static const double demoArenaNameTime = 1.5;

  /// Seconds of fighting so far this round (0 before the fight starts).
  double get fightAge => phase == MatchPhase.fighting ? roundTime - roundTimeLeft : 0;

  /// How visible the arena's name is now, 0 to 1: 1 through the countdown and the first [arenaNameTime] of the fight,
  /// then fading to 0 over [arenaNameFadeTime].
  double get arenaLineOpacity {
    if (arena == null) return 0;
    if (demo) return phase == MatchPhase.countdown && countdownTime - phaseTimer < demoArenaNameTime ? 1 : 0;
    if (phase == MatchPhase.countdown) return 1;
    if (phase != MatchPhase.fighting) return 0;
    return (1 - (fightAge - arenaNameTime) / arenaNameFadeTime).clamp(0.0, 1.0);
  }

  /// The arena's name has moved up out of the banner's way (the fight is on: smaller, higher, see the game).
  bool get arenaLineInFight => phase == MatchPhase.fighting;

  /// Survival: the current opponent's arena's place in the run, 1 to the
  /// number of arenas (1 is where the run started; after the last it is 1 again).
  int get survivalPlace => (run.opponent - 1) % arenas.length + 1;

  /// The arena's name for the start of each round, while it shows ([arenaLineOpacity]; '' otherwise): just its name,
  /// "Paper Temple", in every mode (no number: the flag and the name, as on the title).
  String get arenaLine {
    final a = arena;
    if (a == null || arenaLineOpacity <= 0) return '';
    return a.name;
  }

  /// Move everything to [a]: the fighters to its starts (and its floor), the
  /// hazards and the items start afresh there with its drop weights; no bomb,
  /// darts, mines or gasoline left over. (The game moves its floor and camera
  /// to the new world; the CPU's ledge graph is per layout.)
  void _applyArena(Arena a) {
    arena = a;
    _placeAtStarts(a);
    hazards.useArena(a.layout);
    stations.useLayout(a.layout);
    for (final item in [...items, if (!fanItemOn) fanPickup]) {
      item
        ..dropWeight = a.itemWeight(item.kind)
        ..reset();
    }
    bomb = null;
    darts.clear();
    _clearMines();
    trails.clear();
    cpu.reset();
    p1Cpu.reset();
  }

  /// Plays player 2 in Survival.
  final CpuBrain cpu;

  /// Plays player 1 when the Test Lab's "CPU vs CPU" is on.
  final CpuBrain p1Cpu;

  /// Test Lab: both fighters are played by the CPU (switched off by a new match from the menu).
  bool cpuVsCpu = false;

  /// Test Lab: the CPU stands still and presses nothing.
  bool cpuFrozen = false;

  /// Test Lab: CPU vs CPU, starting a new match by itself after each results screen.
  bool cpuLoop = false;

  /// Test Lab (the arena builder's "Play vs CPU"): the CPU plays player 2 in a 2 PLAYERS match.
  bool cpuPlaysP2 = false;

  /// Test Lab (the arena builder's test matches): nothing counts, no streak (and no Survival, so no leaderboard).
  bool practice = false;

  /// The title screen's demo ("attract mode"): both fighters are played by
  /// the CPU at [CpuLevel.demo], with 2 PLAYERS rules, one match after another.
  /// Nothing in it counts: no streak, no best run, no leaderboard.
  bool demo = false;

  /// Demo matches finished since the game was loaded (Test Lab's "Demo stats").
  int demoMatchesPlayed = 0;

  /// Is player 1 played by the CPU right now?
  bool get p1IsCpu => cpuVsCpu || demo;

  /// Is player 2 played by the CPU right now?
  bool get p2IsCpu => mode == GameMode.survival || p1IsCpu || cpuPlaysP2;

  /// How good Survival opponent n is (tests can swap in their own levels).
  final CpuLevel Function(int opponent) levelFor;

  /// Survival: opponents beaten in this run, and the best run this session.
  final run = SurvivalRun();

  /// The rolled-paper stick that now and then lands on the floor.
  final StickPickup stick;

  /// The paper water bomb that now and then lands on the floor (its own timer).
  final BombPickup bombPickup;

  /// The thrown grenades (a pickup holds [Fighter.grenadesPerPickup]), flying or in the sea until they burst or sink.
  final List<Bomb> bombs = [];

  /// The last grenade thrown, if any still out. Setting it replaces them all (null: none).
  Bomb? get bomb => bombs.isEmpty ? null : bombs.last;
  set bomb(Bomb? b) {
    bombs.clear();
    if (b != null) bombs.add(b);
  }

  /// The bundle of paper darts that now and then lands on the floor (its own timer).
  final DartPickup dartPickup;

  /// The paper hand fan, the jetpack and the paper mine, each on its own timer too.
  final FanPickup fanPickup;
  final JetpackPickup jetpackPickup;
  final MinePickup minePickup;

  /// Mines set down: arming, or armed and waiting for the other fighter's feet.
  final mines = <Mine>[];

  /// The paper gas can, on its own timer (one out at a time: no new one
  /// while one is held, pouring, or its trail is still on the ground).
  final GasCanPickup gasCanPickup;

  /// The paper chainsaw: rare, one in the world at a time.
  final SawPickup sawPickup;

  /// Called when a running chainsaw cuts a fighter (they are knocked out).
  void Function(Fighter cut)? onSawCut;

  /// Gasoline trails: being poured, waiting to light, burning, or fading to ash.
  final trails = <GasTrail>[];

  /// Called when a trail catches fire (its fuse starts).
  void Function(GasTrail trail)? onIgnite;

  /// Called when a fighter's feet touch fire ("WHOOSH!"), just after they are knocked out.
  void Function(Fighter burned)? onBurn;

  /// Called when a mine goes off, with the fighters it caught (maybe none).
  void Function(Mine mine, List<Fighter> caught)? onMineBurst;

  /// The oldest mine fizzled out to make room (see [maxMinesInArena]): a small puff, no blast.
  void Function(Mine mine)? onMineFizzle;

  /// At most this many mines in the whole arena at once (both fighters'): a new one past it makes the oldest fizzle out.
  static const int maxMinesInArena = 9;

  /// Called when a paper fan swing blows a fighter back.
  void Function(Fighter blown)? onFanHit;

  /// Called once per paper fan swing with what happened to it ("hit",
  /// "blocked", "missed: too far (40 px short)", ...). The game prints it
  /// on QA and dev builds, to find swings that seem to do nothing.
  void Function(Fighter swinger, String what)? onFanSwing;

  /// For each fighter whose fan swing is out and hasn't hit anything yet:
  /// why it is missing so far (reported when the swing ends).
  final _fanMissing = <Fighter, String>{};

  /// Thrown darts: flying, or lying on the floor until they fade.
  final darts = <Dart>[];

  /// Every kind of item that lands on the floor.
  List<FloorPickup> get items =>
      [stick, bombPickup, dartPickup, if (fanItemOn) fanPickup, jetpackPickup, minePickup, gasCanPickup, sawPickup];

  /// Each fighter playing to its start in [a] (two: the arena's P1 and P2 starts), the rest to the arena too.
  void _placeAtStarts(Arena a) {
    final starts = startsFor(a, fighters.length);
    for (var i = 0; i < fighters.length; i++) {
      fighters[i].moveToArena(a.layout, Vector2(starts[i].x, a.floorY), startHeight: starts[i].height);
    }
    for (final f in all) {
      if (!fighters.contains(f)) f.moveToArena(a.layout, Vector2(a.p1StartX, a.floorY)); // (not playing: kept in the world's layout)
    }
  }

  /// Where items lie on the floor (or on a ledge) right now.
  List<double> get itemsOnFloor => [for (final item in items) ?item.x];

  /// The items [f] could pick up (the CPU fetches only these).
  List<double> itemsFor(Fighter f) => [for (final item in items) if (item.canTake(f)) ?item.x];

  /// What kind each item [f] could pick up is, by where it lies (the CPU
  /// weighs them up to decide whether to throw its own item away).
  Map<double, ItemKind> itemKindsFor(Fighter f) => {
        for (final item in items)
          if (item.onFloor && item.canTake(f)) item.x!: item.kind,
      };

  /// The items lying on top of a ledge: where each one is (also in [itemsOnFloor]) and on which ledge.
  Map<double, Ledge> get itemsOnLedges => {for (final item in items) if (item.ledge != null) item.x!: item.ledge!};

  /// Called when a fighter picks up the stick or a bomb.
  void Function(Fighter picker)? onPickup;

  /// Called when a fighter throws a bomb.
  void Function(Fighter thrower)? onThrow;

  /// Called when a bomb bursts, with the fighters it caught (maybe none).
  void Function(Bomb bomb, List<Fighter> caught)? onBurst;

  /// Task 10.4: an air strike missile blew up at [blast] and knocked out [caught].
  void Function(StrikeBlast blast, List<Fighter> caught)? onStrikeBlast;

  /// Called when a fighter throws a dart.
  void Function(Fighter thrower)? onDartThrow;

  /// The mode menu on the title screen, and the mode being played.
  final menu = ModeMenu();
  GameMode mode = GameMode.twoPlayer;

  MatchPhase phase = MatchPhase.title;
  double phaseTimer = countdownTime;
  double roundTimeLeft = roundTime;

  /// Rounds won by each fighter, in player order (Task 10.0).
  final List<int> wins;

  /// Rounds won by player 1 and player 2.
  int get p1Wins => wins[0];
  set p1Wins(int n) => wins[0] = n;
  int get p2Wins => wins[1];
  set p2Wins(int n) => wins[1] = n;

  int round = 1;

  /// The player number (1, 2...) of the winner of the last round, 0 for a draw (time ran out, or both down at once).
  int lastRoundWinner = 0;

  /// The winner's player number once the match is over.
  int matchWinner = 0;

  /// Matches won in a row, and the best run this session.
  final streak = WinStreak();

  /// Counts every round started (the game snaps its camera to the new round's start).
  int roundsStarted = 0;

  /// Seconds of hit stop still to go (0 when the game is running normally).
  double hitStopLeft = 0;

  /// Called when an attack lands, so the game can flash and shake the screen.
  void Function(Fighter defender)? onHit;

  /// Called when an attack is blocked, with the point where fist meets shield.
  void Function(Offset contact)? onBlock;

  /// Called when "FIGHT!" appears at the end of each countdown.
  void Function()? onFight;

  /// Called when a round's countdown starts ("ROUND n", or Survival's "OPPONENT n").
  void Function()? onCountdownStart;

  /// 2 PLAYERS: called when player [winner] (1 or 2) takes a round.
  void Function(int winner)? onRoundWon;

  /// Called when the round's time runs out (a draw).
  void Function()? onTimeUp;

  /// Called when a fighter sets a mine down.
  void Function(Mine mine)? onMineSet;

  /// Called when a fighter starts pouring the gas can.
  void Function(Fighter pourer)? onPour;

  /// Called once when the winner (or run-over) screen appears.
  void Function()? onMatchWon;

  /// Should the winner (or run-over) screen play the win jingle? Always in
  /// 2 PLAYERS; in Survival only for a new best, since the player just lost.
  bool get celebrates => mode == GameMode.twoPlayer || run.isNewBest;

  /// Survival's run-over line: "You beat 4 fighters" when the arenas rotate (no arena name: just how many were
  /// beaten; "You beat 1 fighter" for one), otherwise "YOU BEAT 4 OPPONENTS".
  String get runOverText => arenasRotate && arena != null ? 'You beat ${run.beaten} ${run.beaten == 1 ? 'fighter' : 'fighters'}' : run.resultText;

  /// Final score for the winner screen, e.g. "2 - 1" (player 1 first, then each in order).
  String get score => [for (final f in fighters) wins[playerOf(f) - 1]].join(' - ');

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
        if (lastRoundWinner == 0 && mode == GameMode.party) return roundTimeLeft <= 0 ? 'TIME! NO WINNER' : 'NO WINNER'; // (the last two down at once)
        if (lastRoundWinner == 0) return roundTimeLeft <= 0 ? 'TIME! DRAW' : 'DOUBLE KO! DRAW'; // (both down at once: a mine, two pits...)
        return '${fighterNames[lastRoundWinner]} WINS THE ROUND';
      case MatchPhase.matchOver:
        return survival ? 'GAME OVER' : '${fighterNames[matchWinner]} WINS!';
    }
  }

  void update(double dt) {
    // (Drawing only: the art eases the fighters back to their guard while the round is over.)
    for (final f in fighters) {
      f.art.roundOver = phase == MatchPhase.roundOver || phase == MatchPhase.matchOver;
    }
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
        for (final f in fighters) {
          f.fall(dt);
        }
        roundOverAge += dt;
        _stepDance(dt);
        stations.afterRound(dt); // a quadcopter still out hovers on, and dances with its pilot
        for (final t in trails) {
          t.update(dt); // fire keeps burning on screen until the next round (it can't hurt anyone now)
        }
        phaseTimer -= dt;
        if (phaseTimer <= 0) _nextRoundOrEnd();
      case MatchPhase.matchOver:
        // Nobody pressed anything for a while: back to the title screen.
        phaseTimer -= dt;
        final shown = idleReturnTime - phaseTimer; // how long the winner has been showing
        if (demo ? shown >= demoRestartTime : cpuLoop && cpuVsCpu && shown >= loopRestartTime) {
          restart(); // the demo (or the Test Lab's loop): the CPUs play on
        } else if (phaseTimer <= 0) {
          _backToTitle();
        }
    }
  }

  void _fight(double dt) {
    hazards.update(dt);
    hazards.comeBack([for (final f in inRound) f.body], p1.floorY); // floor blocks broken last round, once nobody is in their space
    _carryOnPlatforms();
    // The CPU "presses keys" for player 2 (and for player 1 too in CPU vs CPU and the demo), unless it is frozen.
    if (mode == GameMode.party) {
      // 4 PLAYERS: no CPUs at all.
    } else if (cpuFrozen) {
      if (p2IsCpu) p2.input.clear();
      if (p1IsCpu) p1.input.clear();
    } else {
      if (p2IsCpu) {
        cpu.think(dt, p2, nearestEnemy(p2) ?? p1,
            enemies: enemiesOf(p2),
            items: itemsFor(p2),
            itemKinds: itemKindsFor(p2),
            ledgeItems: itemsOnLedges,
            bombs: bombs,
            darts: darts,
            mines: mines,
            trails: trails,
            stations: stations);
      }
      if (p1IsCpu) {
        p1Cpu.think(dt, p1, nearestEnemy(p1) ?? p2,
            enemies: enemiesOf(p1),
            items: itemsFor(p1),
            itemKinds: itemKindsFor(p1),
            ledgeItems: itemsOnLedges,
            bombs: bombs,
            darts: darts,
            mines: mines,
            trails: trails,
            stations: stations);
      }
    }
    // Stations: S / Down held in front of one gets you in (and never throws your item away there); inside, the keys drive it.
    stations.controls(dt, inRound);
    stations.update(dt);
    darts.addAll(stations.shotDarts); // (a drone's darts fly like any dart)
    stations.shotDarts.clear();
    _syncOwnMines(); // (lifts and ferries may have carried some)
    for (final f in fighters) {
      if (f.isOut) continue; // (out of the round: it lies where it fell)
      f.step(dt, nearestEnemy(f), others: enemiesOf(f));
    }
    // Each item on its own timer; a fighter with full hands walks over the others.
    var lying = items.where((i) => i.onFloor).length;
    for (final item in items) {
      final wasOnFloor = item.onFloor;
      final others = [for (final other in items) if (other != item) ?other.x];
      final otherSpots = [
        for (final other in items)
          if (other != item && other.onFloor) Offset(other.x!, other.level),
      ];
      final picker = item.update(dt, fighters,
          others: others,
          otherSpots: otherSpots,
          inUse: (item == bombPickup && bomb != null) || (item == gasCanPickup && trails.isNotEmpty),
          full: lying >= FloorPickup.maxOnFloor, // (at most 5 lie around at once)
          arena: p1.arena);
      if (item.onFloor != wasOnFloor) lying += item.onFloor ? 1 : -1; // (counted as it changes, so two can't appear on the same frame past the limit)
      if (picker != null) onPickup?.call(picker);
    }
    _updateBomb(dt);
    _updateDarts(dt);
    _updateMines(dt);
    for (final f in fighters) {
      // Thrown things start moving next frame.
      if (f.threwBomb) {
        f.threwBomb = false;
        // As far as attack was held, give or take its spread (Task 9.0: somewhere in the zone everyone saw, picked
        // now with the match's own dice); the zone goes with it, never the real landing.
        final aim = Bomb.preview(f, f.lastThrowHold);
        bombs.add(Bomb.thrownBy(f, hold: f.lastThrowHold, random: _rng)
          ..zoneNear = aim.shortLanding
          ..zoneFar = aim.longLanding
          ..zoneShortPath = aim.shortPath
          ..zoneLongPath = aim.longPath);
        onThrow?.call(f);
      }
      if (f.threwDart) {
        f.threwDart = false;
        darts.add(Dart.thrownBy(f));
        onDartThrow?.call(f);
      }
      if (f.placedMine) {
        f.placedMine = false;
        mines.add(Mine.placedBy(f)); // it stays until someone sets it off or the round ends...
        onMineSet?.call(mines.last);
        while (mines.length > maxMinesInArena) {
          onMineFizzle?.call(mines.removeAt(0)); // ...or too many are down: the oldest fizzles out (a puff, no blast)
        }
        _syncOwnMines(); // (each fighter's own 120 px apart: see Fighter.canSetMineHere)
      }
      if (f.startedPour) {
        f.startedPour = false;
        trails.add(GasTrail.pouredBy(f)); // the first drop, at the feet
        onPour?.call(f);
      }
    }
    _updateGas(dt);
    for (final f in fighters) {
      _resolveSaw(f, dt); // (before the punches: a punch into the front of a running chainsaw is cut first)
    }
    _sawLetGo();
    for (final f in fighters) {
      if (f.isOut) continue;
      final hits = _attackTargets(f);
      if (hits.length == 1) {
        _resolveAttack(f, hits.single);
        continue;
      }
      // (Three or more fighters: every enemy its hit box touches this frame takes it, Task 10.1.)
      for (final e in hits) {
        if (!f.isAttackActive) break; // (blocked: stunned, it's over)
        f.attackResolved = false;
        _resolveAttack(f, e);
      }
    }
    _missileHits();
    _missileBlasts();
    _strikeBlasts();

    if (roundOverIfDecided()) return;

    roundTimeLeft -= dt;
    if (roundTimeLeft <= 0) {
      roundTimeLeft = 0;
      _endRound(0);
    }
  }

  /// The round ends if it is decided (the one place it ends by knockout; Task 10.0). With [roundEndsAtFirstKo] (every
  /// mode today): at the first knockout; the winner is the one fighter left standing, or nobody (a draw: two down on
  /// the same frame). Otherwise those knocked out are out for the rest of the round, and it ends when at most one is
  /// left. Returns true if it ended.
  bool roundOverIfDecided() {
    final down = [for (final f in fighters) if (!f.isOut && f.state == FighterState.defeated) f];
    if (down.isEmpty) return false;
    final standing = [for (final f in fighters) if (f.state != FighterState.defeated) f];
    if (!roundEndsAtFirstKo && standing.length > 1) {
      for (final f in down) {
        f.isOut = true; // out of the round: the others fight on
      }
      return false;
    }
    _endRound(standing.length == 1 ? playerOf(standing.single) : 0); // (both down on the same frame: a draw)
    return true;
  }

  /// Who [attacker]'s attack is checked against: with two fighters, the other one. With more: every enemy its hit box
  /// touches (nearest first), or else just the nearest enemy (walls, booths and drones in the way are found from there).
  List<Fighter> attackTargets(Fighter attacker) => _attackTargets(attacker); // (tests)

  List<Fighter> _attackTargets(Fighter attacker) {
    final enemies = enemiesOf(attacker);
    if (enemies.length <= 1) return enemies;
    if (!attacker.isAttackActive || attacker.attackResolved) return [enemies.first]; // (nothing to hit this frame)
    enemies.sort((a, b) => (a.position.x - attacker.position.x).abs().compareTo((b.position.x - attacker.position.x).abs()));
    final box = attacker.attackBox;
    final touched = [for (final e in enemies) if (e.state != FighterState.defeated && box.overlaps(e.body)) e];
    return touched.isEmpty ? [enemies.first] : touched;
  }

  /// The lifts and ferries moved: what lies on them moves the same (the
  /// fighters carry themselves, see Fighter.riding): items, darts and a bomb
  /// that landed there, mines and gasoline.
  void _carryOnPlatforms() {
    for (final l in hazards.platformLedges) {
      if (l.dx == 0 && l.dy == 0) continue;
      for (final item in items) {
        if (item.onFloor && item.ledge == l) item.x = item.x! + l.dx;
      }
      for (final d in darts) {
        if (d.landed && d.onLedge == l) {
          d.x += l.dx;
          d.y -= l.dy;
        }
      }
      for (final b in bombs) {
        if (b.landed && b.onLedge == l) {
          b.x += l.dx;
          b.y -= l.dy;
        }
      }
      for (final m in mines) {
        if (m.ledge == l) m.x += l.dx;
      }
      for (final t in trails) {
        t.carry(l);
      }
    }
  }

  /// Move the thrown bomb; when it bursts, everyone it touches is knocked out
  /// (blocking doesn't help, and the thrower can be caught too).
  void _updateBomb(double dt) {
    for (final b in [...bombs]) {
      if (!b.update(dt)) {
        if (b.sunkAway) bombs.remove(b); // it fizzled in the sea and sank
      } else {
        bombs.remove(b);
        _burst(b);
      }
    }
  }

  /// Can a blast hurt [f]? Not someone inside a station (the booth takes it).
  static bool _blastCanHurt(Fighter f) => !f.isOut && f.state != FighterState.defeated && f.inStation == null;

  /// [b] bursts: walls and blocks, stations (3 strikes) and drones it reaches
  /// take it, and everyone it catches is knocked out (blocking doesn't help).
  void _burst(Bomb b) {
    final floorY = p1.floorY;
    for (final part in <Solid>[...hazards.standingWalls, ...hazards.intactBlocks]) {
      if (b.reaches(part.rect(floorY))) hazards.hit(part, blast: true); // a blast breaks a paper or brick wall or block it reaches
    }
    final caught = fighters.where((f) => _blastCanHurt(f) && b.catches(f)).toList(); // (before the booths: one breaking doesn't throw its user into the blast)
    for (final r in stations.drones) {
      if (b.reaches(r.hitBox)) stations.breakDrone(stations.dronesStation(r)!);
    }
    for (final s in stations.all) {
      if (!s.broken && b.reaches(s.station.rect(floorY))) stations.strike(s, Stations.blastStrikes);
    }
    for (final f in caught) {
      f.takeHit(cause: KoCause.bomb, by: b.thrower);
    }
    if (caught.isNotEmpty) hitStopLeft = hitStopTime;
    onBurst?.call(b, caught);
    for (final m in [...mines]) {
      if (b.reaches(m.rect)) _burstMine(m); // a blast that reaches a mine sets it off
    }
    for (final t in trails) {
      if (t.gasReachedBy(b.reaches)) _light(t); // ...and gasoline it reaches catches fire at once
    }
  }

  /// Gasoline: the pour follows the pourer's feet; then each trail waits,
  /// lights and burns by itself. Feet in fire are a KO (anyone's, the
  /// pourer's too, no blocking it), fire sets off an armed mine it reaches,
  /// and a trail whose ash has faded is gone.
  void _updateGas(double dt) {
    for (final t in [...trails]) {
      if (t.pouring) t.owner.isPouring ? t.pourAt(t.owner) : t.endPour(); // (knocked out mid-pour: what's poured stays)
      final wasLit = t.isLit;
      t.update(dt);
      if (!wasLit && t.isLit) onIgnite?.call(t);
      if (t.isDone) trails.remove(t);
    }
    final burned = fighters.where((f) => !f.isOut && f.inStation == null && trails.any((t) => t.burns(f))).toList();
    for (final f in burned) {
      final trail = trails.firstWhere((t) => t.burns(f));
      f.takeHit(cause: KoCause.fire, by: identical(trail.owner, f) ? null : trail.owner);
      f.fellInFire = true;
      onBurn?.call(f);
    }
    if (burned.isNotEmpty) hitStopLeft = hitStopTime;
    for (final m in [...mines]) {
      if (m.armed && trails.any((t) => t.fireReaches(m.rect))) _burstMine(m);
    }
  }

  /// Light [t] now; if it is still being poured, the can stops (it's empty).
  void _light(GasTrail t) {
    if (t.isLit) return;
    if (t.pouring) t.owner.emptyGasCan();
    t.light();
  }

  /// Test Lab: light every trail of gasoline now.
  void labLightAllGas() {
    for (final t in trails) {
      _light(t);
    }
  }

  /// Mines arm; an armed one goes off when another fighter's feet touch it (never its owner's).
  void _updateMines(double dt) {
    for (final m in [...mines]) {
      m.update(dt);
      for (final other in fighters) {
        if (identical(other, m.owner) || other.isOut) continue;
        if (other.inStation == null && m.setOffBy(other)) {
          _burstMine(m); // (inside a booth you are out of reach)
          break;
        }
      }
    }
  }

  /// [m] goes off: everyone its small burst reaches is knocked out (no blocking it).
  void _burstMine(Mine m) {
    if (!mines.remove(m)) return;
    _syncOwnMines();
    final caught = fighters.where((f) => !f.isOut && f.state != FighterState.defeated && f.inStation == null && m.reaches(f.body)).toList();
    for (final r in stations.drones) {
      if (m.reaches(r.hitBox)) stations.breakDrone(stations.dronesStation(r)!);
    }
    for (final f in caught) {
      f.takeHit(cause: KoCause.mine, by: identical(m.owner, f) ? null : m.owner);
    }
    if (caught.isNotEmpty) hitStopLeft = hitStopTime;
    onMineBurst?.call(m, caught);
  }

  /// Move the darts. A flying dart that touches the other fighter knocks
  /// them out, unless they block facing it: then it bounces off (no stun,
  /// no push). The thrower's own darts never hit them.
  void _updateDarts(double dt) {
    for (final dart in darts) {
      dart.update(dt);
      if (!dart.dangerous) continue;
      final drone = stations.droneTouching(dart.box, except: dart.thrower);
      if (drone != null) {
        dart.done = true; // a drone breaks from one dart
        stations.breakDrone(stations.dronesStation(drone)!);
        continue;
      }
      for (final target in fighters) {
        if (identical(target, dart.thrower) || target.isOut) continue;
        if (_dartMeets(dart, target)) break; // (one fighter at a time: the first it meets, in player order)
      }
    }
    darts.removeWhere((d) => d.done || (d.drone is Drone && (d.drone! as Drone).gone)); // (a drone's darts go when its station's time is up)
  }

  /// [dart] against [target]: returns true if it met them (a booth, a shield or a hit), so it goes no further this frame.
  bool _dartMeets(Dart dart, Fighter target) {
    if (target.state == FighterState.defeated) return false;
    final booth = stations.stateOf(target);
    if (booth != null) {
      if (dart.box.overlaps(target.body) || dart.box.overlaps(booth.station.rect(target.floorY))) {
        dart.done = true; // inside a station: the booth takes it
        stations.strike(booth);
        return true;
      }
      return false;
    }
    if (!dart.box.overlaps(target.body)) return false;
    final facesDart = target.facingRight != dart.goingRight; // a dart going left comes from the right
    if (target.isBlocking && facesDart) {
      final contact = Offset(dart.goingRight ? target.body.left : target.body.right, dart.y); // where dart meets shield
      dart.bounce(); // (this turns it round, so the contact point comes first)
      onBlock?.call(contact);
    } else {
      dart.done = true; // used up on the hit
      target.takeHit(cause: dart.cause, by: dart.thrower);
      hitStopLeft = hitStopTime;
      onHit?.call(target);
    }
    return true;
  }

  static const double threatRange = 500; // a blocking fighter turns to face a dart, drone or missile coming at it this close

  /// The x of the nearest thing coming at [f] (see Fighter.incomingThreatX):
  /// a dart flying towards it at its height, the other fighter's drone, or a
  /// missile heading its way; within [threatRange]. Null: none.
  double? _incomingThreatX(Fighter f) {
    final body = f.body;
    double? best;
    void consider(double x) {
      if ((x - f.position.x).abs() > threatRange) return;
      if (best == null || (x - f.position.x).abs() < (best! - f.position.x).abs()) best = x;
    }

    for (final d in darts) {
      if (d.thrower == f || !d.dangerous || d.goingRight != (d.x < f.position.x)) continue;
      if (d.box.bottom < body.top || d.box.top > body.bottom) continue; // (flying over or under)
      consider(d.x);
    }
    for (final r in stations.drones) {
      if (r.sender != f) consider(r.x);
    }
    for (final m in stations.missiles) {
      final to = body.center - m.centre;
      if (m.sender != f && m.velocity.dx * to.dx + m.velocity.dy * to.dy > 0) consider(m.x);
    }
    return best;
  }

  /// Task 10.10: the x of the nearest quadcopter or guided missile in the air that isn't [f]'s own (null: none): while
  /// one flies, [f] faces it rather than the pilot in its booth.
  double? _stationShotX(Fighter f) {
    final c = f.body.center;
    Offset? best;
    for (final at in [
      for (final r in stations.drones)
        if (r.sender != f) r.body.center,
      for (final m in stations.missiles)
        if (m.sender != f) m.centre,
    ]) {
      if (best == null || (at - c).distance < (best - c).distance) best = at;
    }
    return best?.dx;
  }

  /// Missiles from missile stations explode on touching a drone or the
  /// other fighter (a shield doesn't help); walls, ledges, booths and the
  /// world's edges are in Stations.update. See [_missileBlasts].
  void _missileHits() {
    for (final s in [...stations.all]) {
      final m = s.missile;
      if (m == null) continue;
      final touches = stations.droneTouching(m.box) != null ||
          fighters.any((f) => !identical(f, m.sender) && !f.isOut && f.state != FighterState.defeated && m.box.overlaps(f.body));
      if (touches) stations.explodeMissile(s);
    }
  }

  /// Each missile that exploded this frame: a blast of Missile.blastRadius.
  /// Everyone it reaches is knocked out ("missile"), but not the fighter
  /// inside the station that fired it, nor anyone inside a booth (the booth
  /// takes it: Stations.blastStrikes strikes, its own booth too). Paper and
  /// brick walls and floor blocks take Stations.missileBlastHits hits (they
  /// break); drones break; mines go off.
  void _missileBlasts() {
    if (stations.blasts.isEmpty) return;
    final floorY = p1.floorY;
    for (final b in [...stations.blasts]) {
      for (final part in <Solid>[...hazards.standingWalls, ...hazards.intactBlocks]) {
        if (!b.reaches(part.rect(floorY))) continue;
        for (var i = 0; i < Stations.missileBlastHits; i++) {
          hazards.hit(part);
        }
      }
      final caught = fighters.where((f) => f != b.sender && !f.isOut && f.state != FighterState.defeated && f.inStation == null && b.reaches(f.body)).toList();
      for (final r in stations.drones) {
        if (b.reaches(r.hitBox)) stations.breakDrone(stations.dronesStation(r)!);
      }
      for (final s in stations.all) {
        if (!s.broken && b.reaches(s.station.rect(floorY))) stations.strike(s, Stations.blastStrikes);
      }
      for (final f in caught) {
        f.takeHit(cause: KoCause.missile, by: b.sender);
      }
      if (caught.isNotEmpty) {
        hitStopLeft = hitStopTime;
        for (final f in caught) {
          onHit?.call(f);
        }
      }
      for (final mine in [...mines]) {
        if (b.reaches(mine.rect)) _burstMine(mine);
      }
    }
    stations.blasts.clear();
  }

  /// Task 10.4: each air strike missile that blew up this frame: a grenade's blast (it can't be blocked). Paper and
  /// brick walls and floor blocks take a blast hit, booths [Stations.blastStrikes], drones break, everyone it catches
  /// is knocked out ("air strike"; the caller too), mines go off and gasoline catches fire.
  void _strikeBlasts() {
    if (stations.strikeBlasts.isEmpty) return;
    final floorY = p1.floorY;
    for (final b in [...stations.strikeBlasts]) {
      for (final part in <Solid>[...hazards.standingWalls, ...hazards.intactBlocks]) {
        if (b.reaches(part.rect(floorY))) hazards.hit(part, blast: true);
      }
      final caught = fighters.where((f) => _blastCanHurt(f) && b.reaches(f.body)).toList(); // (before the booths: one breaking doesn't throw its user into the blast)
      for (final r in stations.drones) {
        if (b.reaches(r.hitBox)) stations.breakDrone(stations.dronesStation(r)!);
      }
      for (final s in stations.all) {
        if (!s.broken && b.reaches(s.station.rect(floorY))) stations.strike(s, b.boothStrikes);
      }
      for (final f in caught) {
        f.takeHit(cause: b.cause, by: identical(f, b.caller) ? null : b.caller);
      }
      if (caught.isNotEmpty) hitStopLeft = hitStopTime;
      onStrikeBlast?.call(b, caught);
      for (final m in [...mines]) {
        if (b.reaches(m.rect)) _burstMine(m);
      }
      for (final t in trails) {
        if (t.gasReachedBy(b.reaches)) _light(t);
      }
    }
    stations.strikeBlasts.clear();
  }

  /// A running chainsaw (past its start-up) cuts: a wall or floor block it
  /// touches takes a hit at once and another every Hazards.sawHitEvery, and
  /// any other fighter touching its zone is knocked out (in player order). Blocking doesn't help.
  void _resolveSaw(Fighter holder, double dt) {
    final cutting = !holder.isOut && holder.sawCutting && holder.state != FighterState.defeated;
    final box = holder.sawBox;
    if (!cutting) return;
    for (final part in <Solid>[...hazards.standingWalls, ...hazards.intactBlocks]) {
      if (box.overlaps(part.rect(holder.floorY))) hazards.sawTouch(part, dt);
    }
    for (final s in stations.all) {
      if (!s.broken && box.overlaps(s.station.rect(holder.floorY))) stations.sawTouch(s, dt); // a booth: a strike every 0.25 s
    }
    final drone = stations.droneTouching(box, except: holder);
    if (drone != null) stations.breakDrone(stations.dronesStation(drone)!);
    for (final other in fighters) {
      if (identical(other, holder) || other.isOut) continue;
      if (other.state == FighterState.defeated || other.inStation != null || !box.overlaps(other.body)) continue; // (inside: the booth takes it)
      other.takeHit(cause: KoCause.saw, by: holder);
      hitStopLeft = hitStopTime;
      onHit?.call(other);
      onSawCut?.call(other);
    }
  }

  static const double punchUpReach = 40; // a punch thrown under a floor block hits it if the head is this close below (a raised fist)

  /// The strip just over [f]'s head (a punch from under a floor block reaches it).
  static Rect _overHead(Fighter f) => Rect.fromLTRB(f.body.left + 5, f.body.top - punchUpReach, f.body.right - 5, f.body.top);

  /// [f]'s chainsaw is cutting something right now: running up to speed, its blade on a standing wall, a whole floor
  /// block, a booth, someone else's drone or another fighter still up (the rumble: Rumble.sawCut).
  bool sawCuttingSomething(Fighter f) {
    if (f.isOut || !f.sawCutting || f.state == FighterState.defeated) return false;
    final box = f.sawBox;
    if (<Solid>[...hazards.standingWalls, ...hazards.intactBlocks].any((part) => box.overlaps(part.rect(f.floorY)))) return true;
    if (stations.all.any((s) => !s.broken && box.overlaps(s.station.rect(f.floorY)))) return true;
    if (stations.droneTouching(box, except: f) != null) return true;
    return fighters.any((o) => !identical(o, f) && !o.isOut && o.state != FighterState.defeated && o.inStation == null && box.overlaps(o.body));
  }

  /// A wall or block no running chainsaw touches any more: its next touch hits at once again.
  void _sawLetGo() {
    for (final part in <Solid>[...hazards.standingWalls, ...hazards.intactBlocks]) {
      final touched = fighters.any((f) => !f.isOut && f.sawCutting && f.state != FighterState.defeated && f.sawBox.overlaps(part.rect(f.floorY)));
      if (!touched) hazards.sawLeft(part);
    }
    for (final s in stations.all) {
      final touched = fighters.any((f) => !f.isOut && f.sawCutting && f.state != FighterState.defeated && f.sawBox.overlaps(s.station.rect(f.floorY)));
      if (!touched) s.sawTouch = null;
    }
  }

  void _resolveAttack(Fighter attacker, Fighter defender) {
    final missing = _fanMissing[attacker];
    if (missing != null && !(attacker.isFanSwing && attacker.isAttackActive && !attacker.attackResolved)) {
      _fanMissing.remove(attacker); // the swing ended without touching anything
      onFanSwing?.call(attacker, missing);
    }
    if (!attacker.isAttackActive || attacker.attackResolved) return;
    final hitBox = attacker.attackBox; // (the stick: exactly the drawn stick, see Fighter.stickBox)
    final hitsDefender = hitBox.overlaps(defender.body);
    // Walls, floor blocks, booths and drones right in front take a stick swing anywhere along its sweep (it comes through there).
    final box = attacker.isStickSwing ? attacker.stickSweep : hitBox;
    // A breakable wall in the way takes the hit instead (it never counts as hitting anyone).
    // A fan's wind blows over a paper wall: it reaches someone right behind it.
    final Solid? wall = hazards.wallTouching(box, attacker.floorY, fromX: attacker.position.x) ??
        (hitsDefender ? null : hazards.blockTouching(box, attacker.floorY, fromX: attacker.position.x)) ?? // a floor block's side...
        (hitsDefender ? null : hazards.blockTouching(_overHead(attacker), attacker.floorY, fromX: attacker.position.x)); // ...or from right under it
    final wallInTheWay = hitsDefender && !attacker.isFanSwing
        ? hazards.wallBetween(attacker.position.x, defender.position.x, feetHeight: attacker.heightAboveFloor) == wall
        : !hitsDefender;
    if (wall != null && wallInTheWay) {
      attacker.attackResolved = true;
      hazards.hit(wall); // one hit (a punch or a stick alike)
      if (attacker.isFanSwing) _reportFan(attacker, 'stopped by wall', defender);
      return;
    }
    // A drone (not its own) breaks from one punch or swing; someone inside a station is out of reach (the booth
    // takes it); a booth in the way of a punch that misses takes it too.
    final inside = stations.stateOf(defender);
    if (!attacker.isFanSwing) {
      final drone = stations.droneTouching(box, except: attacker);
      if (drone != null && (!hitsDefender || inside != null)) {
        attacker.attackResolved = true;
        stations.breakDrone(stations.dronesStation(drone)!);
        return;
      }
      final booth = inside != null
          ? (hitsDefender || box.overlaps(inside.station.rect(attacker.floorY)) ? inside : null)
          : (hitsDefender ? null : stations.boothTouching(box, attacker.floorY, fromX: attacker.position.x, except: attacker));
      if (booth != null) {
        attacker.attackResolved = true;
        stations.strike(booth); // one strike (a punch or a stick alike)
        return;
      }
    }
    if (inside != null) {
      if (hitsDefender) attacker.attackResolved = true; // (a fan's wind can't blow someone out of a booth)
      return;
    }
    if (!hitsDefender) {
      if (attacker.isFanSwing) _fanMissing[attacker] = fanMissReason(attacker, defender);
      return;
    }
    attacker.attackResolved = true;
    final defenderFacesAttacker = defender.facingRight == (attacker.position.x > defender.position.x);
    if (defender.isBlocking && defenderFacesAttacker) {
      // The shield is on the side of the defender's body facing the attacker.
      final contact = Offset(attacker.facingRight ? defender.body.left : defender.body.right, hitBox.center.dy);
      if (attacker.isFanSwing) _reportFan(attacker, 'blocked', defender);
      if (attacker.isStickSwing || attacker.isFanSwing) {
        defender.pushedBackBy(attacker); // a stick (or fan) is stronger: the blocker slides back, the swinger isn't stunned
      } else {
        attacker.getBlocked();
      }
      onBlock?.call(contact);
    } else if (attacker.isFanSwing) {
      _reportFan(attacker, 'hit', defender);
      defender.blownBackBy(attacker); // a fan never knocks out: it blows the other fighter away
      onFanHit?.call(defender);
    } else {
      defender.takeHit(cause: attacker.isStickSwing ? KoCause.stick : KoCause.punch, by: attacker);
      defender.koByAirAttack = attacker.isAirAttack; // (for the stats)
      hitStopLeft = hitStopTime;
      onHit?.call(defender);
    }
  }

  void _clearMines() {
    mines.clear();
    _syncOwnMines();
  }

  /// Tell each fighter where their own mines lie (see Fighter.ownMines).
  void _syncOwnMines() {
    for (final f in fighters) {
      f.ownMines = [
        for (final m in mines)
          if (m.owner == f) Offset(m.x, m.surfaceY),
      ];
    }
  }

  void _reportFan(Fighter attacker, String what, Fighter defender) {
    _fanMissing.remove(attacker);
    onFanSwing?.call(attacker, '$what ${_fanWhere(attacker, defender)}');
  }

  /// Why [attacker]'s fan swing doesn't touch [defender] (checked while it is out).
  static String fanMissReason(Fighter attacker, Fighter defender) {
    final box = attacker.attackBox, body = defender.body;
    final where = _fanWhere(attacker, defender);
    if (defender.state == FighterState.defeated) return 'missed: already down $where';
    if (attacker.facingRight != (defender.position.x > attacker.position.x)) return 'missed: facing away $where';
    if (box.bottom <= body.top || box.top >= body.bottom) return 'missed: different height $where';
    final short = attacker.facingRight ? body.left - box.right : box.left - body.right;
    return 'missed: too far (${short.round()} px short) $where';
  }

  static String _fanWhere(Fighter a, Fighter d) =>
      '[dx ${(d.position.x - a.position.x).round()}, dy ${(d.position.y - a.position.y).round()}, '
      'facing ${a.facingRight ? 'right' : 'left'}, ${a.isAirborne ? 'in air' : 'on ground'}, other ${d.state.name}]';

  void _endRound(int winner) {
    lastRoundWinner = winner;
    stations.endRound(); // missiles and an air strike still to land go; the winner's quadcopter stays
    bomb = null; // a grenade still flying just goes away
    darts.clear(); // so do darts still in the air
    _clearMines(); // and mines set down
    if (mode == GameMode.survival) {
      if (winner == 1) run.recordWin(); // each CPU opponent is one round
    } else if (winner > 0) {
      wins[winner - 1]++;
    }
    phase = MatchPhase.roundOver;
    phaseTimer = fighters.any((f) => f.fellInSea) ? waterRoundOverTime : roundOverTime;
    roundOverAge = 0;
    _danced = false;
    if (winner == 0) {
      if (roundTimeLeft <= 0) onTimeUp?.call();
    } else if (mode != GameMode.survival) {
      onRoundWon?.call(winner); // (Survival: beating an opponent is silent)
    }
  }

  /// The round's winner, when a knockout ended it (null: a time-out or a draw, or the round isn't over).
  Fighter? get danceWinner {
    if (phase != MatchPhase.roundOver || lastRoundWinner <= 0 || lastRoundWinner > all.length) return null;
    final w = all[lastRoundWinner - 1];
    if (!fighters.contains(w) || w.state == FighterState.defeated) return null;
    return fighters.any((f) => f.state == FighterState.defeated) ? w : null;
  }

  /// The winner's dance (drawing only): started once they stand on something, [danceDelay] in, if it fits; its clock.
  void _stepDance(double dt) {
    final w = danceWinner;
    if (w == null) return;
    if (w.dancing) {
      w.stepDance(dt);
      return;
    }
    if (_danced || w.isAirborne || roundOverAge < danceDelay) return;
    final moves = [for (final m in DanceMove.values) if (m != w.lastDance) m];
    final move = moves[_danceRng.nextInt(moves.length)];
    if (phaseTimer < move.length + danceSpare) return; // (landed too late: no room left for it; just the guard)
    _danced = true;
    w.startDance(move);
  }

  /// 2 PLAYERS: a fighter has won enough rounds to take the match (the round just won decided it).
  bool get matchDecided => fighters.any((f) => wins[playerOf(f) - 1] >= winsNeeded);

  void _nextRoundOrEnd() {
    if (mode == GameMode.survival) {
      if (lastRoundWinner == 1) {
        round++;
        _startRound(); // the next, harder opponent
      } else {
        _endRun(); // lost, or a draw / time-out (so nobody can stall at the booth)
      }
      return;
    }
    if (matchDecided) {
      _endMatch(playerOf(fighters.reduce((a, b) => wins[playerOf(b) - 1] > wins[playerOf(a) - 1] ? b : a))); // (the one with the most rounds won)
      return;
    }
    round++;
    _startRound();
  }

  /// The match (or run) is over: what is left of the fight goes (no fire,
  /// gasoline, mines, grenade, darts or items behind the results or the
  /// initials, nor in anyone's hand, nor at the start of the next match).
  void _clearFight() {
    stations.startRound();
    bomb = null;
    darts.clear();
    _clearMines();
    trails.clear();
    for (final item in [...items, fanPickup]) {
      item.reset();
    }
    for (final f in fighters) {
      f.emptyHands();
    }
  }

  /// Survival: the run is over; show the run-over screen.
  void _endRun() {
    _clearFight();
    run.end();
    matchWinner = lastRoundWinner;
    phase = MatchPhase.matchOver;
    phaseTimer = idleReturnTime;
    onMatchWon?.call();
  }

  /// 2 PLAYERS: [winner] took the match; show the winner screen.
  void _endMatch(int winner) {
    _clearFight();
    matchWinner = winner;
    phase = MatchPhase.matchOver;
    phaseTimer = idleReturnTime;
    if (demo) {
      demoMatchesPlayed++; // the demo never counts towards a streak
    } else {
      if (!practice && mode != GameMode.party) streak.recordWin(matchWinner); // streaks are a 2 player thing (a builder test match and 4 PLAYERS don't count)
    }
    onMatchWon?.call();
  }

  void _startRound() {
    roundsStarted++;
    hitStopLeft = 0;
    roundEndsAtFirstKo = mode != GameMode.party; // (4 PLAYERS: the last one standing wins)
    final next = arenaForRound();
    if (next != null && next != arena) _applyArena(next); // a new arena for this round (everything from the last one is cleared)
    hazards.startRound(); // walls whole again, fans calm, springs ready
    stations.startRound(); // every station whole, empty and charged
    for (final f in fighters) {
      f.reset(); // also lets go of every key, including the CPU's (and drops any stick); back in the round
    }
    hazards.comeBack([for (final f in fighters) f.body], p1.floorY); // broken floor blocks are back (unless a fighter starts in one's space)
    cpu.reset();
    p1Cpu
      ..reset()
      ..level = cpu.level;
    stick.reset(); // no stick on the floor, and the wait starts again
    bombPickup.reset(); // the same for the bomb...
    bomb = null;
    dartPickup.reset(); // ...and the darts
    darts.clear();
    fanPickup.reset(); // ...and the fan, jetpack and mine
    jetpackPickup.reset();
    minePickup.reset();
    _clearMines();
    trails.clear(); // gasoline and fire too (the booth is reset)
    gasCanPickup.reset();
    sawPickup.reset();
    if (mode == GameMode.survival) cpu.level = p1Cpu.level = levelFor(run.opponent);
    if (demo) cpu.level = p1Cpu.level = CpuLevel.demo;
    roundTimeLeft = roundTime;
    phase = MatchPhase.countdown;
    phaseTimer = countdownTime;
    onCountdownStart?.call();
  }

  /// The page was hidden for [seconds] (the game didn't run): on the winner screen its idle wait counts that time too,
  /// and if it ran out, back to the title as it would have been.
  void idleFor(double seconds) {
    if (phase != MatchPhase.matchOver || demo) return;
    phaseTimer -= seconds;
    if (phaseTimer <= 0) _backToTitle();
  }

  /// Call on any key press. On the winner screen it restarts the 8 second
  /// wait, so the screen stays up while someone is still playing.
  void noteInput() {
    if (phase == MatchPhase.matchOver) phaseTimer = idleReturnTime;
  }

  /// Leave the title screen and begin the round 1 countdown in [mode]
  /// (the highlighted menu choice if not given).
  void start([GameMode? mode]) {
    stopDemo(); // (the screens stop it first anyway)
    if (phase != MatchPhase.title) return;
    this.mode = mode ?? menu.selected;
    cpuVsCpu = cpuLoop = false; // a new match from the menu is played by people again
    final classic = classicFighters;
    if (this.mode != GameMode.party && classic != null) useFighters(classic);
    _clearScores();
    playerMatchesBegun++;
    _startRound();
  }

  /// 4 PLAYERS (Task 10.1): a match for [players] (the joined slots' fighters, 2 to 4), from the title phase.
  void startParty(List<Fighter> players) {
    stopDemo();
    if (phase != MatchPhase.title) return;
    mode = GameMode.party;
    cpuVsCpu = cpuLoop = cpuPlaysP2 = false;
    useFighters(players);
    _clearScores();
    playerMatchesBegun++;
    _startRound();
  }

  /// Start a fresh match, or a fresh Survival run at opponent 1 (used after the winner screen).
  void restart() {
    _clearScores();
    if (!demo) playerMatchesBegun++; // (the demo starts its next match this way too)
    _startRound();
  }

  /// The title screen's demo: from the title phase, start an endless run of
  /// CPU vs CPU matches with 2 PLAYERS rules (see [demo]).
  void startDemo() {
    if (phase != MatchPhase.title) return;
    _levelBeforeDemo = cpu.level;
    demo = true;
    mode = GameMode.twoPlayer;
    final classic = classicFighters;
    if (classic != null) useFighters(classic);
    _clearScores();
    _startRound();
  }

  /// Stop the demo and clear the arena (fighters back at the start, no
  /// items, bombs or darts, scores 0 - 0), back on the title phase, so the
  /// players' match starts clean. Does nothing if no demo is running.
  void stopDemo() {
    if (demo) _backToTitle();
  }

  CpuLevel? _levelBeforeDemo;

  void _backToTitle() {
    if (demo) {
      demo = false;
      cpu.level = p1Cpu.level = _levelBeforeDemo ?? cpu.level; // the CPU plays as it did before the demo
    }
    hitStopLeft = 0;
    streak.end(); // the players have left; the best streak stays
    menu.reset();
    _clearScores();
    for (final f in fighters) {
      f.reset();
    }
    stick.reset();
    bombPickup.reset();
    bomb = null;
    dartPickup.reset();
    darts.clear();
    fanPickup.reset();
    jetpackPickup.reset();
    minePickup.reset();
    _clearMines();
    gasCanPickup.reset();
    sawPickup.reset();
    trails.clear();
    stations.startRound();
    roundTimeLeft = roundTime;
    phase = MatchPhase.title;
  }

  // --- Test Lab (QA and dev builds only; see test_lab.dart) ---
  // Each one gets to a screen through the same code normal play uses, so
  // the game carries on from there exactly as if you had played your way there.

  /// Test Lab: back to the title screen.
  void labGoToTitle() => _backToTitle();

  /// End the match where it is and go back to the title phase, the same way
  /// the idle return does: a streak ends, a Survival run ends without saving
  /// a best. (Used by the pause box's MAIN MENU and the idle "Still there?".)
  void leave() => _backToTitle();

  /// Test Lab: a fresh match in [mode] (Survival starting at [opponent]), from its countdown.
  void labStartMatch(GameMode mode, {int opponent = 1}) {
    stopDemo();
    this.mode = mode;
    final classic = classicFighters;
    if (classic != null) useFighters(classic);
    _clearScores();
    playerMatchesBegun++;
    run.beaten = opponent - 1; // the opponents before it count as beaten
    _startRound();
  }

  /// Test Lab: end the current round with player [winner] knocking every other fighter out.
  /// From the title or a winner screen, a 2 PLAYERS match starts first.
  void labEndRound(int winner) {
    if (phase == MatchPhase.title || phase == MatchPhase.matchOver || demo) labStartMatch(GameMode.twoPlayer);
    hitStopLeft = 0;
    for (final f in fighters) {
      if (playerOf(f) != winner) f.takeHit(by: fighters[winner - 1]);
    }
    _endRound(winner);
  }

  /// Test Lab: the 2 PLAYERS winner screen, [winner] having won 2 - 1.
  void labWinnerScreen(int winner) {
    labStartMatch(GameMode.twoPlayer);
    for (var i = 0; i < wins.length; i++) {
      wins[i] = i + 1 == winner ? winsNeeded : winsNeeded - 1;
    }
    for (final f in fighters) {
      if (playerOf(f) != winner) f.takeHit(by: fighters[winner - 1]);
    }
    lastRoundWinner = winner;
    _endMatch(winner);
  }

  /// Test Lab: Survival's run-over screen after beating [beaten] opponents,
  /// as a new best or not (the best run is moved to make that true).
  void labRunOver(int beaten, {required bool newBest}) {
    labStartMatch(GameMode.survival, opponent: beaten + 1);
    run.best = newBest ? min(run.best, beaten - 1) : max(run.best, beaten);
    p1.takeHit();
    lastRoundWinner = 2;
    _endRun();
  }

  /// Test Lab: CPU vs CPU on or off. Off: player 1's keys are let go, so it doesn't walk on by itself.
  void labSetCpuVsCpu(bool on) {
    if (!on) cpuLoop = false; // the loop is CPU vs CPU too
    if (cpuVsCpu == on) return;
    cpuVsCpu = on;
    p1Cpu.reset();
    p1.input.clear();
    if (mode == GameMode.twoPlayer) {
      cpu.reset();
      p2.input.clear();
    }
  }

  /// Test Lab: the CPU vs CPU loop on (which turns CPU vs CPU on too) or off.
  void labSetCpuLoop(bool on) {
    cpuLoop = on;
    if (on) labSetCpuVsCpu(true);
  }

  /// Test Lab: freeze the CPU (stands still) or let it go again, starting its thinking afresh.
  void labSetCpuFrozen(bool on) {
    cpuFrozen = on;
    cpu.reset();
    p1Cpu.reset();
  }

  /// Counts the matches (and Survival runs) begun, the demo's too (Task 11.1: a new one starts the arena songs over).
  int matchesBegun = 0;

  /// Counts the matches (and Survival runs) people began since the page opened: not the demo's, nor going back to the
  /// title (the first one shows new players their keys, see FirstMatchKeys).
  int playerMatchesBegun = 0;

  void _clearScores() {
    matchesBegun++;
    wins.fillRange(0, wins.length, 0);
    round = 1;
    matchWinner = 0;
    lastRoundWinner = 0;
    run.start(); // the best run stays
    // A new Survival run: a random first arena the first time, then the arena after where the last run ended.
    if (mode == GameMode.survival) _survivalStart = _survivalLast < 0 ? _rng.nextInt(arenas.length) : (_survivalLast + 1) % arenas.length;
  }
}
