import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/starts.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_art.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/folded/folded_parts.dart';
import 'package:reflex_fighters/game/folded/folded_prism_art.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/party.dart';
import 'package:reflex_fighters/game/roster.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'support/menu_pick.dart';

// Task 10.1: 4 PLAYERS: the JOIN screen, free-for-all rules, Moss and Violet.

const dt = 1 / 60;
const flat = ArenaLayout(width: 2400, edgeMargin: 30);
const a = InputSource.keysA(), b = InputSource.keysB();

Fighter make(double x, {bool right = true, ArenaLayout layout = flat, FighterArt? art, Color color = const Color(0xFF000000)}) =>
    Fighter(color: color, art: art, input: PlayerInput(), facingRight: right, startPosition: Vector2(x, 1230), arena: layout);

void run(MatchController m, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    m.update(dt);
  }
}

/// A 4 PLAYERS match with [count] fighters (2 to 4) on a flat floor, past the countdown, nothing dropping.
MatchController party(int count) {
  final fs = [for (var i = 0; i < 4; i++) make(300.0 + 500 * i, right: i.isEven)];
  final m = MatchController(fs[0], fs[1], more: fs.sublist(2), random: Random(1))..startParty(fs.sublist(0, count));
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

/// Past the round's end and the next countdown.
void nextRound(MatchController m) {
  run(m, MatchController.waterRoundOverTime + MatchController.hitStopTime + 2 * dt);
  run(m, MatchController.countdownTime + dt);
}

void main() {
  group('the JOIN rules', () {
    test('controllers and both key sets fill the slots in order (Prism, Ember, Moss, Violet); nobody joins twice; a fifth is turned away', () {
      final j = PartyJoin();
      expect(j.press(const InputSource.pad(2)), 0);
      expect(j.press(a), 1);
      expect(j.press(b), 2);
      expect(j.press(const InputSource.pad(0)), 3);
      expect(j.joinedCount, 4);
      expect(j.press(const InputSource.pad(5)), isNull); // full
      expect(j.press(a), 1); // (already in: nothing changes)
      expect(j.joinedCount, 4);
    });

    test('START: needs 2+ joined and comes only from a joined player; a join or leave cancels the countdown; leaving frees the slot', () {
      final j = PartyJoin();
      j.press(a);
      expect((j.canStart, j.start(a)), (false, false)); // alone: START does nothing
      expect(j.countdownLeft, isNull);
      j.press(b);
      expect(j.start(const InputSource.pad(0)), isFalse); // a controller that hasn't joined
      expect(j.countdownLeft, isNull);
      expect(j.start(b), isTrue); // any joined player
      expect(j.countdownLeft, PartyJoin.countdownTime);
      expect(j.update(1), isFalse);
      expect(j.countdownText, 'FIGHT IN 2...');
      j.press(const InputSource.pad(0)); // a new join cancels
      expect(j.countdownLeft, isNull);
      j.start(a);
      expect(j.countdownLeft, PartyJoin.countdownTime);
      expect(j.leave(b), isTrue); // a leave cancels
      expect((j.slots[1].joined, j.countdownLeft), (false, null));
      expect(j.press(const InputSource.pad(3)), 1); // the freed slot
      j.start(const InputSource.pad(3));
      for (var i = 0; i < 29; i++) {
        expect(j.update(0.1), isFalse); // (2.9 s)
      }
      expect(j.update(0.1), isTrue); // go
      expect(j.joinedSlots, [0, 1, 2]);
      j.clearCountdown(); // (after the match: the same three, START again for a rematch)
      expect((j.joinedCount, j.countdownLeft), (3, null));
    });
  });

  group('free-for-all', () {
    test('a knockout puts that fighter out; the last one standing wins the round; first to 3 takes the match; nothing counts', () {
      final m = party(4);
      expect((m.mode, m.fighters.length, m.winsNeeded, m.roundEndsAtFirstKo), (GameMode.party, 4, 3, false));
      for (var round = 0; round < 3; round++) {
        m.fighters[1].takeHit(by: m.fighters[2]);
        run(m, dt);
        expect((m.phase, m.fighters[1].isOut), (MatchPhase.fighting, true));
        m.fighters[0].takeHit(by: m.fighters[2]);
        m.fighters[3].takeHit(by: m.fighters[2]);
        run(m, dt);
        expect((m.phase, m.lastRoundWinner), (MatchPhase.roundOver, 3));
        expect(m.banner, 'MOSS WINS THE ROUND');
        if (round < 2) nextRound(m);
      }
      run(m, MatchController.roundOverTime + MatchController.hitStopTime + 2 * dt);
      expect((m.phase, m.matchWinner, m.banner), (MatchPhase.matchOver, 3, 'MOSS WINS!'));
      expect(m.score, '0 - 0 - 3 - 0');
      expect((m.streak.count, m.streak.bestCount), (0, 0)); // no streaks
    });

    test('time running out with more than one left: no winner ("TIME! NO WINNER"); the last two down on the same frame: no winner', () {
      final m = party(3);
      m.p1.takeHit();
      run(m, dt);
      m.roundTimeLeft = 0.01;
      run(m, 2 * dt);
      expect((m.phase, m.lastRoundWinner, m.banner), (MatchPhase.roundOver, 0, 'TIME! NO WINNER'));
      expect(m.wins, [0, 0, 0, 0]);
      nextRound(m);
      m.fighters[0].takeHit();
      run(m, dt);
      m.fighters[1].takeHit();
      m.fighters[2].takeHit();
      run(m, dt);
      expect((m.phase, m.lastRoundWinner, m.banner), (MatchPhase.roundOver, 0, 'NO WINNER'));
    });

    test('a fighter one round from winning: the next round starts the normal way (no intro)', () {
      final m = party(3);
      m.wins[2] = 1;
      nextRoundFromFight(m); // (Moss wins that round: 2 of 3)
      expect(m.wins[2], 2);
      expect((m.phase, m.banner), (MatchPhase.countdown, 'ROUND ${m.round}'));
      run(m, MatchController.countdownTime + dt);
      expect(m.phase, MatchPhase.fighting);
    });

    test('a punch is checked against every enemy its box touches that frame (party chaos); a dash shoves everyone it runs into', () {
      final m = party(4);
      m.p1
        ..position.x = 300
        ..facingRight = true;
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < 1 && !m.p1.isAttackActive; t += dt) {
        for (final f in m.fighters.skip(1)) {
          f.position.x = 1500; // (out of the way until the fist is out)
        }
        m.update(dt);
      }
      expect(m.p1.isAttackActive, isTrue);
      final box = m.p1.attackBox;
      m.fighters[1].position.x = box.center.dx;
      m.fighters[2].position.x = box.center.dx + 10;
      m.fighters[3].position.x = 2000;
      expect(m.attackTargets(m.p1), [m.fighters[1], m.fighters[2]]); // (both touched: both are hit)
      // With two fighters it is always just the other one.
      final two = party(2);
      expect(two.attackTargets(two.p1), [two.p2]);

      // A dash into two fighters at once shoves both.
      final dasher = make(600), x = make(640, right: false), y = make(660, right: false);
      dasher.input.dashPressed = true;
      final shoved = <Fighter>[];
      dasher.onShove = shoved.add;
      for (var i = 0; i < 10 && shoved.length < 2; i++) {
        dasher.step(dt, x, others: [x, y]);
      }
      expect(shoved, [x, y]);
    });

    test('3 and 4 fighters in 4 PLAYERS on every arena, driven by scripted keys, play 60 rounds without an error', () {
      for (final count in [3, 4]) {
        final rng = Random(count + 40);
        final fs = [for (var i = 0; i < 4; i++) make(0, right: i.isEven, layout: Arenas.all.first.layout)];
        final m = MatchController(fs[0], fs[1], more: fs.sublist(2), random: Random(count))..useArenas();
        m.startParty(fs.sublist(0, count));
        var rounds = 0, frames = 0;
        var last = m.phase;
        while (rounds < 60) {
          frames++;
          expect(frames, lessThan(60 * 70 * 60), reason: 'stuck'); // (room for 60 rounds of a full minute each: the scripted keys rarely end one sooner)
          if (m.phase == MatchPhase.fighting && last == MatchPhase.countdown) m.roundTimeLeft = min(m.roundTimeLeft, 10);
          for (final f in m.fighters) {
            final i = f.input;
            if (rng.nextDouble() < 0.05) {
              i.left = rng.nextDouble() < 0.4;
              i.right = !i.left && rng.nextDouble() < 0.6;
            }
            i.block = rng.nextDouble() < 0.1;
            i.attack = rng.nextDouble() < 0.3;
            if (rng.nextDouble() < 0.06) i.attackPressed = true;
            if (rng.nextDouble() < 0.02) i.jumpPressed = true;
            if (rng.nextDouble() < 0.01) i.dashPressed = true;
          }
          m.update(dt);
          if (m.phase == MatchPhase.roundOver && last == MatchPhase.fighting) rounds++;
          if (m.phase == MatchPhase.matchOver) {
            m.leave();
            m.startParty(fs.sublist(0, count));
          }
          last = m.phase;
        }
        expect(m.fighters.length, count);
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  group('in the game', () {
    final plugged = <PadSnapshot Function()>[];
    final buttons = <List<bool>>[];
    FighterGame newGame() {
      plugged.clear();
      buttons.clear();
      return FighterGame(
        sounds: Sounds(player: (_, _) async {}, loader: (_) async {}),
        gamepads: Gamepads(reader: () => [for (final p in plugged) p()]),
      );
    }

    void plugIn(int count) {
      for (var i = 0; i < count; i++) {
        final index = buttons.length, b = List<bool>.filled(18, false);
        buttons.add(b);
        plugged.add(() => PadSnapshot(index: index, buttons: [...b], id: 'Wireless Controller'));
      }
    }

    void tick(FighterGame g, [double seconds = dt]) {
      for (var t = 0.0; t < seconds - 1e-9; t += dt) {
        g.update(dt);
      }
    }

    void tap(FighterGame g, int pad, int button) {
      buttons[pad][button] = true;
      tick(g);
      buttons[pad][button] = false;
      tick(g);
    }

    void key(FighterGame g, LogicalKeyboardKey k, PhysicalKeyboardKey p) {
      g.onKeyEvent(KeyDownEvent(physicalKey: p, logicalKey: k, timeStamp: Duration.zero), {k});
      g.onKeyEvent(KeyUpEvent(physicalKey: p, logicalKey: k, timeStamp: Duration.zero), {});
    }

    /// From the title to the JOIN screen (4 PLAYERS on the main menu).
    void toJoin(FighterGame g) {
      g.flow.handleKey(FlowKey.choose);
      tick(g, 0.5);
      pickMenu(g.flow, MenuItem.party);
      tick(g, 0.5);
      expect(g.flow.screen, Screen.join);
    }

    testWithGame<FighterGame>('4 controllers and no keyboard: 4 players; each drives its own fighter; nothing on the leaderboard', newGame, (g) async {
      await g.ready();
      final board = g.leaderboard.entries.length;
      plugIn(4);
      tick(g, 0.2);
      toJoin(g);
      for (var i = 0; i < 4; i++) {
        tap(g, i, PadButton.square); // join
      }
      expect(g.flow.party.countdownLeft, isNull); // (no READY step: nothing starts until START)
      tap(g, 2, PadButton.options); // START (Options / Menu / +), from any joined controller
      expect(g.flow.screen, Screen.join); // (not the pause box)
      expect(g.flow.party.countdownLeft, isNotNull);
      tick(g, PartyJoin.countdownTime + 0.1);
      expect((g.flow.screen, g.match.mode, g.match.fighters.length), (Screen.playing, GameMode.party, 4));
      tick(g, MatchController.countdownTime + 0.1);
      final violet = g.match.fighters[3], x = violet.position.x;
      final towards = x > g.arena.width / 2 ? PadButton.dpadLeft : PadButton.dpadRight; // (away from the nearer wall)
      buttons[3][towards] = true;
      tick(g, 0.3);
      buttons[3][towards] = false;
      expect((violet.position.x - x).abs(), greaterThan(20)); // pad 3 moves Violet
      expect(g.leaderboard.entries.length, board); // (nothing added: 4 PLAYERS isn't counted)
    });

    testWithGame<FighterGame>('1 controller and both key sets: 3 players (key set A can be Moss); Esc on the empty JOIN screen goes back to the menu', newGame, (g) async {
      await g.ready();
      plugIn(1);
      tick(g, 0.2);
      toJoin(g);
      tap(g, 0, PadButton.square); // the controller: Prism
      key(g, LogicalKeyboardKey.comma, PhysicalKeyboardKey.comma); // set B: Ember
      key(g, LogicalKeyboardKey.keyF, PhysicalKeyboardKey.keyF); // set A: Moss
      expect([for (final s in g.flow.party.slots) s.source], [const InputSource.pad(0), b, a, null]);
      key(g, LogicalKeyboardKey.keyG, PhysicalKeyboardKey.keyG); // set A's block: leaves
      expect(g.flow.party.slots[2].joined, isFalse);
      key(g, LogicalKeyboardKey.keyF, PhysicalKeyboardKey.keyF); // back in: Moss again
      key(g, LogicalKeyboardKey.enter, PhysicalKeyboardKey.enter); // START (a key set has joined)
      expect(g.flow.party.countdownLeft, isNotNull);
      tick(g, PartyJoin.countdownTime + 0.1);
      expect(g.match.mode, GameMode.party);
      expect([for (final f in g.match.fighters) g.match.playerOf(f)], [1, 2, 3]);
      tick(g, MatchController.countdownTime + 0.1);
      final moss = g.match.fighters[2], x = moss.position.x;
      final spot = startsFor(g.arena, 3)[2]; // (Moss's start: walk to its open side, D or else A, never into a wall beside it)
      expect(spot.x, x);
      expect(spot.height, closeTo(g.arena.floorY - moss.position.y, 1e-6));
      final right = startRoom(g.arena, spot, right: true) >= startRoom(g.arena, spot, right: false);
      final (logical, physical) = right ? (LogicalKeyboardKey.keyD, PhysicalKeyboardKey.keyD) : (LogicalKeyboardKey.keyA, PhysicalKeyboardKey.keyA);
      g.onKeyEvent(KeyDownEvent(physicalKey: physical, logicalKey: logical, timeStamp: Duration.zero), {logical});
      tick(g, 0.3);
      expect((moss.position.x - x).abs(), greaterThan(20)); // key set A moves Moss
      expect(moss.position.x > x, right);
      // Back on an empty JOIN screen, Esc goes to the menu.
      g.flow.labShow(Screen.mainMenu);
      tick(g, 0.5);
      expect(g.flow.menuChoice, MenuItem.party); // (the cursor stays on 4 PLAYERS)
      g.flow.handleKey(FlowKey.choose);
      tick(g, 0.5);
      key(g, LogicalKeyboardKey.escape, PhysicalKeyboardKey.escape);
      expect(g.flow.screen, Screen.mainMenu);
    });

    testWithGame<FighterGame>('START: 2 joined starts a 2-fighter match; 1 joined does nothing; Enter with only a controller joined does nothing; Options never pauses on JOIN', newGame, (g) async {
      await g.ready();
      plugIn(2);
      tick(g, 0.2);
      toJoin(g);
      tap(g, 0, PadButton.square); // one joined
      tap(g, 0, PadButton.options);
      expect((g.flow.screen, g.flow.party.countdownLeft), (Screen.join, null)); // alone: nothing (and no pause)
      tap(g, 1, PadButton.options); // a controller that hasn't joined: nothing
      expect(g.flow.party.countdownLeft, isNull);
      tap(g, 1, PadButton.cross); // the second joins (jump)
      key(g, LogicalKeyboardKey.enter, PhysicalKeyboardKey.enter); // Enter: no key set has joined
      expect(g.flow.party.countdownLeft, isNull);
      tap(g, 1, PadButton.options);
      expect(g.flow.party.countdownLeft, isNotNull);
      tick(g, PartyJoin.countdownTime + 0.1);
      expect((g.flow.screen, g.match.mode), (Screen.playing, GameMode.party));
      expect([for (final f in g.match.fighters) g.match.playerOf(f)], [1, 2]);
    });

    testWithGame<FighterGame>('2 PLAYERS still has just Prism and Ember', newGame, (g) async {
      await g.ready();
      g.flow.handleKey(FlowKey.choose);
      tick(g, 0.5);
      pickMenu(g.flow, MenuItem.twoPlayer);
      tick(g, 0.1);
      expect(g.match.mode, GameMode.twoPlayer);
      expect(g.match.fighters, [g.p1, g.p2]);
      expect(g.match.all.length, 4);
    });
  });

  group('Moss and Violet', () {
    test('in the roster as players 3 and 4, each with its own head', () {
      expect([for (final r in roster) r.name], ['PRISM', 'EMBER', 'MOSS', 'VIOLET']);
      final moss = FoldedPrismArt.moss(), violet = FoldedPrismArt.violet();
      expect((moss.body.style, violet.body.style), (HeadStyle.leaves, HeadStyle.hood));
      expect((moss.body.crownHead!.behind.length, violet.body.crownHead!.behind.length), (3, 1));
      expect((moss.body.palette, violet.body.palette), (FoldedPalette.moss, FoldedPalette.violet));
    });

    for (final folded in [true, false]) {
      testWidgets('they draw in their colours (${folded ? 'folded' : 'classic'} look)', (tester) async {
        final before = FoldedArt.useFoldedArt;
        FoldedArt.useFoldedArt = folded;
        addTearDown(() => FoldedArt.useFoldedArt = before);
        for (final (i, hue) in [(2, 'green'), (3, 'purple')]) {
          final f = make(100, art: roster[i].makeArt(), color: roster[i].colour);
          f.reset();
          for (var k = 0; k < 10; k++) {
            f.art.update(dt, f);
          }
          final rec = PictureRecorder(), canvas = Canvas(rec);
          canvas.translate(70, 50);
          f.render(canvas);
          final image = rec.endRecording().toImageSync(220, 240);
          final data = (await tester.runAsync(() => image.toByteData()))!;
          var count = 0;
          for (var p = 0; p < data.lengthInBytes; p += 4) {
            final r = data.getUint8(p), g = data.getUint8(p + 1), bl = data.getUint8(p + 2), al = data.getUint8(p + 3);
            if (al < 200) continue;
            if (hue == 'green' ? g > r + 30 && g > bl + 30 : (r > g + 30 && bl > g + 40)) count++;
          }
          expect(count, greaterThan(800), reason: '${roster[i].name}: $count $hue pixels');
        }
      });
    }
  });
}

/// From the middle of a fight to the next round's start (after the current round is won by a knockout).
void nextRoundFromFight(MatchController m) {
  m.fighters[0].takeHit();
  m.fighters[1].takeHit();
  run(m, dt);
  run(m, MatchController.roundOverTime + MatchController.hitStopTime + 2 * dt);
}
