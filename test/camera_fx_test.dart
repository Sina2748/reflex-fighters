import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/camera_fx.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/follow_camera.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/rumble.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/stations.dart';
import 'package:reflex_fighters/game/test_lab.dart';

import 'support/menu_pick.dart';

// Task 9.1: the dramatic camera: trauma shake, kick, zoom punches, KO slow motion, flash and dark edge, the final 10
// seconds, the match point intro, SCREEN SHAKE, and controller rumble.

const dt = 1 / 60;

final played = <String>[];
double soundTime = 0; // (the sounds' clock: game time, so a tick a second apart isn't "too soon" in a fast test)
final rumbles = <(int, double, double, int)>[];
final stopped = <int>[];

/// A game whose sounds record what plays, with two controllers plugged in (pad 0 plays P1, pad 1 P2) and a fake rumble.
FighterGame newGame() {
  played.clear();
  rumbles.clear();
  stopped.clear();
  return FighterGame(
    sounds: Sounds(player: (file, volume) async => played.add(file), loader: (_) async {}, exists: (f) async => f == 'ui_move.mp3', clock: () => soundTime),
    gamepads: Gamepads(reader: () => const [PadSnapshot(index: 0, buttons: [false]), PadSnapshot(index: 1, buttons: [false])]),
    rumble: Rumble(player: (pad, strong, weak, ms) => rumbles.add((pad, strong, weak, ms)), stopper: stopped.add, hasFocus: () => true),
  );
}

void run(FighterGame game, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    tick(game);
  }
}

void tick(FighterGame game) {
  soundTime += dt;
  game.update(dt);
}

