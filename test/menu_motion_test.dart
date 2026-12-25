import 'dart:typed_data';
import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/camera_fx.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu_art.dart';
import 'package:reflex_fighters/game/menu_screens.dart';
import 'package:reflex_fighters/game/party.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'support/menu_pick.dart';

// The menus' paper movements (Part B): drawing only. They never make the player wait, never move a click area, and
// stop (with nothing left over) when the menu is left; calm mode holds everything still.

const dt = 1 / 60;
final heard = <String>[];

FighterGame newGame() {
  heard.clear();
  return FighterGame(sounds: Sounds(player: (f, _) async => heard.add(f), loader: (_) async {}));
}

void run(FighterGame g, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    g.update(dt);
  }
}

void draw(FighterGame g) {
  final r = PictureRecorder();
  g.render(Canvas(r));
  r.endRecording().dispose();
}

/// The view drawn into pixels (for comparing two frames).
Future<Uint8List> pixels(FighterGame g) async {
  final r = PictureRecorder();
  final c = Canvas(r);
  c.scale(g.canvasSize.x / 1280); // (the test window: draw the 1280 x 720 view at its own size)
  g.render(c);
  final img = await r.endRecording().toImage(g.canvasSize.x.round(), g.canvasSize.y.round());
  return (await img.toByteData(format: ImageByteFormat.rawRgba))!.buffer.asUint8List();
}

