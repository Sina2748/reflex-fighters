import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/art_style.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_art.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/folded/folded_prism_art.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/scale.dart';

// Task 8.4: the stick's hit zone is the drawn stick, and the drawn stick is out from the first frame of the hit.

const dt = 1 / 60;
const floor = 1000.0;

Fighter make(double x, {bool right = true, ArenaLayout layout = const ArenaLayout(width: 2400)}) => Fighter(
    color: const Color(0xFF000000), art: FoldedSwitchArt(), input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: layout);

/// The drawn stick (world space) while it is out: from the folded art, as the game draws it.
Rect drawnStick(Fighter f) {
  final art = (f.art as FoldedSwitchArt).folded;
  expect(art.stickOut, isTrue);
  final c = FoldedPrismArt.stickOutCentre, side = f.facingRight ? 1 : -1;
  Offset w(Offset feet) => Offset(f.position.x + side * feet.dx * fighterScale, f.position.y + feet.dy * fighterScale);
  final a = w(c - const Offset(stickLength / 2, stickThickness / 2)), b = w(c + const Offset(stickLength / 2, stickThickness / 2));
  return Rect.fromPoints(a, b);
}

/// A 2 PLAYERS match, past the countdown, P1 at [x1] with a stick and P2 at [x2] standing still.
MatchController fight(double x1, double x2, {ArenaLayout layout = const ArenaLayout(width: 2400)}) {
  final m = MatchController(make(x1, layout: layout), make(x2, right: false, layout: layout), random: Random(1));
  m.start(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  m.items.clear();
  m.p1.pickUpStick();
  return m;
}

/// P1 swings once; the match runs through the whole swing.
void swing(MatchController m) {
  m.p1.input.attackPressed = true;
  for (var i = 0; i < 40 && m.phase == MatchPhase.fighting; i++) {
    m.update(dt);
    m.p1.update(dt);
    m.p2.update(dt);
  }
}

void main() {
  setUp(() => ArtStyle.folded = true);

  test('the swing times are unchanged (0.14 s wind-up, 0.10 s out, 0.30 s back) and the tip still reaches 120 px', () {
    expect((Fighter.stickWindupTime, Fighter.stickActiveTime, Fighter.stickRecoveryTime), (0.14, 0.10, 0.30));
    expect(Fighter.stickReach, 120);
  });

  test('on every frame the stick is out, its hit zone is the drawn stick (within 1 px): both ways, on the ground and in the air', () {
    for (final right in [true, false]) {
      for (final air in [false, true]) {
        final f = make(1200, right: right)..pickUpStick();
        final far = make(right ? 2300 : 100, right: !right);
        for (var i = 0; i < 30; i++) {
          f.update(dt);
        }
        if (air) {
          f.input.jumpPressed = true;
          f.step(dt, far);
        }
        f.input.attackPressed = true;
        var out = 0, firstOut = -1, frame = 0;
        for (var i = 0; i < 40; i++) {
          f.step(dt, far);
          f.update(dt);
          frame++;
          if (!f.isAttackActive) continue;
          if (firstOut < 0) firstOut = frame;
          out++;
          final zone = f.attackBox, drawn = drawnStick(f);
          for (final (a, b) in [(zone.left, drawn.left), (zone.right, drawn.right), (zone.top, drawn.top), (zone.bottom, drawn.bottom)]) {
            expect(a, closeTo(b, 1), reason: 'right $right, air $air, frame $frame');
          }
          final tip = right ? zone.right : zone.left, front = right ? f.position.x + f.size.x / 2 : f.position.x - f.size.x / 2;
          expect((tip - front).abs(), closeTo(Fighter.stickReach, 1e-9)); // full stretch, from the first frame on
        }
        expect(out, greaterThanOrEqualTo(5), reason: 'right $right, air $air');
      }
    }
  });

  test('the drawn stick is out at full stretch on the very first frame of the hit', () {
    final f = make(1200)..pickUpStick();
    final far = make(2300, right: false);
    f.input.attackPressed = true;
    final art = (f.art as FoldedSwitchArt).folded;
    for (var i = 0; i < 40; i++) {
      f.step(dt, far);
      f.update(dt);
      if (f.isAttackActive) {
        expect(art.stickOut, isTrue);
        expect(art.stickEnd!.dx * fighterScale, closeTo(Fighter.bodyWidth / 2 + Fighter.stickReach, 1));
        return;
      }
      expect(art.stickOut, isFalse); // (not before)
    }
    fail('no hit frame');
  });

  test('a knockout shows the blow: on the hit frame and through the hit-stop the stick is drawn out, in the hand', () {
    final m = fight(1000, 1000 + Fighter.bodyWidth + 100);
    final art = (m.p1.art as FoldedSwitchArt).folded;
    m.onHit = (defender) => m.p1.art.impact(landed: true, at: FighterGame.stickContact(m.p1, defender)); // (as the game does)
    m.p1.input.attackPressed = true;
    var after = -1;
    for (var i = 0; i < 60; i++) {
      m.update(dt); // (as the game: the match, then the drawing)
      m.p1.update(dt);
      m.p2.update(dt);
      if (after < 0 && m.p2.state == FighterState.defeated) after = 0;
      if (after < 0) continue;
      if (after <= 3) {
        expect(art.stickOut, isTrue, reason: '$after frames after the knockout: the stick must still be out');
        final (grip, fist) = art.heldPointAndFist(art.heldGrip!)!;
        final drawnGrip = FoldedPrismArt.stickOutCentre + const Offset(-stickLength / 6, 0);
        expect((fist - drawnGrip).distance, lessThan(12), reason: 'the fist holds the stick (not still raised behind the head)');
        expect(grip, isNotNull);
      }
      after++;
    }
    expect(after, greaterThan(3));
    expect(m.p2.koCause, KoCause.stick);
  });

  test('a fighter touching the tip is knocked out; one 1 px past it is safe', () {
    for (final (gap, ko) in [(Fighter.stickReach - 1, true), (Fighter.stickReach + 1, false)]) {
      final m = fight(1000, 1000 + Fighter.bodyWidth + gap);
      swing(m);
      expect(m.p2.koCause == KoCause.stick, ko, reason: 'a gap of $gap px');
    }
  });

  test('a fighter above or below the drawn stick is safe', () {
    // Below: P1 up on a ledge, P2 on the floor beside it, its head just under the stick (the old, taller box reached it).
    const ledge = Ledge(centreX: 1000, width: 200, height: 45);
    const layout = ArenaLayout(width: 2400, ledges: [ledge]);
    final m = fight(1040, 1040 + Fighter.bodyWidth + 40, layout: layout);
    m.p1.position.y = floor - ledge.height;
    m.update(dt);
    expect(m.p1.standingLedge, ledge);
    expect(m.p2.body.top, greaterThan(m.p1.stickBox.bottom)); // (just under it)
    expect(m.p2.body.top, lessThan(m.p1.position.y - Fighter.bodyHeight * 0.5)); // (inside where the old box reached)
    swing(m);
    expect(m.p2.state, isNot(FighterState.defeated), reason: 'hit from below the stick');

    // Above: P2 on a little ledge with its feet just over the stick (the old box reached 90 px up: it would have hit).
    const step = Ledge(centreX: 1000 + Fighter.bodyWidth + 70, width: 80, height: 88);
    final high = ArenaLayout(width: 2400, ledges: const [step]);
    final a = fight(1000, step.centreX, layout: high);
    a.p2.position.y = floor - step.height;
    a.update(dt);
    expect(a.p2.standingLedge, step);
    expect(a.p2.body.bottom, lessThan(a.p1.stickBox.top));
    swing(a);
    expect(a.p2.state, isNot(FighterState.defeated), reason: 'hit from above the stick');
  });

  test('a paper wall right in front still breaks: the swing comes through there', () {
    const wall = Barrier(centreX: 1000 + Fighter.bodyWidth / 2 + 16, width: 30, height: 220, material: WallMaterial.paper);
    const layout = ArenaLayout(width: 2400, walls: [wall]);
    final m = fight(1000, 2000, layout: layout);
    expect(m.hazards.isStanding(wall), isTrue);
    swing(m);
    expect(m.hazards.isStanding(wall), isFalse);
    expect(Hazards.crumbleTime, greaterThan(0));
  });

  test('the impact star goes where the stick meets the other fighter, at the stick', () {
    final m = fight(1000, 1000 + Fighter.bodyWidth + 50);
    final at = FighterGame.stickContact(m.p1, m.p2);
    expect(at.dx * fighterScale, closeTo(Fighter.bodyWidth / 2 + 50, 1e-9)); // their near edge
    expect(-at.dy * fighterScale, closeTo(Fighter.stickHitHeight, 1e-9));
  });
}
