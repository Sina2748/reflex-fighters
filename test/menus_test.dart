import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show SystemMouseCursors;
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/camera_fx.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/leaderboard.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/menu_art.dart';
import 'package:reflex_fighters/game/menu_pointer.dart';
import 'package:reflex_fighters/game/rumble.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/settings.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'support/menu_pick.dart';

// The new menus (Part A): the folded-paper screens, the SETTINGS screen, and the mouse and touch on every menu.

const dt = 1 / 60;
final heard = <String>[];

FighterGame newGame({ScoreStore? store}) {
  heard.clear();
  return FighterGame(sounds: Sounds(player: (f, _) async => heard.add(f), loader: (_) async {}), store: store);
}

void run(FighterGame g, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    g.update(dt);
  }
}

/// The game drawn once (as a frame would), so the menus lay out what they need.
void draw(FighterGame g) {
  final r = PictureRecorder();
  g.render(Canvas(r));
  r.endRecording().dispose();
}

/// Where the 1280 x 720 view's [view] point lands in a window [w] x [h] (the fixed resolution, black bars around it).
Offset toWindow(Offset view, double w, double h) {
  final s = min(w / 1280, h / 720);
  return Offset((w - 1280 * s) / 2 + view.dx * s, (h - 720 * s) / 2 + view.dy * s);
}

/// A click (mouse down and up) or a tap (touch down and up) at [view] in the game.
void click(FighterGame g, Offset view, {bool touch = false, double? w, double? h, int pointer = 1}) {
  final at = toWindow(view, w ?? g.canvasSize.x, h ?? g.canvasSize.y), kind = touch ? PointerDeviceKind.touch : PointerDeviceKind.mouse;
  g.pointerEvent(PointerDownEvent(pointer: pointer, position: at, kind: kind));
  g.pointerEvent(PointerUpEvent(pointer: pointer, position: at, kind: kind));
}

void toMenu(FighterGame g) {
  g.flow.handleKey(FlowKey.choose);
  run(g, ScreenFlow.keyGuardTime + dt);
  expect(g.flow.screen, Screen.mainMenu);
}

