import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/art_style.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_art.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/folded/folded_items_art.dart';
import 'package:reflex_fighters/game/folded/folded_parts.dart';
import 'package:reflex_fighters/game/folded/folded_prism_art.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/items.dart';
import 'package:reflex_fighters/game/sounds.dart';
import 'package:reflex_fighters/game/test_lab.dart';

// Task 7.3: items, hazards, walls and stations in the folded style (drawing only).

const dt = 1 / 60;

/// Draw [draw] into a picture (and throw it away).
void record(void Function(Canvas) draw) {
  final r = PictureRecorder();
  draw(Canvas(r));
  r.endRecording().dispose();
}

/// Every item drawing (on the floor, in a hand, flying), as the game calls them.
final itemDrawings = <String, void Function(Canvas)>{
  for (final MapEntry(key: kind, value: draw) in itemDrawing.entries) 'floor ${kind.name}': draw,
  'stick with notches, flashing': (c) => drawPaperStick(c, notches: 3, white: true),
  'stick fading': (c) => drawPaperStick(c, alpha: 0.4),
  'grenade without its pin (flying)': (c) => drawPaperBomb(c, pin: false),
  'dart flying, fading': (c) => drawPaperDart(c, alpha: 0.5),
  'mine set, faint': (c) => drawPaperMine(c, alpha: 0.35),
  'mine arming': (c) => drawPaperMine(c, alpha: 0.9, blink: 1),
  'mine armed': (c) => drawPaperMine(c, armed: true, clock: 0.1),
  'gas can flashing': (c) => drawGasCan(c, white: true),
  'jetpack thrusting': (c) => drawJetpack(c, fuel: 0.5, flame: 1),
  'chainsaw running': (c) => drawPaperSaw(c, spin: 2.3),
};

