import 'dart:math';

import 'package:flutter/services.dart';

import 'arena.dart';
import 'arena_themes.dart';
import 'arenas.dart';
import 'flags.dart';
import 'cpu.dart';
import 'env.dart';
import 'folded/folded_ko.dart';
import 'folded/folded_prism_art.dart';
import 'hazards.dart';
import 'leaderboard.dart';
import 'match.dart';
import 'menu.dart';
import 'pickup.dart';
import 'screens.dart';
import 'sounds.dart';
import 'stations.dart' show Stations;

/// One line of the Test Lab panel: a name, maybe a value to pick with
/// Left/Right, and what Enter does with it. A switch (on/off) shows its real
/// state and changes straight away.
class LabLine {
  LabLine(this.title, {this.values = const [], required this.run, this.shows, this.flagFor});

  /// A line with an on/off value that reads [isOn] and calls [turn].
  LabLine.toggle(this.title, {required bool Function() isOn, required void Function(bool on) turn})
      : values = const ['OFF', 'ON'],
        run = ((choice) => turn(choice == 1)),
        shows = (() => isOn() ? 1 : 0),
        flagFor = null;

  final String title;

  /// What Left/Right choose between (empty: nothing to choose).
  final List<String> values;

  /// Runs the line with the chosen value (its index in [values]).
  final void Function(int choice) run;

  /// For a switch: its real state, so the line always shows the truth.
  final int Function()? shows;

  /// The country flag the panel draws after the line for choice n (null: none; the arena list).
  final String? Function(int choice)? flagFor;

  /// The flag to show after the line now.
  String? get flag => flagFor?.call(choice);

  int _choice = 0;

  bool get isSwitch => shows != null;

  /// The value shown (and used by Enter).
  int get choice => shows?.call() ?? _choice;

  /// Left (-1) or Right (+1). A switch flips straight away.
  void change(int step) {
    if (values.isEmpty) return;
    final next = (choice + step) % values.length;
    if (isSwitch) {
      run(next);
    } else {
      _choice = next;
    }
  }

  /// What the panel shows, e.g. "Go to Survival at opponent:  < 7 >".
  String get text => values.isEmpty ? title : '$title:  < ${values[choice]} >';
}

/// The arena builder's test matches (see [TestLab.startBuilderTest]).
enum BuilderTest { watch, vsCpu, twoPlayers }

/// The items, in the order the panel lists them.
enum LabItem { stick, bomb, darts, fan, jetpack, mine, gasCan, saw }

/// What a Test Lab key does (the game turns real keys into these, see [TestLab.keyFor]).
enum LabKey { panel, slowMotion, hitboxes, fps, up, down, left, right, enter, close }

/// The hidden testing panel for QA and dev builds: jump to any screen, drop
/// or hand out items, let the CPU play both sides or stand still, and three
/// switches (slow motion, hitboxes, FPS). Only rules here; the game draws it.
/// On prod ([enabled] false) it does nothing at all and ignores every key.
class TestLab {
  TestLab(this.match,
      {this.flow,
      this.componentCount,
      bool Function(Arena arena)? setArena,
      this.store,
      this.openBuilder,
      this.sounds,
      this.cameraFx,
      this.trauma,
      bool? enabled})
      : enabled = enabled ?? !isProd,
        _setArena = setArena ?? match.setArena {
    lines = _buildLines();
  }

  // --- Tuning numbers ---
  static const double slowMotionSpeed = 0.25; // the game runs at this speed in slow motion
  static const int maxOpponent = 15; // "Go to Survival at opponent" goes up to this
  static const double fpsWindow = 1.0; // the FPS counter averages over this many seconds

  final MatchController match;

  /// Task 9.1, "Camera FX": play one of [cameraFxNames]' effects now (the game's camera; tests may leave it out).
  final void Function(int which)? cameraFx;

  /// The camera's trauma now (0..1), shown next to the FPS.
  final double Function()? trauma;

