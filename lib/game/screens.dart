import 'dart:math';

import 'package:flutter/services.dart';

import 'attract.dart';
import 'leaderboard.dart';
import 'match.dart';
import 'menu.dart';
import 'party.dart';
import 'settings.dart';
import 'sound_list.dart';

/// Which screen is showing. A match is going on in [playing], [paused],
/// [controls] (the keys, over the frozen match), [stillThere], [initials]
/// and [results]; on the others the match waits on its title phase.
enum Screen { title, mainMenu, howToPlay, leaderboard, playing, paused, controls, stillThere, initials, results, join, settings }

/// What a key means for moving between screens (see [ScreenFlow.keyFor]).
enum FlowKey { up, down, left, right, choose, back, controls, other }

/// The main menu's choices, top to bottom: what each says, and the help line under the stage for it. (The code
/// names stay as they were: survival is "1 PLAYER", party "PARTY 2-4", leaderboard "HIGH SCORES".)
enum MenuItem {
  survival('1 PLAYER', 'Survival: beat as many fighters as you can.'),
  twoPlayer('2 PLAYERS', 'One against one. First to win 2 rounds.'),
  party('PARTY 2-4', 'Everyone against everyone, last one standing.'),
  howToPlay('HOW TO PLAY', 'Moves, items and arenas.'),
  leaderboard('HIGH SCORES', 'The best Survival runs on this computer.'),
  settings('SETTINGS', 'Sound, music, screen shake and rumble.');

  const MenuItem(this.label, this.help);
  final String label, help;
}

/// The pause box's choices.
enum PauseItem { resume, restart, settings, mainMenu }

/// The SETTINGS screen's lines: its four rows, then RESET SETTINGS and BACK side by side under them.
enum SettingsLine {
  sound,
  music,
  shake,
  rumble,
  reset,
  back;

  /// The setting this row changes (null: RESET SETTINGS or BACK).
  SettingItem? get item => index < SettingItem.values.length ? SettingItem.values[index] : null;
}

/// The results screen's choices (under the winner or run-over text).
enum ResultsItem { playAgain, mainMenu }

/// Moves between the screens: title, main menu, How to Play, leaderboard,
/// the match, pause, the idle "Still there?" pause and the results. Only
/// rules here (which screen, what is highlighted, the idle timers); the game draws it.
class ScreenFlow {
  ScreenFlow(this.match, {GameSettings? settings, this.onSound, Leaderboard? leaderboard, DateTime Function()? clock})
      : settings = settings ?? MemorySettings(),
        leaderboard = leaderboard ?? Leaderboard(MemoryScoreStore()),
        clock = clock ?? DateTime.now;

  // --- Tuning numbers ---
  static const double partyResultsTime = 5; // 4 PLAYERS: the winner shows this long, then the JOIN screen again
  static const double menuIdleTime = 60; // no key this long on a menu screen, the pause box or the controls box: back to the title
  static const double idlePauseTime = 60; // no key this long during a match: "Still there?"
  static const double idleQuitTime = 10; // ...and this much longer: back to the title
  static const double keyGuardTime = 0.4; // a menu or results screen ignores keys this long after it appears...
  static const double backGuardTime = 0.25; // ...but Esc only this long, so a quick second Esc still goes back again
  static const double winnerGuardTime = 1; // the winner of a 2 PLAYERS or 4 PLAYERS match: every key waits this long

  final MatchController match;

  /// The SETTINGS screen's settings: sound effects, music, screen shake, controller rumble.
  final GameSettings settings;

  /// The value of [item] in words ("HIGH", "ON"...).
  String settingLabel(SettingItem item) => item.choices[settings.valueOf(item)];

  /// Plays a menu sound (move, choose, back, pause; a new leaderboard entry).
  final void Function(Sfx sound)? onSound;

