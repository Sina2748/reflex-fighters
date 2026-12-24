import 'dart:math';
import 'dart:ui';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/camera_fx.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/sounds.dart';

// Task 8.10: a knockout in the sea: SPLASH, it sinks a little, then floats on its back on the water, bobbing and
// drifting, until the round ends. Task 8.11: on lava the same, but it scorches and then burns away; and the next round
// waits 2.4 s (not 1.6) after either.

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

/// A 2 PLAYERS match on [a], past the countdown.
void fightOn(FighterGame game, Arena a) {
  game.lab.pickArena(a);
  game.match.labStartMatch(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + 0.1; t += dt) {
    game.update(dt);
  }
  expect((game.arena.id, game.match.phase), (a.id, MatchPhase.fighting));
}

/// Draw a frame (to be sure the float draws, in the sea's layers).
void drawFrame(FighterGame game) {
  final r = PictureRecorder();
  game.render(Canvas(r));
  r.endRecording().dispose();
}

/// Put [f] down on the floor at [x] (in the water there): it falls in on the next frame.
void dropIn(FighterGame game, Fighter f, double x) {
  f.position.setValues(x, game.floorY);
  game.update(dt);
}

void main() {
  // (These time the floating and burning in game seconds; the KO slow motion, Task 9.1, is checked on its own.)
  setUp(() => CameraFx.slowMotionOn = false);
  tearDown(() => CameraFx.slowMotionOn = true);
  testWithGame<FighterGame>('a sea KO: SPLASH, a little under, then lying on its back at the water line within 1 s, bobbing a few px and drifting', newGame, (game) async {
    await game.ready();
    final ship = Arenas.byId('ship');
    fightOn(game, ship);
    final sea = ship.layout.sea.firstWhere((w) => !w.lava && w.width > 400);
    final f = game.p2;
    dropIn(game, f, (sea.left + sea.right) / 2);
    expect((f.state, f.koCause, f.fellInSea, f.floats), (FighterState.defeated, KoCause.sea, true, true));
    final surface = game.floorY + Sea.surfaceDrop;
    var deepest = 0.0;
    for (var t = 0.0; t < 1; t += dt) {
      game.update(dt);
      if (f.floatT <= Fighter.floatSinkTime) deepest = max(deepest, f.floatPlacement.$1.dy - (f.position.y - f.size.y / 2));
      if (t > 0.5) drawFrame(game);
    }
    expect(deepest, closeTo(Fighter.floatSinkDepth, 2)); // (it went a little under first)
    expect(f.floatingFlat, isTrue);
    final (centre, angle) = f.floatPlacement;
    expect(angle.abs(), closeTo(pi / 2, 1e-9)); // lying flat: a quarter turn
    expect(angle, f.facingRight ? -pi / 2 : pi / 2); // on its back (its front turned up)
    expect((centre.dy - surface).abs(), lessThanOrEqualTo(Fighter.floatDepth + Fighter.floatBob + 0.5));
    // Bobbing and drifting on the waves until the round ends: y moves, but stays within a few px of the surface.
    final ys = <double>[], xs = <double>[];
    for (var t = 0.0; t < 3 && game.match.phase == MatchPhase.roundOver; t += dt) {
      game.update(dt);
      if (!f.floats) break; // (the next round has begun)
      final (c, a) = f.floatPlacement;
      ys.add(c.dy);
      xs.add(c.dx);
      expect(a.abs(), closeTo(pi / 2, 1e-9));
    }
    expect(ys.length, greaterThan(30)); // (the rest of the round over: MatchController.roundOverTime)
    expect(ys.reduce(max) - ys.reduce(min), greaterThan(0.5)); // (it bobs)
    expect(ys.every((y) => (y - surface).abs() <= Fighter.floatDepth + Fighter.floatBob + 0.5), isTrue);
    expect(xs.reduce(max) - xs.reduce(min), inInclusiveRange(0.2, 2 * Fighter.floatDrift + 0.5)); // (a few px sideways)
    // And over a longer float (the deciding round's knockout stays up longer), the full bob.
    final long = [for (var t = 0.0; t < 3; t += dt) () { f.floatT += dt; return f.floatPlacement.$1.dy; }()];
    expect(long.reduce(max) - long.reduce(min), greaterThan(1.5 * Fighter.floatBob));
    expect(f.sunk, 0); // (it doesn't sink out of sight any more)
  });

  testWithGame<FighterGame>('falling in right at the edge of the water: lying, it drifts into the water (not over the floor)', newGame, (game) async {
    await game.ready();
    final ship = Arenas.byId('ship');
    fightOn(game, ship);
    final sea = ship.layout.sea.firstWhere((w) => !w.lava && w.width > 400);
    final f = game.p2;
    dropIn(game, f, sea.left + Fighter.edgeGrip + 5); // (just past the grip: in)
    expect(f.floats, isTrue);
    for (var t = 0.0; t < 1.5; t += dt) {
      game.update(dt);
    }
    final c = f.floatPlacement.$1;
    expect(c.dx - f.size.y / 2, greaterThanOrEqualTo(sea.left - Fighter.floatDrift - 0.5)); // its whole length over the water
    expect(c.dx + f.size.y / 2, lessThanOrEqualTo(sea.right + Fighter.floatDrift + 0.5));
  });

  testWithGame<FighterGame>('a lava KO floats flat within 1 s, scorching, then burns away: gone (only fading flakes) before the next round', newGame, (game) async {
    await game.ready();
    final volcano = Arenas.byId('volcano');
    fightOn(game, volcano);
    final lava = volcano.layout.sea.firstWhere((w) => w.lava && w.width > 300);
    final f = game.p2;
    dropIn(game, f, (lava.left + lava.right) / 2);
    expect((f.fellInSea, f.floats, f.inLava, f.koCause), (true, true, true, KoCause.sea));
    for (var t = 0.0; t < 1; t += dt) {
      game.update(dt);
    }
    expect(f.floatingFlat, isTrue);
    expect(f.floatPlacement.$2.abs(), closeTo(pi / 2, 1e-9)); // on its back, like the sea float
    expect(f.scorch, greaterThan(0.5)); // (scorching)
    expect(f.burned, 0);
    drawFrame(game);
    var sawBurning = false, goneAt = -1.0;
    for (var t = 1.0; game.match.phase == MatchPhase.roundOver && f.floats; t += dt) {
      game.update(dt);
      if (f.burned > 0 && !f.burnedAway) sawBurning = true;
      if (f.burnedAway && goneAt < 0) goneAt = t;
      if (sawBurning) drawFrame(game);
    }
    expect(sawBurning, isTrue);
    expect(goneAt, greaterThan(0), reason: 'never burned away before the next round');
    expect(goneAt, lessThan(MatchController.waterRoundOverTime)); // (fully gone before the next round)
    expect(f.sunk, 0);
  });

  test('the lava burn: scorching from the start of the float, burning away after it, then nothing drawn (its flakes go after flakeLife)', () {
    expect((Fighter.lavaFloatTime, Fighter.burnTime), (1.0, 0.45));
    final gone = Fighter.floatSinkTime + Fighter.floatRiseTime + Fighter.lavaFloatTime + Fighter.burnTime;
    expect(gone, lessThan(MatchController.waterRoundOverTime)); // (gone before the next round)
    expect(FighterGame.flakeLife, lessThan(MatchController.waterRoundOverTime - (gone - Fighter.burnTime) + 0.3));
  });

  testWithGame<FighterGame>('the next round starts 3.0 s after a sea or lava KO, 2.4 s after any other (plus the KO slow motion real time)', newGame, (game) async {
    await game.ready();
    double pause(Arena a, void Function() ko) {
      fightOn(game, a);
      ko();
      expect(game.match.phase, MatchPhase.roundOver);
      var t = 0.0;
      while (game.match.phase == MatchPhase.roundOver) {
        game.update(dt);
        t += dt;
        expect(t, lessThan(5));
      }
      return t;
    }

    final ship = Arenas.byId('ship'), volcano = Arenas.byId('volcano');
    final sea = ship.layout.sea.firstWhere((w) => !w.lava && w.width > 400);
    final lava = volcano.layout.sea.firstWhere((w) => w.lava && w.width > 300);
    CameraFx.slowMotionOn = true; // (with the KO slow motion: it adds its own real time, CameraFx.slowExtra)
    expect(pause(ship, () => dropIn(game, game.p2, (sea.left + sea.right) / 2)), closeTo(MatchController.waterRoundOverTime + CameraFx.slowExtra, 0.1));
    expect(pause(volcano, () => dropIn(game, game.p2, (lava.left + lava.right) / 2)), closeTo(MatchController.waterRoundOverTime + CameraFx.slowExtra, 0.1));
    expect(pause(ship, () {
      game.p2.takeHit(cause: KoCause.punch);
      game.update(dt);
    }), closeTo(MatchController.roundOverTime + CameraFx.slowExtra, 0.15));
    expect((MatchController.roundOverTime, MatchController.waterRoundOverTime), (2.4, 3.0));
  });

  testWithGame<FighterGame>('nothing is left over next round: the next round starts with nobody floating', newGame, (game) async {
    await game.ready();
    final ship = Arenas.byId('ship');
    fightOn(game, ship);
    final sea = ship.layout.sea.firstWhere((w) => !w.lava && w.width > 400);
    dropIn(game, game.p2, (sea.left + sea.right) / 2);
    expect(game.p2.floats, isTrue);
    for (var t = 0.0; t < 15 && game.match.phase != MatchPhase.countdown; t += dt) {
      game.update(dt);
    }
    expect(game.match.phase, MatchPhase.countdown); // (the next round)
    for (final f in [game.p1, game.p2]) {
      expect((f.floats, f.floatT, f.floatSea, f.fellInSea, f.sunk), (false, 0, null, false, 0));
      expect(f.state, isNot(FighterState.defeated));
    }
  });
}