void main() {
  tearDown(() => ArtStyle.folded = ArtStyle.defaultFor('qa'));

  test('every item drawing (floor, held, flying) draws in both art styles', () {
    for (final folded in [true, false]) {
      ArtStyle.folded = folded;
      for (final MapEntry(key: name, value: draw) in itemDrawings.entries) {
        expect(() => record(draw), returnsNormally, reason: '$name ${folded ? 'folded' : 'classic'}');
      }
    }
  });

  test('every item held by a fighter draws in both art styles (both fighters, both ways)', () {
    for (final folded in [true, false]) {
      ArtStyle.folded = folded;
      for (final ember in [false, true]) {
        for (final right in [true, false]) {
          for (final give in <void Function(Fighter)>[
            (f) => f.pickUpStick(),
            (f) => f.pickUpBomb(),
            (f) => f.pickUpDarts(),
            (f) => f.pickUpMine(),
            (f) => f.pickUpGasCan(),
            (f) => f.pickUpJetpack(),
            (f) => f.pickUpSaw(),
          ]) {
            final f = Fighter(
                color: const Color(0xFF3FA9F5),
                art: ember ? FoldedSwitchArt.ember() : FoldedSwitchArt(),
                input: PlayerInput(),
                facingRight: right,
                startPosition: Vector2(600, 1230),
                arena: const ArenaLayout(width: 2400, edgeMargin: 60));
            give(f);
            for (var i = 0; i < 4; i++) {
              f.art.update(dt, f);
            }
            expect(() => record((c) => f.art.render(c, f)), returnsNormally);
          }
        }
      }
    }
  });

  test('the hazard gallery (every hazard, wall at every damage stage, station) draws in both art styles', () {
    for (final folded in [true, false]) {
      ArtStyle.folded = folded;
      for (final theme in ['desk', 'dungeon', 'temple', 'ship', 'volcano']) {
        for (final t in [0.0, 0.37, 1.9]) {
          expect(() => record((c) => HazardGallery.paint(c, t, theme)), returnsNormally, reason: '$theme $t');
        }
      }
    }
  });

  test('no Paint or shader is made per frame: once everything has been drawn, more frames make none', () {
    ArtStyle.folded = true;
    final f = Fighter(
        color: const Color(0xFF3FA9F5), art: FoldedSwitchArt(), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 1230), arena: const ArenaLayout(width: 2400, edgeMargin: 60))
      ..pickUpSaw();
    void frame(double t) {
      record((c) => HazardGallery.paint(c, t, 'desk'));
      for (final draw in itemDrawings.values) {
        record(draw);
      }
      f.art.update(dt, f);
      record((c) => f.art.render(c, f));
    }

    frame(0); // (the first frame makes everything: the shapes, their gradients, the cached pictures)
    final paints = paintsMade, facets = Facet.made;
    for (var i = 1; i <= 30; i++) {
      frame(i * dt);
    }
    expect(paintsMade, paints, reason: 'new Paints after the first frame');
    expect(Facet.made, facets, reason: 'new gradient shaders after the first frame');
  });

  test('every hitbox, blast radius and trigger zone is the same in both art styles', () {
    /// A CPU vs CPU match (fixed seed) and everything the rules measure, frame by frame.
    List<Object> play(bool folded) {
      ArtStyle.folded = folded;
      Fighter make(double x, bool right) => Fighter(
          color: const Color(0xFF3FA9F5),
          art: right ? FoldedSwitchArt() : FoldedSwitchArt.ember(),
          input: PlayerInput(),
          facingRight: right,
          startPosition: Vector2(x, 1230),
          arena: ArenaLayout.standard);
      final m = MatchController(make(500, true), make(1700, false), random: Random(3), cpu: CpuBrain(const CpuLevel(reactionTime: 0.1, blockChance: 0.3, attackRange: 100, aggression: 0.7), random: Random(4)),
          p1Cpu: CpuBrain(CpuLevel.forOpponent(1), random: Random(5))) // (both brains seeded, so the two runs are the same match)
        ..start(GameMode.twoPlayer)
        ..labSetCpuVsCpu(true);
      final seen = <Object>[
        Bomb.blastRadius, Mine.blastRadius, Fighter.sawBladeArt, Fighter.attackReach, Fighter.stickReach, Fighter.sawReach, Fan.reach, Fan.zoneHeight, //
      ];
      for (var i = 0; i < 60 * 20; i++) {
        m.update(dt);
        m.p1.update(dt); // (the art runs too, as in the game)
        m.p2.update(dt);
        for (final f in [m.p1, m.p2]) {
          seen
            ..add(f.body)
            ..add(f.attackBox)
            ..add(f.sawBox)
            ..add(f.state);
        }
        for (final item in m.items) {
          seen.add((item.x, item.level, item.onFloor));
        }
        final bomb = m.bomb;
        if (bomb != null) seen.add(bomb.centre);
        for (final mine in m.mines) {
          seen.add((mine.x, mine.armed));
        }
      }
      return seen;
    }

    final folded = play(true), classic = play(false);
    expect(folded.length, classic.length);
    expect(folded, classic);
  });

  testWithGame<FighterGame>(
    'a real fight with every item on the floor and every hazard on screen renders in both art styles',
    () => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {})),
    (game) async {
      await game.ready();
      for (final folded in [true, false]) {
        ArtStyle.folded = folded;
        game.match.labStartMatch(GameMode.twoPlayer);
        game.match.labSetCpuVsCpu(true);
        final places = game.lab.places.map((p) => p.$1).toList();
        var i = 0;
        for (final item in TestLab.offeredItems) {
          game.lab.dropItem(item, places[i++ % places.length]);
        }
        for (var frame = 0; frame < 240; frame++) {
          game.update(dt);
          if (frame % 20 == 0) expect(() => record(game.render), returnsNormally, reason: '${folded ? 'folded' : 'classic'} frame $frame');
        }
        game.lab.showHazardGallery = true;
        game.update(dt);
        expect(() => record(game.render), returnsNormally);
        game.lab.showHazardGallery = false;
      }
    },
  );
}
