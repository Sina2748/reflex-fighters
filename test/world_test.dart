import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/test_lab.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/follow_camera.dart';
import 'package:reflex_fighters/game/gas.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'support/menu_pick.dart';

const dt = 1 / 60;
final world = ArenaLayout.standard;
const floor = worldFloorY;
final graph = LedgeGraph.of(world);

/// A fighter in the real world, on the floor at [x] (or standing on [on]).
Fighter make(double x, {Ledge? on, bool facingRight = true}) {
  final f = Fighter(
      color: const Color(0xFF000000),
      input: PlayerInput(),
      facingRight: facingRight,
      startPosition: Vector2(x, floor),
      arena: world);
  if (on != null) f.position.setValues(x, floor - on.height); // standing on top of it
  return f;
}

/// A keen CPU level, so tests don't wait on dice rolls.
const keen = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 1);

/// Somewhere on the floor far from [x], for a fighter who should stay out of the way.
double farFrom(double x) => x < worldWidth / 2 ? world.maxX : world.minX;

/// Let [brain] walk [me] towards [x] on [target] until it stands there (or [seconds] run out).
bool travelTo(CpuBrain brain, Fighter me, double x, Ledge? target, {double seconds = 8}) {
  final other = make(farFrom(me.position.x));
  for (var t = 0.0; t < seconds; t += dt) {
    if (!me.isAirborne && me.standingLedge == target && (me.position.x - x).abs() < 40) return true;
    brain.travel(me, x, target);
    me.step(dt, other);
  }
  return false;
}