  /// What "Camera FX" can play, in its order.
  static const cameraFxNames = ['punch', 'block', 'grenade blast', 'grenade miss', 'mine blast', 'air strike', 'missile blast', 'booth breaks', 'fire catches', 'wall breaks', 'KO slow-mo'];

  /// The screens (menus, pause...), so a jump shows the right one. Tests may leave it out.
  final ScreenFlow? flow;

  /// False on prod: then nothing here ever runs.
  final bool enabled;

  /// How many components the game has right now (for "Demo stats"; tests may leave it out).
  final int Function()? componentCount;

  /// Changes the arena (the game's own, which also moves the camera; the match's in tests).
  final bool Function(Arena arena) _setArena;

  /// "Arena": end whatever is going on, go back to the title phase, play
  /// every round in [a] from now on (the title's demo starts again there).
  /// Null: back to normal, the arenas rotating as in the real game.
  void pickArena(Arena? a) {
    match.labGoToTitle();
    if (a == null) {
      match.unpinArena();
    } else {
      _setArena(a);
    }
    flow?.labFollowMatch();
  }

  /// Where the arena builder keeps its saved arenas (the browser's storage on the web; tests may leave it out).
  final ScoreStore? store;

  /// "Arena builder": the game opens it (tests may leave it out).
  final void Function()? openBuilder;

  /// A test match from the arena builder ("Watch CPU vs CPU", "Play vs CPU", "2 players"): every
  /// round in [a], nothing counting towards a streak or the leaderboard. Esc goes back to the builder.
  void startBuilderTest(Arena a, BuilderTest test) {
    match.labGoToTitle();
    _setArena(a);
    match.practice = true;
    match.labStartMatch(GameMode.twoPlayer);
    match.cpuPlaysP2 = test == BuilderTest.vsCpu;
    if (test == BuilderTest.vsCpu) match.cpu.level = CpuLevel.forOpponent(builderCpuOpponent);
    match.labSetCpuVsCpu(test == BuilderTest.watch);
    match.labSetCpuLoop(test == BuilderTest.watch);
    flow?.labFollowMatch();
  }

  /// The end of a builder test match: back to the title phase, everything normal again.
  void endBuilderTest() {
    match
      ..labSetCpuLoop(false)
      ..labSetCpuVsCpu(false)
      ..cpuPlaysP2 = false
      ..practice = false
      ..labGoToTitle();
    flow?.labFollowMatch();
  }

  /// "Play vs CPU" in the builder: the CPU plays like this Survival opponent (a middling one).
  static const int builderCpuOpponent = 3;

  /// Runs every frame of game time (nothing to do now; kept for the game's loop).
  void update(double dt) {}

  /// The panel is showing (the game is paused).
  bool open = false;

  bool slowMotion = false;
  bool showHitboxes = false;
  bool showFps = false;

  /// Task 11.7: the country arenas' weather layer (ON at the start; OFF to compare, or for a booth laptop that struggles).
  bool weatherOn = true;

  /// "Demo stats": demo matches played and the component count, in the corner.
  bool showDemoStats = false;

  /// Task 7.3: the still screen with every item, hazard, wall and station side by side.
  bool showHazardGallery = false;

  /// "CPU thoughts": what each CPU is doing right now (see CpuBrain.thought), in the corner.
  bool showCpuThoughts = false;

  /// "Log fan swings": each fan swing told in the console (what it did), for debugging. Off by default, not saved.
  bool logFanSwings = false;

  /// The highlighted line.
  int selected = 0;

  late final List<LabLine> lines;

  /// The game's sounds, for the sound board (tests may leave it out).
  final Sounds? sounds;

  /// Task 7.7: "Sound board": the panel lists every sound instead (its file, FOUND or the stand-in);
  /// Up/Down picks, Enter plays it once (a loop for 2 s), Esc goes back to the Test Lab's lines.
  bool showSoundBoard = false;

  /// The highlighted sound on the sound board.
  int soundSelected = 0;

  List<LabLine> _soundLines = const [];

  /// The sound board's lines, one per sound (made when it opens: after the files were looked for).
  List<LabLine> get soundLines => _soundLines;

