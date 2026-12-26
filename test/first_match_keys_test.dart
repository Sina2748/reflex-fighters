import 'dart:io';

import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/first_match_keys.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/key_chips.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/menu_pointer.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/ui_text.dart';

// New players' keys: in the first round of the first match after the page opens, a row of key chips for each human
// player in the floor band, on their side (move, jump, attack, block, dash), from the countdown until 4 s into the
// fight, then fading. Never on touch, in the demo, in PARTY 2-4, in later rounds or in a later match.

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));
FighterGame padGame() => FighterGame(
      sounds: Sounds(player: (_, _) async {}, loader: (_) async {}),
      gamepads: Gamepads(reader: () => const [PadSnapshot(index: 0, buttons: [false], id: 'Xbox Wireless Controller')]),
    );

/// What a row says: its chips and words in order ("[A] [D] move [W] jump"...).
String said(KeyRow r) => [for (final g in r.groups) ...g.$1.map((p) => '$p')].join(' ');

void start(FighterGame g, GameMode mode) {
  g.match.labStartMatch(mode);
  g.flow.labFollowMatch();
  g.update(dt);
}

void run(FighterGame g, double seconds) {
  for (var t = 0.0; t < seconds; t += dt) {
    g.update(dt);
  }
}

Future<void> loadFont(String family, String file) async {
  final font = FontLoader(family)..addFont(File(file).readAsBytes().then(ByteData.sublistView));
  await font.load();
}

