import 'dart:io';
import 'dart:ui';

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
import 'package:reflex_fighters/game/stations.dart';
import 'package:reflex_fighters/game/ui_text.dart';

// Task 8.1: How to Play as pages of animated cards (now eight: MOVES, ITEMS, ARENA and STATIONS, two each).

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
  game.flow.handleKey(FlowKey.down); // (past 4 PLAYERS and SURVIVAL)
  game.flow.handleKey(FlowKey.choose);
  expect(game.flow.screen, Screen.howToPlay);
  run(game, 0.5); // (a new screen ignores keys for a moment)
}

KeyDownEvent keyDown(LogicalKeyboardKey key) =>
    KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero);
KeyUpEvent keyUp(LogicalKeyboardKey key) => KeyUpEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero);

void main() {
  // The real font (the test font draws every letter as a full square): the text must fit as it is drawn.
  setUpAll(() async {
    final font = FontLoader(UiText.fontFamily)..addFont(File('assets/fonts/Fredoka-Variable.ttf').readAsBytes().then(ByteData.sublistView));
    await font.load();
  });

  test('eight pages in order, never more than 4 cards on one: MOVES 1-2, ITEMS 3-4, ARENA 5-6, STATIONS 7-8, with their names', () {
    expect(HowToPlay.pageNames, ['MOVES', 'MOVES', 'ITEMS', 'ITEMS', 'ARENA', 'ARENA', 'STATIONS', 'STATIONS']);
    expect(ScreenFlow.howToPages, HowToPlay.pages.length);
    expect(HowToPlay.pages.length, 8);
    String names(int page) => HowToPlay.pages[page].map((c) => c.name).join(', ');
    expect(names(0), 'Punch, Block, Jump, Dash: shove!');
    expect(names(1), 'Grab / throw away, In the air too');
    expect(names(2), 'Stick, Grenade, Darts, Jetpack');
    expect(names(3), 'Mines, Gas can, Chainsaw');
    expect(names(4), 'Spring, Fan, Spikes, Sea / lava');
    expect(names(5), 'Walls, Lifts and ferries');
    expect(names(6), 'Get in, Pushed out, Recharging, Break it!');
    expect(names(7), 'Missile, Quadcopter, Air strike');
    expect(HowToPlay.pages.every((p) => p.length <= HowToPlay.maxCards), isTrue);
    expect(HowToPlay.maxCards, 4);
    expect((HowToPlay.movesHintPage, HowToPlay.hintLinePage), (1, 5)); // (the pause / controls line, the rules line)
    expect(HowToPlay.pages[2][0].lines.single, contains('${Fighter.stickUsesPerPickup} swings'));
    expect(HowToPlay.pages[2][2].lines.single, contains('${Fighter.dartsPerBundle} throws'));
    // The station cards' buttons: get in, then attack for each kind.
    expect(HowToPlay.pages[6][0].buttons, [Move.getIn]);
    expect([for (final c in HowToPlay.pages[7]) c.buttons], [[Move.attack], [Move.attack], [Move.attack]]);
  });

  test('every line of every card on all 8 pages fits inside its card (narrower than it, with room either side)', () {
    for (var page = 0; page < HowToPlay.pages.length; page++) {
      final cards = HowToPlay.pages[page], rects = HowToPlay.cardRects(cards.length);
      for (var i = 0; i < cards.length; i++) {
        final room = rects[i].width - 24;
        final name = UiText.paint(HowToPlay.nameSize, FighterGame.white, title: true).getLineMetrics(cards[i].name).width;
        expect(name, lessThan(room), reason: 'page ${page + 1}: ${cards[i].name}');
        if (cards[i].buttonsBeside) {
          // The name with its buttons beside it, for every way the buttons can show.
          for (final style in PadStyle.values) {
            KeyChips.style = style;
            for (final (pad, touch) in [(false, false), (true, false), (false, true)]) {
              expect(HowToPlay.nameRowWidth(cards[i], pad: pad, touch: touch), lessThan(room), reason: '${cards[i].name} (pad: $pad, touch: $touch, $style)');
            }
          }
          KeyChips.style = PadStyle.playStation;
        }
        for (final line in cards[i].lines) {
          final w = UiText.paint(HowToPlay.lineSize, FighterGame.grey).getLineMetrics(line).width;
          expect(w, lessThan(room), reason: 'page ${page + 1}, ${cards[i].name}: "$line" is ${w.round()} wide, the card ${rects[i].width.round()}');
        }
      }
    }
  });

  test('the station cards show the Stations numbers (never typed in by hand)', () {
    String text(int page, int card) => HowToPlay.pages[page][card].lines.join(' ');
    expect(text(6, 1), contains('After ${Stations.useTime.round()} s'));
    expect(text(6, 2), contains('for ${Stations.rechargeTime.round()} s'));
    expect(text(6, 3), contains('${Stations.strikesToBreak} hits break a booth. A blast counts as ${Stations.blastStrikes}.'));
    expect(text(7, 1), contains('${Stations.quadDarts} darts, ${Stations.quadBurst} at a time'));
    expect(text(7, 2), contains('call ${Stations.airStrikeMissiles} missiles'));
    expect((Stations.useTime, Stations.rechargeTime, Stations.strikesToBreak, Stations.blastStrikes, Stations.quadDarts, Stations.quadBurst, Stations.airStrikeMissiles),
        (20.0, 10.0, 7, 3, 20, 5, 8)); // (what the cards say today)
    expect(HowToPlay.pages[7][1].name, 'Quadcopter');
  });

  test('the cards are a 2 x 2 grid of one size (2 cards side by side in the middle, 3 as 2 over 1), about twice the old 7-a-page ones', () {
    final four = HowToPlay.cardRects(4), three = HowToPlay.cardRects(3), two = HowToPlay.cardRects(2);
    expect(four.map((r) => r.size).toSet().length, 1);
    expect([three, two].every((rs) => rs.every((r) => r.size == four.first.size)), isTrue);
    expect((four[0].top, four[1].top), (HowToPlay.gridTop, HowToPlay.gridTop)); // two rows of two
    expect(four[2].top, greaterThan(four[0].bottom));
    expect(three[2].center.dx, closeTo(FighterGame.arenaWidth / 2, 1e-9)); // the third in the middle
    expect(two[0].center.dy, closeTo((HowToPlay.gridTop + HowToPlay.gridBottom) / 2, 1e-9)); // one row, in the middle
    const oldArea = 264.0 * 220; // (a card when 7 shared a page)
    expect(four.first.width * four.first.height / oldArea, greaterThan(1.9));
  });

  test('the demos step in small fixed steps: one slow 0.2 s frame plays out exactly like 12 normal ones (no move skipped), and every demo loops back to its start', () {
    for (var page = 0; page < HowToPlay.pages.length; page++) {
      final smooth = HowToPlay(), slow = HowToPlay();
      smooth.update(0, page);
      slow.update(0, page);
      for (var frame = 0; frame < 60; frame++) {
        if (frame % 12 == 11) slow.update(0.2, page); // (12 frames' worth at once)
        for (var i = 0; i < 12 && frame % 12 == 0; i++) {
          smooth.update(1 / 60, page);
        }
      }
      // 5 slow frames of 0.2 s and 60 smooth frames of 1/60 s: the same second, step for step.
      for (var d = 0; d < smooth.demos.length; d++) {
        final a = smooth.demos[d], b = slow.demos[d];
        expect(b.t, closeTo(a.t, 1e-6), reason: 'page $page card $d');
        expect(b.loops, a.loops);
        for (var f = 0; f < a.fighters.length; f++) {
          expect((b.fighters[f].position - a.fighters[f].position).length, lessThan(1e-6), reason: 'page $page card $d fighter $f');
          expect(b.fighters[f].state, a.fighters[f].state, reason: 'page $page card $d fighter $f');
        }
      }
    }
    expect(HowToPlay.demoStep, 1 / 120);
    // A long stall (the tab in the background): at most demoCatchUp is caught up, in steps.
    final h = HowToPlay()..update(0, 0);
    h.update(5, 0);
    expect(h.demos.first.clock, closeTo(HowToPlay.demoCatchUp, HowToPlay.demoStep));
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
        final demo = HowToPlay.demoRect(r, withButtons: card.buttons.isNotEmpty, lines: card.lines.length, buttonsBeside: card.buttonsBeside);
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
    expect(KeyChips.label('Options', PadStyle.playStation), 'OPTIONS'); // (the word printed on the DS4)
    // The Xbox Menu chip has room for its drawn ☰ before the word.
    final menuRoom = UiText.paint(16, FighterGame.white).getLineMetrics('Menu').width + 2 * KeyChips.padX;
    expect(KeyChips.width([([const KeyPart('Menu')], FighterGame.white)], 16), greaterThan(menuRoom + 10));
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
      for (var i = 0; i < ScreenFlow.howToPages - 1; i++) {
        game.flow.handleKey(FlowKey.right);
      }
      expect(game.flow.howToPage, 0); // round again
      game.flow.handleKey(FlowKey.left);
      expect(game.flow.howToPage, ScreenFlow.howToPages - 1); // (the last page: STATIONS)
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
      for (var i = 0; i < ScreenFlow.howToPages - 1; i++) {
        game.flow.handleKey(FlowKey.choose);
      }
      expect(game.flow.howToPage, ScreenFlow.howToPages - 1);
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
      expect(game.flow.howToPage, 3);
      game.onKeyEvent(keyUp(LogicalKeyboardKey.arrowRight), {});
      run(game, 1);
      expect(game.flow.howToPage, 3);

      // The controller: D-pad right, held.
      final buttons = List<bool>.filled(18, false);
      plugged.add(PadSnapshot(index: 0, buttons: [...buttons]));
      game.update(dt);
      buttons[PadButton.dpadRight] = true;
      plugged[0] = PadSnapshot(index: 0, buttons: [...buttons]);
      game.update(dt);
      expect(game.flow.howToPage, 4);
      run(game, 0.45);
      expect(game.flow.howToPage, 5);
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
      for (var page = 0; page < HowToPlay.pages.length; page++) {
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

  test('the station demos: each runs three loops without an error, starting each loop the same, and does what its card says', () {
    final makers = <String, BoothDemo Function()>{
      'Get in': GetInDemo.new,
      'Pushed out': PushedOutDemo.new,
      'Recharging': RechargeDemo.new,
      'Break it!': BreakBoothDemo.new,
      'Missile': MissileDemo.new,
      'Quadcopter': QuadcopterDemo.new,
      'Air strike': AirStrikeDemo.new,
    };
    for (final MapEntry(key: name, value: make) in makers.entries) {
      final d = make()..start();
      String state() => [
            for (final f in d.fighters) '${f.position} ${f.facingRight} ${f.state} ${f.inStation != null}',
            'inside ${d.fighters.indexOf(d.inside ?? d.fighters.first)}/${d.inside != null} used ${d.usedFor} recharge ${d.rechargeLeft} strikes ${d.strikes} broken ${d.brokenAge} held ${d.enterHeld}',
            if (d is StationKindDemo) 'slide ${d.slide}',
            if (d is MissileDemo) 'missile ${d.missile}',
            if (d is QuadcopterDemo) 'drone ${d.drone?.x} ${d.drone?.dartsLeft} darts ${d.darts.length}',
            if (d is AirStrikeDemo) 'aim ${d.aim} called ${d.called}',
          ].join(' | ');
      final first = state();
      var wentIn = false, poppedOut = false, broke = false, knockedOut = false, recharged = false;
      for (var loop = 1; loop <= 3; loop++) {
        var frames = 0;
        while (d.loops < loop) {
          final wasIn = d.inside != null;
          d.update(dt);
          if (d.loops >= loop) break; // (the new loop has just started)
          final recorder = PictureRecorder();
          d.render(Canvas(recorder), const Rect.fromLTWH(0, 0, 531, 130));
          recorder.endRecording().dispose();
          wentIn |= !wasIn && d.inside != null;
          poppedOut |= wasIn && d.inside == null;
          broke |= d.brokenAge != null;
          knockedOut |= d.fighters.any((f) => f.state == FighterState.defeated);
          recharged |= d.rechargeLeft > 0;
          expect(++frames, lessThan(10 * 60), reason: name);
        }
        expect(state(), first, reason: '$name: loop ${loop + 1} starts as the first did');
      }
      switch (name) {
        case 'Get in' || 'Recharging':
          expect(wentIn, isTrue, reason: name);
        case 'Pushed out':
          expect((poppedOut, recharged), (true, true), reason: name);
        case 'Break it!':
          expect((broke, knockedOut), (true, true), reason: name);
        default:
          expect(poppedOut, isTrue, reason: name);
      }
    }
  });

  test('page 8 is drawn closer: about 1.5 times the size of the other cards, the booth and its sign in view at the start', () {
    double scale(CardDemo d, Rect area) => area.width / d.fitted(area).width;
    final rects = HowToPlay.cardRects(3);
    final closer = [
      for (var i = 0; i < 3; i++)
        () {
          final card = HowToPlay.pages[7][i], d = card.demo()..start();
          expect(card.buttonsBeside, isTrue); // (the buttons beside the name: the demo gets the height)
          final area = HowToPlay.demoRect(rects[i], withButtons: true, lines: card.lines.length, buttonsBeside: true);
          final shown = d.fitted(area), booth = (d as BoothDemo).booth;
          expect(shown.contains(booth.topLeft) && shown.contains(booth.bottomRight), isTrue, reason: card.name);
          return scale(d, area);
        }(),
    ];
    final others = <double>[];
    for (var page = 0; page < 6; page++) {
      final rs = HowToPlay.cardRects(HowToPlay.pages[page].length);
      for (var i = 0; i < rs.length; i++) {
        final card = HowToPlay.pages[page][i];
        others.add(scale(card.demo(), HowToPlay.demoRect(rs[i], withButtons: card.buttons.isNotEmpty, lines: card.lines.length)));
      }
    }
    final usual = others.reduce((a, b) => a + b) / others.length;
    for (final k in closer) {
      expect(k / usual, inInclusiveRange(1.35, 1.75));
    }
  });
}
