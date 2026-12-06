import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_art.dart';

Fighter make(FighterArt art) =>
    Fighter(color: const Color(0xFF29B6F6), input: PlayerInput(), facingRight: true, startPosition: Vector2(600, 600), art: art);

/// Draws the fighter onto a throwaway canvas (fails the test if drawing throws).
void draw(Fighter f) {
  final recorder = ui.PictureRecorder();
  f.render(Canvas(recorder));
  recorder.endRecording().dispose();
}

void main() {
  for (final entry in {'Prism': PrismArt.new, 'Ember': EmberArt.new}.entries) {
    test('${entry.key} can draw every state, facing both ways', () {
      final opponent = make(PrismArt())..position.x = 900;
      for (final facingRight in [true, false]) {
        final f = make(entry.value())..facingRight = facingRight;
        void frame(double dt) {
          f.step(dt, opponent);
          f.update(dt);
          draw(f);
        }

        frame(0.016); // idle
        f.input.right = true;
        frame(0.1); // walking
        f.input.right = false;
        f.input.attackPressed = true;
        for (var i = 0; i < 30; i++) {
          frame(0.016); // windup, active, recovery
        }
        f.input.block = true;
        frame(0.016); // blocking
        f.input.block = false;
        frame(0.016);
        f.input.dashPressed = true;
        for (var i = 0; i < 10; i++) {
          frame(0.016); // dashing, with afterimages
        }
        f.getBlocked();
        frame(0.1); // stunned
        f.takeHit();
        f.flash();
        for (var i = 0; i < 50; i++) {
          f.update(0.016); // white flash, then falling apart
          draw(f);
        }
      }
    });
  }

  test('the art does not change the hitboxes', () {
    final f = make(EmberArt());
    // At fighterScale 0.75: a 60 x 120 body, and the attack box at chest height (90 to 60 px above the floor).
    expect(f.body, const Rect.fromLTWH(570, 480, 60, 120));
    expect(f.attackBox, const Rect.fromLTWH(630, 510, Fighter.attackReach, 30));
    f.facingRight = false;
    expect(f.attackBox, const Rect.fromLTWH(570 - Fighter.attackReach, 510, Fighter.attackReach, 30));
  });
}