void main() {
  testWithGame<FighterGame>('1 PLAYER, keys: player 1\'s row on the left through the countdown and 4 s of the fight, then it fades out', newGame, (g) async {
    await g.ready();
    g.lastInput = InputKind.keys;
    start(g, GameMode.survival);
    expect(g.match.phase, MatchPhase.countdown);
    final rows = g.firstMatchKeys;
    expect(rows, hasLength(1));
    final r = rows.single;
    expect((r.player, r.x, r.pad), (1, FirstMatchKeys.sideX, null));
    expect(said(r), '[A] [D] move [W] jump [F] attack [G] block [H] dash');
    expect(r.groups.every((gr) => gr.$2 == FighterGame.blue), isTrue);
    expect(g.firstMatchKeysOpacity, 1);
    for (var t = 0.0; t < 10 && g.match.phase == MatchPhase.countdown; t += dt) {
      g.update(dt);
      expect(g.firstMatchKeysOpacity, 1);
    }
    expect(g.match.phase, MatchPhase.fighting);
    run(g, FirstMatchKeys.showFor - 0.2);
    expect(g.firstMatchKeysOpacity, 1);
    run(g, 0.2 + FirstMatchKeys.fadeTime / 2);
    expect(g.firstMatchKeysOpacity, inExclusiveRange(0, 1)); // fading
    run(g, FirstMatchKeys.fadeTime);
    expect(g.firstMatchKeysOpacity, 0);
  });

  testWithGame<FighterGame>('2 PLAYERS: each player\'s own keys, Prism\'s on the left in blue, Ember\'s on the right in orange (the same labels as How to Play)', newGame, (g) async {
    await g.ready();
    g.lastInput = InputKind.keys;
    g.match.cpuPlaysP2 = false;
    start(g, GameMode.twoPlayer);
    final rows = g.firstMatchKeys;
    expect([for (final r in rows) (r.player, r.x)], [(1, 320.0), (2, 960.0)]);
    expect(said(rows[0]), '[A] [D] move [W] jump [F] attack [G] block [H] dash');
    expect(said(rows[1]), '[Arrows] move [Up] jump [,] [1] attack [.] [2] block [/] [3] dash');
    expect(rows[1].groups.every((gr) => gr.$2 == FighterGame.orange), isTrue);
    // The next match: nothing.
    g.match.labGoToTitle();
    start(g, GameMode.twoPlayer);
    expect(g.firstMatchKeys, isEmpty);
  });

  testWithGame<FighterGame>('a vs-CPU first match: only the human player\'s row', newGame, (g) async {
    await g.ready();
    g.lastInput = InputKind.keys;
    g.match.cpuPlaysP2 = true;
    start(g, GameMode.twoPlayer);
    expect([for (final r in g.firstMatchKeys) r.player], [1]);
  });

  testWithGame<FighterGame>('with a controller: its buttons, in its own labels', padGame, (g) async {
    await g.ready();
    g.lastInput = InputKind.pad;
    start(g, GameMode.survival);
    final r = g.firstMatchKeys.single;
    expect(r.pad, PadStyle.xbox);
    expect(said(r), '[stick] move [Cross] jump [Square] attack [R1] block [Circle] dash'); // (drawn as A, X, RB, B)
  });

  testWithGame<FighterGame>('only the first round: not in round 2, nor in the next match', newGame, (g) async {
    await g.ready();
    g.lastInput = InputKind.keys;
    start(g, GameMode.survival);
    expect(g.firstMatchKeys, isNotEmpty);
    g.match.labEndRound(1);
    run(g, 6);
    expect(g.match.round, 2);
    expect(g.firstMatchKeys, isEmpty);
    g.match.labGoToTitle();
    start(g, GameMode.survival);
    expect(g.match.round, 1);
    expect(g.firstMatchKeys, isEmpty); // (the second match)
  });

  testWithGame<FighterGame>('never in the demo (and the demo does not use up the first match), on touch, or in PARTY 2-4', newGame, (g) async {
    await g.ready();
    g.lastInput = InputKind.keys;
    g.flow.labShow(Screen.title);
    for (var t = 0.0; t < 120 && !g.flow.demoRunning; t += dt) {
      g.update(dt);
    }
    expect(g.flow.demoRunning, isTrue);
    for (var t = 0.0; t < 30; t += dt) {
      g.update(dt);
      expect(g.firstMatchKeys, isEmpty);
    }
    // Touch: nothing (the buttons are on the screen); the same match with keys shows it.
    g.lastInput = InputKind.touch;
    start(g, GameMode.survival);
    expect(g.match.playerMatchesBegun, 1);
    expect(g.firstMatchKeys, isEmpty);
    g.lastInput = InputKind.keys;
    expect(g.firstMatchKeys, isNotEmpty);
  });

  testWithGame<FighterGame>('PARTY 2-4 as the first match: nothing', newGame, (g) async {
    await g.ready();
    g.lastInput = InputKind.keys;
    g.flow.labPartyTest();
    g.update(dt);
    expect(g.match.mode, GameMode.party);
    expect(g.firstMatchKeys, isEmpty);
  });

  test('the rows fit on their own half of the floor band, clear of the version in the corner', () async {
    await loadFont(UiText.fontFamily, 'assets/fonts/Fredoka-Variable.ttf');
    final rows = [
      FirstMatchKeys.row(FighterGame.blue, keys: (m) => m.p1),
      FirstMatchKeys.row(FighterGame.orange, keys: (m) => m.p2),
      FirstMatchKeys.row(FighterGame.white),
    ];
    for (final (i, row) in rows.indexed) {
      final w = KeyChips.width(row, FirstMatchKeys.size) + 2 * FirstMatchKeys.backPadX;
      expect(w, lessThan(2 * FirstMatchKeys.sideX - 20), reason: 'row $i: $w wide');
      expect(w, greaterThan(200), reason: 'row $i (measured in the real font)');
    }
    final h = KeyChips.chipHeight(FirstMatchKeys.size) + 2 * FirstMatchKeys.backPadY;
    expect(FirstMatchKeys.y + h / 2, lessThan(FighterGame.arenaHeight - 24)); // (over the corner labels' line: DEV, the version)
    expect(FirstMatchKeys.y - h / 2, greaterThan(640)); // (in the floor band, under the fighters' feet)
  });

  test('the opacity: whole through the countdown and for 4 s of the fight, fading, then gone; nothing between rounds', () {
    double o(double age) => FirstMatchKeys.opacity(countdown: false, fighting: true, fightAge: age);
    expect(FirstMatchKeys.opacity(countdown: true, fighting: false, fightAge: 0), 1);
    expect((o(0), o(4)), (1, 1));
    expect(o(4.25), closeTo(0.5, 1e-9));
    expect(o(4.5), 0);
    expect(FirstMatchKeys.opacity(countdown: false, fighting: false, fightAge: 0), 0);
  });
}