void main() {
  group('MenuPointer (no game)', () {
    late List<String> log;
    late List<MenuHit> hits;
    setUp(() {
      log = [];
      hits = [
        MenuHit('a', const Rect.fromLTWH(0, 0, 100, 80), choose: () => log.add('choose a'), highlight: () => log.add('highlight a')),
        MenuHit('b', const Rect.fromLTWH(0, 100, 100, 80), choose: () => log.add('choose b'), highlight: () => log.add('highlight b')),
      ];
    });

    test('a moving mouse highlights the button under it, once per change; a mouse lying still never does', () {
      final p = MenuPointer();
      p.handle(PointerPhase.move, pointer: 0, kind: InputKind.mouse, at: const Offset(10, 10), hits: hits);
      p.handle(PointerPhase.move, pointer: 0, kind: InputKind.mouse, at: const Offset(20, 20), hits: hits);
      p.handle(PointerPhase.move, pointer: 0, kind: InputKind.mouse, at: const Offset(20, 120), hits: hits);
      expect(log, ['highlight a', 'highlight b']);
      log.clear();
      for (var i = 0; i < 5; i++) {
        p.handle(PointerPhase.move, pointer: 0, kind: InputKind.mouse, at: const Offset(20, 120), hits: hits); // (still: not moved)
      }
      expect(log, isEmpty);
      p.handle(PointerPhase.move, pointer: 0, kind: InputKind.touch, at: const Offset(20, 20), hits: hits); // (a finger hovering? no)
      expect(log, isEmpty);
    });

    test('press, then let go inside the same button: chosen; slide off first: cancelled; a cancel forgets the press', () {
      final p = MenuPointer();
      p.handle(PointerPhase.down, pointer: 1, kind: InputKind.touch, at: const Offset(50, 40), hits: hits);
      expect(log, ['highlight a']);
      expect(p.isPressed('a'), isTrue);
      p.handle(PointerPhase.up, pointer: 1, kind: InputKind.touch, at: const Offset(60, 50), hits: hits);
      expect(log, ['highlight a', 'choose a']); // (a tap: highlighted and chosen in one go)
      log.clear();
      p.handle(PointerPhase.down, pointer: 2, kind: InputKind.touch, at: const Offset(50, 40), hits: hits);
      p.handle(PointerPhase.move, pointer: 2, kind: InputKind.touch, at: const Offset(50, 130), hits: hits); // slid onto b
      p.handle(PointerPhase.up, pointer: 2, kind: InputKind.touch, at: const Offset(50, 130), hits: hits);
      expect(log, ['highlight a']); // nothing chosen
      log.clear();
      p.handle(PointerPhase.down, pointer: 3, kind: InputKind.mouse, at: const Offset(50, 40), hits: hits);
      p.handle(PointerPhase.cancel, pointer: 3, kind: InputKind.mouse, at: const Offset(50, 40), hits: hits);
      p.handle(PointerPhase.up, pointer: 3, kind: InputKind.mouse, at: const Offset(50, 40), hits: hits);
      expect(log, ['highlight a']);
    });

    test('one pointer at a time: a second finger is ignored until the first lifts', () {
      final p = MenuPointer();
      p.handle(PointerPhase.down, pointer: 1, kind: InputKind.touch, at: const Offset(50, 40), hits: hits);
      p.handle(PointerPhase.down, pointer: 2, kind: InputKind.touch, at: const Offset(50, 140), hits: hits);
      p.handle(PointerPhase.up, pointer: 2, kind: InputKind.touch, at: const Offset(50, 140), hits: hits);
      expect(log, ['highlight a']);
      p.handle(PointerPhase.up, pointer: 1, kind: InputKind.touch, at: const Offset(50, 40), hits: hits);
      expect(log, ['highlight a', 'choose a']);
    });
  });

  group('the screens\' buttons', () {
    /// Every menu screen, reached the way the Test Lab does, with its buttons.
    Map<String, List<MenuHit>> everyScreen(FighterGame g) {
      final out = <String, List<MenuHit>>{};
      void at(String name, void Function() go) {
        go();
        run(g, 0.5);
        draw(g);
        out[name] = g.menuHits;
      }

      at('title', () => g.flow.labShow(Screen.title));
      at('main menu', () => g.flow.labShow(Screen.mainMenu));
      at('settings', () => g.flow.openSettings());
      at('high scores', () => g.flow.labShow(Screen.leaderboard));
      at('how to play', () => g.flow.labShow(Screen.howToPlay));
      at('party', () => g.flow.labShow(Screen.join));
      at('pause', g.flow.labPause);
      at('settings over pause', () => g.flow.openSettings(from: Screen.paused));
      at('still there', () => g.flow.labPause(stillThere: true));
      at('results', () {
        g.match.labWinnerScreen(1);
        g.flow.labFollowMatch();
      });
      at('initials', () => g.flow.labInitials(5));
      return out;
    }

    testWithGame<FighterGame>('every screen: each button inside 1280 x 720, at least 80 high, and none hidden under another', newGame, (g) async {
      await g.ready();
      final screens = everyScreen(g);
      expect(screens.keys, hasLength(11));
      for (final MapEntry(key: name, value: hits) in screens.entries) {
        expect(hits, isNotEmpty, reason: name);
        for (final h in hits) {
          expect(const Rect.fromLTWH(0, 0, 1280, 720).intersect(h.rect), h.rect, reason: '$name ${h.id}: inside the view');
          expect(h.rect.height, greaterThanOrEqualTo(MenuLayout.minTouch), reason: '$name ${h.id}: at least 80 high');
          // (Its middle chooses it: no other area lies on top of it there.)
          expect(MenuPointer.hitAt(hits, h.rect.center)!.id, h.id, reason: '$name ${h.id}: not hidden');
        }
      }
    });

    testWithGame<FighterGame>('the main menu\'s strips have the drawing\'s own rectangles (grown to 80 high), one each', newGame, (g) async {
      await g.ready();
      toMenu(g);
      final hits = g.menuHits;
      expect([for (final h in hits) h.id], MenuItem.values);
      for (final item in MenuItem.values) {
        final strip = MenuLayout.menuStrip(item.index), touch = hits[item.index].rect;
        expect(touch.contains(strip.topLeft) && touch.contains(strip.bottomRight - const Offset(1, 1)), isTrue);
        expect(touch.height, MenuLayout.minTouch);
      }
    });
  });

  group('the mouse and touch in the game', () {
    for (final (w, h) in [(1280.0, 720.0), (1920.0, 1200.0), (844.0, 390.0)]) {
      testWithGame<FighterGame>('a click on 2 PLAYERS starts it, in a ${w.round()} x ${h.round()} window (black bars where they fall)', newGame, (g) async {
        g.onGameResize(Vector2(w, h));
        await g.ready();
        g.update(dt);
        click(g, const Offset(640, 360), w: w, h: h); // the title: a click anywhere opens the menu
        expect(g.flow.screen, Screen.mainMenu);
        expect(g.lastInput, InputKind.mouse);
        run(g, ScreenFlow.keyGuardTime + dt);
        click(g, MenuLayout.menuStrip(MenuItem.twoPlayer.index).center, w: w, h: h);
        expect((g.flow.screen, g.match.mode), (Screen.playing, GameMode.twoPlayer));
        expect(g.p1.input.attackPressed, isFalse); // (the click that started it is no attack)
      });
    }

    testWithGame<FighterGame>('a tap during the 0.4 s guard after a screen appears does nothing, as a key wouldn\'t', newGame, (g) async {
      await g.ready();
      g.update(dt);
      click(g, const Offset(640, 360), touch: true);
      expect(g.flow.screen, Screen.mainMenu);
      expect(g.lastInput, InputKind.touch);
      click(g, MenuLayout.menuStrip(MenuItem.survival.index).center, touch: true);
      expect(g.flow.screen, Screen.mainMenu); // too soon: swallowed
      run(g, ScreenFlow.keyGuardTime + dt);
      click(g, MenuLayout.menuStrip(MenuItem.survival.index).center, touch: true); // (1 PLAYER: the one a phone can play)
      expect((g.flow.screen, g.match.mode), (Screen.playing, GameMode.survival));
    });

    testWithGame<FighterGame>('in a fight the mouse does nothing at all (no buttons, no pause, no attack); the arrow hides', newGame, (g) async {
      await g.ready();
      toMenu(g);
      pickMenu(g.flow, MenuItem.twoPlayer);
      run(g, MatchController.countdownTime + 0.1);
      expect(g.menuHits, isEmpty);
      for (final at in [const Offset(640, 360), MenuLayout.back.center, MenuLayout.pauseStrip(0).center]) {
        click(g, at);
      }
      expect(g.flow.screen, Screen.playing);
      expect((g.p1.input.attackPressed, g.p1.state.name), (false, 'idle'));
      g.update(dt);
      expect(g.mouseCursor, SystemMouseCursors.none);
    });

    testWithGame<FighterGame>('the whole menu with only the mouse: SETTINGS, its arrows, BACK, HIGH SCORES and its BACK, then 1 PLAYER', newGame, (g) async {
      await g.ready();
      g.update(dt);
      click(g, const Offset(100, 100));
      run(g, 0.5);
      click(g, MenuLayout.menuStrip(MenuItem.settings.index).center);
      expect(g.flow.screen, Screen.settings);
      run(g, 0.5);
      final music = g.flow.settings.valueOf(SettingItem.music);
      click(g, Offset(MenuLayout.settingsRightArrowX, MenuLayout.settingsRow(1).center.dy));
      expect(g.flow.settings.valueOf(SettingItem.music), music + 1);
      click(g, MenuLayout.settingsBack.center);
      expect(g.flow.screen, Screen.mainMenu);
      run(g, 0.5);
      click(g, MenuLayout.menuStrip(MenuItem.leaderboard.index).center);
      expect(g.flow.screen, Screen.leaderboard);
      run(g, 0.5);
      click(g, MenuLayout.back.center);
      expect(g.flow.screen, Screen.mainMenu);
      run(g, 0.5);
      click(g, MenuLayout.menuStrip(MenuItem.survival.index).center);
      expect((g.flow.screen, g.match.mode), (Screen.playing, GameMode.survival));
    });
  });

  group('SETTINGS', () {
    ScreenFlow flow() {
      final f = ScreenFlow(MatchController(_fighter(300), _fighter(980), random: Random(1), cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(2))));
      f.openSettings();
      f.screenAge = 1;
      return f;
    }

    test('each row: Left / Right change it and stop at the ends; Enter steps it on and wraps round', () {
      final f = flow();
      for (final item in SettingItem.values) {
        f.settingsChoice = SettingsLine.values[item.index];
        final n = item.choices.length;
        for (var i = 0; i < n + 2; i++) {
          f.handleKey(FlowKey.left);
        }
        expect(f.settings.valueOf(item), 0, reason: '${item.label}: stops at the bottom');
        for (var i = 0; i < n + 2; i++) {
          f.handleKey(FlowKey.right);
        }
        expect(f.settings.valueOf(item), n - 1, reason: '${item.label}: stops at the top');
        f.handleKey(FlowKey.choose);
        expect(f.settings.valueOf(item), 0, reason: '${item.label}: Enter wraps round');
      }
    });

    test('RESET SETTINGS gives the first visit\'s values; Up / Down and Left / Right in the bottom row', () {
      final f = flow();
      for (final item in SettingItem.values) {
        f.settings.setValue(item, 0);
      }
      f.handleKey(FlowKey.up); // (from the first row round to BACK)
      expect(f.settingsChoice, SettingsLine.back);
      f.handleKey(FlowKey.left);
      expect(f.settingsChoice, SettingsLine.reset);
      f.handleKey(FlowKey.choose);
      expect([for (final item in SettingItem.values) f.settings.valueOf(item)], [3, 1, 2, 1]); // HIGH, LOW, FULL, ON
      expect(f.screen, Screen.settings);
      f.handleKey(FlowKey.right);
      f.handleKey(FlowKey.choose); // BACK
      expect(f.screen, Screen.mainMenu);
    });

    testWithGame<FighterGame>('in the game: each row changes the real setting, saved and read back by a new game; RESET puts the defaults back',
        () => newGame(store: _store), (g) async {
      await g.ready();
      g.flow.openSettings();
      g.flow.screenAge = 1;
      g.flow.handleKey(FlowKey.left); // SOUND EFFECTS: MEDIUM
      g.flow.handleKey(FlowKey.down);
      g.flow.handleKey(FlowKey.right); // MUSIC: MEDIUM
      g.flow.handleKey(FlowKey.down);
      g.flow.handleKey(FlowKey.left); // SCREEN SHAKE: LOW
      g.flow.handleKey(FlowKey.down);
      g.flow.handleKey(FlowKey.left); // CONTROLLER RUMBLE: OFF
      expect((g.sounds.level, g.sounds.music.level.name, g.fx.level, g.rumble.enabled), (SoundLevel.medium, 'medium', ShakeLevel.low, false));
      expect(_store.read(Rumble.settingKey), 'off');
      final again = newGame(store: _store);
      await again.onLoad(); // (a second game on the same browser store)
      expect([for (final item in SettingItem.values) again.flow.settings.valueOf(item)], [2, 2, 1, 0]);
      again.flow.settings.reset();
      expect((again.sounds.level, again.sounds.music.level.name, again.fx.level, again.rumble.enabled), (SoundLevel.high, 'low', ShakeLevel.full, true));
    });

    testWithGame<FighterGame>('rumble no longer depends on SCREEN SHAKE', newGame, (g) async {
      await g.ready();
      for (final shake in ShakeLevel.values) {
        g.shakeLevel = shake;
        expect(g.rumble.enabled, isTrue, reason: '$shake');
      }
      g.rumbleOn = false;
      g.shakeLevel = ShakeLevel.full;
      expect(g.rumble.enabled, isFalse);
    });

    testWithGame<FighterGame>('from the pause box: the fight stays frozen and unchanged behind it; BACK returns to the pause box with SETTINGS highlighted', newGame, (g) async {
      await g.ready();
      toMenu(g);
      pickMenu(g.flow, MenuItem.twoPlayer);
      run(g, MatchController.countdownTime + 0.5);
      g.flow.handleKey(FlowKey.back); // pause
      run(g, 0.5);
      g.flow.handleKey(FlowKey.up);
      g.flow.handleKey(FlowKey.up); // (QUIT TO MENU, then SETTINGS)
      expect(g.flow.pauseChoice, PauseItem.settings);
      final before = (g.match.roundTimeLeft, g.p1.position.x, g.p2.position.x, g.match.phase);
      g.flow.handleKey(FlowKey.choose);
      expect((g.flow.screen, g.flow.settingsOverMatch, g.flow.frozen, g.fightOnScreen), (Screen.settings, true, true, true));
      run(g, 5);
      expect((g.match.roundTimeLeft, g.p1.position.x, g.p2.position.x, g.match.phase), before);
      g.flow.handleKey(FlowKey.back);
      expect((g.flow.screen, g.flow.pauseChoice), (Screen.paused, PauseItem.settings));
      expect((g.match.roundTimeLeft, g.p1.position.x, g.p2.position.x, g.match.phase), before);
    });

    testWithGame<FighterGame>('60 s with no key on SETTINGS goes to the title (leaving the match first, if opened from the pause box)', newGame, (g) async {
      await g.ready();
      toMenu(g);
      pickMenu(g.flow, MenuItem.settings);
      run(g, ScreenFlow.menuIdleTime + dt);
      expect(g.flow.screen, Screen.title);
      run(g, 0.5);
      g.flow.handleKey(FlowKey.choose);
      run(g, 0.5);
      pickMenu(g.flow, MenuItem.twoPlayer);
      run(g, MatchController.countdownTime + 0.5);
      g.flow.handleKey(FlowKey.back);
      g.flow.openSettings(from: Screen.paused);
      run(g, ScreenFlow.menuIdleTime + dt);
      expect(g.flow.screen, Screen.title);
      expect(g.match.demo, isTrue); // (the players' match was left)
    });
  });

  testWithGame<FighterGame>('no new Paints, shaders or text layouts per frame on the menus (once each screen has been drawn)', newGame, (g) async {
    await g.ready();
    void each(void Function(void Function() go) visit) {
      visit(() => g.flow.labShow(Screen.title));
      visit(() => g.flow.labShow(Screen.mainMenu));
      for (final item in MenuItem.values) {
        visit(() => g.flow.menuChoice = item);
      }
      visit(() => g.flow.openSettings());
      visit(() => g.flow.labShow(Screen.leaderboard));
      visit(() => g.flow.labShow(Screen.join));
      visit(g.flow.labPause);
    }

    each((go) {
      go();
      for (var i = 0; i < 40; i++) {
        g.update(dt);
        draw(g);
      }
    });
    final made = menuArtMade;
    each((go) {
      go();
      for (var i = 0; i < 40; i++) {
        g.update(dt);
        draw(g);
      }
    });
    expect(menuArtMade, made);
  });
}

final _store = MemoryScoreStore();

Fighter _fighter(double x) => Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(x, 600), arena: ArenaLayout.standard);
