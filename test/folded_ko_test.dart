import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/folded/folded_ko.dart';
import 'package:reflex_fighters/game/folded/folded_prism_art.dart';

// Task 7.2: knockouts in the folded style, and the folded Ember (drawing only).

const dt = 1 / 60;
const floor = 1230.0;

Fighter make({bool ember = false, bool right = true, double x = 600, ArenaLayout layout = const ArenaLayout(width: 2400, edgeMargin: 60), FoldedSwitchArt? art}) => Fighter(
    color: const Color(0xFF3FA9F5),
    art: art ?? (ember ? FoldedSwitchArt.ember() : FoldedSwitchArt()),
    input: PlayerInput(),
    facingRight: right,
    startPosition: Vector2(x, floor),
    arena: layout);

FoldedPrismArt artOf(Fighter f) => (f.art as FoldedSwitchArt).folded;

/// Run the art [seconds] (the fighter not stepped, as in the round-over pause), drawing every few frames.
void run(Fighter f, double seconds, {bool draw = false}) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    f.art.update(dt, f);
    if (draw) {
      final r = PictureRecorder();
      f.art.render(Canvas(r), f);
      r.endRecording().dispose();
    }
  }
}

/// Knock [f] out with [cause] the way the match does (the art sees it go down on its next update).
void knockOut(Fighter f, KoCause cause) {
  run(f, 0.2); // (standing first)
  f.takeHit(cause: cause);
}

