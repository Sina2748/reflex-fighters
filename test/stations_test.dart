import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_builder.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/scale.dart';
import 'package:reflex_fighters/game/stations.dart';

// Task 6.2: stations (guided missile, robot, launcher).

const dt = 1 / 60;
const floor = 1230.0; // an arena 1350 high: its floor
const width = 2400.0;

Arena arenaOf(List<Piece> pieces) => Arena.fromPieces(id: 't', name: 'T', width: width, height: 1350, pieces: [
      ...pieces,
      if (!pieces.any((p) => p.kind == Pieces.p1)) Piece(Pieces.p1, {'x': 300.0, 'height': 0.0}),
      if (!pieces.any((p) => p.kind == Pieces.p2)) Piece(Pieces.p2, {'x': 2100.0, 'height': 0.0}),
    ]);

ArenaLayout layoutOf(List<Piece> pieces) => arenaOf(pieces).layout;

Piece station(PieceKind kind, double x, {double height = 0}) => Piece(kind, {'x': x, 'height': height});
Piece wall(double x, String material) => Piece(Pieces.wall, {'x': x, 'material': material});

Fighter make(ArenaLayout layout, double x, {bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000), input: PlayerInput(), facingRight: facingRight, startPosition: Vector2(x, floor), arena: layout);

/// A 2 PLAYERS match in [layout], fighters at [x1] and [x2], skipped to "FIGHT!", nothing dropping.
MatchController fight(ArenaLayout layout, double x1, double x2) {
  final m = MatchController(make(layout, x1), make(layout, x2, facingRight: false), random: Random(1))..start(GameMode.twoPlayer);
  run(m, MatchController.countdownTime + dt);
  for (final item in m.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  return m;
}

void run(MatchController m, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    m.update(dt);
  }
}

/// [f] holds S / Down for [seconds] (in the match [m]).
void holdDown(MatchController m, Fighter f, double seconds) {
  run(m, seconds, each: () => f.input.down = true);
  f.input.down = false;
}

/// p1 gets into the (only) station at its feet.
StationState getIn(MatchController m) {
  holdDown(m, m.p1, Stations.enterHoldTime + 2 * dt);
  final s = m.stations.stateOf(m.p1);
  expect(s, isNotNull, reason: 'p1 should be inside');
  return s!;
}

/// Punch [times] times with [f], waiting for each punch to finish.
void punch(MatchController m, Fighter f, int times) {
  for (var i = 0; i < times; i++) {
    f.input.attackPressed = true;
    run(m, 0.6);
  }
}

