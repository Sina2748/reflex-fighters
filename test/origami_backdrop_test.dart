import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/menu_art.dart';
import 'package:reflex_fighters/game/origami_backdrop.dart';

// The menus' background: a moving night scene of classic origami (cranes, a paper plane, a boat on a lake, tulips, a
// lotus, a frog, a fox and a butterfly), standing still with SCREEN SHAKE off (calm).

/// The scene at [time] as pixels (a quarter size: enough to compare two pictures).
Future<Uint8List> pixels(double time, {bool calm = false, bool bank = true, bool stage = false}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)..scale(0.25);
  OrigamiBackdrop.draw(canvas, time, calm: calm, bank: bank);
  if (stage) OrigamiBackdrop.stageLife(canvas, time, MenuLayout.stageLeft, MenuLayout.stageFloorY, calm: calm);
  final picture = recorder.endRecording();
  final image = await picture.toImage(320, 180);
  final data = await image.toByteData();
  picture.dispose();
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  test('the scene draws without an error at many moments from 0 to 200 s, with the bank and without (the main menu: its stage life instead)', () {
    for (var t = 0.0; t <= 200; t += 0.37) {
      for (final bank in [true, false]) {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        OrigamiBackdrop.draw(canvas, t, bank: bank);
        if (!bank) OrigamiBackdrop.stageLife(canvas, t, MenuLayout.stageLeft, MenuLayout.stageFloorY);
        recorder.endRecording().dispose();
      }
    }
  });

  test('it moves: two moments are two different pictures', () async {
    expect(await pixels(3), isNot(await pixels(9)));
    expect(await pixels(3, bank: false, stage: true), isNot(await pixels(9, bank: false, stage: true)));
  });

  test('calm (SCREEN SHAKE off): the same picture at any time, with the bank and on the main menu\'s stage', () async {
    final still = await pixels(0, calm: true), stillStage = await pixels(0, calm: true, bank: false, stage: true);
    for (final t in [1.0, 17.5, 63.2, 199.9]) {
      expect(await pixels(t, calm: true), still, reason: 'at $t s');
      expect(await pixels(t, calm: true, bank: false, stage: true), stillStage, reason: 'at $t s, the main menu');
    }
  });
}
