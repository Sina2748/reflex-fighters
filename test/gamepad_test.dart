import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// Task 8.0: game controllers, with made-up controllers (no browser in the tests).

const dt = 1 / 60;

/// A made-up controller: press and let go of its buttons, push its stick.
class FakePad {
  FakePad(this.index, {this.id = ''});
  final int index;
  final String id;
  final buttons = List<bool>.filled(18, false);
  final axes = [0.0, 0.0, 0.0, 0.0];

  void press(int b) => buttons[b] = true;
  void release(int b) => buttons[b] = false;
  void stick(double x, double y) {
    axes[0] = x;
    axes[1] = y;
  }

  PadSnapshot get snapshot => PadSnapshot(index: index, buttons: [...buttons], axes: [...axes], id: id);
}

/// The controllers plugged in now.
final plugged = <FakePad>[];

FighterGame newGame() {
  plugged.clear();
  return FighterGame(
    sounds: Sounds(player: (_, _) async {}, loader: (_) async {}),
    gamepads: Gamepads(reader: () => [for (final p in plugged) p.snapshot]),
  );
}

void run(FighterGame game, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    game.update(dt);
  }
}

/// Plug in [count] controllers (resting), and let the game see them.
List<FakePad> plugIn(FighterGame game, int count) {
  final pads = [for (var i = 0; i < count; i++) FakePad(plugged.length + i)];
  plugged.addAll(pads);
  game.update(dt);
  return pads;
}

/// From the title into a match in [mode], past its countdown (the keyboard's flow keys).
void fight(FighterGame game, {GameMode mode = GameMode.twoPlayer}) {
  game.flow.handleKey(FlowKey.choose); // the title -> the main menu
  run(game, 0.5);
  if (mode == GameMode.survival) {
    game.flow.handleKey(FlowKey.down);
    game.flow.handleKey(FlowKey.down); // (past 4 PLAYERS)
  }
  game.flow.handleKey(FlowKey.choose);
  run(game, MatchController.countdownTime + 0.1);
  expect(game.match.phase, MatchPhase.fighting);
  expect(game.match.mode, mode);
}

KeyDownEvent keyDown(LogicalKeyboardKey key) =>
    KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero);
KeyUpEvent keyUp(LogicalKeyboardKey key) =>
    KeyUpEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero);