void main() {
  group('getting in and out', () {
    test('hold S / Down 0.3 s in front of a station: in; let go sooner: still out', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2100);
      holdDown(m, m.p1, Stations.enterHoldTime - 3 * dt);
      expect(m.p1.inStation, isNull);
      run(m, dt);
      expect(m.stations.enterHeldBy(m.p1), 0); // (letting go starts the count again)
      final s = getIn(m);
      expect((m.p1.inStation, s.user), (s.station, m.p1));
      expect(Stations.enterHoldTime, 0.3);
    });

    test('at a station S / Down never throws your item away (it stays in the hand, unused, inside too)', () {
      final m = fight(layoutOf([station(Pieces.robot, 600)]), 600, 2100);
      m.p1.pickUpStick();
      m.p1.input
        ..throwAwayPressed = true
        ..down = true;
      run(m, dt);
      expect(m.p1.holdsStick, isTrue);
      getIn(m);
      expect(m.p1.holdsStick, isTrue);
      expect(m.p1.stickUses, Fighter.stickUsesPerPickup);
      // ...and away from a station it throws it away as before.
      final m2 = fight(layoutOf([station(Pieces.robot, 600)]), 900, 2100);
      m2.p1
        ..pickUpStick()
        ..input.throwAwayPressed = true;
      run(m2, dt);
      expect(m2.p1.holdsStick, isFalse);
    });

    test('inside: no moving; S / Down again gets you out (and it starts recharging)', () {
      final m = fight(layoutOf([station(Pieces.launcher, 600)]), 600, 2100);
      final s = getIn(m);
      m.p1.input.right = true;
      run(m, 0.5);
      expect(m.p1.position.x, 600);
      m.p1.input.right = false;
      m.p1.input.throwAwayPressed = true;
      run(m, dt);
      expect((m.p1.inStation, s.user), (null, null));
      expect(s.rechargeLeft, closeTo(Stations.rechargeTime, 2 * dt));
    });

    test('3 s of use, then popped out; 10 s of recharging, when nobody can get in; then ready again', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2100);
      final s = getIn(m);
      var t = s.usedFor; // (already used a frame or two)
      while (m.p1.inStation != null && t < 5) {
        run(m, dt);
        t += dt;
      }
      expect(t, closeTo(Stations.useTime, 2 * dt));
      expect(s.rechargeLeft, greaterThan(Stations.rechargeTime - 3 * dt));
      run(m, 0.5); // (landed from the pop)
      m.p1.position.x = 600;
      holdDown(m, m.p1, 1);
      expect(m.p1.inStation, isNull, reason: 'it is recharging');
      run(m, Stations.rechargeTime);
      expect(s.ready, isTrue);
      getIn(m);
      expect((Stations.useTime, Stations.rechargeTime), (3, 10));
    });

    test('one fighter at a time', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 620);
      final s = getIn(m);
      m.p2.position.x = 600;
      holdDown(m, m.p2, 1);
      expect((s.user, m.p2.inStation), (m.p1, null));
    });

    test('not from the air, nor from a ledge above it', () {
      final m = fight(
          layoutOf([station(Pieces.missile, 600), Piece(Pieces.ledge, {'x': 600.0, 'height': 150.0, 'width': 240.0})]), 600, 2100);
      m.p1.position.y = floor - 150; // on the ledge over it
      holdDown(m, m.p1, 1);
      expect(m.p1.inStation, isNull);
    });
  });

  group('strikes and breaking', () {
    test('punches and stick swings on someone inside hit the station instead (they are safe)', () {
      final m = fight(layoutOf([station(Pieces.launcher, 600)]), 600, 2100);
      final s = getIn(m);
      m.p2.position.x = 600 + Fighter.bodyWidth + 20;
      punch(m, m.p2, 2);
      m.p2.pickUpStick();
      punch(m, m.p2, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      expect(s.strikes, 3);
    });

    test('10 strikes break it (a grenade blast is 3); it pops its user out, unable to act for 0.3 s; broken until the next round', () {
      final m = fight(layoutOf([station(Pieces.robot, 600)]), 600, 2100);
      final s = getIn(m);
      m.bomb = Bomb.droppedAt(m.p2, 600, floor - 10);
      run(m, dt);
      expect(s.strikes, Stations.blastStrikes);
      expect(m.p1.state, isNot(FighterState.defeated)); // (inside, the booth takes the blast)
      m.bomb = Bomb.droppedAt(m.p2, 600, floor - 10);
      run(m, dt);
      m.p2.position.x = 600 + Fighter.bodyWidth + 20;
      for (var i = 0; i < Stations.strikesToBreak - 2 * Stations.blastStrikes - 1; i++) {
        m.p2.input.attackPressed = true;
        run(m, 0.5);
      }
      expect(s.strikes, Stations.strikesToBreak - 1);
      expect((s.broken, m.p1.inStation), (false, s.station));
      m.p2.input.attackPressed = true;
      var t = 0.0;
      while (!s.broken && t < 1) {
        run(m, dt);
        t += dt;
      }
      expect(s.broken, isTrue);
      expect(m.p1.inStation, isNull);
      expect(m.p1.state, FighterState.stunned);
      expect(m.p1.stateTimeLeft, closeTo(Stations.brokenStun, 2 * dt));
      // Broken: nobody gets in until the next round.
      run(m, 1);
      m.p1.position.x = 600;
      holdDown(m, m.p1, 1);
      expect(m.p1.inStation, isNull);
      m.stations.startRound();
      expect((s.broken, s.strikes, s.ready), (false, 0, true));
      expect((Stations.strikesToBreak, Stations.blastStrikes), (10, 3));
    });

    test('a dart at someone inside is a strike on the station; an empty booth lets darts through', () {
      final m = fight(layoutOf([station(Pieces.missile, 1000)]), 1000, 1400);
      final s = getIn(m);
      m.p2
        ..pickUpDarts()
        ..input.attackPressed = true;
      run(m, 1);
      expect(s.strikes, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      // Empty: a dart flies past it at the other fighter.
      final m2 = fight(layoutOf([station(Pieces.missile, 900)]), 700, 1100);
      m2.p2
        ..pickUpDarts()
        ..input.attackPressed = true;
      run(m2, 1);
      expect(m2.p1.koCause, KoCause.dart);
      expect(m2.stations.all.single.strikes, 0);
    });

    test('a running chainsaw on someone inside: a strike every 0.25 s on the booth, never a KO', () {
      final m = fight(layoutOf([station(Pieces.launcher, 600)]), 600, 2100);
      final s = getIn(m);
      m.p2
        ..position.x = 600 + Fighter.bodyWidth / 2 + Station.width / 2
        ..facingRight = false
        ..pickUpSaw()
        ..input.attack = true;
      run(m, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      expect(s.strikes, inInclusiveRange(3, 5));
    });

    test('a punch that misses but touches an empty booth is a strike on it', () {
      final m = fight(layoutOf([station(Pieces.missile, 700)]), 600, 2100);
      punch(m, m.p1, 2);
      expect(m.stations.all.single.strikes, 2);
    });

    test('a station on a floor block breaks when the block breaks', () {
      final m = fight(
          layoutOf([station(Pieces.missile, 600, height: 150), Piece(Pieces.floor, {'x': 600.0, 'height': 150.0, 'material': 'paper'})]),
          300,
          2100);
      final s = m.stations.all.single;
      m.hazards.hit(m.p1.arena.blocks.single);
      run(m, dt);
      expect(s.broken, isTrue);
    });
  });

  group('missile station', () {
    test('it flies at a steady 350 px/s the way you faced; left / right turn it 180° a second', () {
      final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2100);
      final s = getIn(m);
      final missile = s.missile!;
      expect(missile.angle, 0); // p1 faced right
      final x0 = missile.x, y0 = missile.y;
      run(m, 0.5);
      expect(missile.x - x0, closeTo(Missile.speed * 0.5, 4));
      expect(missile.y, y0);
      m.p1.input.right = true; // clockwise: the nose turns down
      run(m, 0.25);
      expect(missile.angle, closeTo(pi / 4, 0.05));
      m.p1.input
        ..right = false
        ..left = true;
      run(m, 0.5);
      expect(missile.angle, closeTo(-pi / 4, 0.05));
      expect(missile.velocity.distance, closeTo(Missile.speed, 1e-6));
      expect((Missile.speed, Missile.turnRate), (350, pi));
    });

    test('touching the other fighter is a KO ("missile"), unless they block (the shield pops it)', () {
      for (final blocking in [false, true]) {
        final m = fight(layoutOf([station(Pieces.missile, 600)]), 600, 1000);
        m.p2.input.block = blocking;
        final s = getIn(m);
        s.missile!.y = m.p2.body.center.dy; // (level with their chest)
        run(m, 1.5);
        expect(s.missile, isNull, reason: 'blocking $blocking: popped');
        expect(m.p2.koCause, blocking ? isNull : KoCause.missile);
      }
    });

    test('it pops on a wall (breaking a paper one), a ledge, the floor or the edge, and never hurts its sender', () {
      final l = layoutOf([station(Pieces.missile, 600), wall(800, 'paper')]);
      final m = fight(l, 600, 2100);
      final s = getIn(m);
      run(m, 1);
      expect(s.missile, isNull);
      expect(m.hazards.isStanding(l.walls.single), isFalse);
      // A ledge in the way.
      final m2 = fight(layoutOf([station(Pieces.missile, 600), Piece(Pieces.ledge, {'x': 900.0, 'height': 110.0, 'width': 240.0})]), 600, 2100);
      final s2 = getIn(m2);
      run(m2, 1.5);
      expect(s2.missile, isNull);
      // Steered round into its sender: nothing happens to them.
      final m3 = fight(layoutOf([station(Pieces.missile, 600)]), 600, 2100);
      final s3 = getIn(m3);
      s3.missile!
        ..x = m3.p1.position.x
        ..y = m3.p1.body.center.dy;
      run(m3, dt);
      expect(m3.p1.state, isNot(FighterState.defeated));
    });

    test('it is gone when the 3 s are up', () {
      final m = fight(layoutOf([station(Pieces.missile, 1200)]), 1200, 2300);
      final s = getIn(m);
      m.p1.input.right = true; // round and round in circles
      run(m, Stations.useTime + dt);
      expect(s.missile, isNull);
      expect(m.stations.missiles, isEmpty);
    });
  });

  group('robot station', () {
    test('it comes out next to the booth, walks at 70% of a fighter\'s speed and hops 100 px', () {
      final m = fight(layoutOf([station(Pieces.robot, 600)]), 600, 2100);
      final s = getIn(m);
      final r = s.robot!;
      expect(r.x, greaterThan(600 + Station.width / 2));
      expect(r.body.height, Fighter.bodyHeight / 2);
      final x0 = r.x;
      m.p1.input.right = true;
      run(m, 0.5);
      expect(r.x - x0, closeTo(Fighter.walkSpeed * 0.7 * 0.5, 4));
      m.p1.input
        ..right = false
        ..jumpPressed = true;
      var top = r.y;
      run(m, 0.6, each: () => top = min(top, r.y));
      expect(floor - top, closeTo(Robot.hopHeight, 6));
      expect(r.airborne, isFalse);
    });

    test('attack shoots a dart forward, at most one every 0.5 s; a hit is a KO ("robot")', () {
      final m = fight(layoutOf([station(Pieces.robot, 600)]), 600, 2300);
      final s = getIn(m);
      var shots = 0;
      m.stations.onRobotShoot = (_) => shots++;
      run(m, 1.2, each: () => m.p1.input.attackPressed = true);
      expect(shots, 3); // at 0, 0.5 and 1.0 s
      expect(s.robot, isNotNull);
      final m2 = fight(layoutOf([station(Pieces.robot, 600)]), 600, 1000);
      getIn(m2);
      m2.p1.input.attackPressed = true;
      run(m2, 1);
      expect(m2.p2.koCause, KoCause.robot);
    });

    test('its darts can be blocked', () {
      final m = fight(layoutOf([station(Pieces.robot, 600)]), 600, 1000);
      m.p2.input.block = true;
      getIn(m);
      m.p1.input.attackPressed = true;
      run(m, 1);
      expect(m.p2.state, isNot(FighterState.defeated));
    });

    test('one punch breaks it', () {
      final m = fight(layoutOf([station(Pieces.robot, 600)]), 600, 2100);
      final s = getIn(m);
      final r = s.robot!;
      m.p2.position.x = r.x + Fighter.bodyWidth / 2 + Robot.width / 2 + 10;
      run(m, dt);
      punch(m, m.p2, 1);
      expect(s.robot, isNull);
      expect(s.strikes, 0); // (the robot took it, not the booth)
    });

    test('it falls off edges like a fighter: the sea, lava, pits and spikes break it', () {
      for (final hazard in [
        Piece(Pieces.sea, {'from': 700.0, 'to': 1000.0}),
        Piece(Pieces.lava, {'from': 700.0, 'to': 1000.0}),
        Piece(Pieces.pit, {'x': 800.0, 'width': 150.0}),
        Piece(Pieces.spikes, {'x': 760.0}),
      ]) {
        final m = fight(layoutOf([station(Pieces.robot, 600), hazard]), 600, 2100);
        final s = getIn(m);
        m.p1.input.right = true;
        run(m, 1.5);
        expect(s.robot, isNull, reason: hazard.kind.id);
      }
    });

    test('walls stop it (it can\'t climb them), and it is gone (darts too) when the 3 s are up', () {
      final m = fight(layoutOf([station(Pieces.robot, 600), wall(800, 'cement')]), 600, 2100);
      final s = getIn(m);
      final r = s.robot!;
      m.p1.input.right = true;
      run(m, 1);
      expect(r.body.right, lessThanOrEqualTo(800 - ArenaLayout.wallWidth / 2 + 0.01));
      m.p1.input
        ..right = false
        ..left = true;
      run(m, 2.2, each: () => m.p1.input.attackPressed = true);
      expect(m.p1.inStation, isNull);
      expect(m.stations.robots, isEmpty);
      expect(r.gone, isTrue);
      expect(m.darts.where((d) => d.robot == r), isEmpty);
    });
  });

  group('launcher station', () {
    test('6 grenades over 3 s, one every 0.5 s, each to a different spot across the arena (landing crosses for both players)', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      final s = getIn(m);
      final spots = <double>[];
      var launched = 0;
      m.stations.onLaunch = (b) {
        launched++;
        spots.add(b.landingX);
      };
      run(m, Stations.useTime + 2 * dt);
      expect(launched + 1, Stations.launcherShots); // (the first went as p1 got in, before counting)
      expect(s.shotsFired, Stations.launcherShots);
      expect(spots.toSet().length, spots.length);
      final all = [for (var i = 0; i < Stations.launcherShots; i++) m.stations.launcherTarget(s, i)];
      expect(all.reduce(min), lessThan(width * 0.3));
      expect(all.reduce(max), greaterThan(width * 0.7));
    });

    test('a grenade lands where its cross says (on the floor at its target), and bursts with the usual blast', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      final s = getIn(m);
      final b = m.stations.bombs.first;
      final target = m.stations.launcherTarget(s, 0);
      expect(b.landingX, closeTo(target, 20)); // (give or take a frame's flight)
      expect(Bomb.blastRadius, 150 * fighterScale);
    });

    test('left / right push the aim that way', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      final s = getIn(m);
      final before = m.stations.launcherTarget(s, 3);
      m.p1.input.right = true;
      run(m, 0.2);
      expect(m.stations.launcherTarget(s, 3) - before, closeTo(Stations.aimSpeed * 0.2, 20));
      m.p1.input
        ..right = false
        ..left = true;
      run(m, 0.4);
      expect(m.stations.launcherTarget(s, 3), lessThan(before));
    });

    test('its grenades can\'t hurt the fighter who sent them (inside, or popped out), nor their own booth; they do hurt the other', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      final s = getIn(m);
      m.stations.bombs.clear();
      m.stations.bombs.add(Bomb.launched(m.p1, 1200, floor - 300, 0, 0)); // straight down onto its own booth
      run(m, 1);
      expect(s.strikes, 0);
      expect(m.p1.state, isNot(FighterState.defeated));
      // After it popped out: still safe; the other fighter isn't.
      m.p1.input.throwAwayPressed = true;
      run(m, 1);
      m.p2.position.x = 1500;
      m.stations.bombs
        ..add(Bomb.launched(m.p1, m.p1.position.x, floor - 200, 0, 0))
        ..add(Bomb.launched(m.p1, 1500, floor - 200, 0, 0));
      run(m, 1);
      expect(m.p1.state, isNot(FighterState.defeated));
      expect(m.p2.koCause, KoCause.bomb);
    });

    test('everything a station sent out is gone when the round ends', () {
      final m = fight(layoutOf([station(Pieces.launcher, 1200)]), 1200, 2300);
      getIn(m);
      expect(m.stations.bombs, isNotEmpty);
      m.labEndRound(1);
      expect([m.stations.bombs.length, m.stations.missiles.length, m.stations.robots.length], [0, 0, 0]);
    });
  });

  group('arenas', () {
    test('each station is one piece: in the palette, saved and loaded as JSON (old arenas still load)', () {
      expect([Pieces.missile.label, Pieces.robot.label, Pieces.launcher.label], ['Missile station', 'Robot station', 'Launcher station']);
      final a = arenaOf([station(Pieces.missile, 500), station(Pieces.robot, 900, height: 150), station(Pieces.launcher, 1300),
          Piece(Pieces.ledge, {'x': 900.0, 'height': 150.0, 'width': 240.0})]);
      final back = Arena.parse(a.toJsonText());
      expect([for (final s in back.layout.stations) (s.kind, s.x, s.height)],
          [(StationKind.missile, 500, 0), (StationKind.robot, 900, 150), (StationKind.launcher, 1300, 0)]);
      expect(back.toJsonText(), a.toJsonText());
      for (final game in Arenas.all) {
        final kinds = [for (final s in Arena.parse(game.toJsonText()).layout.stations) s.kind];
        // Only test 001 (added from the builder) has stations, one of each.
        expect(kinds, game.id == 'test001' ? [StationKind.missile, StationKind.robot, StationKind.launcher] : isEmpty, reason: game.id);
      }
      expect(Station.width, 80);
      expect(Station.boothHeight, 100);
    });

    test('the builder sits a station on top of what it is dropped on (floor, ledge, floor block, branch)', () {
      final b = ArenaBuilder();
      b.add(Pieces.ledge, 1000, 300);
      b.add(Pieces.floor, 1600, 200);
      b.add(Pieces.tree, 400, 0);
      final onLedge = b.add(Pieces.missile, 1000, 320);
      final onBlock = b.add(Pieces.robot, 1600, 185); // let go a little below its top: still on it
      final onFloor = b.add(Pieces.launcher, 1300, 250);
      final branch = Arena.fromPieces(id: 'x', name: 'x', width: 2400, height: 1350, pieces: b.pieces).layout.trees.single.branches.first;
      final onBranch = b.add(Pieces.missile, branch.centreX, branch.height + 60);
      expect([for (final i in [onLedge, onBlock, onFloor, onBranch]) b.pieces[i].num_('height')], [300, 200, 0, branch.height]);
      expect(b.warnings().where((w) => w.text.contains('station')), isEmpty);
    });

    test('the builder warns about a floating station and one whose front is blocked', () {
      final b = ArenaBuilder();
      b.pieces.add(Piece(Pieces.robot, {'x': 1000.0, 'height': 250.0}));
      b.pieces.add(Piece(Pieces.missile, {'x': 1400.0, 'height': 0.0}));
      b.pieces.add(Piece(Pieces.wall, {'x': 1400.0, 'material': 'brick'}));
      final texts = [for (final w in b.warnings()) w.text];
      expect(texts, contains('station floating: Robot station at x 1000'));
      expect(texts, contains("station's front is blocked: Missile station at x 1400"));
    });
  });

  group('CPU', () {
    MatchController cpuMatch(ArenaLayout l, double humanX, double cpuX, {CpuLevel level = CpuLevel.hardest}) {
      final m = MatchController(make(l, humanX), make(l, cpuX, facingRight: false),
          cpu: CpuBrain(level, random: Random(3)), levelFor: (_) => level, random: Random(1))
        ..start(GameMode.survival);
      run(m, MatchController.countdownTime + dt);
      for (final item in m.items) {
        item
          ..dropWeight = 0
          ..reset();
      }
      return m;
    }

    test('it walks to a free, charged station close by (the player far from it), gets in and steers the missile at the player', () {
      final l = layoutOf([station(Pieces.missile, 1700)]);
      final m = cpuMatch(l, 1050, 1800); // (a missile goes 350 px/s for 3 s: about 1050 px at most)
      var got = false;
      for (var t = 0.0; t < 12 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
        got |= m.p2.inStation != null;
      }
      expect(got, isTrue);
      expect(m.p1.koCause, KoCause.missile);
    });

    test('it blocks a missile coming at it', () {
      final l = layoutOf([station(Pieces.missile, 600)]);
      const keen = CpuLevel(reactionTime: 0.05, blockChance: 1, attackRange: 100, aggression: 0);
      final m = cpuMatch(l, 600, 1100, level: keen);
      final s = getIn(m);
      s.missile!.y = m.p2.body.center.dy;
      run(m, 2);
      expect(m.p2.state, isNot(FighterState.defeated));
      expect(s.missile, isNull);
    });

    test('it punches a robot that comes close', () {
      final l = layoutOf([station(Pieces.robot, 600)]);
      const keen = CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 0);
      final m = cpuMatch(l, 600, 1000, level: keen);
      final s = getIn(m);
      m.p1.input.right = true;
      run(m, 2, each: () => m.p1.input.right = true);
      expect(s.robot, isNull);
      expect(m.p2.state, isNot(FighterState.defeated));
    });
  });
}