void main() {
  testWithGame<FighterGame>('a key in the middle of any movement does exactly what it does without it (calm and not, side by side)', newGame, (g) async {
    await g.ready();
    final calm = FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));
    await calm.onLoad();
    calm.shakeLevel = ShakeLevel.off;
    final keys = [FlowKey.choose, FlowKey.down, FlowKey.up, FlowKey.choose, FlowKey.back, FlowKey.down, FlowKey.down, FlowKey.down, FlowKey.down, FlowKey.down, FlowKey.choose, FlowKey.right, FlowKey.back];
    for (final key in keys) {
      for (final game in [g, calm]) {
        run(game, ScreenFlow.keyGuardTime + 0.02); // (just past the guard: the sweep, the strips and the logo still moving)
        game.flow.handleKey(key);
      }
      expect((g.flow.screen, g.flow.menuChoice, g.flow.settingsChoice), (calm.flow.screen, calm.flow.menuChoice, calm.flow.settingsChoice), reason: '$key');
    }
  });

  testWithGame<FighterGame>('click areas never move while things move (the sweep, unfolding strips, the chosen strip sliding)', newGame, (g) async {
    await g.ready();
    g.flow.handleKey(FlowKey.choose);
    for (final go in [() {}, () => g.flow.openSettings(), g.flow.labPause]) {
      go();
      g.update(dt);
      draw(g);
      final early = [for (final h in g.menuHits) (h.id, h.rect)];
      g.flow.handleKey(FlowKey.down); // (a new strip chosen: it slides)
      for (var i = 0; i < 10; i++) {
        g.update(dt);
        draw(g);
        expect([for (final h in g.menuHits) (h.id, h.rect)], early);
      }
      run(g, 1);
      expect([for (final h in g.menuHits) (h.id, h.rect)], early);
    }
  });

  testWithGame<FighterGame>('holding Down through the menu, and Enter then Esc many times quickly, leaves the right screen with nothing half open', newGame, (g) async {
    await g.ready();
    g.flow.handleKey(FlowKey.choose);
    run(g, 0.5);
    for (var i = 0; i < 40; i++) {
      g.flow.handleKey(FlowKey.down);
      g.update(dt);
    }
    expect(g.flow.menuChoice, MenuItem.values[40 % MenuItem.values.length]);
    pickMenu(g.flow, MenuItem.settings, choose: false);
    for (var i = 0; i < 30; i++) {
      g.flow.handleKey(FlowKey.choose);
      g.update(dt);
      g.flow.handleKey(FlowKey.back);
      g.update(dt);
    }
    run(g, 1);
    expect(g.flow.screen, anyOf(Screen.mainMenu, Screen.settings, Screen.title));
    expect(g.menuMotion.sweepAt, isNull); // (the sweep long over)
    draw(g); // (draws without trouble)
  });

  for (final (name, go) in [
    ('SETTINGS', (FighterGame g) => g.flow.openSettings()),
    ('HIGH SCORES', (FighterGame g) => g.flow.labShow(Screen.leaderboard)),
    ('the main menu (HIGH SCORES chosen: no fighters)', (FighterGame g) => g.flow
      ..labShow(Screen.mainMenu)
      ..menuChoice = MenuItem.leaderboard),
  ]) {
    testWithGame<FighterGame>('calm mode (SCREEN SHAKE OFF): two pictures of $name one second apart are the same', newGame, (g) async {
      await g.ready();
      g.shakeLevel = ShakeLevel.off;
      go(g);
      run(g, 0.5);
      final a = await pixels(g);
      run(g, 1);
      final b = await pixels(g);
      expect(a, b);
    });
  }

  testWithGame<FighterGame>('calm mode: no sweep, strips fully open at once, the stage fighters stand in guard', newGame, (g) async {
    await g.ready();
    g.reducedMotion = true; // (the browser asks for less motion)
    g.flow.handleKey(FlowKey.choose);
    g.update(dt);
    expect(g.menuMotion.sweepAt, isNull);
    run(g, 3);
    expect(g.stageFighters.every((f) => f.state == FighterState.idle && !f.isAirborne), isTrue);
  });

  testWithGame<FighterGame>('the stage scenes never touch the real match, the streaks, the scores or the sounds', newGame, (g) async {
    await g.ready();
    g.flow.handleKey(FlowKey.choose);
    run(g, 0.5);
    heard.clear();
    final board = [...g.leaderboard.entries], streak = g.match.streak.bestText, run0 = g.match.run.best;
    var acted = false;
    for (final item in MenuItem.values) {
      g.flow.menuChoice = item;
      for (var t = 0.0; t < 4; t += dt) {
        g.update(dt);
        draw(g);
        if (g.stageFighters.any((f) => f.state != FighterState.idle)) acted = true;
      }
    }
    expect(acted, isTrue); // (the scenes did play)
    expect(heard, isEmpty); // no sounds
    expect((g.match.phase, g.match.p1.state, g.match.p2.state), (MatchPhase.title, FighterState.idle, FighterState.idle));
    expect(g.leaderboard.entries, board);
    expect((g.match.streak.bestText, g.match.run.best), (streak, run0));
  });

  testWithGame<FighterGame>('leaving the main menu stops the stage fighters and clears their particles', newGame, (g) async {
    await g.ready();
    g.flow.handleKey(FlowKey.choose);
    g.flow.menuChoice = MenuItem.party;
    run(g, 3);
    g.flow.labShow(Screen.leaderboard);
    run(g, dt * 2);
    expect(g.stageFighters.every((f) => f.state == FighterState.idle), isTrue);
    expect(g.stageParticles.now, 0);
  });

  testWithGame<FighterGame>('Party: a player joining unfolds their fighter with a few paper scraps; leaving folds it back', newGame, (g) async {
    await g.ready();
    g.flow.labShow(Screen.join);
    run(g, 0.5);
    g.flow.joinPress(const InputSource.keysA());
    g.update(dt);
    expect(g.menuMotion.scraps.flying, greaterThan(0));
    run(g, MenuTiming.joinUnfold + 0.05);
    expect(g.menuMotion.joined[0], 1);
    g.flow.joinLeave(const InputSource.keysA());
    run(g, MenuTiming.joinUnfold + 0.05);
    expect(g.menuMotion.joined[0], 0);
    run(g, PaperScraps.life);
    expect(g.menuMotion.scraps.flying, 0);
  });

  testWithGame<FighterGame>('PARTY 2-4: 20 joins and leaves, drawn every frame, make nothing new after the first', newGame, (g) async {
    await g.ready();
    g.flow.labShow(Screen.join);
    run(g, 0.5);
    // Each join at a slightly different frame length (as on a real screen), so the unfold passes through new in-between
    // shades every time.
    void joinAndLeave(double frame) {
      g.flow.joinPress(const InputSource.keysA());
      for (var t = 0.0; t < MenuTiming.joinUnfold + 0.1; t += frame) {
        g.update(frame);
        draw(g);
      }
      g.flow.joinLeave(const InputSource.keysA());
      for (var t = 0.0; t < MenuTiming.joinUnfold + 0.1; t += frame) {
        g.update(frame);
        draw(g);
      }
    }

    joinAndLeave(dt); // (the first lays out what it needs)
    final made = menuArtMade;
    for (var i = 1; i <= 20; i++) {
      joinAndLeave(dt + i * 0.0007);
    }
    expect(menuArtMade, made);
  });

  testWithGame<FighterGame>('after 200 visits to the menu the component and particle counts are where they started', newGame, (g) async {
    await g.ready();
    g.flow.handleKey(FlowKey.choose);
    run(g, 0.5);
    g.flow.handleKey(FlowKey.back);
    run(g, 0.5);
    final components = g.componentCount, made = menuArtMade;
    for (var i = 0; i < 200; i++) {
      g.flow.handleKey(FlowKey.choose); // the menu...
      g.flow.menuChoice = MenuItem.values[i % MenuItem.values.length];
      run(g, 0.45);
      draw(g);
      g.flow.handleKey(FlowKey.back); // ...and back
      run(g, 0.45);
    }
    expect(g.componentCount, components);
    expect((g.stageParticles.now, g.menuMotion.scraps.flying), (0, 0));
    expect(menuArtMade, made);
  });
}