/// From the title into a 2 PLAYERS round on The Desk (2400 x 1350: fully zoomed out it fills the screen exactly), past its countdown.
Future<void> fight(FighterGame game) async {
  await game.ready();
  game.match.pinnedArena = Arena.desk; // (every round there)
  await game.sounds.preload();
  game.sounds.unlock();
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

/// The part of the world the real camera shows now (no tilt counted: it is tiny).
Rect shown(FighterGame game) {
  final v = game.camera.viewfinder;
  return Rect.fromCenter(center: Offset(v.position.x, v.position.y), width: FollowCamera.viewWidth / v.zoom, height: FollowCamera.viewHeight / v.zoom);
}

void main() {
  group('trauma', () {
    test('events add up and cap at 1; punches drain at 1.5 a second, blasts (their own pool) at 1.0; the shake is both squared times 40 px', () {
      final fx = CameraFx(random: Random(1));
      fx.event(CameraEvent.hit);
      expect(fx.trauma, closeTo(0.35, 1e-9));
      expect(fx.blastTrauma, 0);
      expect(fx.shakeSize, closeTo(0.35 * 0.35 * CameraFx.maxShake, 1e-9));
      fx.event(CameraEvent.hit);
      fx.event(CameraEvent.hit);
      expect(fx.trauma, 1); // capped
      fx.event(CameraEvent.blastMiss);
      expect(fx.blastTrauma, closeTo(0.6, 1e-9));
      expect(fx.shake, 1); // (both together: at most 1)
      fx.event(CameraEvent.missileBlast);
      expect(fx.blastTrauma, 1); // capped
      expect(fx.shakeSize, CameraFx.maxShake);
      fx.update(0.2);
      expect(fx.trauma, closeTo(1 - 0.3, 1e-9));
      expect(fx.blastTrauma, closeTo(1 - 0.2, 1e-9));
      fx.update(0.6);
      expect(fx.trauma, 0);
      expect(fx.blastTrauma, closeTo(0.2, 1e-9)); // (the boom still rumbling on...)
      fx.update(0.21);
      expect((fx.shake, fx.shakeSize, fx.shakeOffset, fx.tilt), (0, 0, Offset.zero, 0)); // (...gone after 1 s)
      expect((CameraFx.traumaDrain, CameraFx.blastDrain, CameraFx.maxShake), (1.5, 1.0, 40));
      expect(CameraFx.maxTilt, closeTo(2.5 * pi / 180, 1e-12));
    });

    test('the shake moves smoothly (no jump from one frame to the next), up to its size each way, with a small tilt', () {
      final fx = CameraFx(random: Random(2))..trauma = 1;
      var last = fx.shakeOffset;
      var biggest = 0.0, tilt = 0.0;
      for (var i = 0; i < 60; i++) {
        fx
          ..trauma = 1
          ..update(1 / 120);
        final now = fx.shakeOffset;
        expect((now - last).distance, lessThan(CameraFx.maxShake * 2 * pi * CameraFx.shakeHz / 120 * 1.6)); // (a smooth wave's step)
        biggest = max(biggest, max(now.dx.abs(), now.dy.abs()));
        tilt = max(tilt, fx.tilt.abs());
        last = now;
      }
      expect(biggest, lessThanOrEqualTo(CameraFx.maxShake + 1e-9));
      expect(biggest, greaterThan(CameraFx.maxShake * 0.5));
      expect(tilt, lessThanOrEqualTo(CameraFx.maxTilt + 1e-12));
      expect(tilt, greaterThan(0));
    });

    test('each listed event has its trauma; a far blast shakes less, none from 1600 px, but one on screen at least half; the demo gets 60%', () {
      expect({for (final e in CameraEvent.values) e: CameraFx.traumaFor(e)}, {
        CameraEvent.hit: 0.35, CameraEvent.koHit: 0.25, CameraEvent.block: 0.12, CameraEvent.shove: 0.2, //
        CameraEvent.dashIntoWall: 0.15, CameraEvent.wallHit: 0.15, CameraEvent.wallBreak: 0.45, CameraEvent.blast: 0.9,
        CameraEvent.blastMiss: 0.6, CameraEvent.airStrikeBlast: 0.85, CameraEvent.droneBlast: 0.45, CameraEvent.missileBlast: 1.0, CameraEvent.boothBreak: 0.9,
        CameraEvent.highLanding: 0.15, CameraEvent.spring: 0.1, CameraEvent.fireCatches: 0.4, CameraEvent.splash: 0.2,
      });
      expect([for (final e in CameraEvent.values) if (CameraFx.isBlast(e)) e],
          [CameraEvent.blast, CameraEvent.blastMiss, CameraEvent.airStrikeBlast, CameraEvent.droneBlast, CameraEvent.missileBlast, CameraEvent.boothBreak, CameraEvent.fireCatches]);
      final near = CameraFx()..event(CameraEvent.blast, at: const Offset(100, 0), viewCentre: Offset.zero);
      final mid = CameraFx()..event(CameraEvent.blast, at: const Offset(1200, 0), viewCentre: Offset.zero);
      final far = CameraFx()..event(CameraEvent.blast, at: const Offset(1600, 0), viewCentre: Offset.zero);
      expect(near.blastTrauma, greaterThan(mid.blastTrauma));
      expect(mid.blastTrauma, closeTo(0.9 * 0.25, 1e-9));
      expect(far.blastTrauma, 0);
      // On screen (however far from the middle of the view): at least half its full amount.
      final onScreen = CameraFx()..event(CameraEvent.blast, at: const Offset(1200, 0), viewCentre: Offset.zero, onScreen: true);
      expect(onScreen.blastTrauma, closeTo(0.9 * 0.5, 1e-9));
      final close = CameraFx()..event(CameraEvent.blast, at: const Offset(100, 0), viewCentre: Offset.zero, onScreen: true);
      expect(close.blastTrauma, closeTo(near.blastTrauma, 1e-9)); // (closer than that: the usual amount)
      final demo = CameraFx()
        ..demo = true
        ..event(CameraEvent.hit);
      expect(demo.trauma, closeTo(0.35 * 0.6, 1e-9));
      final saw = CameraFx()..holdTrauma(CameraFx.sawRumble);
      expect(saw.trauma, CameraFx.sawRumble);
      saw.holdTrauma(CameraFx.sawRumble); // (kept at least that: not added up)
      expect(saw.trauma, CameraFx.sawRumble);
    });

    test('SCREEN SHAKE OFF: no offset, kick, tilt, zoom punch or white flash for any event; LOW: half the trauma, no tilt or punch', () {
      final off = CameraFx()..level = ShakeLevel.off;
      final low = CameraFx()..level = ShakeLevel.low;
      for (final fx in [off, low]) {
        for (final e in CameraEvent.values) {
          fx.event(e);
        }
        fx
          ..kick(const Offset(1, 0), CameraFx.blastKick)
          ..punch(CameraFx.koPunch)
          ..flash()
          ..update(0.01);
      }
      expect((off.shake, off.shakeOffset, off.kickOffset, off.tilt, off.punchNow, off.flashAlpha), (0, Offset.zero, Offset.zero, 0, 0, 0));
      expect((off.blastHitStop(caught: true), off.blastHitStop(caught: false), low.blastHitStop(caught: true)), (0, 0, 0)); // (no blast hit stop)
      expect((CameraFx().blastHitStop(caught: true), CameraFx().blastHitStop(caught: false)), (0.07, 0.04));
      expect((CameraFx()..demo = true).blastHitStop(caught: true), 0); // (nor in the demo)
      expect(off.vignetteNow, greaterThan(0)); // (the dark edge can stay)
      expect((low.tilt, low.punchNow), (0, 0));
      expect(low.kickOffset.distance, greaterThan(0));
      final half = CameraFx()..level = ShakeLevel.low;
      half.event(CameraEvent.hit);
      expect(half.trauma, closeTo(0.35 / 2, 1e-9));
      half.event(CameraEvent.blast);
      expect(half.blastTrauma, closeTo(0.9 / 2, 1e-9));
      expect(ShakeLevel.values.map((l) => l.label), ['OFF', 'LOW', 'FULL']);
    });

    test('the kick pushes the view along the force and springs back over about 0.25 s', () {
      final fx = CameraFx()..kick(const Offset(-3, 0), CameraFx.punchKick);
      expect(fx.kickOffset, const Offset(-CameraFx.punchKick, 0));
      fx.update(CameraFx.kickBack);
      expect(fx.kickOffset.distance, lessThan(CameraFx.punchKick * 0.06));
    });

    test('a zoom punch goes in over 0.06 s and back over 0.35 s', () {
      final fx = CameraFx()..punch(CameraFx.blastPunch);
      fx.update(CameraFx.punchIn);
      expect(fx.punchNow, closeTo(CameraFx.blastPunch, 1e-9));
      fx.update(CameraFx.punchOut);
      expect(fx.punchNow, 0);
    });

    test('zoomKeeping: a punch at the far ends of the world can\'t push a fighter out of view', () {
      const a = Rect.fromLTWH(60, 1100, 60, 120), b = Rect.fromLTWH(2280, 1100, 60, 120);
      final z = CameraFx.zoomKeeping(const Offset(1200, 675), [a, b], 0.5);
      expect(z, greaterThanOrEqualTo(0.5));
      final halfW = FollowCamera.viewWidth / z / 2;
      expect(1200 - halfW, lessThanOrEqualTo(a.left - CameraFx.keepInView / z + 1e-6));
      expect(1200 + halfW, greaterThanOrEqualTo(b.right + CameraFx.keepInView / z - 1e-6));
    });
  });

  group('in the game', () {
    testWithGame<FighterGame>('a punch, a blast, a booth breaking add their trauma; a chainsaw cutting keeps it at 0.12', newGame, (game) async {
      await fight(game);
      game.fx.clear();
      game.p2.takeHit(); // (as a landed punch knocks out)
      game.match.onHit!(game.p2);
      expect(game.fx.trauma, closeTo(0.35 + 0.25, 1e-9));
      game.fx.clear();
      final c = game.followCamera.centre;
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = c.dx..y = c.dy, [game.p2]);
      expect(game.fx.blastTrauma, closeTo(0.9, 1e-9));
      game.fx.clear();
      final booth = StationState(Station(kind: StationKind.missile, x: c.dx), const []);
      game.match.stations.onStrike!(booth, true);
      final at = booth.station.rect(game.floorY).center; // (it shakes less the further from the view's middle; on screen, at least half)
      expect(game.fx.blastTrauma, closeTo(0.9 * CameraFx.distanceShare(at, c, onScreen: game.followCamera.visible.contains(at)), 1e-9));
      game.fx.clear();
      game.fx.holdTrauma(CameraFx.sawRumble);
      expect(game.fx.trauma, CameraFx.sawRumble);
    });

    testWithGame<FighterGame>('Task 10.3: a blast on screen far from the fighters still shakes at least half its full amount; off screen it fades', newGame, (game) async {
      await fight(game);
      game.p1.position.x = game.arena.layout.minX;
      game.p2.position.x = game.arena.layout.minX + 200; // (both at the left end)
      run(game, 3);
      game.fx.clear();
      final v = game.followCamera.visible, c = game.followCamera.centre;
      final corner = Offset(v.right - 10, v.top + 10); // (on screen, far from the fighters and the view's middle)
      expect(CameraFx.distanceShare(corner, c), lessThan(0.5));
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = corner.dx..y = corner.dy, const []);
      expect(game.fx.blastTrauma, closeTo(CameraFx.traumaFor(CameraEvent.blastMiss) * 0.5, 1e-9));
      game.fx.clear();
      final off = Offset(v.right + 400, c.dy); // (off screen)
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = off.dx..y = off.dy, const []);
      expect(game.fx.blastTrauma, closeTo(CameraFx.traumaFor(CameraEvent.blastMiss) * CameraFx.distanceShare(off, c), 1e-9));
      expect(game.fx.blastTrauma, lessThan(CameraFx.traumaFor(CameraEvent.blastMiss) * 0.5));
      expect(game.fx.flashAlpha, 0); // (off screen: no flash, no hit stop)
    });

    testWithGame<FighterGame>('Task 10.3: blast hit stop: 0.07 s when it catches a fighter, 0.04 s for any other on screen; none in the demo', newGame, (game) async {
      await fight(game);
      final c = game.followCamera.centre;
      game.match.hitStopLeft = 0;
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = c.dx..y = c.dy - 300, const []); // (on screen, caught nobody)
      expect(game.match.hitStopLeft, CameraFx.blastStop);
      expect(game.fx.flashAlpha, closeTo(CameraFx.blastFlash, 1e-9)); // (a flash on every blast on screen)
      game.match.hitStopLeft = 0;
      game.match.onMineBurst!(Mine.placedBy(game.p2), [game.p2]); // (under p2)
      expect(game.match.hitStopLeft, CameraFx.blastCatchStop);
      expect(game.fx.flashAlpha, closeTo(CameraFx.flashPeak, 1e-9));
      final frozenX = game.p1.position.x;
      game.p1.input.left = true;
      game.update(dt);
      expect(game.p1.position.x, frozenX); // (frozen)
      game.p1.input.left = false;
      // The demo: no hit stop from blasts.
      game.match.hitStopLeft = 0;
      game.fx.demo = true;
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = c.dx..y = c.dy, [game.p2]);
      expect(game.match.hitStopLeft, 0);
      game.fx.demo = false;
    });

    testWithGame<FighterGame>('Task 10.3: SCREEN SHAKE OFF: a blast gives no shake, kick, zoom, flash or hit stop (the shockwave ring stays; the rumble has its own setting now); LOW: half, no hit stop', newGame, (game) async {
      await fight(game);
      game.shakeLevel = ShakeLevel.off;
      rumbles.clear();
      game.match.hitStopLeft = 0;
      final rings = game.world.children.where((c) => c.runtimeType.toString() == '_Shockwave').length;
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = game.p2.body.center.dx..y = game.p2.body.center.dy, [game.p2]);
      expect((game.fx.shake, game.fx.shakeOffset, game.fx.kickOffset, game.fx.punchNow, game.fx.flashAlpha, game.match.hitStopLeft), (0, Offset.zero, Offset.zero, 0, 0, 0));
      expect(rumbles, isNotEmpty); // (CONTROLLER RUMBLE is its own setting: SCREEN SHAKE OFF doesn't stop it)
      game.update(dt);
      expect(game.world.children.where((c) => c.runtimeType.toString() == '_Shockwave').length, rings + 1);
      game.shakeLevel = ShakeLevel.low;
      game.fx.clear();
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = game.p2.body.center.dx..y = game.p2.body.center.dy, const []);
      expect(game.fx.blastTrauma, greaterThan(0));
      expect(game.fx.blastTrauma, lessThanOrEqualTo(CameraFx.traumaFor(CameraEvent.blastMiss) / 2 + 1e-9));
      expect((game.fx.punchNow, game.match.hitStopLeft), (0, 0));
      game.shakeLevel = ShakeLevel.full;
    });

    testWithGame<FighterGame>('Task 10.3: every blast type makes a shockwave ring, rumbles every on-screen fighter for 0.4 s, and can be replayed from the Test Lab', newGame, (game) async {
      await fight(game);
      expect(TestLab.cameraFxNames,
          ['punch', 'block', 'grenade blast', 'grenade miss', 'mine blast', 'air strike', 'missile blast', 'booth breaks', 'fire catches', 'wall breaks', 'KO slow-mo']);
      rumbles.clear();
      final c = game.followCamera.centre;
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = c.dx..y = c.dy - 300, const []); // (caught nobody, on screen)
      expect({for (final r in rumbles) r.$1}, {0, 1}); // (both players' pads)
      expect(rumbles.every((r) => r.$4 == 400), isTrue);
      game.update(dt);
      expect(game.world.children.where((c) => c.runtimeType.toString() == '_Shockwave'), isNotEmpty);
      run(game, CameraFx.ringTime + 0.1);
      expect(game.world.children.where((c) => c.runtimeType.toString() == '_Shockwave'), isEmpty); // (gone after 0.25 s)
    });

    testWithGame<FighterGame>('fully zoomed out, a blast still moves the view (it zooms in just enough), never past the world', newGame, (game) async {
      await fight(game);
      game.p1.position.x = game.arena.layout.minX;
      game.p2.position.x = game.arena.layout.maxX;
      run(game, 3); // (the camera glides right out)
      expect(game.followCamera.zoom, closeTo(game.followCamera.lowestZoom, 0.01));
      final still = shown(game);
      game.fx.event(CameraEvent.missileBlast);
      var moved = 0.0;
      for (var i = 0; i < 20; i++) {
        game.update(dt);
        final s = shown(game);
        moved = max(moved, (s.center - still.center).distance);
        final w = Rect.fromLTWH(0, 0, game.arena.width, game.arena.height);
        expect(w.inflate(1).contains(s.topLeft) && w.inflate(1).contains(s.bottomRight), isTrue, reason: 'showed $s');
      }
      expect(moved, greaterThan(5));
    });

    testWithGame<FighterGame>('zoom punches and the slow motion never push a fighter out of view (both at opposite ends)', newGame, (game) async {
      await fight(game);
      game.p1.position.x = game.arena.layout.minX;
      game.p2.position.x = game.arena.layout.maxX;
      run(game, 3);
      game.fx
        ..level = ShakeLevel.full
        ..punch(CameraFx.koPunch)
        ..slowMotion(game.p2.body.center);
      for (var i = 0; i < 40; i++) {
        game.fx.trauma = 0; // (only the punch and the slow motion here)
        game.update(dt);
        final s = shown(game);
        for (final f in [game.p1, game.p2]) {
          expect(s.inflate(1).contains(f.body.topLeft) && s.inflate(1).contains(f.body.bottomRight), isTrue, reason: 'frame $i: $s, body ${f.body}');
        }
      }
    });

    testWithGame<FighterGame>('KO slow motion: only on a round\'s deciding knockout, 30% for 0.45 s of real time then back over 0.2 s; the result is the same', newGame, (game) async {
      await fight(game);
      game.p2.takeHit();
      game.update(dt);
      expect(game.match.phase, MatchPhase.roundOver);
      expect(game.match.lastRoundWinner, 1);
      expect(game.fx.slowing, isTrue);
      expect(game.fx.timeScale, CameraFx.slowSpeed);
      var t = dt;
      while (game.fx.slowing) {
        game.update(dt);
        t += dt;
      }
      expect(t, closeTo(CameraFx.slowTime + CameraFx.slowRamp, 2 * dt));
      expect(game.fx.timeScale, 1);
      expect((game.match.lastRoundWinner, game.match.p1Wins, game.match.p2Wins), (1, 1, 0)); // unchanged
      // A time-out: no slow motion.
      run(game, MatchController.roundOverTime + 0.1);
      run(game, MatchController.countdownTime + 0.1);
      game.match.roundTimeLeft = 0.01;
      game.update(dt);
      expect(game.match.phase, MatchPhase.roundOver);
      expect(game.fx.slowing, isFalse);
    });

    testWithGame<FighterGame>('a deciding KO zooms in gently: no jump from frame to frame, at most 6% closer, eased in over 0.35 s', newGame, (game) async {
      await fight(game);
      game.fx.level = ShakeLevel.low; // (no shake on top: only the slow motion's zoom here)
      final base = game.followCamera.zoom;
      game.p2.takeHit();
      var last = game.camera.viewfinder.zoom, biggestStep = 0.0, peak = 0.0, peakAt = 0.0;
      for (var t = 0.0; t < 1.2; t += dt) {
        game.fx.trauma = 0;
        game.update(dt);
        final z = game.camera.viewfinder.zoom / game.followCamera.zoom;
        biggestStep = max(biggestStep, (game.camera.viewfinder.zoom - last).abs() / base);
        if (z > peak) (peak, peakAt) = (z, t);
        last = game.camera.viewfinder.zoom;
      }
      expect(peak, lessThanOrEqualTo(1 + CameraFx.slowZoom + 1e-6));
      expect(peak, greaterThan(1.03));
      expect(peakAt, greaterThan(CameraFx.slowCamIn - 0.05)); // (not all at once)
      expect(biggestStep, lessThan(0.006)); // (under 0.6% a frame)
      expect((CameraFx.slowZoom, CameraFx.slowPull, CameraFx.slowCamIn, CameraFx.slowCamOut), (0.06, 0.2, 0.35, 0.45));
    });

    testWithGame<FighterGame>('the flash and dark edge: a big blast and a deciding KO; not a block; no white flash with SCREEN SHAKE OFF', newGame, (game) async {
      await fight(game);
      game.match.onBlock!(game.p1.body.center);
      expect((game.fx.flashAlpha, game.fx.vignetteNow), (0, 0));
      game.match.onBurst!(Bomb.thrownAt(game.p1, 300)..x = game.p2.body.center.dx..y = game.p2.body.center.dy, const []);
      game.update(dt / 4);
      expect(game.fx.flashAlpha, greaterThan(0)); // (near a fighter, though it caught nobody)
      game.fx.clear();
      game.shakeLevel = ShakeLevel.off;
      game.p2.takeHit();
      for (var i = 0; i < 10 && game.match.phase != MatchPhase.roundOver; i++) {
        game.update(dt); // (past the blast's hit stop)
      }
      game.update(dt); // (the edge fades in from 0)
      expect(game.fx.flashAlpha, 0);
      expect(game.fx.vignetteNow, greaterThan(0));
      expect(game.fx.slowing, isTrue); // (the slow motion stays with SCREEN SHAKE OFF)
      game.shakeLevel = ShakeLevel.full;
    });

    testWithGame<FighterGame>('the final 10 s: the creep-in starts at 10 s and never hides a fighter, 5 ticks play, all ends with the round', newGame, (game) async {
      await fight(game);
      game.fx.trauma = 0;
      game.match.roundTimeLeft = 10.3;
      run(game, 0.2);
      final normal = game.followCamera.zoom;
      expect(game.camera.viewfinder.zoom, closeTo(normal, 1e-6));
      played.clear();
      for (var t = 0.0; t < 10.1 && game.match.phase == MatchPhase.fighting; t += dt) {
        game.p1.input.clear();
        game.p2.input.clear();
        tick(game);
        final s = shown(game);
        for (final f in [game.p1, game.p2]) {
          expect(s.inflate(1).contains(f.body.topLeft) && s.inflate(1).contains(f.body.bottomRight), isTrue);
        }
        if (game.match.roundTimeLeft < 1 && game.match.phase == MatchPhase.fighting) {
          expect(game.camera.viewfinder.zoom, greaterThan(game.followCamera.zoom * 1.04));
        }
      }
      expect(game.match.phase, MatchPhase.roundOver); // a time-out
      expect(played.where((f) => f == 'ui_move.mp3').length, CameraFx.ticks);
      run(game, 0.5);
      expect(game.camera.viewfinder.zoom, closeTo(game.followCamera.zoom, 1e-6)); // over with the round
      expect(CameraFx.timerScaleFor(20), 1);
      expect(CameraFx.timerScaleFor(4.999), closeTo(1 + CameraFx.timerPulse, 0.01));
      expect((CameraFx.timerYellowFor(4.9), CameraFx.timerYellowFor(4.2), CameraFx.timerYellowFor(12)), (true, false, false));
    });

    testWithGame<FighterGame>('rumble: the right pad gets each effect; none with CONTROLLER RUMBLE OFF, full strength with it ON whatever SCREEN SHAKE says; a pause stops it all', newGame, (game) async {
      await fight(game);
      game.update(dt);
      rumbles.clear();
      game.match.onHit!(game.p2); // P1 (pad 0) landed a hit on P2 (pad 1)
      expect(rumbles.map((r) => r.$1).toSet(), {0, 1});
      expect(rumbles.firstWhere((r) => r.$1 == 1).$4, (Rumble.hit.seconds * 1000).round());
      expect(rumbles.firstWhere((r) => r.$1 == 0).$4, (Rumble.landed.seconds * 1000).round());
      // A pause stops everything.
      game.flow.handleKey(FlowKey.back);
      game.update(dt);
      expect(game.flow.screen, Screen.paused);
      expect(stopped, containsAll([0, 1]));
      expect(game.rumble.rumbling, isEmpty);
      // CONTROLLER RUMBLE OFF: nothing.
      game.flow.handleKey(FlowKey.back);
      game.update(dt);
      rumbles.clear();
      game.rumbleOn = false;
      game.rumble.allowed = true;
      game.rumble.play([0], Rumble.ko);
      expect(rumbles, isEmpty);
      // ON: full strength, even with SCREEN SHAKE LOW (it no longer follows it).
      game.rumbleOn = true;
      game.shakeLevel = ShakeLevel.low;
      game.rumble.allowed = true;
      game.rumble.play([0], Rumble.ko);
      expect(rumbles.single.$2, closeTo(Rumble.ko.strong, 1e-9));
      game.shakeLevel = ShakeLevel.full;
    });

    testWithGame<FighterGame>('the demo never rumbles', newGame, (game) async {
      await game.ready();
      run(game, 40); // (the title's demo starts and plays)
      expect(game.flow.demoRunning, isTrue);
      expect(rumbles, isEmpty);
    });
  });

  group('rumble rules', () {
    test('a weaker rumble doesn\'t cut a stronger one short; the page losing focus stops it; never throws', () {
      final got = <(int, double)>[];
      var focus = true;
      final r = Rumble(player: (pad, s, w, ms) => got.add((pad, s)), stopper: (_) => throw StateError('no pad'), hasFocus: () => focus)
        ..allowed = true;
      r.play([3], Rumble.ko);
      r.play([3], Rumble.block); // (weaker, while the KO one runs)
      expect(got, [(3, Rumble.ko.strong)]);
      r.blastNear([2], 250);
      expect(got.last.$1, 2);
      expect(got.last.$2, lessThan(Rumble.blast.strong));
      r.blastNear([4], Rumble.blastReach + 10); // (far, but on screen, as the game asks: still a little)
      expect(got.last.$1, 4);
      expect(got.last.$2, closeTo(Rumble.blast.strong * Rumble.blastMinShare * 0.8, 1e-9));
      focus = false;
      r.update(dt); // (stopping throws inside: it's caught)
      expect(r.rumbling, isEmpty);
      r.play([3], Rumble.ko);
      expect(got.length, 3); // nothing while the page isn't focused (the KO, the near blast, the far one)
      final keyboard = Rumble(player: (pad, s, w, ms) => got.add((pad, s)))..allowed = true;
      keyboard.play(const [], Rumble.ko); // (a keyboard player has no pads)
      expect(got.length, 3);
    });
  });

  group('every round starts the normal way (no match point intro)', () {
    MatchController match() => MatchController(
        Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 1230)),
        Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: false, startPosition: Vector2(1600, 1230)),
        random: Random(1));
    void step(MatchController m, double s) {
      for (var t = 0.0; t < s - 1e-9; t += dt) {
        m.update(dt);
      }
    }

    test('a round that can end the match (2 PLAYERS) starts like any other: ROUND 2, FIGHT!, the fighters move', () {
      final m = match()..start(GameMode.twoPlayer);
      var readies = 0;
      m.onCountdownStart = () => readies++;
      expect(m.banner, 'ROUND 1');
      step(m, MatchController.countdownTime + dt);
      m.p2.takeHit();
      step(m, MatchController.roundOverTime + MatchController.hitStopTime + 2 * dt);
      expect((m.phase, m.p1Wins, m.banner, readies), (MatchPhase.countdown, 1, 'ROUND 2', 1)); // (one round from the match)
      step(m, MatchController.countdownTime / 2 + dt);
      expect(m.banner, 'FIGHT!');
      step(m, MatchController.countdownTime / 2);
      expect(m.phase, MatchPhase.fighting); // (the same countdown: no longer pause first)
      final x = m.p1.position.x;
      m.p1.input.right = true;
      step(m, 0.2);
      expect(m.p1.position.x, greaterThan(x));
    });
  });

  group('the camera at the start of every round', () {
    /// The normal framing of [fighters]: a fresh camera snapped to them, as the game does when a round starts.
    (Offset, double) normal(FighterGame game, List<Fighter> fighters) {
      final cam = FollowCamera(worldWidth: game.arena.width, worldHeight: game.arena.height);
      final a = fighters.first.body, b = fighters.skip(1).map((f) => f.body).reduce((x, y) => x.expandToInclude(y));
      cam.snap(a, b);
      return (cam.centre, cam.zoom);
    }

    /// Run until a new round starts; returns on its first frame.
    void toNextRound(FighterGame game) {
      final before = game.match.roundsStarted;
      for (var t = 0.0; t < 10 && game.match.roundsStarted == before; t += dt) {
        tick(game);
      }
      expect(game.match.roundsStarted, before + 1);
    }

    testWithGame<FighterGame>('its first frame is the normal framing of the fighters: no glide from the last round, the KO slow motion or a zoom punch', newGame, (game) async {
      await fight(game);
      game.fx.level = ShakeLevel.full;
      for (final loser in [game.p2, game.p1]) { // round 2 (a match point), then round 3
        // Fighters at one side, then a KO there: the slow motion pulls in on it and the punch zooms in.
        loser.position.x = game.arena.layout.minX + 100;
        run(game, 0.5);
        loser.takeHit();
        tick(game);
        expect(game.fx.slowing, isTrue);
        game.fx.punch(CameraFx.koPunch);
        toNextRound(game);
        expect(game.match.phase, MatchPhase.countdown);
        expect(game.match.banner, startsWith('ROUND'));
        final (c, z) = normal(game, [game.p1, game.p2]);
        final v = game.camera.viewfinder;
        expect(v.position.x, closeTo(c.dx, 0.5), reason: 'round ${game.match.round}');
        expect(v.position.y, closeTo(c.dy, 0.5), reason: 'round ${game.match.round}');
        expect(v.zoom, closeTo(z, 1e-6), reason: 'round ${game.match.round}');
        expect((game.fx.slowing, game.fx.trauma, game.fx.punchNow), (false, 0.0, 0.0));
        run(game, MatchController.countdownTime + 0.1);
      }
    });
  });
}
