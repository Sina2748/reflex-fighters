import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/origami_backdrop.dart';

// The menus' background: a moving night scene of classic origami (cranes, a paper plane, a boat on a lake), standing
// still with SCREEN SHAKE off (calm).

/// The scene at [time] as pixels (a quarter size: enough to compare two pictures).
Future<Uint8List> pixels(double time, {bool calm = false, bool bank = true}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)..scale(0.25);
  OrigamiBackdrop.draw(canvas, time, calm: calm, bank: bank);
  final picture = recorder.endRecording();
  final image = await picture.toImage(320, 180);
  final data = await image.toByteData();
  picture.dispose();
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  test('the scene draws without an error at many moments from 0 to 200 s, with the bank and without (the main menu)', () {
    for (var t = 0.0; t <= 200; t += 0.37) {
      for (final bank in [true, false]) {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        OrigamiBackdrop.draw(canvas, t, bank: bank);
        recorder.endRecording().dispose();
      }
    }
  });

  test('it moves: two moments are two different pictures', () async {
    expect(await pixels(3), isNot(await pixels(9)));
    expect(await pixels(3, bank: false), isNot(await pixels(9, bank: false)));
  });

  test('calm (SCREEN SHAKE off): the same picture at any time, with the bank and without (the main menu)', () async {
    final still = await pixels(0, calm: true), stillStage = await pixels(0, calm: true, bank: false);
    for (final t in [1.0, 17.5, 63.2, 199.9]) {
      expect(await pixels(t, calm: true), still, reason: 'at $t s');
      expect(await pixels(t, calm: true, bank: false), stillStage, reason: 'at $t s, the main menu');
    }
  });
}
