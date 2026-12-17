import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/how_to_play.dart';
import 'package:reflex_fighters/game/key_chips.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// Task 8.1: How to Play as three pages of animated cards.

const dt = 1 / 60;

final played = <String>[];
final plugged = <PadSnapshot>[];

FighterGame newGame() {
  played.clear();
  plugged.clear();
  return FighterGame(
    sounds: Sounds(player: (file, _) async => played.add(file), loader: (_) async {}),
    gamepads: Gamepads(reader: () => [...plugged]),
  );
}

void run(FighterGame game, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    game.update(dt);
  }
}

/// From the title to How to Play (the menu's third line).
void openHowToPlay(FighterGame game) {
  game.flow.handleKey(FlowKey.choose);
  run(game, 0.5);
  game.flow.handleKey(FlowKey.down);
  game.flow.handleKey(FlowKey.down);
  game.flow.handleKey(FlowKey.choose);
  expect(game.flow.screen, Screen.howToPlay);
  run(game, 0.5); // (a new screen ignores keys for a moment)
}

KeyDownEvent keyDown(LogicalKeyboardKey key) =>
    KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero);
KeyUpEvent keyUp(LogicalKeyboardKey key) => KeyUpEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero);

void main() {
  test('three pages in order: MOVES (6 cards), ITEMS (7), ARENA (7), with their names', () {
    expect(HowToPlay.pageNames, ['MOVES', 'ITEMS', 'ARENA']);
    expect(ScreenFlow.howToPages, HowToPlay.pages.length);
    String names(int page) => HowToPlay.pages[page].map((c) => c.name).join(', ');
    expect(names(0), 'Punch, Block, Jump, Dash: shove!, Grab / throw away, In the air too');
    expect(names(1), 'Stick, Grenade, Darts, Jetpack, Mines, Gas can, Chainsaw');
    expect(names(2), 'Spring, Fan, Spikes, Sea / lava, Walls, Lifts and ferries, Stations');
    expect(HowToPlay.pages[1][0].lines.single, contains('${Fighter.stickUsesPerPickup} swings'));
    expect(HowToPlay.pages[1][2].lines.single, contains('${Fighter.dartsPerBundle} throws'));
  });

  test('every card fits inside 1280 x 720, between the title and the bottom line, with no overlap', () {
    for (final page in HowToPlay.pages) {
      final rects = HowToPlay.cardRects(page.length);
      for (var i = 0; i < rects.length; i++) {
        final r = rects[i];
        expect(r.left, greaterThan(HowToPlay.arrowInset + 20));
        expect(r.right, lessThan(FighterGame.arenaWidth - HowToPlay.arrowInset - 20));
        expect(r.top, greaterThan(HowToPlay.pageTitleY + 16));
        expect(r.bottom, lessThan(HowToPlay.bottomLineY - 12));
        for (var j = i + 1; j < rects.length; j++) {
          expect(r.overlaps(rects[j]), isFalse);
        }
        final card = page[i];
        final demo = HowToPlay.demoRect(r, withButtons: card.buttons.isNotEmpty, lines: card.lines.length);
        expect(demo.height, greaterThan(90), reason: card.name);
        for (final style in PadStyle.values) {
          KeyChips.style = style;
          for (final pad in [false, true]) {
            final w = KeyChips.width(HowToPlay.buttonLabels(card.buttons, pad: pad), HowToPlay.buttonSize);
            expect(w, lessThan(r.width - 24), reason: '${card.name} chips (pad: $pad, $style)');
          }
        }
        KeyChips.style = PadStyle.playStation;
      }
    }
  });

  test('each demo loops: after one loop its fighters are back where they started, as they started', () {
    for (final page in HowToPlay.pages) {
      for (final card in page) {
        final d = card.demo()..start();
        final starts = [for (final f in d.fighters) (f.position.clone(), f.facingRight)];
        var frames = 0;
        while (d.loops < 1) {
          d.update(dt);
          frames++;
          expect(frames, lessThan(10 * 60), reason: card.name);
        }
        for (var i = 0; i < d.fighters.length; i++) {
          final f = d.fighters[i];
          expect(f.position, starts[i].$1, reason: card.name);
          expect(f.facingRight, starts[i].$2, reason: card.name);
          expect(f.state, FighterState.idle, reason: card.name);
          expect(f.sunk, 0, reason: card.name);
        }
        expect(d.t, lessThan(dt + 1e-9), reason: card.name);
      }
    }
  });

  test('the demos do what their cards say (the real rules): a punch flinches, the mines, saw, spikes and sea knock out', () {
    CardDemo runOnce(CardDemo d, bool Function(CardDemo) happened) {
      d.start();
      var seen = false;
      while (d.loops < 1) {
        d.update(dt);
        seen = seen || happened(d);
      }
      expect(seen, isTrue, reason: d.runtimeType.toString());
      return d;
    }

    runOnce(PunchDemo(), (d) => (d as PunchDemo).e.isFlashing && d.e.state != FighterState.defeated);
    runOnce(BlockDemo(), (d) => (d as BlockDemo).e.state == FighterState.stunned);
    runOnce(JumpDemo(), (d) => (d as JumpDemo).p.standingLedge == JumpDemo.ledge);
    runOnce(DashDemo(), (d) => (d as DashDemo).e.isShoved);
    runOnce(GrabDemo(), (d) => (d as GrabDemo).p.holdsStick);
    runOnce(AirDemo(), (d) => (d as AirDemo).p.isAirAttack);
    runOnce(GrenadeDemo(), (d) => (d as GrenadeDemo).e.koCause == KoCause.bomb);
    runOnce(DartsDemo(), (d) => (d as DartsDemo).darts.any((x) => x.blocked));
    runOnce(JetpackDemo(), (d) => (d as JetpackDemo).p.thrusting);
    runOnce(MinesDemo(), (d) => (d as MinesDemo).e.koCause == KoCause.mine);
    runOnce(GasDemo(), (d) => (d as GasDemo).trail?.isLit ?? false);
    runOnce(SawDemo(), (d) => (d as SawDemo).e.koCause == KoCause.saw);
    runOnce(SpringDemo(), (d) => (d as SpringDemo).p.heightAboveFloor > 300);
    runOnce(SpikesDemo(), (d) => (d as SpikesDemo).p.koCause == KoCause.spikes && d.e.koCause == KoCause.pit);
    runOnce(SeaDemo(), (d) => (d as SeaDemo).p.fellInSea && d.e.fellInSea);
    runOnce(WallsDemo(), (d) {
      final h = d.hazards!;
      return !h.isStanding(WallsDemo.paper) && !h.isStanding(WallsDemo.brick) && h.isStanding(WallsDemo.cement);
    });
    runOnce(LiftsDemo(), (d) => (d as LiftsDemo).p.position.x > 800);
  });

  test('labels come from the shared move data: keys for each player, or the controller buttons', () {
    String show(List<KeyGroup> groups) => groups.map((g) => g.$1.join(' ')).join(' | ');
    expect(show(HowToPlay.buttonLabels([Move.attack], pad: false)), '[F] | [,] [1]');
    expect(HowToPlay.buttonLabels([Move.attack], pad: false).map((g) => g.$2), [FighterGame.blue, FighterGame.orange]);
    expect(show(HowToPlay.buttonLabels([Move.attack], pad: true)), '[Square]');
    // "In the air too": jump + attack, the first key of each.
    expect(show(HowToPlay.buttonLabels([Move.jump, Move.attack], pad: false)), '[W] + [F] | [Up] + [,]');
    expect(show(HowToPlay.buttonLabels([Move.jump, Move.attack], pad: true)), '[Cross] + [Square]');
    expect(show(HowToPlay.movesHint(pad: false)), 'Pause [Esc] | Controls [Tab]');
    expect(show(HowToPlay.movesHint(pad: true)), 'Pause [Options] | Controls [Share]');
    expect(Move.attack.p1, ['F']); // (one key per chip, from the shared data)
    for (final page in HowToPlay.pages) {
      for (final card in page) {
        expect(card.buttons, everyElement(isIn(Move.values)));
      }
    }
  });

  test('the PlayStation face buttons are round symbol chips, as wide as a chip is tall; L1, R1, Options, Share stay text', () {
    for (final b in ['Cross', 'Circle', 'Square', 'Triangle']) {
      expect(KeyChips.isFace(KeyPart(b)), isTrue);
      expect(KeyChips.width([([KeyPart(b)], FighterGame.white)], 16), KeyChips.chipHeight(16));
    }
    for (final b in ['L1', 'R1', 'Options', 'Share', 'Down']) {
      expect(KeyChips.isFace(KeyPart(b)), isFalse);
    }
    expect(KeyChips.isFace(const KeyPart.text('Cross')), isFalse); // (plain words stay words)
    expect(Move.dash.padButtons, ['Circle', 'L1']);
  });

  test('the chips name the buttons the way the pad does: Xbox A B X Y / RB LB Menu View, Nintendo B A Y X / R L + -', () {
    expect([for (final b in ['Cross', 'Circle', 'Square', 'Triangle', 'R1', 'L1', 'Options', 'Share', 'Down', 'stick']) KeyChips.label(b, PadStyle.xbox)],
        ['A', 'B', 'X', 'Y', 'RB', 'LB', 'Menu', 'View', 'Down', 'stick']);
    expect([for (final b in ['Cross', 'Circle', 'Square', 'Triangle', 'R1', 'L1', 'Options', 'Share']) KeyChips.label(b, PadStyle.nintendo)],
        ['B', 'A', 'Y', 'X', 'R', 'L', '+', '-']);
    expect(KeyChips.label('Cross', PadStyle.playStation), 'Cross'); // (drawn as the symbol)
    expect(KeyChips.xboxColours.keys, ['A', 'B', 'X', 'Y']);
  });

  test("the Tab / Share box's controller column fits inside the box (the widest row: Circle + L1)", () {
    // The box is controlsBoxPadWidth (760) wide around the middle; the column starts 465 - 275 = 190 right of the middle.
    for (final style in PadStyle.values) {
      KeyChips.style = style;
      final widest = Move.values.map((m) => KeyChips.width([(KeyChips.chips(m.padButtons), FighterGame.white)], 22)).reduce((a, b) => a > b ? a : b);
      expect(190 + widest, lessThan(760 / 2 - 16), reason: '$style');
    }
    KeyChips.style = PadStyle.playStation;
  });

  group('in the game', () {
    testWithGame<FighterGame>('Left / Right flip the pages and wrap; opening starts on page 1; Esc goes back', newGame, (game) async {
      await game.ready();
      openHowToPlay(game);
      expect(game.flow.howToPage, 0);
      game.flow.handleKey(FlowKey.right);
      expect(game.flow.howToPage, 1);
      game.flow.handleKey(FlowKey.right);
      game.flow.handleKey(FlowKey.right);
      expect(game.flow.howToPage, 0); // round again
      game.flow.handleKey(FlowKey.left);
      expect(game.flow.howToPage, 2);
      game.flow.handleKey(FlowKey.back);
      expect(game.flow.screen, Screen.mainMenu);
      run(game, 0.5);
      game.flow.handleKey(FlowKey.choose); // How to Play again: page 1
      expect(game.flow.screen, Screen.howToPlay);
      expect(game.flow.howToPage, 0);
      game.flow.howToPage = 2;
      game.flow.labShow(Screen.howToPlay); // the Test Lab's "Go to screen"
      expect(game.flow.howToPage, 0);
    });

    testWithGame<FighterGame>('Enter turns to the next page, and on the last one goes back to the menu', newGame, (game) async {
      await game.ready();
      openHowToPlay(game);
      game.flow.handleKey(FlowKey.choose);
      game.flow.handleKey(FlowKey.choose);
      expect(game.flow.howToPage, 2);
      game.flow.handleKey(FlowKey.choose);
      expect(game.flow.screen, Screen.mainMenu);
    });

    testWithGame<FighterGame>('a held Right key (or D-pad right) flips on after 0.4 s, then every 0.12 s', newGame, (game) async {
      await game.ready();
      openHowToPlay(game);
      game.onKeyEvent(keyDown(LogicalKeyboardKey.arrowRight), {LogicalKeyboardKey.arrowRight});
      expect(game.flow.howToPage, 1);
      run(game, 0.3);
      expect(game.flow.howToPage, 1);
      run(game, 0.15);
      expect(game.flow.howToPage, 2);
      run(game, 0.12);
      expect(game.flow.howToPage, 0);
      game.onKeyEvent(keyUp(LogicalKeyboardKey.arrowRight), {});
      run(game, 1);
      expect(game.flow.howToPage, 0);

      // The controller: D-pad right, held.
      final buttons = List<bool>.filled(18, false);
      plugged.add(PadSnapshot(index: 0, buttons: [...buttons]));
      game.update(dt);
      buttons[PadButton.dpadRight] = true;
      plugged[0] = PadSnapshot(index: 0, buttons: [...buttons]);
      game.update(dt);
      expect(game.flow.howToPage, 1);
      run(game, 0.45);
      expect(game.flow.howToPage, 2);
    });

    testWithGame<FighterGame>('the labels switch live when a controller connects or disconnects', newGame, (game) async {
      await game.ready();
      openHowToPlay(game);
      game.update(dt);
      expect(game.howToShowsPad, isFalse);
      plugged.add(const PadSnapshot(index: 0));
      game.update(dt);
      expect(game.howToShowsPad, isTrue);
      plugged.clear();
      game.update(dt);
      expect(game.howToShowsPad, isFalse);
    });

    testWithGame<FighterGame>('every screen\'s controller chips follow the pad that pressed last (Xbox, then the DualShock 4)', newGame, (game) async {
      await game.ready();
      final none = List<bool>.filled(18, false), cross = [...none]..[PadButton.cross] = true;
      plugged
        ..add(PadSnapshot(index: 0, buttons: none, id: 'Wireless Controller (STANDARD GAMEPAD Vendor: 054c)'))
        ..add(PadSnapshot(index: 1, buttons: none, id: 'Xbox Wireless Controller (XInput STANDARD GAMEPAD)'));
      game.update(dt);
      expect(KeyChips.style, PadStyle.playStation);
      plugged[1] = PadSnapshot(index: 1, buttons: cross, id: plugged[1].id); // the Xbox pad presses A
      game.update(dt);
      expect(KeyChips.style, PadStyle.xbox);
      plugged[0] = PadSnapshot(index: 0, buttons: cross, id: plugged[0].id); // then the DualShock presses Cross
      game.update(dt);
      expect(KeyChips.style, PadStyle.playStation);
      plugged.clear();
      game.update(dt);
    });

    testWithGame<FighterGame>('the demos are cosmetic: no sounds, nothing in the world; flipping or leaving leaves nothing behind',
        newGame, (game) async {
      await game.ready();
      openHowToPlay(game);
      game.sounds.unlock();
      final worldBefore = game.world.children.length;
      played.clear();
      for (var page = 0; page < 3; page++) {
        run(game, 4); // (every demo loops at least once)
        expect(game.howTo.running, isTrue);
        expect(game.howTo.demos.length, HowToPlay.pages[page].length);
        expect(played, isEmpty);
        expect(game.effectCount, 0);
        expect(game.world.children.length, worldBefore);
        final old = game.howTo.demos;
        game.flow.handleKey(FlowKey.right);
        played.clear(); // (the page flip's own click)
        game.update(dt);
        expect(identical(game.howTo.demos, old), isFalse); // a new page: new demos, the old ones dropped
      }
      expect((game.match.streak.count, game.match.streak.bestCount), (0, 0)); // (no streak counted)
      game.flow.handleKey(FlowKey.back);
      game.update(dt);
      expect(game.howTo.running, isFalse);
      expect(game.p1.isVisible || game.p2.isVisible, isFalse);
    });

    testWithGame<FighterGame>('How to Play still goes back to the title after the usual idle time', newGame, (game) async {
      await game.ready();
      openHowToPlay(game);
      run(game, ScreenFlow.menuIdleTime + 0.2);
      expect(game.flow.screen, Screen.title);
    });
  });
}
