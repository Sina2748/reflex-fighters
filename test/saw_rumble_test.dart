import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/camera_fx.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/rumble.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'support/menu_pick.dart';

// The chainsaw's rumble: a short kick as it starts, a light steady buzz while it runs, stronger while it cuts
// something; only on the holder's pad, each pad on its own clock; SCREEN SHAKE OFF none, LOW half, never in the demo.

const dt = 1 / 60;
final rumbles = <(int, double, double, int)>[];

FighterGame newGame() {
  rumbles.clear();
  return FighterGame(
    sounds: Sounds(player: (_, _) async {}, loader: (_) async {}),
    gamepads: Gamepads(reader: () => const [PadSnapshot(index: 0, buttons: [false]), PadSnapshot(index: 1, buttons: [false])]),
    rumble: Rumble(player: (pad, strong, weak, ms) => rumbles.add((pad, strong, weak, ms)), stopper: (_) {}, hasFocus: () => true),
  );
}

void run(FighterGame game, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    game.update(dt);
  }
}

/// A 2 PLAYERS round on [arena] (pad 0 plays P1, pad 1 P2), past its countdown, nothing dropping.
Future<void> fight(FighterGame game, {Arena? arena}) async {
  await game.ready();
  game.match.pinnedArena = arena ?? Arena.desk;
  game.flow.handleKey(FlowKey.choose); // the title -> the main menu
  run(game, 0.5);
  pickMenu(game.flow, MenuItem.twoPlayer);
  run(game, MatchController.countdownTime + 0.1);
  expect(game.match.phase, MatchPhase.fighting);
  for (final item in game.match.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
}

/// [f] runs its chainsaw (attack held) for [seconds].
void runSaw(FighterGame game, Fighter f, double seconds) => run(game, seconds, each: () => f.input.attack = true);

void main() {
  group('rules', () {
    test('the strengths', () {
      expect((Rumble.saw.strong, Rumble.saw.weak), (0.12, 0.35));
      expect((Rumble.sawCut.strong, Rumble.sawCut.weak), (0.35, 0.6));
      expect((Rumble.sawStart.strong, Rumble.sawStart.weak, Rumble.sawStart.seconds), (0.4, 0.5, 0.1));
    });

    test('two saws on two pads both buzz (each pad its own clock), and starting to cut renews it at once, stronger', () {
      final got = <(int, double, double)>[];
      final r = Rumble(player: (pad, s, w, ms) => got.add((pad, s, w)), stopper: (_) {}, hasFocus: () => true)..allowed = true;
      for (var i = 0; i < 30; i++) {
        r.sawRunning([0]);
        r.sawRunning([1]);
        r.update(dt);
      }
      expect(got.where((g) => g.$1 == 0).length, greaterThanOrEqualTo(4)); // (renewed every 0.1 s over 0.5 s)
      expect(got.where((g) => g.$1 == 1).length, got.where((g) => g.$1 == 0).length);
      expect(got.every((g) => (g.$2, g.$3) == (Rumble.saw.strong, Rumble.saw.weak)), isTrue);
      got.clear();
      r.sawRunning([0], cutting: true); // (in the middle of its 0.1 s: no waiting)
      expect(got.single, (0, Rumble.sawCut.strong, Rumble.sawCut.weak));
    });
  });

  group('in the game', () {
    testWithGame<FighterGame>('a running chainsaw: the start kick, then the buzz renewed on the holder\'s pad only, at the new strengths', newGame, (game) async {
      await fight(game);
      game.p1.pickUpSaw();
      rumbles.clear();
      runSaw(game, game.p1, 0.6);
      expect(game.p1.sawRunning, isTrue);
      expect(rumbles.map((r) => r.$1).toSet(), {0}); // P1's pad only
      expect((rumbles.first.$2, rumbles.first.$3), (Rumble.sawStart.strong, Rumble.sawStart.weak)); // the kick first
      final buzz = rumbles.where((r) => (r.$2, r.$3) == (Rumble.saw.strong, Rumble.saw.weak)).length;
      expect(buzz, greaterThanOrEqualTo(3)); // renewed over 0.6 s (in the open: cutting nothing)
    });

    testWithGame<FighterGame>('cutting a wall raises it for as long as it cuts', newGame, (game) async {
      await fight(game);
      final wall = game.match.hazards.standingWalls.first;
      final rect = wall.rect(game.p1.floorY);
      final p1 = game.p1;
      p1
        ..position.x = rect.left - p1.size.x / 2 - 20 // just in front of the wall, facing it
        ..facingRight = true;
      game.p2.position.x = min(rect.right + 600, game.arena.layout.maxX); // (out of the way)
      p1.pickUpSaw();
      runSaw(game, p1, 0.3);
      expect(game.match.sawCuttingSomething(p1), isTrue);
      rumbles.clear();
      runSaw(game, p1, 0.3);
      expect(rumbles, isNotEmpty);
      expect(rumbles.every((r) => r.$1 == 0 && (r.$2, r.$3) == (Rumble.sawCut.strong, Rumble.sawCut.weak)), isTrue);
    });

    testWithGame<FighterGame>('two players with chainsaws: both pads buzz', newGame, (game) async {
      await fight(game);
      game.p1.pickUpSaw();
      game.p2.pickUpSaw();
      rumbles.clear();
      run(game, 0.6, each: () {
        game.p1.input.attack = true;
        game.p2.input.attack = true;
      });
      final saw = (Rumble.saw.strong, Rumble.saw.weak);
      expect(rumbles.where((r) => r.$1 == 0 && (r.$2, r.$3) == saw).length, greaterThanOrEqualTo(3));
      expect(rumbles.where((r) => r.$1 == 1 && (r.$2, r.$3) == saw).length, greaterThanOrEqualTo(3));
    });

    testWithGame<FighterGame>('CONTROLLER RUMBLE OFF: no rumble at all; ON: full strength, whatever SCREEN SHAKE says', newGame, (game) async {
      await fight(game);
      game.rumbleOn = false;
      game.p1.pickUpSaw();
      rumbles.clear();
      runSaw(game, game.p1, 0.5);
      expect(game.p1.sawRunning, isTrue);
      expect(rumbles, isEmpty);
      game.rumbleOn = true;
      game.shakeLevel = ShakeLevel.off;
      runSaw(game, game.p1, 0.3);
      expect(rumbles, isNotEmpty);
      expect(rumbles.every((r) => (r.$2, r.$3) == (Rumble.saw.strong, Rumble.saw.weak)), isTrue);
      game.shakeLevel = ShakeLevel.full;
    });
  });

  test('sawCuttingSomething: only a running saw up to speed with its blade on something', () {
    const wall = Barrier(centreX: 800, width: 24, height: 80);
    const layout = ArenaLayout(width: 2400, edgeMargin: 60, walls: [wall]);
    Fighter make(double x, {bool right = true}) =>
        Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, 1230), arena: layout);
    final m = MatchController(make(700), make(2000, right: false), random: Random(1))..start(GameMode.twoPlayer);
    for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
      m.update(dt);
    }
    for (final item in m.items) {
      item
        ..dropWeight = 0
        ..reset();
    }
    m.p1
      ..position.x = wall.centreX - wall.width / 2 - m.p1.size.x / 2 - 20
      ..pickUpSaw();
    expect(m.sawCuttingSomething(m.p1), isFalse); // (not running)
    m.p1.input.attack = true;
    m.update(dt);
    expect(m.p1.sawRunning, isTrue);
    expect(m.sawCuttingSomething(m.p1), isFalse); // (starting up: not cutting yet)
    for (var t = 0.0; t < Fighter.sawStartup + 0.05; t += dt) {
      m.p1.input.attack = true;
      m.update(dt);
    }
    expect(m.sawCuttingSomething(m.p1), isTrue); // the wall
    m.p1.facingRight = false;
    expect(m.sawCuttingSomething(m.p1), isFalse); // (blade in the air)
  });
}
