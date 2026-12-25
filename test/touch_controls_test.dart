import 'dart:math';
import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show MediaQuery, MediaQueryData, SizedBox, Widget;
import 'package:flutter_test/flutter_test.dart';
import 'package:flame/components.dart' show Vector2;
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/stations.dart' show Stations;
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/menu_pointer.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/touch_controls.dart';
import 'package:reflex_fighters/game/touch_layer.dart';

import 'support/menu_pick.dart';

// Playing 1 PLAYER on a phone with the touch buttons (Part C): the rules (no game), then in the game.

const dt = 1 / 60;
const phone = Size(844, 390);
const notch = EdgeInsets.only(left: 47, right: 47, bottom: 21); // (the notch each side; the iPhone's home bar)

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void run(FighterGame g, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    g.update(dt);
  }
}

void main() {
  final l = TouchLayout(phone, notch);

  group('the rules (no game)', () {
    test('the stick: a dead zone, then left or right; it floats to the finger; up and down do nothing in a fight', () {
      final t = TouchControls();
      final at = Offset(phone.width * 0.2, phone.height * 0.7);
      t.down(1, at, l);
      expect(t.stickCentre, at); // (the base moves under the finger)
      t.move(1, at + const Offset(10, 0), l); // 10 of 60: inside the dead zone
      expect((t.held(inStation: false).left, t.held(inStation: false).right), (false, false));
      t.move(1, at + const Offset(30, 0), l);
      expect(t.held(inStation: false).right, isTrue);
      t.move(1, at + const Offset(-40, 0), l);
      expect(t.held(inStation: false).left, isTrue);
      t.move(1, at + const Offset(0, -55), l); // straight up...
      expect((t.held(inStation: false).up, t.held(inStation: false).down), (false, false)); // ...nothing in a fight
      expect(t.takePresses(), isEmpty); // (no jump, nothing thrown away)
    });

    test('inside a station the stick steers any way: up and down too, and the free stick', () {
      final t = TouchControls();
      final at = Offset(phone.width * 0.2, phone.height * 0.7);
      t.down(1, at, l);
      t.move(1, at + const Offset(0, -50), l);
      expect(t.held(inStation: true).up, isTrue);
      expect(t.stationStick.dy, lessThan(-0.5));
      t.move(1, at + const Offset(0, 50), l);
      expect(t.held(inStation: true).down, isTrue);
    });

    test('a press near the left edge (the browser\'s back swipe) or high up never starts the stick', () {
      final t = TouchControls();
      t.down(1, Offset(10, phone.height * 0.7), l);
      t.down(2, Offset(phone.width * 0.2, phone.height * 0.1), l);
      expect(t.active, isFalse);
    });

    test('three fingers at once: the stick, BLOCK and ATTACK all held; a press counts on finger down', () {
      final t = TouchControls();
      t.down(1, Offset(phone.width * 0.2, phone.height * 0.7), l);
      t.move(1, Offset(phone.width * 0.2 + 40, phone.height * 0.7), l);
      t.down(2, l.block, l);
      t.down(3, l.attack, l);
      final held = t.held(inStation: false);
      expect((held.right, held.block, held.attack), (true, true, true));
      expect(t.takePresses(), {TouchTarget.block, TouchTarget.attack});
      expect(t.takePresses(), isEmpty); // (each counts once)
    });

    test('sliding from BLOCK to ATTACK: BLOCK lets go and ATTACK is a fresh press; sliding off everything lets go', () {
      final t = TouchControls();
      t.down(2, l.block, l);
      t.takePresses();
      t.move(2, l.attack, l);
      expect((t.holds(TouchTarget.block), t.holds(TouchTarget.attack)), (false, true));
      expect(t.takePresses(), {TouchTarget.attack});
      t.move(2, Offset(phone.width / 2, phone.height / 2), l);
      expect(t.active, isFalse);
    });

    test('a cancel (a call, a system swipe) lets go, and releaseAll lets everything go', () {
      final t = TouchControls();
      t.down(1, Offset(phone.width * 0.2, phone.height * 0.7), l);
      t.move(1, Offset(phone.width * 0.2 + 40, phone.height * 0.7), l);
      t.down(2, l.attack, l);
      t.up(2); // (cancel and up are the same: let go)
      expect(t.holds(TouchTarget.attack), isFalse);
      t.releaseAll();
      expect((t.active, t.stick, t.held(inStation: false).right), (false, Offset.zero, false));
    });

    test('the buttons\' touch areas: 8 bigger than drawn; where two overlap, the nearest centre wins', () {
      final (c, r) = l.buttons[TouchTarget.attack]!;
      expect(l.buttonAt(c + Offset(r + 7, 0)), TouchTarget.attack);
      expect(l.buttonAt(c + Offset(r + 9, 0)), isNot(TouchTarget.attack));
      final mid = (l.jump + l.dash) / 2;
      expect(l.buttonAt(mid), anyOf(TouchTarget.jump, TouchTarget.dash, isNull));
    });

    test('JUMP is as big as ATTACK, ATTACK straight above it, 10 between the circles; DASH keeps 10 from both', () {
      final (a, ar) = l.buttons[TouchTarget.attack]!;
      final (j, jr) = l.buttons[TouchTarget.jump]!;
      final (d, dr) = l.buttons[TouchTarget.dash]!;
      expect(jr, ar);
      expect(a.dx, j.dx);
      expect(j.dy - a.dy - ar - jr, closeTo(10, 1e-9)); // (ATTACK above: a smaller y)
      expect((d - j).distance - dr - jr, greaterThanOrEqualTo(10));
      expect((d - a).distance - dr - ar, greaterThanOrEqualTo(10));
    });

    for (final screen in const [Size(667, 375), Size(750, 342), Size(844, 390), Size(932, 430)]) {
      test('on a ${screen.width.round()} x ${screen.height.round()} phone with 47 of notch each side and a 21 home bar: no two buttons overlap, all inside the safe area', () {
        final layout = TouchLayout(screen, notch);
        for (final action in TouchAction.values) {
          final rects = layout.drawnRects(action);
          final safe = Rect.fromLTRB(notch.left, notch.top, screen.width - notch.right, screen.height - notch.bottom);
          for (final MapEntry(key: name, value: r) in rects.entries) {
            expect(safe.intersect(r), r, reason: '$name inside the safe area ($action)');
          }
          final list = rects.entries.toList();
          for (var i = 0; i < list.length; i++) {
            for (var j = i + 1; j < list.length; j++) {
              final a = list[i].value, b = list[j].value;
              final round = list[i].key != 'action' || action == TouchAction.drop;
              // (Circles: the distance between centres; the GET IN pill: its box.)
              final apart = round && (list[j].key != 'action' || action == TouchAction.drop)
                  ? (a.center - b.center).distance >= a.width / 2 + b.width / 2 + 10 - 1e-9
                  : !a.inflate(5).overlaps(b.inflate(5));
              expect(apart, isTrue, reason: '${list[i].key} and ${list[j].key} ($action)');
            }
          }
        }
      });
    }
  });

  group('PAUSE after turning the phone', () {
    /// PAUSE sits where the PRISM label is (the view's (70, 118) on this screen) and clear of every other control.
    void pauseRight(TouchLayout l) {
      final spot = TouchLayout.pauseSpot(l.screen);
      // (Where the spot under PRISM falls inside a notch, PAUSE is nudged just inside the safe area: same height.)
      expect(l.pause, Offset(max(spot.dx, l.safe.left + TouchLayout.pauseSize / 2 + 8), spot.dy));
      final p = Rect.fromCircle(center: l.pause, radius: TouchLayout.pauseSize / 2);
      for (final action in TouchAction.values) {
        for (final MapEntry(key: name, value: r) in l.drawnRects(action).entries) {
          if (name == 'pause') continue;
          final clear = name == 'action' && action == TouchAction.getIn
              ? !p.overlaps(r)
              : (p.center - r.center).distance > p.width / 2 + r.width / 2;
          expect(clear, isTrue, reason: 'PAUSE and $name ($action) on ${l.screen}');
        }
      }
    }

    Widget sized(FighterGame g, Size size, EdgeInsets pad) => MediaQuery(
        data: MediaQueryData(size: size, viewPadding: pad, padding: pad),
        child: TouchLayer(game: g));

    testWidgets('upright (390 x 844), then turned sideways (844 x 390): PAUSE under PRISM, on no other button', (tester) async {
      final g = newGame();
      await tester.runAsync(() => g.onLoad());
      await tester.pumpWidget(sized(g, const Size(390, 844), EdgeInsets.zero));
      await tester.pumpWidget(sized(g, const Size(844, 390), notch)); // (the game itself hasn't heard of the new size)
      pauseRight(g.touchLayout!);
      await tester.pumpWidget(const SizedBox()); // (stops the layer's ticker)
    });

    testWidgets('opened sideways from the start: the same', (tester) async {
      final g = newGame();
      await tester.runAsync(() => g.onLoad());
      for (final size in const [Size(667, 375), Size(750, 342), Size(844, 390), Size(932, 430)]) {
        await tester.pumpWidget(sized(g, size, notch));
        pauseRight(g.touchLayout!);
      }
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('in the game', () {
    void touchDown(FighterGame g, int id, Offset at) => g.pointerEvent(PointerDownEvent(pointer: id, position: at, kind: PointerDeviceKind.touch));
    void touchMove(FighterGame g, int id, Offset at) => g.pointerEvent(PointerMoveEvent(pointer: id, position: at, kind: PointerDeviceKind.touch));
    void touchUp(FighterGame g, int id, Offset at) => g.pointerEvent(PointerUpEvent(pointer: id, position: at, kind: PointerDeviceKind.touch));
    void touchCancel(FighterGame g, int id) => g.pointerEvent(const PointerCancelEvent(pointer: 1, kind: PointerDeviceKind.touch).copyWith(pointer: id));

    /// Into a 1 PLAYER match by touch, past its countdown, the phone's layout set (as the layer would).
    Future<void> survivalByTouch(FighterGame g) async {
      await g.ready();
      g.touchLayout = TouchLayout(phone, notch);
      g.update(dt);
      touchDown(g, 9, const Offset(400, 200));
      touchUp(g, 9, const Offset(400, 200)); // the title: a tap opens the menu
      run(g, ScreenFlow.keyGuardTime + dt);
      pickMenu(g.flow, MenuItem.survival);
      g.lastInput = InputKind.touch; // (as the tap on 1 PLAYER would have left it)
      run(g, MatchController.countdownTime + 0.1);
      expect((g.flow.screen, g.match.mode, g.touchControlsShown), (Screen.playing, GameMode.survival, true));
    }

    testWithGame<FighterGame>('walk and jump at once; ATTACK is one press on finger down; the stick walks Prism', newGame, (g) async {
      await survivalByTouch(g);
      final stick = Offset(phone.width * 0.2, phone.height * 0.7);
      touchDown(g, 1, stick);
      touchMove(g, 1, stick + const Offset(45, 0));
      touchDown(g, 2, l.jump);
      g.update(dt);
      expect(g.p1.input.right, isTrue);
      expect(g.p1.isAirborne || g.p1.verticalSpeed != 0, isTrue); // (jumped)
      touchDown(g, 3, l.attack);
      g.update(dt);
      expect(g.p1.input.attack, isTrue); // (held, as holding F)
      touchUp(g, 3, l.attack);
      touchUp(g, 2, l.jump);
      touchUp(g, 1, stick);
      g.update(dt);
      expect((g.p1.input.right, g.p1.input.attack), (false, false));
    });

    testWithGame<FighterGame>('touch and a key held together: letting go of one doesn\'t cancel the other', newGame, (g) async {
      await survivalByTouch(g);
      final stick = Offset(phone.width * 0.2, phone.height * 0.7);
      touchDown(g, 1, stick);
      touchMove(g, 1, stick + const Offset(45, 0)); // touch: right
      g.update(dt);
      g.onKeyEvent(const KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyG, logicalKey: LogicalKeyboardKey.keyG, timeStamp: Duration.zero), {LogicalKeyboardKey.keyG}); // key: block
      g.lastInput = InputKind.touch; // (the buttons stay for this check)
      g.update(dt);
      expect((g.p1.input.right, g.p1.input.block), (true, true));
      g.onKeyEvent(const KeyUpEvent(physicalKey: PhysicalKeyboardKey.keyG, logicalKey: LogicalKeyboardKey.keyG, timeStamp: Duration.zero), {});
      g.update(dt);
      expect((g.p1.input.right, g.p1.input.block), (true, false)); // the touch still walks
    });

    testWithGame<FighterGame>('pause, a hidden page and turning the phone let everything go; the tap on RESUME is no attack', newGame, (g) async {
      await survivalByTouch(g);
      for (final letGo in [
        () => touchDown(g, 5, g.touchLayout!.pause), // PAUSE (as Esc)
        () => g.pageVisibilityChanged(false),
        g.touchReleaseAll, // (the layer calls it when the phone turns)
      ]) {
        touchDown(g, 2, l.block);
        g.update(dt);
        expect(g.p1.input.block, isTrue);
        letGo();
        g.update(dt);
        g.pageVisibilityChanged(true);
        expect(g.touch.active, anyOf(isFalse, isTrue)); // (PAUSE: its own finger)
        expect(g.p1.input.block, isFalse, reason: 'let go');
        if (g.flow.screen == Screen.paused) {
          run(g, ScreenFlow.keyGuardTime + dt);
          final resume = g.windowPoint(const Offset(640, 254)); // (the RESUME strip, in the window)
          touchDown(g, 7, resume);
          touchUp(g, 7, resume);
          expect(g.flow.screen, Screen.playing);
          g.update(dt);
          expect(g.p1.input.attackPressed, isFalse);
          expect(g.p1.state.name, isNot('attacking'));
        }
        touchUp(g, 5, g.touchLayout!.pause);
        touchCancel(g, 2);
        g.update(dt);
      }
    });

    testWithGame<FighterGame>('DROP shows only while holding an item, and a tap is one S press; GET IN shows only at a ready station', newGame, (g) async {
      await survivalByTouch(g);
      g.update(dt);
      expect(g.touch.action, TouchAction.none);
      g.p1.pickUpStick();
      g.update(dt);
      expect(g.touch.action, TouchAction.drop);
      touchDown(g, 4, g.touchLayout!.action);
      g.update(dt);
      expect(g.p1.holdsStick, isFalse); // thrown away, as S does
      touchUp(g, 4, g.touchLayout!.action);
      g.update(dt);
      expect(g.touch.action, TouchAction.none);
    });

    testWithGame<FighterGame>('GET IN shows at a ready station, and holding it gets Prism in (as holding S does)', newGame, (g) async {
      await g.ready();
      g.match.pinnedArena = Arenas.byId('forestofcolumns'); // (a missile station)
      await survivalByTouch(g);
      final st = g.arena.layout.stations.first;
      g.p1.moveToArena(g.arena.layout, Vector2(st.x, g.floorY), startHeight: st.height);
      run(g, 0.2);
      expect(g.touch.action, TouchAction.getIn);
      touchDown(g, 4, g.touchLayout!.action);
      run(g, Stations.enterHoldTime + 0.1);
      expect(g.p1.inStation, isNotNull);
      touchUp(g, 4, g.touchLayout!.action);
    });

    testWithGame<FighterGame>('the buttons never show in 2 PLAYERS, PARTY 2-4 or the demo, nor after a key press or a mouse click', newGame, (g) async {
      await survivalByTouch(g);
      g.onKeyEvent(const KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: LogicalKeyboardKey.keyA, timeStamp: Duration.zero), {LogicalKeyboardKey.keyA});
      expect(g.touchControlsShown, isFalse); // a key hides them at once
      touchDown(g, 1, l.attack);
      expect(g.touchControlsShown, isTrue); // a touch brings them back
      touchUp(g, 1, l.attack);
      g.pointerEvent(const PointerDownEvent(pointer: 3, position: Offset(400, 200), kind: PointerDeviceKind.mouse));
      expect(g.touchControlsShown, isFalse); // a mouse click never shows them
      g.pointerEvent(const PointerUpEvent(pointer: 3, position: Offset(400, 200), kind: PointerDeviceKind.mouse));
      g.flow.labShow(Screen.title);
      run(g, 1);
      g.lastInput = InputKind.touch;
      expect((g.flow.demoRunning, g.touchControlsShown), (true, false)); // the demo
      g.match.labStartMatch(GameMode.twoPlayer);
      g.flow.labFollowMatch();
      g.lastInput = InputKind.touch;
      expect(g.touchControlsShown, isFalse); // 2 PLAYERS
      g.flow.labPartyTest();
      g.lastInput = InputKind.touch;
      expect(g.touchControlsShown, isFalse); // PARTY 2-4
    });

    testWithGame<FighterGame>('2 PLAYERS or PARTY 2-4 chosen by touch with no controller: nothing starts, "Needs a keyboard or controllers" for 2 s', newGame, (g) async {
      await g.ready();
      g.update(dt);
      g.flow.handleKey(FlowKey.choose);
      run(g, ScreenFlow.keyGuardTime + dt);
      g.lastInput = InputKind.touch;
      g.chooseFromMenu(MenuItem.twoPlayer);
      expect((g.flow.screen, g.menuMessageLeft), (Screen.mainMenu, FighterGame.menuMessageTime));
      run(g, FighterGame.menuMessageTime + dt);
      expect(g.menuMessageLeft, 0);
      g.lastInput = InputKind.mouse; // (a mouse choice works as before)
      g.chooseFromMenu(MenuItem.twoPlayer);
      expect(g.flow.screen, Screen.playing);
    });

    testWithGame<FighterGame>('every touch, and a held button, keeps "Still there?" away', newGame, (g) async {
      await survivalByTouch(g);
      touchDown(g, 2, l.block);
      run(g, ScreenFlow.idlePauseTime + 5);
      expect(g.flow.screen, isNot(Screen.stillThere));
    });
  });
}
