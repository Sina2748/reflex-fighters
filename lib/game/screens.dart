import 'package:flutter/services.dart';

import 'arenas.dart';
import 'attract.dart';
import 'leaderboard.dart';
import 'match.dart';
import 'menu.dart';

/// Which screen is showing. A match is going on in [playing], [paused],
/// [controls] (the keys, over the frozen match), [stillThere], [initials]
/// and [results]; on the others the match waits on its title phase.
enum Screen { title, mainMenu, howToPlay, leaderboard, playing, paused, controls, stillThere, initials, results }

/// What a key means for moving between screens (see [ScreenFlow.keyFor]).
enum FlowKey { up, down, left, right, choose, back, controls, other }

/// The main menu's choices, top to bottom.
enum MenuItem { twoPlayer, survival, howToPlay, leaderboard, sound }

/// The pause box's choices.
enum PauseItem { resume, restart, mainMenu }

/// The results screen's choices (under the winner or run-over text).
enum ResultsItem { playAgain, mainMenu }

/// Moves between the screens: title, main menu, How to Play, leaderboard,
/// the match, pause, the idle "Still there?" pause and the results. Only
/// rules here (which screen, what is highlighted, the idle timers); the game draws it.
class ScreenFlow {
  ScreenFlow(this.match,
      {required this.isSoundOn, required this.toggleSound, Leaderboard? leaderboard, DateTime Function()? clock})
      : leaderboard = leaderboard ?? Leaderboard(MemoryScoreStore()),
        clock = clock ?? DateTime.now;

  // --- Tuning numbers ---
  static const double menuIdleTime = 20; // no key this long on a menu screen, the pause box or the controls box: back to the title
  static const double idlePauseTime = 20; // no key this long during a match: "Still there?"
  static const double idleQuitTime = 10; // ...and this much longer: back to the title
  static const double keyGuardTime = 0.4; // a menu or results screen ignores keys this long after it appears...
  static const double backGuardTime = 0.25; // ...but Esc only this long, so a quick second Esc still goes back again

  final MatchController match;

  /// Sound is on (for the menu's "SOUND: ON|OFF").
  final bool Function() isSoundOn;

  /// Flip sound on or off.
  final void Function() toggleSound;

  /// The best Survival runs ("King of the Booth").
  final Leaderboard leaderboard;

  /// The time now (tests set their own).
  final DateTime Function() clock;

  /// Typing initials after a Survival run that made the board (null otherwise).
  InitialsEntry? entry;

  /// Where the last run landed on the board (null: it didn't, or it was 2 PLAYERS).
  int? lastRank;

  Screen _screen = Screen.title;

  /// Seconds since the current screen appeared (the first title counts as long ago).
  double screenAge = keyGuardTime;

  Screen get screen => _screen;
  set screen(Screen value) {
    if (value == _screen) return;
    _screen = value;
    screenAge = 0;
  }

  /// True just after a menu or results screen appeared: keys do nothing yet,
  /// so a player still mashing attack can't choose something by accident.
  bool get ignoringKeys => (onMenus || screen == Screen.results) && screenAge < keyGuardTime;

  /// The same for Esc, with the shorter [backGuardTime].
  bool get ignoringBack => (onMenus || screen == Screen.results) && screenAge < backGuardTime;

  /// The highlighted choice on the main menu, the pause box and the results screen.
  MenuItem menuChoice = MenuItem.twoPlayer;
  PauseItem pauseChoice = PauseItem.resume;
  ResultsItem resultsChoice = ResultsItem.playAgain;

  /// The ARENA line under 2 PLAYERS: 0 is Random, then each arena in [Arenas.all]
  /// (kept until the page is reloaded, also when the game goes back to the title).
  int arenaChoiceIndex = 0;

  /// What the ARENA line says, e.g. "ARENA:  < Random >".
  String get arenaLabel => 'ARENA:  < ${arenaChoiceIndex == 0 ? 'Random' : Arenas.all[arenaChoiceIndex - 1].name} >';

  /// The ARENA line shows only while 2 PLAYERS is highlighted on the main menu.
  bool get showsArenaLine => screen == Screen.mainMenu && menuChoice == MenuItem.twoPlayer;

  /// Left (-1) or Right (+1) on the ARENA line: the arena before or after, wrapping round through Random.
  void changeArena(int step) {
    final count = Arenas.all.length + 1;
    arenaChoiceIndex = (arenaChoiceIndex + step) % count;
    match.arenaChoice = arenaChoiceIndex == 0 ? null : Arenas.all[arenaChoiceIndex - 1];
  }