  void _openSoundBoard(bool on) {
    showSoundBoard = on;
    final s = sounds;
    if (!on || s == null) return;
    _soundLines = [
      for (final sfx in Sfx.values) LabLine(s.describe(sfx), run: (_) => s.play(sfx, force: true)),
      // Task 7.8: the music at the bottom (Enter: 5 s of it, then it fades out).
      for (final t in MusicTrack.values) LabLine(s.music.describe(t), run: (_) => s.music.preview(t)),
      for (final n in menuSongNumbers) LabLine(s.music.describeMenuSong(n), run: (_) => s.music.previewMenuSong(n)),
      // Task 11.1: a song per arena theme (Enter: 5 s of it once loaded; a missing one plays the fight music).
      for (final theme in ArenaThemes.all) LabLine(s.music.describeSong(theme.id), run: (_) => s.music.previewSong(theme.id)),
    ];
    soundSelected = soundSelected.clamp(0, _soundLines.length - 1);
  }

  /// The list the panel shows now (the lines, or the sound board) and its highlighted row.
  List<LabLine> get shownList => showSoundBoard ? _soundLines : lines;
  int get highlighted => showSoundBoard ? soundSelected : selected;
  set highlighted(int i) => showSoundBoard ? soundSelected = i : selected = i;

  /// The most lines the panel shows at once, so it fits on the screen. With
  /// more lines than this the list scrolls: moving the highlight past the
  /// bottom (or top) line brings the next ones into view.
  static const int shownLines = 14;

  int _firstShown = 0;

  /// The first line the panel shows. It moves only when it has to, so the
  /// highlighted line is always on screen.
  int get firstShown {
    final sel = highlighted, list = shownList;
    if (sel < _firstShown) _firstShown = sel;
    if (sel >= _firstShown + shownLines) _firstShown = sel - shownLines + 1;
    _firstShown = _firstShown.clamp(0, max(0, list.length - shownLines));
    return _firstShown;
  }

  /// The lines the panel shows now, as (index, line), top to bottom.
  List<(int, LabLine)> get visibleLines {
    final first = firstShown;
    final list = shownList;
    return [for (var i = first; i < min(list.length, first + shownLines); i++) (i, list[i])];
  }

  /// Lines hidden above and below the panel's list (for its "more" arrows).
  bool get moreAbove => firstShown > 0;
  bool get moreBelow => firstShown + shownLines < shownList.length;

  final _frames = <double>[]; // real seconds of the latest frames, newest last

  /// The Test Lab key for [key], or null. ` opens the panel; 8, 9 and 0 are
  /// the switches. (F-keys are avoided: Chrome uses F1, F3, F5 and F7.)
  static LabKey? keyFor(LogicalKeyboardKey key) => {
        LogicalKeyboardKey.backquote: LabKey.panel,
        LogicalKeyboardKey.digit8: LabKey.slowMotion,
        LogicalKeyboardKey.digit9: LabKey.hitboxes,
        LogicalKeyboardKey.digit0: LabKey.fps,
        LogicalKeyboardKey.arrowUp: LabKey.up,
        LogicalKeyboardKey.arrowDown: LabKey.down,
        LogicalKeyboardKey.arrowLeft: LabKey.left,
        LogicalKeyboardKey.arrowRight: LabKey.right,
        LogicalKeyboardKey.enter: LabKey.enter,
        LogicalKeyboardKey.escape: LabKey.close,
      }[key];