void main() {
  group('the rules (no game)', () {
    test('Square goes down once: just pressed on that frame only; held while held', () {
      final pad = FakePad(0);
      final pads = Gamepads(reader: () => [pad.snapshot]);
      pads.update(dt); // first seen: it only wakes up
      pad.press(PadButton.square);
      pads.update(dt);
      expect(Gamepads.pressedOf(pads.frames), contains(PadAction.attack));
      expect(Gamepads.heldOf(pads.frames).attack, isTrue);
      pads.update(dt);
      expect(Gamepads.pressedOf(pads.frames), isNot(contains(PadAction.attack)));
      expect(Gamepads.heldOf(pads.frames).attack, isTrue);
      pad.release(PadButton.square);
      pads.update(dt);
      expect(Gamepads.heldOf(pads.frames).attack, isFalse);
    });

    test('the first press only wakes a controller up: nothing happens on the frame it shows up', () {
      final pad = FakePad(0)..press(PadButton.cross);
      final pads = Gamepads(reader: () => [pad.snapshot]);
      pads.update(dt);
      expect(pads.frames.single.pressed, isEmpty);
      expect(pads.anyPress, isFalse);
      expect(pads.flowKeys(inFight: false), isEmpty);
    });

    test('the stick has a dead zone, and pushing it up jumps once until it comes back', () {
      final pad = FakePad(0);
      final pads = Gamepads(reader: () => [pad.snapshot]);
      pads.update(dt);
      pad.stick(-0.3, 0);
      pads.update(dt);
      expect(Gamepads.heldOf(pads.frames), Gamepads.heldOf(const []));
      pad.stick(-0.7, 0);
      pads.update(dt);
      expect(Gamepads.heldOf(pads.frames).left, isTrue);

      pad.stick(0, -0.7);
      pads.update(dt);
      expect(Gamepads.pressedOf(pads.frames), contains(PadAction.jump));
      pad.stick(0, -0.9); // still up
      pads.update(dt);
      pad.stick(0, -0.6);
      pads.update(dt);
      expect(Gamepads.pressedOf(pads.frames), isNot(contains(PadAction.jump)));
      pad.stick(0, -0.4); // back under 0.5...
      pads.update(dt);
      pad.stick(0, -0.8); // ...and up again: a new jump
      pads.update(dt);
      expect(Gamepads.pressedOf(pads.frames), contains(PadAction.jump));
    });

    test('the first controller listed (lowest index) is player 1 in 2 PLAYERS; a lone one is player $oneControllerPlays', () {
      final a = FakePad(3), b = FakePad(1);
      var list = [a, b];
      final pads = Gamepads(reader: () => [for (final p in list) p.snapshot]);
      pads.update(dt);
      expect(pads.padsFor(1, GameMode.twoPlayer).single.index, 1);
      expect(pads.padsFor(2, GameMode.twoPlayer).single.index, 3);
      expect(pads.padsFor(1, GameMode.survival).length, 2);
      expect(pads.padsFor(2, GameMode.survival), isEmpty);
      list = [a];
      pads.update(dt);
      expect(pads.padsFor(oneControllerPlays, GameMode.twoPlayer).single.index, 3);
      expect(pads.padsFor(3 - oneControllerPlays, GameMode.twoPlayer), isEmpty);
    });

    test('the labels follow the pad type: Xbox / XInput is Xbox, a Nintendo pad Nintendo, a DualShock 4 or unknown PlayStation', () {
      expect(PadStyle.fromId('Xbox 360 Controller (XInput STANDARD GAMEPAD)'), PadStyle.xbox);
      expect(PadStyle.fromId('xbox wireless controller'), PadStyle.xbox);
      expect(PadStyle.fromId('045e-02fd-XINPUT pad'), PadStyle.xbox);
      expect(PadStyle.fromId('Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 09cc)'), PadStyle.playStation);
      expect(PadStyle.fromId('Pro Controller (STANDARD GAMEPAD Vendor: 057e Product: 2009)'), PadStyle.nintendo);
      expect(PadStyle.fromId('Nintendo Switch Joy-Con'), PadStyle.nintendo);
      expect(PadStyle.fromId('Some Gamepad'), PadStyle.playStation);
      expect(PadStyle.fromId(''), PadStyle.playStation);
    });

    test('with two different pads, the labels are those of the pad that pressed a button most recently', () {
      final ps = FakePad(0, id: 'Wireless Controller'), xbox = FakePad(1, id: 'Xbox Wireless Controller');
      final list = [ps, xbox];
      final pads = Gamepads(reader: () => [for (final p in list) p.snapshot]);
      pads.update(dt);
      expect(pads.style, PadStyle.playStation); // nobody pressed yet: the first one
      xbox.press(PadButton.cross);
      pads.update(dt);
      expect(pads.style, PadStyle.xbox);
      xbox.release(PadButton.cross);
      pads.update(dt);
      expect(pads.style, PadStyle.xbox); // (it stays until the other one presses)
      ps.press(PadButton.square);
      pads.update(dt);
      expect(pads.style, PadStyle.playStation);
      ps.release(PadButton.square);
      xbox.stick(0.9, 0); // the stick counts as a press too
      pads.update(dt);
      expect(pads.style, PadStyle.xbox);
      list.remove(xbox); // unplugged: back to the one still there
      pads.update(dt);
      expect(pads.style, PadStyle.playStation);
    });

    test('"Controller 1 connected" shows for a few seconds after one connects, "2 controllers connected" for two', () {
      final list = <FakePad>[];
      final pads = Gamepads(reader: () => [for (final p in list) p.snapshot]);
      pads.update(dt);
      expect(pads.hint, '');
      list.add(FakePad(0));
      pads.update(dt);
      expect(pads.hint, 'Controller 1 connected');
      for (var t = 0.0; t < 10; t += dt) {
        pads.update(dt, hintShowing: false); // (on the title: it waits for the main menu)
      }
      expect(pads.hint, 'Controller 1 connected');
      for (var t = 0.0; t < Gamepads.hintTime; t += dt) {
        pads.update(dt);
      }
      expect(pads.hint, '');
      list.add(FakePad(1));
      pads.update(dt);
      expect(pads.hint, '2 controllers connected');
    });
  });

  group('in the game', () {
    testWithGame<FighterGame>('Square attacks once per press; held, the attack button stays held; let go, it lets go', newGame,
        (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      pad.press(PadButton.square);
      game.update(dt);
      expect(game.p1.attackPhase, isNotNull); // the press: a punch
      expect(game.p1Input.attack, isTrue);
      game.p1Input.attackPressed = false;
      run(game, 1); // still held: no new press
      expect(game.p1Input.attackPressed, isFalse);
      expect(game.p1Input.attack, isTrue);
      pad.release(PadButton.square);
      game.update(dt);
      expect(game.p1Input.attack, isFalse);
    });

    testWithGame<FighterGame>('the stick: 0.3 does nothing, 0.7 walks; up past 0.5 jumps once', newGame, (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      pad.stick(-0.3, 0);
      game.update(dt);
      expect(game.p1Input.left, isFalse);
      pad.stick(-0.7, 0);
      game.update(dt);
      expect(game.p1Input.left, isTrue);
      pad.stick(0, -0.8);
      game.update(dt);
      expect(game.p1.isAirborne, isTrue); // jumped
      expect(game.p1Input.up, isTrue);
    });

    testWithGame<FighterGame>('2 PLAYERS with two controllers: the first moves Prism, the second Ember', newGame, (game) async {
      await game.ready();
      final pads = plugIn(game, 2);
      fight(game);
      pads[0].stick(1, 0);
      pads[1].press(PadButton.dpadLeft);
      game.update(dt);
      expect((game.p1Input.right, game.p1Input.left), (true, false));
      expect((game.p2Input.left, game.p2Input.right), (true, false));
    });

    testWithGame<FighterGame>('2 PLAYERS with one controller: it moves Prism, and the arrows still move Ember', newGame,
        (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      pad.press(PadButton.dpadRight);
      game.onKeyEvent(keyDown(LogicalKeyboardKey.arrowLeft), {LogicalKeyboardKey.arrowLeft});
      game.update(dt);
      expect(game.p1Input.right, isTrue);
      expect(game.p2Input.left, isTrue);
      expect(game.p2Input.right, isFalse);
    });

    testWithGame<FighterGame>('Survival: every controller drives player 1 (player 2 is the CPU)', newGame, (game) async {
      await game.ready();
      final pads = plugIn(game, 2);
      fight(game, mode: GameMode.survival);
      pads[1].press(PadButton.triangle);
      game.update(dt);
      expect(game.p1Input.block, isTrue);
      pads[1].release(PadButton.triangle);
      pads[0].press(PadButton.r1);
      game.update(dt);
      expect(game.p1Input.block, isTrue);
      pads[0].release(PadButton.r1);
      game.update(dt);
      expect(game.p1Input.block, isFalse);
    });

    testWithGame<FighterGame>('the keyboard and the controller together: holding D, the stick let go does not stop the fighter',
        newGame, (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      game.onKeyEvent(keyDown(LogicalKeyboardKey.keyD), {LogicalKeyboardKey.keyD});
      game.update(dt);
      expect(game.p1Input.right, isTrue);
      pad.stick(-1, 0);
      game.update(dt);
      expect(game.p1Input.left, isTrue);
      pad.stick(0, 0);
      game.update(dt);
      expect((game.p1Input.left, game.p1Input.right), (false, true)); // D is still held

      // The other way round: holding the stick, a key let go doesn't let go of it.
      pad.stick(-1, 0);
      game.update(dt);
      game.onKeyEvent(keyUp(LogicalKeyboardKey.keyD), {});
      expect((game.p1Input.left, game.p1Input.right), (true, false));
    });

    testWithGame<FighterGame>('a controller unplugged mid-match lets go of everything; plugged back in, it works again', newGame,
        (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      pad.press(PadButton.triangle);
      game.update(dt);
      expect(game.p1Input.block, isTrue);
      plugged.clear();
      game.update(dt);
      expect(game.p1Input.block, isFalse);
      plugged.add(pad); // still holding Triangle
      game.update(dt);
      expect(game.p1Input.block, isTrue);
    });

    testWithGame<FighterGame>('the menus: D-pad down moves once, held it repeats after 0.4 s; Cross chooses; Circle goes back',
        newGame, (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      pad.press(PadButton.cross); // the very first press after loading only lets the sound in (the demo's music)...
      game.update(dt);
      expect(game.flow.screen, Screen.title);
      expect(game.sounds.unlocked, isTrue);
      pad.release(PadButton.cross);
      game.update(dt);
      pad.press(PadButton.cross); // ...then on the title Cross starts, like Enter
      game.update(dt);
      expect(game.flow.screen, Screen.mainMenu);
      pad.release(PadButton.cross);
      run(game, 0.5); // (the menu ignores keys for a moment)
      expect(game.flow.menuChoice, MenuItem.twoPlayer);
      pad.press(PadButton.dpadDown);
      game.update(dt);
      expect(game.flow.menuChoice, MenuItem.party);
      run(game, 0.3);
      expect(game.flow.menuChoice, MenuItem.party); // not yet
      run(game, 0.15); // 0.4 s held: one repeat
      expect(game.flow.menuChoice, MenuItem.survival);
      run(game, 0.12);
      expect(game.flow.menuChoice, MenuItem.howToPlay); // then every 0.12 s
      pad.release(PadButton.dpadDown);
      run(game, 0.5);
      expect(game.flow.menuChoice, MenuItem.howToPlay);

      pad.press(PadButton.cross);
      game.update(dt);
      expect(game.flow.screen, Screen.howToPlay);
      pad.release(PadButton.cross);
      run(game, 0.5);
      pad.press(PadButton.circle);
      game.update(dt);
      expect(game.flow.screen, Screen.mainMenu);
    });

    testWithGame<FighterGame>('in a match a held direction never repeats, and Circle dashes instead of going back', newGame,
        (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      pad.press(PadButton.circle);
      game.update(dt);
      expect(game.flow.screen, Screen.playing);
      expect(game.pads.flowKeys(inFight: true), [FlowKey.other]);
      pad.press(PadButton.dpadDown);
      run(game, 1);
      expect(game.pads.frames.single.repeated, isEmpty);
    });

    testWithGame<FighterGame>('Options pauses a match and Circle resumes it; the resume press is not an attack', newGame,
        (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      pad.press(PadButton.options);
      game.update(dt);
      expect(game.flow.screen, Screen.paused);
      pad.release(PadButton.options);
      run(game, 0.2);
      // Resume with Circle while pressing Square on the same frame: no punch, no dash.
      pad
        ..press(PadButton.circle)
        ..press(PadButton.square);
      game.update(dt);
      expect(game.flow.screen, Screen.playing);
      expect(game.p1.attackPhase, isNull);
      expect((game.p1Input.attackPressed, game.p1Input.dashPressed), (false, false));
      expect(game.p1Input.attack, isTrue); // (held, though: it counts as held from now on)

      // The Share button shows the controls box; Share again goes back to the fight.
      pad
        ..release(PadButton.circle)
        ..release(PadButton.square)
        ..press(PadButton.share);
      game.update(dt);
      expect(game.flow.screen, Screen.controls);
      pad.release(PadButton.share);
      game.update(dt);
      pad.press(PadButton.share);
      game.update(dt);
      expect(game.flow.screen, Screen.playing);
    });

    testWithGame<FighterGame>('a controller press resets the idle timer in a match and on the menus', newGame, (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      game.flow.handleKey(FlowKey.choose); // the main menu
      run(game, 5);
      expect(game.flow.idle, greaterThan(4));
      pad.press(6); // a button with no job here (L2) still counts
      game.update(dt);
      expect(game.flow.idle, lessThan(0.1));
      pad.release(6);

      game.flow.handleKey(FlowKey.choose); // 2 PLAYERS
      run(game, 5);
      expect(game.flow.idle, greaterThan(4));
      pad.press(PadButton.square);
      game.update(dt);
      expect(game.flow.idle, lessThan(0.1));
      pad.release(PadButton.square);
      pad.stick(1, 0); // a stick pushed counts as a press too...
      game.update(dt);
      expect(game.flow.idle, lessThan(0.1));
      run(game, 2); // ...but just holding it doesn't keep resetting the timer
      // (Over 1 s, not 1.9: a knockout in those 2 s plays in slow motion (Task 9.1), and the idle timer runs on game time.)
      expect(game.flow.idle, greaterThan(1));
    });

    testWithGame<FighterGame>('a controller press keeps the pause box and the Tab box from timing out (60 s), like a key', newGame, (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      for (final (open, keep) in [(PadButton.options, PadButton.dpadDown), (PadButton.share, 6)]) {
        pad.press(open);
        game.update(dt);
        pad.release(open);
        final box = open == PadButton.options ? Screen.paused : Screen.controls;
        expect(game.flow.screen, box);
        run(game, ScreenFlow.menuIdleTime - 1);
        pad.press(keep); // a press that keeps the box open: the 60 s start again
        game.update(dt);
        pad.release(keep);
        run(game, ScreenFlow.menuIdleTime - 1);
        expect(game.flow.screen, box);
        run(game, 1.2);
        expect(game.flow.screen, Screen.title);
        run(game, 0.5); // (the title ignores keys for a moment)
        game.flow.handleKey(FlowKey.choose); // back into a match for the next box
        run(game, 0.5);
        game.flow.handleKey(FlowKey.choose);
        run(game, MatchController.countdownTime + 0.1);
      }
    });

    testWithGame<FighterGame>('with the Test Lab panel or the arena builder open, a controller does nothing', newGame,
        (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      fight(game);
      pad.press(PadButton.triangle);
      game.update(dt);
      expect(game.p1Input.block, isTrue);
      game.lab.open = true;
      game.update(dt);
      expect(game.p1Input.block, isFalse); // as if no controller were there
      pad.press(PadButton.options);
      game.update(dt);
      expect(game.flow.screen, Screen.playing);
      expect(game.pads.frames, isEmpty);
      game.lab.open = false;
      pad.release(PadButton.options);
      pad.release(PadButton.triangle);
      game.update(dt);

      game.openBuilder();
      pad.press(PadButton.options);
      pad.press(PadButton.cross);
      run(game, 0.2);
      expect(game.pads.frames, isEmpty);
      expect(game.builderOpen, isTrue);
    });

    testWithGame<FighterGame>('on the title with the demo, only Cross starts (other buttons do nothing)', newGame, (game) async {
      await game.ready();
      final pad = plugIn(game, 1).single;
      run(game, 1);
      expect(game.flow.demoRunning, isTrue);
      pad.press(PadButton.triangle);
      game.update(dt);
      pad.press(PadButton.circle);
      game.update(dt);
      expect(game.flow.screen, Screen.title);
      pad.press(PadButton.cross);
      game.update(dt);
      expect(game.flow.screen, Screen.mainMenu);
    });
  });
}