  /// Seconds since the last key (on a menu screen, or during a match).
  double idle = 0;

  /// Seconds left on the "Still there?" countdown.
  double stillThereLeft = 0;

  /// The flow key for [key]: Up/Down are W/S or the arrows; Enter, Space
  /// or either player's attack key chooses; Esc goes back; Tab shows the controls.
  static FlowKey keyFor(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.arrowUp) return FlowKey.up;
    if (key == LogicalKeyboardKey.keyS || key == LogicalKeyboardKey.arrowDown) return FlowKey.down;
    if (key == LogicalKeyboardKey.keyA || key == LogicalKeyboardKey.arrowLeft) return FlowKey.left;
    if (key == LogicalKeyboardKey.keyD || key == LogicalKeyboardKey.arrowRight) return FlowKey.right;
    if (key == LogicalKeyboardKey.escape) return FlowKey.back;
    if (key == LogicalKeyboardKey.tab) return FlowKey.controls;
    final choose = {
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.keyF, // player 1's attack
      LogicalKeyboardKey.comma, // player 2's attack...
      LogicalKeyboardKey.numpad1,
    };
    return choose.contains(key) ? FlowKey.choose : FlowKey.other;
  }

  /// What each main menu line says.
  String menuLabel(MenuItem item) => switch (item) {
        MenuItem.twoPlayer => '2 PLAYERS',
        MenuItem.survival => 'SURVIVAL',
        MenuItem.howToPlay => 'HOW TO PLAY',
        MenuItem.leaderboard => 'LEADERBOARD',
        MenuItem.sound => 'SOUND: ${isSoundOn() ? 'ON' : 'OFF'}',
      };

  static const pauseLabels = {PauseItem.resume: 'RESUME', PauseItem.restart: 'RESTART', PauseItem.mainMenu: 'MAIN MENU'};
  static const resultsLabels = {ResultsItem.playAgain: 'PLAY AGAIN', ResultsItem.mainMenu: 'MAIN MENU'};

  /// The match stands still (nothing moves, no timer runs).
  bool get frozen => screen == Screen.paused || screen == Screen.controls || screen == Screen.stillThere;

  /// The title screen's demo is playing behind the title text.
  bool get demoRunning => screen == Screen.title && match.demo;

  /// The line under the logo on the title screen, changing every few seconds.
  String get titleLine => TitleTicker.lineAt(
      screenAge, TitleTicker.lines(top: leaderboard.entries.firstOrNull, streak: match.streak));

  /// Tell the second-screen board what is happening. The demo is on the
  /// title screen, so the board shows nothing playing.
  void reportLive(LiveReporter live, DateTime now) =>
      live.report(screen: screen.name, mode: match.mode.name, beaten: match.run.beaten, now: now);

  /// The title and the menu screens (no match of the players' going on;
  /// the title may show the demo).
  bool get onMenus =>
      screen == Screen.title || screen == Screen.mainMenu || screen == Screen.howToPlay || screen == Screen.leaderboard;

  /// The fighters get the keys only while the match is being played.
  bool get fightersListen => screen == Screen.playing;

  /// Runs every frame (with game time: none while the Test Lab panel is open).
  void update(double dt) {
    screenAge += dt;
    syncToMatch();
    switch (screen) {
      case Screen.title:
        if (!match.demo) match.startDemo(); // the title always plays the demo (also after a Test Lab jump)
        match.update(dt); // no idle timers: the demo just goes on
      case Screen.mainMenu:
      case Screen.howToPlay:
      case Screen.leaderboard:
        idle += dt;
        if (idle >= menuIdleTime) _toTitle();
      case Screen.playing:
        match.update(dt);
        if (!match.cpuVsCpu) idle += dt; // nobody needs to press anything while the CPU plays both
        if (idle >= idlePauseTime && screen == Screen.playing && match.phase != MatchPhase.matchOver) {
          screen = Screen.stillThere;
          stillThereLeft = idleQuitTime;
        }
        syncToMatch();
      case Screen.initials:
        // The match waits (its 8 s results idle starts only after this); the entry has its own 15 s idle.
        entry!.update(dt);
        if (entry!.done) _finishEntry();
      case Screen.results:
        match.update(dt); // its own 8 s idle return to the title (and the CPU vs CPU loop)
        syncToMatch();
      case Screen.paused:
      case Screen.controls:
        // Someone pressed Esc or Tab and walked away: after a while, leave the match
        // (nothing recorded, as with MAIN MENU from the pause box) and play the demo again.
        idle += dt;
        if (idle >= menuIdleTime) {
          match.leave();
          _toTitle();
        }
      case Screen.stillThere:
        stillThereLeft -= dt;
        if (stillThereLeft <= 0) {
          match.leave();
          _toTitle();
        }
    }
  }

  /// Follow the match when it moved on by itself (or the Test Lab moved it):
  /// the match over shows the results; the match back on its title phase
  /// shows the title; a match started shows the play.
  void syncToMatch() {
    if (match.demo) {
      if (screen == Screen.title) return; // the demo's matches never show results or play screens
      match.stopDemo(); // (a demo only runs on the title)
    }
    final phase = match.phase;
    final inMatch = !onMenus;
    if (inMatch && phase == MatchPhase.title) {
      _toTitle();
    } else if (phase == MatchPhase.matchOver && (screen == Screen.playing || onMenus)) {
      _showMatchOver();
    } else if (screen == Screen.results && phase != MatchPhase.matchOver && phase != MatchPhase.title) {
      _toPlaying(); // a new match started (play again, or the CPU vs CPU loop)
    } else if (onMenus && phase != MatchPhase.title && phase != MatchPhase.matchOver) {
      _toPlaying();
    }
  }

  /// A key went down. Returns true if it was used for the screens (then it
  /// must not also reach the fighters).
  bool handleKey(FlowKey key) {
    if (key == FlowKey.back ? ignoringBack : ignoringKeys) return true; // too soon after the screen appeared: swallowed
    idle = 0; // any key, from either player
    switch (screen) {
      case Screen.title:
        if (key == FlowKey.choose) {
          match.stopDemo(); // clears the arena, so the players' match starts clean
          _toMenu();
        }
        return true;
      case Screen.mainMenu:
        switch (key) {
          case FlowKey.up:
            menuChoice = MenuItem.values[(menuChoice.index - 1) % MenuItem.values.length];
          case FlowKey.down:
            menuChoice = MenuItem.values[(menuChoice.index + 1) % MenuItem.values.length];
          case FlowKey.back:
            _toTitle();
          case FlowKey.choose:
            _chooseMenu();
          case FlowKey.left:
          case FlowKey.right:
            if (showsArenaLine) changeArena(key == FlowKey.left ? -1 : 1); // the ARENA line under 2 PLAYERS
          default:
            break; // other keys do nothing here
        }
        return true;
      case Screen.howToPlay:
      case Screen.leaderboard:
        if (key == FlowKey.back || key == FlowKey.choose) screen = Screen.mainMenu; // (the cursor stays on the item you came from)
        return true;
      case Screen.playing:
        if (key == FlowKey.controls) {
          screen = Screen.controls; // the keys, over the frozen match
          return true;
        }
        if (key != FlowKey.back) return false; // every other key is for the fighters
        screen = Screen.paused;
        pauseChoice = PauseItem.resume;
        return true;
      case Screen.controls:
        if (key == FlowKey.controls || key == FlowKey.back || key == FlowKey.choose) screen = Screen.playing; // Tab again, Esc or Enter: back to the fight
        return true;
      case Screen.paused:
        switch (key) {
          case FlowKey.up:
            pauseChoice = PauseItem.values[(pauseChoice.index - 1) % PauseItem.values.length];
          case FlowKey.down:
            pauseChoice = PauseItem.values[(pauseChoice.index + 1) % PauseItem.values.length];
          case FlowKey.back:
            screen = Screen.playing; // Esc again: resume
          case FlowKey.choose:
            _choosePause();
          default:
            break; // Left/Right and other keys do nothing here
        }
        return true;
      case Screen.stillThere:
        screen = Screen.playing; // any key, Esc too: keep playing
        return true;
      case Screen.initials:
        switch (key) {
          case FlowKey.up:
            entry!.change(1);
          case FlowKey.down:
            entry!.change(-1);
          case FlowKey.left:
            entry!.move(-1);
          case FlowKey.right:
            entry!.move(1);
          case FlowKey.choose:
            entry!.confirm();
          case FlowKey.back:
            entry!.back(); // the letter before; on the first one, skip saving
          default:
            break;
        }
        if (entry!.done) _finishEntry();
        return true;
      case Screen.results:
        match.noteInput(); // keeps the results up a while longer
        switch (key) {
          case FlowKey.up:
          case FlowKey.down:
            resultsChoice = resultsChoice == ResultsItem.playAgain ? ResultsItem.mainMenu : ResultsItem.playAgain;
          case FlowKey.back:
            _leaveToMenu();
          case FlowKey.choose:
            if (resultsChoice == ResultsItem.playAgain) {
              match.restart();
              _toPlaying();
            } else {
              _leaveToMenu();
            }
          default:
            break; // Left/Right and other keys do nothing here
        }
        return true;
    }
  }

  /// The match is over: a Survival run that makes the board asks for
  /// initials first; anything else goes straight to the results.
  void _showMatchOver() {
    lastRank = null;
    leaderboard.reload(); // the board window may have changed it
    if (match.mode == GameMode.survival && leaderboard.qualifies(match.run.beaten)) {
      _startEntry();
    } else {
      _showResults();
    }
  }

  void _startEntry() {
    entry = InitialsEntry();
    screen = Screen.initials;
  }

  /// The initials are in: save the run (unless Esc skipped it), then the
  /// results (whose 8 s idle starts now).
  void _finishEntry() {
    leaderboard.reload();
    lastRank = entry!.skipped
        ? null
        : leaderboard.add(LeaderboardEntry(initials: entry!.initials, beaten: match.run.beaten, when: clock()));
    entry = null;
    match.noteInput();
    _showResults();
  }

  void _showResults() {
    screen = Screen.results;
    resultsChoice = ResultsItem.playAgain;
  }

  void _chooseMenu() {
    switch (menuChoice) {
      case MenuItem.twoPlayer:
        match.start(GameMode.twoPlayer);
        _toPlaying();
      case MenuItem.survival:
        match.start(GameMode.survival);
        _toPlaying();
      case MenuItem.howToPlay:
        screen = Screen.howToPlay;
      case MenuItem.leaderboard:
        leaderboard.reload();
        screen = Screen.leaderboard;
      case MenuItem.sound:
        toggleSound(); // flips in place
    }
  }

  void _choosePause() {
    switch (pauseChoice) {
      case PauseItem.resume:
        screen = Screen.playing;
      case PauseItem.restart:
        match.restart(); // the same mode from the beginning (Survival: opponent 1 again)
        _toPlaying();
      case PauseItem.mainMenu:
        _leaveToMenu();
    }
  }

  /// End the match the way the idle return does (streaks end, a Survival run
  /// ends without saving a best) and show the main menu.
  void _leaveToMenu() {
    match.leave();
    _toMenu();
  }

  void _toPlaying() {
    screen = Screen.playing;
    idle = 0;
    lastRank = null;
  }

  void _toMenu() {
    screen = Screen.mainMenu;
    idle = 0;
  }

  /// Back to the title, which starts the demo again.
  void _toTitle() {
    screen = Screen.title;
    menuChoice = MenuItem.twoPlayer;
    idle = 0;
    leaderboard.reload(); // for the "King of the Booth" line
    match.startDemo();
  }

  // --- Test Lab (QA and dev builds only) ---

  /// Test Lab: after jumping the match somewhere, show the screen that goes with it.
  void labFollowMatch() {
    switch (match.phase) {
      case MatchPhase.title:
        _toTitle();
      case MatchPhase.matchOver:
        _showMatchOver();
      default:
        _toPlaying();
    }
  }

  /// Test Lab: the initials screen, as after a Survival run that beat [beaten]
  /// (even if that wouldn't make the board).
  void labInitials(int beaten) {
    match.labRunOver(beaten, newBest: match.run.best < beaten);
    lastRank = null;
    _startEntry();
  }

  /// Test Lab: show one of the menu screens (the match, if any, ends first).
  void labShow(Screen menuScreen) {
    if (match.phase != MatchPhase.title) match.leave();
    leaderboard.reload();
    screen = menuScreen;
    idle = 0;
  }

  /// Test Lab: pause a match (starting a 2 PLAYERS one first if none is going),
  /// as Esc does, or as the idle pause does when [stillThere].
  void labPause({bool stillThere = false}) {
    if (match.phase == MatchPhase.title || match.phase == MatchPhase.matchOver || match.demo) {
      match.labStartMatch(GameMode.twoPlayer);
    }
    screen = stillThere ? Screen.stillThere : Screen.paused;
    pauseChoice = PauseItem.resume;
    stillThereLeft = idleQuitTime;
    idle = 0;
  }
}