  /// A key went down. Returns true if the Test Lab used it (then the game
  /// must not pass it on). While the panel is open every key is the panel's.
  bool handleKey(LogicalKeyboardKey key) {
    if (!enabled) return false;
    final lab = keyFor(key);
    switch (lab) {
      case LabKey.panel:
        open = !open;
        return true;
      case LabKey.slowMotion:
        slowMotion = !slowMotion;
        return true;
      case LabKey.hitboxes:
        showHitboxes = !showHitboxes;
        return true;
      case LabKey.fps:
        showFps = !showFps;
        return true;
      default:
        break;
    }
    if (!open) return false;
    if (showSoundBoard) {
      final list = shownList;
      switch (lab) {
        case LabKey.close:
          showSoundBoard = false; // back to the Test Lab's lines
        case LabKey.up when list.isNotEmpty:
          soundSelected = (soundSelected - 1) % list.length;
        case LabKey.down when list.isNotEmpty:
          soundSelected = (soundSelected + 1) % list.length;
        case LabKey.enter when list.isNotEmpty:
          list[soundSelected].run(0);
        default:
          break;
      }
      return true;
    }
    switch (lab) {
      case LabKey.close:
        open = false;
      case LabKey.up:
        selected = (selected - 1) % lines.length;
      case LabKey.down:
        selected = (selected + 1) % lines.length;
      case LabKey.left:
        lines[selected].change(-1);
      case LabKey.right:
        lines[selected].change(1);
      case LabKey.enter:
        final line = lines[selected];
        if (line.isSwitch) {
          line.change(1);
        } else {
          line.run(line.choice);
          open = false; // back to the game to see the result
        }
      default:
        break; // any other key: swallowed while the panel is open
    }
    return true;
  }

  /// How many seconds of game time pass in a frame of [dt] real seconds:
  /// none while the panel is open, a quarter in slow motion.
  double gameTime(double dt) => open ? 0 : dt * (slowMotion ? slowMotionSpeed : 1);

  /// Called every frame with the real time it took, for the FPS counter.
  void noteFrame(double dt) {
    _frames.add(dt);
    var total = _frames.fold(0.0, (sum, f) => sum + f);
    while (_frames.length > 1 && total - _frames.first >= fpsWindow) {
      total -= _frames.removeAt(0); // keep only the last second
    }
  }

  /// Frames per second, averaged over the last [fpsWindow] seconds.
  double get fps {
    final total = _frames.fold(0.0, (sum, f) => sum + f);
    return total == 0 ? 0 : _frames.length / total;
  }

  /// The small yellow labels in the top-left corner for the switches that are on.
  List<String> get statusLabels => [
        if (slowMotion) 'SLOW MOTION ON',
        if (showHitboxes) 'HITBOXES ON',
        if (showFps) trauma == null ? 'FPS ${fps.round()}' : 'FPS ${fps.round()}  TRAUMA ${trauma!().toStringAsFixed(2)}',
        if (showDemoStats) demoStatsText,
        if (showCpuThoughts) cpuThoughtsText,
      ];

  /// e.g. "CPU: dodge missile" (and "P1 CPU: chase" when player 1 is a CPU too).
  String get cpuThoughtsText => [
        if (match.p1IsCpu) 'P1 CPU: ${match.p1Cpu.thought}',
        if (match.p2IsCpu) 'CPU: ${match.cpu.thought}',
        if (!match.p1IsCpu && !match.p2IsCpu) 'CPU: (no CPU playing)',
      ].join('   ');

  /// e.g. "DEMO 12 matches, 41 components": left running for hours, both should stay small and steady.
  String get demoStatsText =>
      'DEMO ${match.demoMatchesPlayed} matches, ${componentCount?.call() ?? 0} components${match.demo ? '' : ' (not running)'}';

  // --- What the lines do ---