void main() {
  setUp(FoldedArt.resetParticles);

  test('every KoCause picks its knockout effect', () {
    const want = {
      KoCause.punch: KoEffect.shred,
      KoCause.stick: KoEffect.shred,
      KoCause.dart: KoEffect.shred,
      KoCause.drone: KoEffect.shred,
      KoCause.booth: KoEffect.shred,
      KoCause.bomb: KoEffect.blast,
      KoCause.mine: KoEffect.blast,
      KoCause.missile: KoEffect.blast,
      KoCause.airStrike: KoEffect.blast,
      KoCause.fire: KoEffect.burn,
      KoCause.sea: KoEffect.soggy,
      KoCause.pit: KoEffect.shred, // (bursting up from the tacks)
      KoCause.spikes: KoEffect.shred,
      KoCause.saw: KoEffect.cut,
    };
    expect(want.keys.toSet(), KoCause.values.toSet()); // (every cause is listed)
    for (final MapEntry(key: cause, value: effect) in want.entries) {
      expect(koEffectFor(cause), effect, reason: cause.name);
      final f = make();
      knockOut(f, cause);
      run(f, dt * 2);
      expect(artOf(f).koEffect, effect, reason: '${cause.name} in the art');
    }
  });

  for (final ember in [false, true]) {
    test('${ember ? 'Ember' : 'Prism'}: a shred makes one scrap per facet, and every one lands within 4 s', () {
      final f = make(ember: ember);
      knockOut(f, KoCause.punch);
      run(f, dt * 2);
      final art = artOf(f);
      expect(art.scraps.length, art.body.facetCount);
      expect(art.body.facetCount, ember ? 68 : 70);
      run(f, 4, draw: true);
      expect(art.scraps.every((s) => s.landed), isTrue);
      // On the floor (none fell through it), lying flat.
      for (final s in art.scraps) {
        expect(s.at.dy, lessThanOrEqualTo(floor));
        expect(s.turn % 180, closeTo(0, 1e-6));
      }
    });
  }

  test('scraps falling into the sea are gone; over a pit they rest on top of the tacks', () {
    const layout = ArenaLayout(width: 2400, edgeMargin: 60, pits: [Pit(centreX: 380, width: 300)], sea: [Sea(fromX: 700, toX: 1100)]);
    final f = make(layout: layout);
    knockOut(f, KoCause.bomb); // (a blast throws scraps every way: some over the pit on the left, some into the sea on the right)
    run(f, dt * 2);
    final art = artOf(f), made = art.scraps.length;
    run(f, 4.2);
    expect(art.scraps.length, lessThan(made)); // some fell into the sea...
    var onTacks = 0;
    for (final s in art.scraps) {
      expect(s.landed, isTrue);
      expect(layout.seaUnder(s.at.dx), isNull, reason: 'a scrap left lying in the sea at x ${s.at.dx}');
      if (layout.pits.first.isOver(s.at.dx)) {
        expect(s.at.dy, closeTo(floor - Pit.tackHeight - 2, 0.01)); // ...the ones over the pit lie on the tacks
        onTacks++;
      }
    }
    expect(onTacks, greaterThan(0));
  });

  for (final cause in [KoCause.pit, KoCause.spikes]) {
    test('${cause.name}: a shred bursting up and out from underneath, the scraps resting on the tacks or spike wall and the floor', () {
      const wall = Barrier(centreX: 720, width: 40, height: 60); // (just past the pit)
      const layout = ArenaLayout(width: 2400, edgeMargin: 60, pits: [Pit(centreX: 600, width: 150)], spikeWalls: [wall]);
      final f = make(layout: layout);
      knockOut(f, cause);
      run(f, dt * 6); // (past the hit-stop)
      final art = artOf(f);
      expect(art.koEffect, KoEffect.shred);
      expect(art.scraps.length, art.body.facetCount);
      final rising = art.scraps.where((s) => s.vy < 0).length;
      expect(rising, greaterThan(art.scraps.length * 0.8)); // nearly all of them going up
      final spread = art.scraps.map((s) => s.vx).fold<double>(0, (m, v) => max(m, v.abs()));
      expect(spread, greaterThan(100)); // ...and outward
      run(f, 4.2);
      expect(art.scraps.length, art.body.facetCount); // none gone: the tacks and the wall are something to rest on
      final top = wall.rect(floor).top;
      var onTacks = 0, onWall = 0;
      for (final s in art.scraps) {
        expect(s.landed, isTrue);
        if (layout.pits.first.isOver(s.at.dx)) {
          expect(s.at.dy, closeTo(floor - Pit.tackHeight - 2, 0.01));
          onTacks++;
        } else if ((s.at.dy - (top - 2)).abs() < 0.01) {
          onWall++;
        } else {
          expect(s.at.dy, anyOf(closeTo(floor - 2, 0.01), lessThan(floor)));
        }
      }
      expect(onTacks + onWall, greaterThan(0));
    });
  }

  for (final effect in KoEffect.values) {
    test('$effect: the next round rebuilds the fighter at its start position, with no scraps left (even with scraps still in the air)', () {
      final f = make();
      final cause = {
        KoEffect.shred: KoCause.punch,
        KoEffect.blast: KoCause.bomb,
        KoEffect.burn: KoCause.fire,
        KoEffect.soggy: KoCause.sea,
        KoEffect.cut: KoCause.saw,
      }[effect]!;
      knockOut(f, cause);
      run(f, 0.3, draw: true); // (scraps still flying)
      final art = artOf(f);
      expect(art.koEffect, effect);
      f.position.x += 300; // (as if it had been thrown somewhere)
      f.reset(); // the next round
      expect(f.position.x, 600);
      run(f, 0.1, draw: true);
      expect(art.rebuilding, isTrue);
      run(f, FoldedPrismArt.rebuildDrop + FoldedPrismArt.rebuildTime + 0.1, draw: true);
      expect(art.koEffect, isNull);
      expect(art.scraps, isEmpty);
      final r = PictureRecorder();
      f.art.render(Canvas(r), f);
      r.endRecording().dispose();
      expect(art.outlineBounds.isEmpty, isFalse); // the fighter itself is drawn again
    });
  }

  test('the particle budget (120, both fighters together) holds over 20 knockouts in a row', () {
    final a = make(), b = make(ember: true, right: false, x: 900);
    var most = 0;
    for (var round = 0; round < 20; round++) {
      run(a, 0.1);
      run(b, 0.1);
      a.takeHit(cause: KoCause.values[round % KoCause.values.length]);
      b.takeHit(cause: KoCause.values[(round + 3) % KoCause.values.length]); // (both at once: a double knockout)
      for (var i = 0; i < 70; i++) {
        a.art.update(dt, a);
        b.art.update(dt, b);
        most = most > FoldedArt.particlesNow ? most : FoldedArt.particlesNow;
        expect(FoldedArt.particlesNow, lessThanOrEqualTo(FoldedPrismArt.maxParticles), reason: 'round $round frame $i');
      }
      a.reset();
      b.reset();
    }
    expect(most, greaterThan(60));
  });

  test('every knockout effect draws, both ways, Prism and Ember (and the Test Lab preview rebuilds after 2 s)', () {
    for (final ember in [false, true]) {
      for (final right in [true, false]) {
        for (final effect in KoEffect.values) {
          final f = make(ember: ember, right: right);
          run(f, 0.1);
          (f.art as FoldedSwitchArt).previewKo(effect);
          run(f, dt);
          expect(artOf(f).koEffect, effect);
          expect(() => run(f, 2.8, draw: true), returnsNormally, reason: '$effect ${right ? 'right' : 'left'} ${ember ? 'Ember' : 'Prism'}');
          expect(artOf(f).koEffect, isNull, reason: 'rebuilt after the preview');
        }
      }
    }
  });

  test('folded Ember: the same skeleton and poses as Prism, its own head (crest, slash eye, no headband or ear)', () {
    final prism = make(), ember = make(ember: true);
    run(prism, 0.5);
    run(ember, 0.5);
    expect(artOf(ember).body.ember, isTrue);
    expect(artOf(ember).body.head, isNull);
    expect(artOf(ember).body.emberHead, isNotNull);
    expect(artOf(prism).body.emberHead, isNull);
    expect(artOf(ember).body.palette.mid, const Color(0xFFF47C58));
    final r = PictureRecorder();
    ember.art.render(Canvas(r), ember);
    r.endRecording().dispose();
  });

  group('the chainsaw cut', () {
    final fighters = <String, FoldedSwitchArt Function()>{'Prism': FoldedSwitchArt.new, 'Ember': FoldedSwitchArt.ember, 'Moss': FoldedSwitchArt.moss, 'Violet': FoldedSwitchArt.violet};

    /// Cut [f] in two with a saw and run the halves' fall for [seconds].
    FoldedPrismArt cut(Fighter f, {double seconds = 2}) {
      knockOut(f, KoCause.saw);
      run(f, dt * 2);
      final art = artOf(f);
      expect(art.koEffect, KoEffect.cut);
      run(f, seconds - dt * 2, draw: true);
      return art;
    }

    /// The scraps of half [g] (0 the upper, 1 the lower) still there.
    List<Scrap> half(FoldedPrismArt art, int g) => [for (final s in art.scraps) if (s.group == g) s];

    // Where the fighter stands (or hangs) when the saw gets it; the ledges are 200 wide.
    const ledge = Ledge(centreX: 700, width: 200, height: 160), low = Ledge(centreX: 700, width: 200, height: 40);
    final places = <String, (ArenaLayout, double, double)>{
      'on a flat floor': (const ArenaLayout(width: 2400, edgeMargin: 60), 600, floor),
      'in the air beside a ledge': (const ArenaLayout(width: 2400, edgeMargin: 60, ledges: [ledge]), 580, floor - 220),
      'beside a low ledge': (const ArenaLayout(width: 2400, edgeMargin: 60, ledges: [low]), 585, floor),
      'on a ledge with one side over its edge': (const ArenaLayout(width: 2400, edgeMargin: 60, ledges: [ledge]), 795, floor - 160),
    };

    for (final MapEntry(key: name, value: art) in fighters.entries) {
      for (final right in [true, false]) {
        for (final MapEntry(key: where, value: (layout, x0, y)) in places.entries) {
          // (Facing left: the place mirrored, so the same side of the fighter is over the edge or by the ledge.)
          final x = right ? x0 : 2 * 700 - x0;
          test('$name facing ${right ? 'right' : 'left'}, $where: within 2 s both halves land lying flat (turned 90 degrees), resting on the ground under them', () {
            final f = make(art: art(), right: right, x: x, layout: layout)..position.y = y; // (its floor stays the floor)
            final a = cut(f);
            expect(a.scraps.every((s) => s.landed), isTrue);
            for (final g in [0, 1]) {
              final h = half(a, g);
              expect(h, isNotEmpty, reason: 'half $g');
              for (final s in h) {
                expect(s.turn.abs(), 90, reason: 'half $g');
              }
              final middle = h.fold(0.0, (m, s) => m + s.at.dx) / h.length, lowest = h.map((s) => s.at.dy).reduce(max);
              final ground = layout.groundBelow(middle, lowest, floor);
              expect(lowest, closeTo(ground - 2, 0.01), reason: 'half $g, middle at x ${middle.toStringAsFixed(1)}');
            }
            // The halves turned opposite ways: the top falls back, the legs topple forward.
            expect(half(a, 0).first.turn.sign, -half(a, 1).first.turn.sign);
          });
        }

        test('$name facing ${right ? 'right' : 'left'}: both arms and the head are in the upper half, both legs in the lower', () {
          final f = make(art: art(), right: right);
          final a = cut(f, seconds: 0.1);
          final b = a.body;
          final arms = {...b.upperArmB.values, ...b.forearmB.values, ...b.upperArmF.values, ...b.forearmF.values, b.fistB, b.fistF};
          final legs = {...b.thighB.values, ...b.shinB.values, ...b.thighF.values, ...b.shinF.values, b.footB, b.footF};
          final head = b.head?.head ?? b.emberHead?.head ?? b.crownHead!.head;
          var seen = (arms: 0, legs: 0, head: 0);
          for (final s in a.scraps) {
            final p = a.partOf(s);
            if (arms.contains(p)) {
              expect(s.group, 0, reason: 'an arm');
              seen = (arms: seen.arms + 1, legs: seen.legs, head: seen.head);
            } else if (legs.contains(p)) {
              expect(s.group, 1, reason: 'a leg');
              seen = (arms: seen.arms, legs: seen.legs + 1, head: seen.head);
            } else if (p == head) {
              expect(s.group, 0, reason: 'the head');
              seen = (arms: seen.arms, legs: seen.legs, head: seen.head + 1);
            }
          }
          expect(seen.arms, greaterThan(0));
          expect(seen.legs, greaterThan(0));
          expect(seen.head, greaterThan(0));
        });

        test('$name facing ${right ? 'right' : 'left'}: over the sea, the half that comes down in it is gone', () {
          // The sea behind the fighter: the top half falls back into it, the legs topple forward onto the floor.
          final layout = ArenaLayout(width: 2400, edgeMargin: 60, sea: [right ? const Sea(fromX: 200, toX: 590) : const Sea(fromX: 610, toX: 1000)]);
          final f = make(art: art(), right: right, layout: layout);
          final a = cut(f);
          expect(half(a, 0), isEmpty, reason: 'the top half');
          expect(half(a, 1), isNotEmpty, reason: 'the legs');
          expect(half(a, 1).every((s) => s.landed && s.turn.abs() == 90), isTrue);
          // A fighter right in the middle of the sea: both halves are gone.
          final both = make(art: art(), right: right, x: 600, layout: const ArenaLayout(width: 2400, edgeMargin: 60, sea: [Sea(fromX: 200, toX: 1000)]));
          expect(cut(both).scraps, isEmpty);
        });
      }
    }
  });
}
