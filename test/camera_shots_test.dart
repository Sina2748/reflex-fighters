import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/follow_camera.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/stations.dart';

// The camera frames a station's missile, quadcopter or a called air strike's zone too, while it is out.

const dt = 1 / 60;
const floor = 1230.0;

Arena arenaWith(List<Piece> pieces) => Arena.fromPieces(id: 't', name: 'T', width: 2400, height: 1350, pieces: [
      ...pieces,
      Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
      Piece(Pieces.p2, {'x': 600.0, 'height': 0.0}),
    ]);

Fighter make(ArenaLayout l, double x, {bool right = true}) =>
    Fighter(color: const Color(0xFF000000), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: l);

/// A 2 PLAYERS match (the fighters close together on the left, at 300 and 600), with a camera that follows like the game's.
(MatchController, FollowCamera) setUp(Arena a) {
  final m = MatchController(make(a.layout, 300), make(a.layout, 600, right: false), random: Random(1))
    ..setArena(a)
    ..start(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  final cam = FollowCamera(worldWidth: a.width, worldHeight: a.height)..snap(m.p1.body, m.p2.body);
  return (m, cam);
}

/// One frame of the match and of the camera (as the game does it), checking the camera never moves more than its smoothing allows.
void frame(MatchController m, FollowCamera cam) {
  m.update(dt);
  final extras = m.stations.cameraTargets;
  final (c, z) = cam.target(m.p1.body, m.p2.body, extras);
  final k = 1 - exp(-FollowCamera.followRate * dt);
  final before = cam.centre, zoomBefore = cam.zoom;
  cam.follow(dt, m.p1.body, m.p2.body, extras);
  expect((cam.zoom - zoomBefore).abs(), lessThanOrEqualTo((z - zoomBefore).abs() * k + 1e-9), reason: 'a zoom jump');
  // (Moving the centre back inside the world as the zoom changes can add a little; never a jump.)
  expect((cam.centre - before).distance, lessThanOrEqualTo((c - before).distance * k + 20), reason: 'a camera jump');
}

/// Get p1 into the station at its feet (hold S / Down).
StationState getIn(MatchController m, FollowCamera cam) {
  for (var t = 0.0; t < Stations.enterHoldTime + 3 * dt; t += dt) {
    m.p1.input.down = true;
    frame(m, cam);
  }
  m.p1.input.down = false;
  return m.stations.stateOf(m.p1)!;
}

bool shows(FollowCamera cam, Rect r) => cam.visible.inflate(1).contains(r.topLeft) && cam.visible.inflate(1).contains(r.bottomRight);

void main() {
  // (Grenades land exactly where they are aimed here, as before Task 9.0: the spread has its own tests, grenade_zone_test.dart.)
  setUpAll(() => Bomb.grenadeSpreadOn = false);
  tearDownAll(() => Bomb.grenadeSpreadOn = true);

  test('with no station shot out, the camera frames exactly as before (just the two fighters)', () {
    final a = Rect.fromLTWH(300, 1100, 60, 120), b = Rect.fromLTWH(900, 1100, 60, 120);
    expect(FollowCamera.frame(a, b, const []), FollowCamera.frame(a, b));
    final (m, _) = setUp(arenaWith([]));
    expect(m.stations.cameraTargets, isEmpty);
    final desk = setUp(Arenas.all.first).$1;
    expect(desk.stations.cameraTargets, isEmpty);
  });

  test('a missile far from both fighters: the view takes in it and both fighters (or is all the way out); after it explodes, back to the two within about 1 s', () {
    final (m, cam) = setUp(arenaWith([Piece(Pieces.missile, {'x': 300.0, 'height': 0.0})]));
    final s = getIn(m, cam);
    m.p1.input.attackPressed = true;
    frame(m, cam);
    final missile = s.missile!..y = floor - 400; // (over both fighters' heads)
    final zoomBefore = cam.zoom;
    // It flies right, across the arena, far from both fighters (they stay at 300 and 600).
    var checked = 0;
    while (s.missile != null && missile.x < 2300) {
      frame(m, cam);
      if (missile.x > 1600 && missile.age > 1) {
        // (once the camera has had time to catch up: it glides)
        final allIn = shows(cam, missile.box) && shows(cam, m.p1.body) && shows(cam, m.p2.body);
        expect(allIn || (cam.zoom - cam.lowestZoom).abs() < 0.01, isTrue, reason: 'missile at x ${missile.x.round()}');
        checked++;
      }
    }
    expect(checked, greaterThan(20));
    expect(cam.zoom, lessThan(zoomBefore)); // it zoomed out to take the missile in
    // It explodes at the world's edge: the camera eases back to the two fighters.
    while (s.missile != null) {
      frame(m, cam);
    }
    for (var t = 0.0; t < 1; t += dt) {
      frame(m, cam);
    }
    final (c, z) = cam.target(m.p1.body, m.p2.body);
    expect((cam.zoom - z).abs(), lessThan(0.02));
    expect((cam.centre - c).distance, lessThan(30));
  });

  test('a quadcopter out is framed too', () {
    final (m, cam) = setUp(arenaWith([Piece(Pieces.quadcopter, {'x': 300.0, 'height': 0.0})]));
    final s = getIn(m, cam);
    for (var t = 0.0; t < 0.5; t += dt) {
      m.p1.input.up = true; // up over the other fighter's head first (it blows up on touching anyone)
      frame(m, cam);
    }
    m.p1.input.up = false;
    for (var t = 0.0; t < 3.5; t += dt) {
      m.p1.input.right = true; // drive it right, away from both fighters
      frame(m, cam);
    }
    final r = s.drone!;
    expect(r.x, greaterThan(1500));
    expect(shows(cam, r.hitBox) || (cam.zoom - cam.lowestZoom).abs() < 0.01, isTrue);
  });

  test('the quadcopter stays fully on screen: up at the ceiling, out at both side walls (it flies right up to them), down at the floor; the view never shows past the world', () {
    final (m, cam) = setUp(arenaWith([Piece(Pieces.quadcopter, {'x': 300.0, 'height': 0.0})]));
    final s = getIn(m, cam);
    frame(m, cam); // (S / Down let go)
    final r = s.drone!;
    // Up to the ceiling, left to the edge, right to the other edge, down to the floor (within its 20 s).
    for (final (what, seconds, up, down, left, right) in [
      ('up', 4.0, true, false, false, false),
      ('left', 2.0, false, false, true, false),
      ('right', 6.5, false, false, false, true),
      ('down', 3.5, false, true, false, false),
    ]) {
      var worst = double.infinity, worstBelow = double.infinity;
      for (var t = 0.0; t < seconds; t += dt) {
        m.p1.input
          ..up = up
          ..down = down
          ..left = left
          ..right = right;
        frame(m, cam);
        if (t < 1) continue; // (the camera glides after it, as before: checked once it has caught up)
        final v = cam.visible, b = r.hitBox;
        worst = min(worst, [b.left - v.left, v.right - b.right, b.top - v.top, v.bottom - b.bottom].reduce(min) * cam.zoom); // (screen pixels)
        worstBelow = min(worstBelow, (v.bottom - b.bottom) * cam.zoom);
        // (Never past the world's edges, as for the fighters: the view stops there.)
        expect(v.left, greaterThanOrEqualTo(-0.01));
        expect(v.top, greaterThanOrEqualTo(-0.01));
        expect(v.right, lessThanOrEqualTo(cam.worldWidth + 0.01));
        expect(v.bottom, lessThanOrEqualTo(cam.worldHeight + 0.01));
      }
      expect(m.stations.drones, contains(r));
      // At the ceiling and the side walls it is right up against the world's edge (touching it), and the view stops there.
      if (what == 'left') expect(r.x, closeTo(Drone.width / 2 + Drone.edgeGap, 0.01));
      if (what == 'right') expect(r.x, closeTo(cam.worldWidth - Drone.width / 2 - Drone.edgeGap, 0.01));
      if (what == 'up') expect(r.hitBox.top, closeTo(Drone.edgeGap, 0.01));
      // Fully on screen (down on the floor the floor line is the limit: 120 px of world under it, like the fighters' feet).
      expect(worst, greaterThanOrEqualTo(-1), reason: '$what: $worst px'); // (touching the edge: within a screen pixel)
      if (what == 'down') expect(worstBelow, greaterThanOrEqualTo(Arena.floorFromBottom * cam.lowestZoom - 1), reason: 'down: $worstBelow px below');
    }
  });

  test('a called air strike is framed with its target zone through its warning and impact (Task 10.4)', () {
    final (m, cam) = setUp(arenaWith([Piece(Pieces.airStrike, {'x': 300.0, 'height': 0.0})]));
    getIn(m, cam);
    frame(m, cam); // (S / Down let go)
    m.p1.input.attackPressed = true; // (the bullseye on the other fighter: called)
    frame(m, cam);
    final a = m.stations.airStrikes.single;
    final zone = m.stations.strikeZoneRect(a);
    expect(m.stations.cameraTargets, [zone]);
    for (var t = 0.0; t < Stations.airStrikeImpact + 0.5; t += dt) {
      frame(m, cam);
    }
    expect(shows(cam, zone) || (cam.zoom - cam.lowestZoom).abs() < 0.01, isTrue);
  });
}