  /// Where an item can be dropped: the middle of the floor (beside the
  /// barrier, if one stands there), halfway from the middle to each wall, a
  /// low ledge (the lowest one not over a barrier) and a top ledge (the
  /// highest, on the left).
  List<(String, double, Ledge?)> get places {
    final arena = match.p1.arena;
    final middle = (arena.minX + arena.maxX) / 2;
    const clear = StickPickup.stickWidth / 2 + 10; // the widest item, with room to spare
    // Out of the way of barriers, walls, pits and the sea: moved towards the middle, past whatever is there.
    double clearSpot(double x) {
      for (final (left, right) in [
        for (final b in [...arena.barriers, ...arena.walls]) (b.left, b.right),
        for (final p in arena.pits) (p.left, p.right),
        for (final w in arena.sea) (w.left, w.right),
      ]) {
        if (x > left - clear && x < right + clear) x = x < middle ? right + clear : left - clear;
      }
      return x;
    }

    var centre = middle;
    for (final b in arena.barriers) {
      if (centre > b.left - clear && centre < b.right + clear) centre = b.left - clear;
    }
    bool overABarrier(Ledge l) => arena.barriers.any((b) => l.isOver(b.centreX));
    int lowFirst(Ledge a, Ledge b) => a.height != b.height ? a.height.compareTo(b.height) : a.centreX.compareTo(b.centreX);
    final byHeight = [...arena.ledges]..sort(lowFirst);
    final low = byHeight.where((l) => !overABarrier(l)).firstOrNull ?? byHeight.firstOrNull;
    final topLeft = byHeight.isEmpty ? null : byHeight.firstWhere((l) => l.height == byHeight.last.height); // the leftmost of the highest
    return [
      ('floor centre', centre, null),
      ('floor left', clearSpot((arena.minX + middle) / 2), null),
      ('floor right', clearSpot((middle + arena.maxX) / 2), null),
      if (low != null) ('low ledge', low.centreX, low),
      if (topLeft != null && topLeft != low) ('top ledge', topLeft.centreX, topLeft),
    ];
  }

  FloorPickup _pickup(LabItem item) => switch (item) {
        LabItem.stick => match.stick,
        LabItem.bomb => match.bombPickup,
        LabItem.darts => match.dartPickup,
        LabItem.fan => match.fanPickup,
        LabItem.jetpack => match.jetpackPickup,
        LabItem.mine => match.minePickup,
        LabItem.gasCan => match.gasCanPickup,
        LabItem.saw => match.sawPickup,
      };

  /// Put [item] on the floor (or a ledge) at the place named [place].
  void dropItem(LabItem item, String place) {
    final (_, x, ledge) = places.firstWhere((p) => p.$1 == place);
    _pickup(item).place(x, ledge: ledge);
  }

  /// Put [item] in [player]'s hand (1 or 2), instead of whatever they held.
  void giveItem(int player, LabItem item) {
    final f = player == 1 ? match.p1 : match.p2;
    f.emptyHands();
    switch (item) {
      case LabItem.stick:
        f.pickUpStick();
      case LabItem.bomb:
        f.pickUpBomb();
      case LabItem.darts:
        f.pickUpDarts();
      case LabItem.fan:
        f.pickUpFan();
      case LabItem.jetpack:
        f.pickUpJetpack();
      case LabItem.mine:
        f.pickUpMine();
      case LabItem.gasCan:
        f.pickUpGasCan();
      case LabItem.saw:
        f.pickUpSaw();
    }
  }

  /// Fill [board] with [Leaderboard.size] made-up runs (random initials, 1 to 15 beaten).
  static void addFakeScores(Leaderboard board, {Random? random}) {
    final r = random ?? Random();
    final now = DateTime.now();
    board.reload(); // (the board window may have cleared it)
    for (var i = 0; i < Leaderboard.size; i++) {
      final initials = String.fromCharCodes([for (var c = 0; c < 3; c++) 65 + r.nextInt(26)]);
      board.add(LeaderboardEntry(
          initials: initials, beaten: 1 + r.nextInt(maxOpponent), when: now.subtract(Duration(minutes: 10 * i + 1))));
    }
  }

  /// The items the Test Lab can drop or give (not the parked paper fan, see [MatchController.fanItemOn]).
  static List<LabItem> get offeredItems =>
      [for (final item in LabItem.values) if (item != LabItem.fan || MatchController.fanItemOn) item];

  static String _name(LabItem item) => switch (item) {
        LabItem.stick => 'Stick',
        LabItem.bomb => 'Grenade',
        LabItem.darts => 'Darts',
        LabItem.fan => 'Paper fan',
        LabItem.jetpack => 'Jetpack',
        LabItem.mine => 'Mine',
        LabItem.gasCan => 'Gas can',
        LabItem.saw => 'Chainsaw',
      };