  void _sound(Sfx s) => onSound?.call(s);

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
    if (value == Screen.howToPlay) howToPage = 0; // How to Play always opens on its first page (the Test Lab's jump too)
  }

  /// How to Play's pages (Task 8.1): 1 MOVES, 2 ITEMS, 3 ARENA.
  static const int howToPages = 8; // (HowToPlay.pages: two each of MOVES, ITEMS, ARENA and STATIONS, Task 8.9)

  /// With touch only, How to Play shows two bigger cards a page (HowToPlay.phonePages): the page each of those comes
  /// from, in order. (The tests check it against HowToPlay.)
  static const howToPhoneFrom = [0, 0, 1, 2, 2, 3, 3, 4, 4, 5, 6, 6, 7, 7];

  /// The How to Play page showing (0 is the first).
  int howToPage = 0;

  /// How to Play's pages are the phone's ([howToPhoneFrom]): set by the game every frame from the last input. A
  /// change keeps the same cards in view: a phone page goes to the page it comes from, a page to its first phone page.
  bool get howToTouch => _howToTouch;
  bool _howToTouch = false;
  set howToTouch(bool value) {
    if (value == _howToTouch) return;
    _howToTouch = value;
    howToPage = value ? max(0, howToPhoneFrom.indexOf(howToPage)) : howToPhoneFrom[howToPage.clamp(0, howToPhoneFrom.length - 1)];
  }

  /// How many How to Play pages there are now.
  int get howToPageCount => _howToTouch ? howToPhoneFrom.length : howToPages;

  /// True just after a menu or results screen appeared: keys do nothing yet,
  /// so a player still mashing attack can't choose something by accident.
  bool get ignoringKeys => (onMenus || screen == Screen.results) && screenAge < (_winnerShowing ? winnerGuardTime : keyGuardTime);

  /// The same for Esc, with the shorter [backGuardTime].
  bool get ignoringBack => (onMenus || screen == Screen.results) && screenAge < (_winnerShowing ? winnerGuardTime : backGuardTime);

  /// The winner of a 2 PLAYERS or 4 PLAYERS match is showing (the spotlight): keys wait [winnerGuardTime].
  bool get _winnerShowing => screen == Screen.results && match.mode != GameMode.survival;

  /// The highlighted choice on the main menu, the pause box, the results screen and SETTINGS.
  MenuItem menuChoice = MenuItem.survival;
  PauseItem pauseChoice = PauseItem.resume;
  ResultsItem resultsChoice = ResultsItem.playAgain;
  SettingsLine settingsChoice = SettingsLine.sound;

  /// Where SETTINGS was opened from: the main menu or the pause box (then the fight waits, frozen, behind it).
  Screen settingsFrom = Screen.mainMenu;

  /// SETTINGS is showing over a paused match.
  bool get settingsOverMatch => screen == Screen.settings && settingsFrom == Screen.paused;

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
  String menuLabel(MenuItem item) => item.label;

  static const pauseLabels = {PauseItem.resume: 'RESUME', PauseItem.restart: 'START AGAIN', PauseItem.settings: 'SETTINGS', PauseItem.mainMenu: 'QUIT TO MENU'};

  /// What RESET SETTINGS and BACK say, and the help line under the settings for each line.
  static const settingsButtonLabels = {SettingsLine.reset: 'RESET SETTINGS', SettingsLine.back: 'BACK'};
  static String settingsHelp(SettingsLine line, {bool touch = false}) =>
      line.item?.helpFor(touch: touch) ?? (line == SettingsLine.reset ? 'Put everything back to how it was at the start.' : 'Your settings are saved.');
  static const resultsLabels = {ResultsItem.playAgain: 'PLAY AGAIN', ResultsItem.mainMenu: 'MAIN MENU'};

  /// The match stands still (nothing moves, no timer runs).
  bool get frozen => screen == Screen.paused || screen == Screen.controls || screen == Screen.stillThere || settingsOverMatch;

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
      screen == Screen.title ||
      screen == Screen.mainMenu ||
      screen == Screen.howToPlay ||
      screen == Screen.leaderboard ||
      screen == Screen.join ||
      (screen == Screen.settings && settingsFrom != Screen.paused);

  /// 4 PLAYERS' JOIN screen (Task 10.1): who has joined which slot, who is ready.
  final party = PartyJoin();

  /// A 4 PLAYERS match is being played (or its results shown).
  bool get inParty => match.mode == GameMode.party && !onMenus;

  /// JOIN screen: [source] pressed attack (or a controller's jump): it joins the next free slot.
  void joinPress(InputSource source) {
    if (screen != Screen.join || ignoringKeys) return;
    idle = 0;
    if (party.slotOf(source) != null || party.press(source) == null) return;
    _sound(Sfx.uiChoose);
  }

  /// JOIN screen: [source] pressed START (Enter, or a controller's Options / Menu / +): with at least two joined and
  /// [source] one of them, the countdown starts. Returns true if it started (or was running).
  bool joinStart(InputSource source) {
    if (screen != Screen.join || ignoringKeys) return false;
    idle = 0;
    final was = party.countdownLeft != null;
    if (!party.start(source)) return false;
    if (!was) _sound(Sfx.uiChoose);
    return true;
  }

  /// JOIN screen: [source] pressed block: it leaves its slot. With nobody joined, a controller's back goes to the menu.
  void joinLeave(InputSource source, {bool back = false}) {
    if (screen != Screen.join) return;
    idle = 0;
    if (party.leave(source)) {
      _sound(Sfx.uiBack);
    } else if (back && party.empty && !ignoringBack) {
      _toMenu();
      _sound(Sfx.uiBack);
    }
  }

  void _toJoin({bool keepPlayers = false}) {
    if (match.phase != MatchPhase.title) match.leave();
    keepPlayers ? party.clearCountdown() : party.reset();
    screen = Screen.join;
    idle = 0;
  }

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
      case Screen.settings:
        idle += dt;
        if (idle >= menuIdleTime) {
          if (settingsOverMatch) match.leave(); // (opened from the pause box: the match ends first, as from there)
          _toTitle();
        }
      case Screen.join:
        idle += dt;
        if (idle >= menuIdleTime) {
          party.reset();
          _toTitle();
        } else if (party.update(dt)) {
          match.startParty([for (final i in party.joinedSlots) match.all[i]]); // (the joined slots' fighters)
          _toPlaying();
        }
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
        if (match.mode == GameMode.party && screenAge >= partyResultsTime) {
          _toJoin(keepPlayers: true); // 4 PLAYERS: back to JOIN, the same players (not ready)
          return;
        }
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

  /// The page was hidden for [hidden] seconds (another tab, a sleeping laptop: the game didn't run meanwhile). The idle
  /// timers count that time as if it had gone by here, so a long absence goes straight back to the title as it would
  /// have; otherwise a real match being played is paused (the normal pause box), so nobody comes back to a round
  /// already decided. The title's demo just goes on.
  void pageShownAfter(double hidden) {
    if (hidden <= 0) return;
    screenAge += hidden;
    switch (screen) {
      case Screen.title:
        return; // (the demo just carries on)
      case Screen.playing:
        if (!match.cpuVsCpu) idle += hidden;
        if (idle >= idlePauseTime + idleQuitTime) {
          match.leave(); // ("Still there?" and its countdown would have run out)
          _toTitle();
          return;
        }
        screen = Screen.paused;
        pauseChoice = PauseItem.resume;
        if (idle >= menuIdleTime) {
          match.leave(); // (the pause box's own idle time is over too)
          _toTitle();
        }
      case Screen.stillThere:
        stillThereLeft -= hidden;
        if (stillThereLeft <= 0) {
          match.leave();
          _toTitle();
        }
      case Screen.paused:
      case Screen.controls:
        idle += hidden;
        if (idle >= menuIdleTime) {
          match.leave();
          _toTitle();
        }
      case Screen.settings:
        idle += hidden;
        if (idle >= menuIdleTime) {
          if (settingsOverMatch) match.leave();
          _toTitle();
        }
      case Screen.mainMenu:
      case Screen.howToPlay:
      case Screen.leaderboard:
      case Screen.join:
        idle += hidden;
        if (idle >= menuIdleTime) {
          party.reset();
          _toTitle();
        }
      case Screen.initials:
        entry!.update(hidden); // (its own idle: the letters are kept as they are once it runs out)
        if (entry!.done) _finishEntry();
      case Screen.results:
        if (match.mode == GameMode.party) {
          if (screenAge >= partyResultsTime) _toJoin(keepPlayers: true);
        } else {
          match.idleFor(hidden);
          syncToMatch(); // (its 8 s ran out: the title)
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
        if (key != FlowKey.controls && key != FlowKey.other) {
          // Any key opens the menu: the game sends the other keys that count as choose (it leaves out M, Tab, modifier
          // keys alone and the Test Lab's keys, see FighterGame.opensMenuFromTitle).
          match.stopDemo(); // clears the arena, so the players' match starts clean
          _toMenu();
          _sound(Sfx.uiChoose);
        }
        return true;
      case Screen.mainMenu:
        switch (key) {
          case FlowKey.up:
            menuChoice = MenuItem.values[(menuChoice.index - 1) % MenuItem.values.length];
            _sound(Sfx.uiMove);
          case FlowKey.down:
            menuChoice = MenuItem.values[(menuChoice.index + 1) % MenuItem.values.length];
            _sound(Sfx.uiMove);
          case FlowKey.back:
            _toTitle();
            _sound(Sfx.uiBack);
          case FlowKey.choose:
            _chooseMenu();
            _sound(Sfx.uiChoose);
          default:
            break; // other keys do nothing here (the game picks the arenas by itself)
        }
        return true;
      case Screen.settings:
        _settingsKey(key);
        return true;
      case Screen.join:
        // (The joins and leaves come straight from the keys and controllers: see [joinPress], [joinLeave].)
        if (key == FlowKey.back) {
          if (party.empty) {
            _toMenu();
          } else {
            party.reset(); // Esc with players in: everyone leaves (a second Esc goes back to the menu)
          }
          _sound(Sfx.uiBack);
        }
        return true;
      case Screen.howToPlay:
        // Left / Right flip the pages (round and round); Enter turns to the next one, and on the last goes back.
        if (key == FlowKey.left || key == FlowKey.right) {
          howToPage = (howToPage + (key == FlowKey.left ? -1 : 1)) % howToPageCount;
          _sound(Sfx.uiMove);
        } else if (key == FlowKey.choose && howToPage < howToPageCount - 1) {
          howToPage++;
          _sound(Sfx.uiMove);
        } else if (key == FlowKey.back || key == FlowKey.choose) {
          screen = Screen.mainMenu; // (the cursor stays on the item you came from)
          _sound(Sfx.uiBack);
        }
        return true;
      case Screen.leaderboard:
        if (key == FlowKey.back || key == FlowKey.choose) {
          screen = Screen.mainMenu; // (the cursor stays on the item you came from)
          _sound(Sfx.uiBack);
        }
        return true;
      case Screen.playing:
        if (key == FlowKey.controls) {
          screen = Screen.controls; // the keys, over the frozen match
          _sound(Sfx.uiPause);
          return true;
        }
        if (key != FlowKey.back) return false; // every other key is for the fighters
        screen = Screen.paused;
        pauseChoice = PauseItem.resume;
        _sound(Sfx.uiPause);
        return true;
      case Screen.controls:
        if (key == FlowKey.controls || key == FlowKey.back || key == FlowKey.choose) {
          screen = Screen.playing; // Tab again, Esc or Enter: back to the fight
          _sound(Sfx.uiPause);
        }
        return true;
      case Screen.paused:
        switch (key) {
          case FlowKey.up:
            pauseChoice = PauseItem.values[(pauseChoice.index - 1) % PauseItem.values.length];
            _sound(Sfx.uiMove);
          case FlowKey.down:
            pauseChoice = PauseItem.values[(pauseChoice.index + 1) % PauseItem.values.length];
            _sound(Sfx.uiMove);
          case FlowKey.back:
            screen = Screen.playing; // Esc again: resume
            _sound(Sfx.uiPause);
          case FlowKey.choose:
            _sound(pauseChoice == PauseItem.resume ? Sfx.uiPause : Sfx.uiChoose);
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
            _sound(Sfx.uiMove);
          case FlowKey.down:
            entry!.change(-1);
            _sound(Sfx.uiMove);
          case FlowKey.left:
            entry!.move(-1);
            _sound(Sfx.uiMove);
          case FlowKey.right:
            entry!.move(1);
            _sound(Sfx.uiMove);
          case FlowKey.choose:
            entry!.confirm();
            _sound(Sfx.uiChoose);
          case FlowKey.back:
            entry!.back(); // the letter before; on the first one, skip saving
            _sound(Sfx.uiBack);
          default:
            break;
        }
        if (entry!.done) _finishEntry();
        return true;
      case Screen.results:
        match.noteInput(); // keeps the results up a while longer
        if (match.mode == GameMode.party) {
          // 4 PLAYERS: no PLAY AGAIN or MAIN MENU: Enter goes straight back to JOIN (the same players), Esc to the menu.
          if (key == FlowKey.choose) {
            _sound(Sfx.uiChoose);
            _toJoin(keepPlayers: true);
          } else if (key == FlowKey.back) {
            _sound(Sfx.uiBack);
            party.reset();
            _leaveToMenu();
          }
          return true;
        }
        switch (key) {
          case FlowKey.up:
          case FlowKey.down:
          case FlowKey.left:
          case FlowKey.right:
            resultsChoice = resultsChoice == ResultsItem.playAgain ? ResultsItem.mainMenu : ResultsItem.playAgain;
            _sound(Sfx.uiMove);
          case FlowKey.back:
            _leaveToMenu();
            _sound(Sfx.uiBack);
          case FlowKey.choose:
            _sound(Sfx.uiChoose);
            if (resultsChoice == ResultsItem.playAgain) {
              match.restart();
              _toPlaying();
            } else {
              _leaveToMenu();
            }
          default:
            break; // other keys do nothing here
        }
        return true;
    }
  }

  /// SETTINGS: Up / Down move through the rows and the two buttons; Left / Right change a row's value (stopping at
  /// the ends) or, in the bottom row, move between RESET SETTINGS and BACK; Enter steps a row on (round and round),
  /// or does what the button says; Esc goes back.
  void _settingsKey(FlowKey key) {
    final line = settingsChoice, item = line.item;
    switch (key) {
      case FlowKey.up:
        settingsChoice = line == SettingsLine.back ? SettingsLine.rumble : SettingsLine.values[(line.index - 1) % SettingsLine.values.length];
        _sound(Sfx.uiMove);
      case FlowKey.down:
        settingsChoice = line == SettingsLine.reset ? SettingsLine.sound : SettingsLine.values[(line.index + 1) % SettingsLine.values.length];
        if (line == SettingsLine.rumble) settingsChoice = SettingsLine.reset;
        _sound(Sfx.uiMove);
      case FlowKey.left || FlowKey.right when item != null:
        stepSetting(item, key == FlowKey.left ? -1 : 1);
      case FlowKey.left || FlowKey.right:
        settingsChoice = line == SettingsLine.reset ? SettingsLine.back : SettingsLine.reset;
        _sound(Sfx.uiMove);
      case FlowKey.choose when item != null:
        stepSetting(item, 1, wrap: true);
      case FlowKey.choose when line == SettingsLine.reset:
        settings.reset();
        _sound(Sfx.uiChoose);
      case FlowKey.choose:
      case FlowKey.back:
        leaveSettings();
      default:
        break;
    }
  }

  /// Change [item] by [step]: stopping at the ends, or round and round when [wrap]. A change plays the move click
  /// after it (so a new SOUND level is heard at once).
  void stepSetting(SettingItem item, int step, {bool wrap = false}) {
    final n = item.choices.length, now = settings.valueOf(item);
    final next = wrap ? (now + step) % n : (now + step).clamp(0, n - 1);
    if (next == now) return;
    settings.setValue(item, next);
    _sound(Sfx.uiMove);
  }

  // --- The mouse and touch (see menu_pointer.dart): the same rules and sounds as the keys ---

  /// A mouse or finger highlights [choice] (a MenuItem, PauseItem, ResultsItem or SettingsLine on the screen
  /// showing): the move click once if it changed. Returns true if it changed.
  bool pointAt(Object choice) {
    idle = 0;
    final changed = switch (choice) {
      MenuItem c when screen == Screen.mainMenu && c != menuChoice => (menuChoice = c) == c,
      PauseItem c when screen == Screen.paused && c != pauseChoice => (pauseChoice = c) == c,
      ResultsItem c when screen == Screen.results && c != resultsChoice => (resultsChoice = c) == c,
      SettingsLine c when screen == Screen.settings && c != settingsChoice => (settingsChoice = c) == c,
      _ => false,
    };
    if (changed) _sound(Sfx.uiMove);
    return changed;
  }

  /// A click or tap chose [choice]: highlighted, then chosen as Enter would (the same guard after a screen appears).
  void pointChoose(Object choice) {
    if (ignoringKeys) return;
    pointAt(choice);
    handleKey(FlowKey.choose);
  }

  /// SETTINGS: a click or tap on row [item]'s arrow ([step] -1 or 1), or on the row itself (the next value, round).
  void pointSetting(SettingItem item, int step, {bool wrap = false}) {
    if (ignoringKeys) return;
    pointAt(SettingsLine.values[item.index]);
    stepSetting(item, step, wrap: wrap);
  }

  /// Initials: a click or tap on letter [i] ([step] 0), or on its up (1) or down (-1) arrow.
  void pointInitial(int i, int step) {
    final e = entry;
    if (e == null || screen != Screen.initials) return;
    idle = 0;
    e.select(i);
    if (step != 0) {
      e.change(step);
      _sound(Sfx.uiMove);
    }
  }

  /// Initials: the OK button: saved as they are.
  void pointInitialsOk() {
    final e = entry;
    if (e == null || screen != Screen.initials) return;
    e.finish();
    if (e.done) {
      _sound(Sfx.uiChoose);
      _finishEntry();
    }
  }

  /// Party: the START strip (it works like Enter, for whoever has joined).
  bool pointPartyStart() {
    for (final slot in party.slots) {
      final src = slot.source;
      if (src != null && joinStart(src)) return true;
    }
    return false;
  }

  /// SETTINGS from the main menu or the pause box ([from]); its first row highlighted.
  void openSettings({Screen from = Screen.mainMenu}) {
    settingsFrom = from;
    settingsChoice = SettingsLine.sound;
    screen = Screen.settings;
    idle = 0;
  }

  /// BACK or Esc on SETTINGS: back where it came from (the pause box with SETTINGS highlighted, or the main menu).
  void leaveSettings() {
    _sound(Sfx.uiBack);
    if (settingsFrom == Screen.paused) {
      screen = Screen.paused;
      pauseChoice = PauseItem.settings;
    } else {
      screen = Screen.mainMenu;
    }
    idle = 0;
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
    if (lastRank != null) _sound(Sfx.record); // a new leaderboard entry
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
      case MenuItem.party:
        _toJoin(); // (the match starts from the JOIN screen)
      case MenuItem.survival:
        match.start(GameMode.survival);
        _toPlaying();
      case MenuItem.howToPlay:
        screen = Screen.howToPlay;
      case MenuItem.leaderboard:
        leaderboard.reload();
        screen = Screen.leaderboard;
      case MenuItem.settings:
        openSettings();
    }
  }

  void _choosePause() {
    switch (pauseChoice) {
      case PauseItem.resume:
        screen = Screen.playing;
      case PauseItem.restart:
        match.restart(); // the same mode from the beginning (Survival: opponent 1 again)
        _toPlaying();
      case PauseItem.settings:
        openSettings(from: Screen.paused); // (the fight stays frozen behind it)
      case PauseItem.mainMenu:
        _leaveToMenu();
    }
  }

  /// End the match the way the idle return does (streaks end, a Survival run
  /// ends without saving a best) and show the main menu.
  void _leaveToMenu() {
    match.leave();
    party.reset();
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
    menuChoice = MenuItem.survival;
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

  /// Test Lab "4 PLAYERS test" (Task 10.1): a 4 PLAYERS match with all four fighters; keys A play Prism, nobody plays
  /// the other three (they stand there), so one person can try the mode and the new fighters.
  void labPartyTest() {
    if (match.phase != MatchPhase.title || match.demo) match.leave();
    party.reset();
    party.slots[0].source = const InputSource.keysA();
    match.startParty(match.all);
    _toPlaying();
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
    if (menuScreen == Screen.howToPlay) howToPage = 0; // (also when it was showing already)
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