void main() {
  group('the world', () {
    test('2400 x 1350 (the screen\'s shape), the floor 120 from the bottom, walls at both sides', () {
      expect((worldWidth, worldHeight, worldFloorY), (2400, 1350, 1230));
      expect(worldWidth / worldHeight, closeTo(FollowCamera.viewWidth / FollowCamera.viewHeight, 1e-9));
      expect((world.width, world.minX, world.maxX), (2400, Fighter.bodyWidth / 2, 2400 - Fighter.bodyWidth / 2));
    });

    test('the layout is the same mirrored left to right, so neither side has an advantage', () {
      bool mirrored(Ledge l) =>
          world.ledges.any((m) => m.centreX == worldWidth - l.centreX && m.width == l.width && m.height == l.height);
      expect(world.ledges.every(mirrored), isTrue);
      expect(world.barriers.single.centreX, worldWidth / 2);
    });

    test('ledges go up to 600 px above the floor and spread across the whole width', () {
      final heights = world.ledges.map((l) => l.height).toSet();
      expect(heights.reduce(max), ArenaLayout.topRow);
      expect(ArenaLayout.topRow, 600);
      expect(world.ledges.map((l) => l.left).reduce(min), lessThan(worldWidth * 0.15));
      expect(world.ledges.map((l) => l.right).reduce(max), greaterThan(worldWidth * 0.85));
      for (final l in world.ledges) {
        expect((l.left >= 0, l.right <= worldWidth), (true, true), reason: 'inside the walls');
      }
    });

    test('the fighters start 700 apart around the middle of the floor', () {
      expect(Arena.desk.p2StartX - Arena.desk.p1StartX, 700);
      expect((Arena.desk.p1StartX + Arena.desk.p2StartX) / 2, worldWidth / 2);
    });
  });

  group('reachability', () {
    test('a jump reaches about 195 px; the highest ledge it lands on is ~170 above', () {
      expect(LedgeGraph.jumpPeak, closeTo(195, 2));
      expect(LedgeGraph.climbHeight, closeTo(170, 2));
      expect(LedgeGraph.jumpReach(0), closeTo(280, 2)); // across the air at the same height
    });

    test('every ledge can be reached from the floor by jumps alone, and left by walking off ends alone', () {
      for (final l in world.ledges) {
        final up = graph.route(null, l, skipSprings: world.springs.toSet()); // (springs are tested in hazards_test.dart)
        expect(up, isNotNull, reason: 'no way up to the ledge at x ${l.centreX}, ${l.height} high');
        expect(up!.every((m) => m.isJump), isTrue);
        final down = graph.route(l, null);
        expect(down, isNotNull, reason: 'no way down from the ledge at x ${l.centreX}');
        expect(down!.every((m) => !m.isJump), isTrue);
      }
    });

    test('the CPU finds a chain of jumps to a top ledge and climbs it to the player', () {
      final top = world.ledges.firstWhere((l) => l.height == ArenaLayout.topRow);
      final path = graph.route(null, top, skipSprings: world.springs.toSet())!;
      expect(path.length, 4); // floor -> low -> middle -> high -> top (without a spring)
      Ledge? at;
      for (final move in path) {
        expect(graph.canJump(at, move.to!), isTrue);
        at = move.to;
      }

      final cpu = make(Arena.desk.p2StartX, facingRight: false);
      final player = make(top.centreX, on: top);
      final brain = CpuBrain(const CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 1),
          random: Random(3));
      var t = 0.0;
      while (cpu.standingLedge != top && t < 15) {
        brain.think(dt, cpu, player);
        cpu.step(dt, player);
        player.step(dt, cpu);
        t += dt;
      }
      expect(cpu.standingLedge, top, reason: 'did not get up there in 15 s');
    });

    test('coming down, it walks off the end towards the target', () {
      final high = world.ledges.firstWhere((l) => l.height == ArenaLayout.highRow && l.centreX == 600);
      final towardsRight = graph.nextMove(high, null, towardsX: 2000)!;
      final towardsLeft = graph.nextMove(high, null, towardsX: 100)!;
      expect((towardsRight.walkOffLeft, towardsLeft.walkOffLeft), (false, true));
      expect(towardsLeft.to, isNotNull); // (off the left end it lands on the low ledge first: it walks off again from there)
      final underIt = graph.nextMove(high, null, towardsX: high.left + 20)!;
      expect(underIt.walkOffLeft, isTrue); // the spot is right under the ledge: the nearer end
    });
  });

  group('the walls', () {
    test('a fighter stops at each wall', () {
      final f = make(200), other = make(2000);
      f.input.left = true;
      for (var t = 0.0; t < 2; t += dt) {
        f.step(dt, other);
      }
      expect(f.position.x, world.minX);
      expect(f.body.left, closeTo(0, 0.001)); // touching the wall
      final g = make(2200);
      g.input.right = true;
      for (var t = 0.0; t < 2; t += dt) {
        g.step(dt, other..position.x = 200);
      }
      expect(g.body.right, closeTo(worldWidth, 0.001));
    });

    test('a dart stops at the wall and drops', () {
      final thrower = make(world.maxX - 50)..facingRight = true;
      final d = Dart.thrownBy(thrower);
      for (var t = 0.0; t < 1 && !d.landed; t += dt) {
        d.update(dt);
      }
      expect(d.landed, isTrue);
      expect(d.x, lessThanOrEqualTo(worldWidth - Dart.width / 2));
    });

    test('a grenade bounces off the world\'s wall and comes down inside', () {
      final thrower = make(world.minX + 40)..facingRight = false;
      final b = Bomb.thrownBy(thrower, hold: Bomb.holdFor(384));
      for (var t = 0.0; t < 2 && !b.landed; t += dt) {
        b.update(dt);
      }
      expect(b.landed, isTrue);
      expect(b.x, greaterThan(world.minX));
    });
  });

  test('items appear across the whole world: on the floor and on many different ledges', () {
    final xs = <double>[];
    final ledges = <Ledge>{};
    final p1 = make(Arena.desk.p1StartX), p2 = make(Arena.desk.p2StartX);
    for (var seed = 0; seed < 300; seed++) {
      final s = StickPickup(random: Random(seed));
      for (var t = 0.0; t < 5 && !s.onFloor; t += dt) {
        s.update(dt, [p1, p2], arena: world);
      }
      expect(s.onFloor, isTrue);
      xs.add(s.x!);
      if (s.ledge != null) ledges.add(s.ledge!);
      expect((s.x! >= world.minX, s.x! <= world.maxX), (true, true));
      for (final f in [p1, p2]) {
        expect((s.x! - f.position.x).abs(), greaterThanOrEqualTo(FloorPickup.minDistance));
      }
    }
    expect(xs.reduce(min), lessThan(400));
    expect(xs.reduce(max), greaterThan(2000));
    expect(ledges.length, greaterThan(world.ledges.length / 2));
  });

  group('the follow camera', () {
    FollowCamera cam() => FollowCamera(worldWidth: worldWidth, worldHeight: worldHeight);
    Rect body(double x, double feetY) => make(x).body.shift(Offset(0, feetY - floor));
    bool inWorld(Rect r) => r.left >= -1e-6 && r.top >= -1e-6 && r.right <= worldWidth + 1e-6 && r.bottom <= worldHeight + 1e-6;
    bool shows(Rect visible, Rect r) => visible.inflate(1e-6).contains(r.topLeft) && visible.inflate(1e-6).contains(r.bottomRight);

    test('close together: zoomed right in (1.0), both fighters and the room around them on screen', () {
      final c = cam();
      final a = body(1100, floor), b = body(1300, floor);
      c.snap(a, b);
      expect(c.zoom, FollowCamera.maxZoom);
      expect((shows(c.visible, a), shows(c.visible, b)), (true, true));
    });

    test('far apart: zooms out, never past the limit, and both fighters stay on screen', () {
      final c = cam();
      final a = body(300, floor), b = body(2100, floor - ArenaLayout.topRow); // the far middle ledges, one on the top row
      c.snap(a, b);
      expect(c.zoom, inInclusiveRange(c.lowestZoom, 0.6)); // well zoomed out, not past the limit
      expect((shows(c.visible, a), shows(c.visible, b)), (true, true));
    });

    test('at min zoom the whole world fits exactly, so fighters at both walls are fully on screen', () {
      final c = cam();
      expect(c.lowestZoom, closeTo(0.5333, 1e-4)); // worked out from the world's size: 1280 / 2400
      final a = body(world.minX, floor), b = body(world.maxX, floor - ArenaLayout.topRow);
      c.snap(a, b);
      expect(c.zoom, closeTo(c.lowestZoom, 1e-9));
      expect(c.visible.width, closeTo(worldWidth, 1e-6));
      expect(c.visible.height, closeTo(worldHeight, 1e-6));
      expect((shows(c.visible, a), shows(c.visible, b)), (true, true));
    });

    test('never shows outside the world, wherever the fighters go', () {
      final c = cam();
      final r = Random(4);
      c.snap(body(850, floor), body(1550, floor));
      for (var i = 0; i < 2000; i++) {
        final ax = world.minX + r.nextDouble() * (world.maxX - world.minX);
        final bx = world.minX + r.nextDouble() * (world.maxX - world.minX);
        final a = body(ax, floor - r.nextDouble() * 800), b = body(bx, floor - r.nextDouble() * 800);
        for (var k = 0; k < 5; k++) {
          c.follow(dt, a, b);
          expect(inWorld(c.visible), isTrue, reason: 'showed ${c.visible}');
          expect(c.zoom, inInclusiveRange(c.lowestZoom, FollowCamera.maxZoom));
        }
      }
    });

    test('glides towards a new view instead of jumping, and snaps when told to', () {
      final c = cam();
      final a = body(850, floor), b = body(1550, floor);
      c.snap(a, b);
      final far = body(100, floor);
      c.follow(dt, far, b);
      final (target, targetZoom) = c.target(far, b);
      expect(c.zoom, lessThan(1)); // started zooming out...
      expect(c.zoom, greaterThan(targetZoom)); // ...but only a little way
      c.snap(far, b);
      expect((c.centre, c.zoom), (target, targetZoom));
    });

    test('a screen shake (and its tilt) never shows past the world edges; fully zoomed out it zooms in just enough to shake (Task 9.1)', () {
      final c = cam();
      final r = Random(5);
      // The tilted view's corners are all inside the world.
      bool shownInWorld(Offset at, double z, double tilt) {
        final hw = FollowCamera.viewWidth / z / 2, hh = FollowCamera.viewHeight / z / 2;
        for (final (x, y) in [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)]) {
          final p = at + Offset(x * cos(tilt) - y * sin(tilt), x * sin(tilt) + y * cos(tilt));
          if (p.dx < -1e-6 || p.dy < -1e-6 || p.dx > world.width + 1e-6 || p.dy > c.worldHeight + 1e-6) return false;
        }
        return true;
      }

      for (var i = 0; i < 500; i++) {
        final ax = world.minX + r.nextDouble() * (world.maxX - world.minX);
        c.snap(body(ax, floor), body(ax + 1600 * r.nextDouble(), floor));
        final reach = 60 * r.nextDouble(), tiltReach = 0.02 * r.nextDouble();
        final shake = Offset((r.nextDouble() * 2 - 1) * reach, (r.nextDouble() * 2 - 1) * reach);
        final tilt = (r.nextDouble() * 2 - 1) * tiltReach;
        final (at, z) = c.shakenView(shake, tilt: tilt, reach: reach, tiltReach: tiltReach);
        expect(z, greaterThanOrEqualTo(c.zoom));
        expect(shownInWorld(at, z, tilt), isTrue, reason: 'shake $shake showed outside');
      }
      c.snap(body(world.minX, floor), body(world.maxX, floor)); // zoomed right out
      expect(c.zoom, closeTo(c.lowestZoom, 1e-9));
      final (at, z) = c.shakenView(const Offset(12, -12), reach: 30);
      expect(at, isNot(c.centre)); // it shakes now...
      expect((at - c.centre).dx, closeTo(12, 1e-6));
      expect(z, greaterThan(c.zoom)); // ...by zooming in a little
      expect(z, lessThan(c.zoom * 1.1));
      expect(c.shakenView(Offset.zero), (c.centre, c.zoom)); // no shake: exactly the normal view
    });

    group('off-screen item arrows', () {
      FollowCamera atStart() => cam()..snap(body(Arena.desk.p1StartX, floor), body(Arena.desk.p2StartX, floor));
      const inset = FollowCamera.arrowInset;
      bool onInsetEdge(Offset p) {
        const right = FollowCamera.viewWidth - inset, bottom = FollowCamera.viewHeight - inset;
        final onSide = ((p.dx - inset).abs() < 1e-6 || (p.dx - right).abs() < 1e-6) && p.dy >= inset - 1e-6 && p.dy <= bottom + 1e-6;
        final onTopOrBottom =
            ((p.dy - inset).abs() < 1e-6 || (p.dy - bottom).abs() < 1e-6) && p.dx >= inset - 1e-6 && p.dx <= right + 1e-6;
        return onSide || onTopOrBottom;
      }

      test('none for something on screen, or partly on screen', () {
        final c = atStart();
        expect(c.arrowTo(c.centre), isNull);
        final justOff = Offset(c.visible.right + 10, c.centre.dy);
        expect(c.arrowTo(justOff), isNotNull);
        expect(c.arrowTo(justOff, size: 40), isNull); // 20 of its 40 px width still show
      });

      test('straight to the right: at the right edge, level with the middle, pointing right', () {
        final c = atStart();
        final a = c.arrowTo(Offset(c.visible.right + 500, c.centre.dy))!;
        expect(a.position.dx, closeTo(FollowCamera.viewWidth - inset, 1e-6));
        expect(a.position.dy, closeTo(FollowCamera.viewHeight / 2, 1e-6));
        expect(a.angle, closeTo(0, 1e-9));
      });

      test('up and to the left: on the top or left edge, pointing up-left', () {
        final c = atStart();
        final a = c.arrowTo(c.visible.topLeft - const Offset(300, 800))!;
        expect(onInsetEdge(a.position), isTrue);
        expect(a.angle, inExclusiveRange(-pi, -pi / 2)); // up-left (y grows downwards)
      });

      test('anywhere off screen: on the edge rectangle, on the line from the middle towards the item', () {
        final c = atStart();
        final r = Random(6);
        var arrows = 0;
        for (var i = 0; i < 1000; i++) {
          final p = Offset(r.nextDouble() * worldWidth, r.nextDouble() * worldHeight);
          final a = c.arrowTo(p);
          expect(a == null, c.visible.contains(p));
          if (a == null) continue;
          arrows++;
          expect(onInsetEdge(a.position), isTrue, reason: '${a.position}');
          final towards = c.toScreen(p) - const Offset(FollowCamera.viewWidth / 2, FollowCamera.viewHeight / 2);
          expect(a.angle, closeTo(atan2(towards.dy, towards.dx), 1e-9));
          final along = a.position - const Offset(FollowCamera.viewWidth / 2, FollowCamera.viewHeight / 2);
          expect(atan2(along.dy, along.dx), closeTo(a.angle, 1e-9));
        }
        expect(arrows, greaterThan(100));
      });
    });

    test('paused (no time passing): it does not move', () {
      final c = cam();
      c.snap(body(850, floor), body(1550, floor));
      final before = (c.centre, c.zoom);
      c.follow(0, body(100, floor), body(2300, floor));
      expect((c.centre, c.zoom), before);
    });
  });

  group('in the game', () {
    testWithGame<FighterGame>(
      'the game plays in an arena recipe: setArena moves the camera\'s world and the floor to it, only between matches',
      () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})),
      (game) async {
        await game.ready();
        game.update(dt);
        final a = game.arena; // wherever the demo started (a random arena)
        expect(a, game.match.arena);
        expect((game.followCamera.worldWidth, game.followCamera.worldHeight), (a.width, a.height));
        expect(game.backgroundColor(), Arena.desk.backgroundColour); // (the page around the world; each arena paints its own sky)
        game.flow.handleKey(FlowKey.choose); // leave the demo for the main menu
        game.update(dt);
        expect(game.setArena(Arena.desk), isTrue);
        expect(game.match.arena, Arena.desk);
        expect(game.p1.position.x, Arena.desk.p1StartX);
        for (var i = 0; i < 30; i++) {
          game.update(dt); // (past the menu's short key guard)
        }
        game.flow.handleKey(FlowKey.choose); // 2 PLAYERS
        game.update(dt);
        expect(game.flow.screen, Screen.playing);
        expect(game.setArena(Arena.desk), isFalse); // not in the middle of a match
      },
    );

    testWithGame<FighterGame>(
      'the HUD, title and menus are drawn on the screen, not in the world, so the camera never moves them',
      () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})),
      (game) async {
        await game.ready();
        expect(game.world.children.whereType<TextComponent>(), isEmpty);
        final hud = game.camera.viewport.children.whereType<TextComponent>().toList();
        expect(hud, isNotEmpty);
        // Start a match, then pull the fighters far apart: the camera zooms out and moves.
        game.flow.handleKey(FlowKey.choose);
        game.flow.handleKey(FlowKey.choose);
        game.update(dt);
        final before = [for (final t in hud) t.absolutePosition.clone()];
        final zoomAtStart = game.camera.viewfinder.zoom;
        game.p1.position.x = world.minX;
        game.p2.position.x = world.maxX;
        for (var i = 0; i < 120; i++) {
          game.update(dt);
        }
        expect(game.camera.viewfinder.zoom, lessThan(zoomAtStart));
        expect([for (final t in hud) t.absolutePosition], before);
      },
    );

    testWithGame<FighterGame>(
      'a new round snaps the camera back to the start view',
      () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})),
      (game) async {
        await game.ready();
        game.match.pinnedArena = Arena.desk; // (the same arena both rounds: the loop would change it)
        game.flow.handleKey(FlowKey.choose); // the main menu...
        for (var t = 0.0; game.flow.ignoringKeys && t < 1; t += dt) {
          game.update(dt); // (waiting out the short key guard after a screen appears)
        }
        pickMenu(game.flow, MenuItem.twoPlayer); // ...2 PLAYERS
        game.update(dt);
        expect((game.flow.screen, game.arena), (Screen.playing, Arena.desk));
        final start = (game.followCamera.centre, game.followCamera.zoom);
        game.p1.position.x = world.minX;
        for (var i = 0; i < 60; i++) {
          game.update(dt);
        }
        expect(game.followCamera.zoom, isNot(start.$2));
        final rounds = game.match.roundsStarted; // (the demo's rounds count too)
        game.match.labEndRound(2);
        for (var t = 0.0; t < 10 && game.match.roundsStarted == rounds; t += dt) {
          game.update(dt);
        }
        expect(game.match.roundsStarted, rounds + 1);
        game.update(dt);
        expect((game.followCamera.centre, game.followCamera.zoom), start);
      },
    );

    /// A burning trail of gasoline from [from] to [to], poured by [owner], in [m].
    void fireAt(MatchController m, Fighter owner, double from, double to) {
      final home = owner.position.x;
      owner.position.x = from;
      final t = GasTrail.pouredBy(owner);
      for (var x = from; (to - x).abs() > 0.01;) {
        x += (to - x).clamp(-5.0, 5.0);
        owner.position.x = x;
        t.pourAt(owner);
      }
      owner.position.x = home;
      t
        ..endPour()
        ..light()
        ..age += GasTrail.fuseTime + dt;
      m.trails.add(t);
    }

    /// Nothing from the fight is drawn, and nothing is left of it.
    void expectNoFight(FighterGame game, String where) {
      final m = game.match;
      expect(game.fightOnScreen, isFalse, reason: where);
      final pieces = [...game.world.children, ...game.camera.viewport.children].whereType<FightOnly>().toList();
      expect(pieces.length, 12, reason: where); // items, grenade, aiming arc, darts, item arrows, mines, gasoline, fire, wind, station fronts, station shots, air strike crosshairs
      expect([m.stations.missiles.length, m.stations.drones.length, m.stations.airStrikes.length, m.stations.strikeMissiles.length], [0, 0, 0, 0], reason: where);
      expect([for (final p in pieces) if (p.isDrawn) p.runtimeType], isEmpty, reason: where);
      expect((m.trails.length, m.mines.length, m.bomb, m.darts.length), (0, 0, null, 0), reason: where);
      expect(m.items.any((i) => i.onFloor), isFalse, reason: where);
      expect(game.effectCount, 0, reason: where);
      expect([m.p1.holdsItem, m.p2.holdsItem], [false, false], reason: '$where: nothing in anyone\'s hand');
    }

    testWithGame<FighterGame>(
      'after a Survival run ends in fire, nothing from the fight is drawn on the initials screen, and the next run starts clean',
      () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})),
      (game) async {
        await game.ready();
        final m = game.match..pinnedArena = Arena.desk;
        m.labStartMatch(GameMode.survival, opponent: 3); // 2 beaten already: a new high score
        for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
          game.update(dt);
        }
        expect((game.flow.screen, game.fightOnScreen), (Screen.playing, true));
        // A mess: fire under the player, a mine, a grenade in the air, a stick on the floor.
        fireAt(m, m.p2, m.p1.position.x - 60, m.p1.position.x + 60);
        m.mines.add(Mine.placedBy(m.p2));
        m.bomb = Bomb.thrownBy(m.p2, hold: 0.8);
        m.stick.place(m.p1.position.x + 300);
        for (var t = 0.0; t < 10 && game.flow.screen != Screen.initials; t += dt) {
          game.update(dt);
        }
        expect(m.p1.koCause, KoCause.fire);
        expect(game.flow.screen, Screen.initials);
        expectNoFight(game, 'initials');
        for (var i = 0; i < 30; i++) {
          game.update(dt); // (it stays that way)
        }
        expectNoFight(game, 'initials, a moment later');

        // Skip the initials (Esc on the first letter): the run-over results, then PLAY AGAIN.
        game.flow.handleKey(FlowKey.back);
        game.update(dt);
        expect(game.flow.screen, Screen.results);
        expectNoFight(game, 'results');
        for (var t = 0.0; game.flow.ignoringKeys && t < 1; t += dt) {
          game.update(dt);
        }
        game.flow.handleKey(FlowKey.choose); // PLAY AGAIN
        game.update(dt);
        expect((game.flow.screen, game.fightOnScreen), (Screen.playing, true));
        expect((m.trails.length, m.mines.length, m.bomb, m.p1.state), (0, 0, null, FighterState.idle)); // a clean start
      },
    );

    testWithGame<FighterGame>(
      'the 2 PLAYERS results screen and the menus show nothing from the fight either',
      () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})),
      (game) async {
        await game.ready();
        final m = game.match..pinnedArena = Arena.desk;
        m.labStartMatch(GameMode.twoPlayer);
        for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
          game.update(dt);
        }
        m.labEndRound(1);
        for (var t = 0.0; t < 10 && m.phase != MatchPhase.fighting; t += dt) {
          game.update(dt);
        }
        fireAt(m, m.p1, m.p2.position.x - 300, m.p2.position.x - 200);
        m.mines.add(Mine.placedBy(m.p1));
        m.dartPickup.place(m.p1.position.x + 300);
        m.p1.pickUpBomb(); // the winner still holding a grenade
        m.labEndRound(1); // the second round: P1 takes the match
        for (var t = 0.0; t < 10 && game.flow.screen != Screen.results; t += dt) {
          game.update(dt);
        }
        expect(game.flow.screen, Screen.results);
        expectNoFight(game, '2 PLAYERS results');
        game.flow.handleKey(FlowKey.down); // MAIN MENU
        for (var t = 0.0; game.flow.ignoringKeys && t < 1; t += dt) {
          game.update(dt);
        }
        game.flow
          ..handleKey(FlowKey.down)
          ..handleKey(FlowKey.choose);
        game.update(dt);
        expect(game.flow.screen, Screen.mainMenu);
        expectNoFight(game, 'main menu');
      },
    );

    testWithGame<FighterGame>(
      'the arena builder: the world shows the arena being built; a test match plays in it; Esc comes back with the layout and its undo',
      () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})),
      (game) async {
        await game.ready();
        game.openBuilder();
        expect((game.builderOpen, game.match.phase, game.p1.isVisible), (true, MatchPhase.title, true));
        game.update(dt);
        expect(game.p1.isVisible, isFalse); // (the fighters are hidden while building)
        final i = game.builder.add(Pieces.ledge, 700, 150);
        game.showBuilderArena();
        game.update(dt);
        expect(game.arena.layout.ledges.single.centreX, 700); // the game's world is the arena being built
        game.startBuilderTest(BuilderTest.vsCpu);
        expect((game.builderOpen, game.inBuilderTest, game.match.p2IsCpu, game.match.practice), (false, true, true, true));
        for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
          game.update(dt);
        }
        expect(game.match.phase, MatchPhase.fighting);
        expect(game.arena.layout.ledges.single.centreX, 700);
        game.onKeyEvent(
            const KeyDownEvent(physicalKey: PhysicalKeyboardKey.escape, logicalKey: LogicalKeyboardKey.escape, timeStamp: Duration.zero),
            {LogicalKeyboardKey.escape});
        expect((game.builderOpen, game.inBuilderTest, game.match.practice, game.match.p2IsCpu), (true, false, false, false));
        expect(game.builder.pieces[i].num_('x'), 700); // the layout is kept...
        game.builder.undo();
        expect(game.builder.toArena().layout.ledges, isEmpty); // ...and so is its undo history
        game.closeBuilder();
        expect((game.builderOpen, game.match.pinnedArena), (false, null)); // back to the arenas looping as normal
      },
    );
  });
}