  /// The panel's lines, top to bottom. To add one, add a [LabLine] here.
  List<LabLine> _buildLines() {
    final runOver = [
      for (var n = 0; n <= maxOpponent; n++) ...[
        if (n > 0) (n, true),
        (n, false),
      ],
    ];
    final drops = [
      for (final item in offeredItems)
        for (final place in places) (item, place.$1),
    ];
    final gives = [
      for (final player in [1, 2])
        for (final item in offeredItems) (player, item),
    ];
    // A jump moves the match, then the screens follow it.
    void Function(int) jump(void Function(int) move) => (i) {
          move(i);
          flow?.labFollowMatch();
        };
    final screens = <(String, void Function())>[
      ('Main menu', () => flow?.labShow(Screen.mainMenu)),
      ('How to Play', () => flow?.labShow(Screen.howToPlay)),
      ('Leaderboard', () => flow?.labShow(Screen.leaderboard)),
      ('Initials entry (pretend 5 beaten)', () => flow?.labInitials(5)),
      ('Paused', () => flow?.labPause()),
      ('Still there?', () => flow?.labPause(stillThere: true)),
    ];
    return [
      LabLine('Go to title', run: jump((_) => match.labGoToTitle())),
      LabLine('Go to screen', values: [for (final s in screens) s.$1], run: (i) => screens[i].$2()),
      LabLine('Go to 2 Players fight', run: jump((_) => match.labStartMatch(GameMode.twoPlayer))),
      // (Task 10.1: all four fighters; keys A play Prism, the other three just stand there.)
      LabLine('4 PLAYERS test', run: (_) => flow?.labPartyTest()),
      LabLine('Go to Survival at opponent',
          values: [for (var n = 1; n <= maxOpponent; n++) '$n'],
          run: jump((i) => match.labStartMatch(GameMode.survival, opponent: i + 1))),
      LabLine('Go to round over', values: const ['P1 won', 'P2 won'], run: jump((i) => match.labEndRound(i + 1))),
      LabLine('Go to winner screen',
          values: const ['P1 won', 'P2 won'], run: jump((i) => match.labWinnerScreen(i + 1))),
      LabLine('Go to run over',
          values: [for (final (n, best) in runOver) '$n beaten, ${best ? 'new best' : 'not a new best'}'],
          run: jump((i) => match.labRunOver(runOver[i].$1, newBest: runOver[i].$2))),
      LabLine('Drop item',
          values: [for (final (item, place) in drops) '${_name(item)} at $place'],
          run: (i) => dropItem(drops[i].$1, drops[i].$2)),
      LabLine('Give item',
          values: [for (final (player, item) in gives) '${_name(item)} to P$player'],
          run: (i) => giveItem(gives[i].$1, gives[i].$2)),
      LabLine.toggle('CPU vs CPU', isOn: () => match.cpuVsCpu, turn: match.labSetCpuVsCpu),
      LabLine.toggle('CPU vs CPU loop', isOn: () => match.cpuLoop, turn: match.labSetCpuLoop),
      LabLine.toggle('Freeze CPU', isOn: () => match.cpuFrozen, turn: match.labSetCpuFrozen),
      LabLine.toggle('Demo stats', isOn: () => showDemoStats, turn: (on) => showDemoStats = on),
      LabLine.toggle('CPU thoughts', isOn: () => showCpuThoughts, turn: (on) => showCpuThoughts = on),
      if (cameraFx != null)
        LabLine('Camera FX', values: cameraFxNames, run: (i) => cameraFx!(i)), // (Task 9.1: to tune the camera by eye)
      LabLine.toggle('Log skipped sounds', isOn: () => sounds?.logSkips ?? false, turn: (on) => sounds?.logSkips = on), // (the console; not saved)
      LabLine.toggle('Log fan swings', isOn: () => logFanSwings, turn: (on) => logFanSwings = on), // (the console; not saved)
      LabLine('Art style', // (fighters, items and hazards together)
          values: const ['folded', 'classic'],
          run: (i) => FoldedArt.useFoldedArt = i == 0,
          shows: () => FoldedArt.useFoldedArt ? 0 : 1),
      LabLine.toggle('Weather layer', isOn: () => weatherOn, turn: (on) => weatherOn = on), // (Task 11.7; not saved)
      LabLine.toggle('Hazard gallery', isOn: () => showHazardGallery, turn: (on) => showHazardGallery = on),
      LabLine('KO effect preview',
          values: [for (final e in KoEffect.values) e.name],
          run: (i) {
            final art = match.p2.art;
            if (art is FoldedSwitchArt) art.previewKo(KoEffect.values[i]); // (P2, in place; rebuilt after 2 s)
          }),
      LabLine('Freeze pose',
          values: [for (final p in FreezePose.values) p.label],
          run: (i) => FoldedArt.freezePose = FreezePose.values[i],
          shows: () => FoldedArt.freezePose.index),
      LabLine.toggle('Hazards: walls', isOn: () => match.hazards.wallsOn, turn: (on) => match.hazards.wallsOn = on),
      LabLine.toggle('Hazards: springs', isOn: () => match.hazards.springsOn, turn: (on) => match.hazards.springsOn = on),
      LabLine.toggle('Hazards: fans', isOn: () => match.hazards.fansOn, turn: (on) => match.hazards.fansOn = on),
      LabLine.toggle('Hazards: pits', isOn: () => match.hazards.pitsOn, turn: (on) => match.hazards.pitsOn = on),
      LabLine.toggle('Hazards: sea', isOn: () => match.hazards.seaOn, turn: (on) => match.hazards.seaOn = on),
      LabLine('Fans',
          values: const ['normal (take turns)', 'left fan always blows', 'right fan always blows'],
          run: (i) => match.hazards.fanMode = FanMode.values[i],
          shows: () => match.hazards.fanMode.index),
      LabLine('Repair walls', run: (_) => match.hazards.repairWalls()),
      LabLine('Put P1 in a station', // (Task 8.5: try the stations without climbing to them; one of this arena's, in order)
          values: const ['missile', 'quadcopter', 'air strike'],
          run: (i) => match.stations.labEnter(match.p1, StationKind.values[i])),
      LabLine('Light all gasoline now', run: (_) => match.labLightAllGas()),
      // (Task 10.4: an air strike called by P1 on a chosen spot, as if from this arena's air strike station; none: nothing.)
      LabLine('Call air strike',
          values: const ['on P2', 'on P1', 'middle', 'left end', 'right end'],
          run: (i) {
            final l = match.stations.layout, floorY = match.p1.floorY;
            final target = switch (i) {
              0 => match.p2.body.center,
              1 => match.p1.body.center,
              2 => Offset((l.minX + l.maxX) / 2, floorY - 60),
              3 => Offset(l.minX + Stations.airStrikeSpread, floorY - 60),
              _ => Offset(l.maxX - Stations.airStrikeSpread, floorY - 60),
            };
            match.stations.labCallStrike(match.p1, target);
          }),
      LabLine('Arena', // (every arena, the retired ones too, so they can still be tried; "Normal" rotates the playable ones)
          values: ['Normal (rotating)', for (final a in Arenas.all) Arenas.listName(a)],
          run: (i) => pickArena(i == 0 ? null : Arenas.all[i - 1]),
          flagFor: (i) => i == 0 ? null : Flags.themeFor(Arenas.all[i - 1])),
      LabLine('Arena builder', run: (_) {
        open = false; // (the builder takes over the screen)
        openBuilder?.call();
      }),
      LabLine('Add fake scores', run: (_) {
        final board = flow?.leaderboard;
        if (board != null) addFakeScores(board);
      }),
      LabLine('Clear leaderboard', run: (_) => flow?.leaderboard.clear()),
      LabLine('Reset best streak and best survival run', run: (_) {
        match.streak.resetBest();
        match.run.resetBest();
      }),
      if (sounds != null) LabLine.toggle('Sound board', isOn: () => showSoundBoard, turn: _openSoundBoard),
    ];
  }
}
