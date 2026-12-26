import 'dart:ui';

import 'package:flame/components.dart' show Vector2;
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/menu_screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// The main menu's dark fighters are drawn in a layer only as big as their box (not the whole screen): every pose the
// stage can show (punches, blocks, shoves, jumps, dashes) stays inside that box, so nothing is ever cut off.

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

const margin = 400.0; // the picture's room around the fighter's own box

void main() {
  testWithGame<FighterGame>('every stage pose of every fighter stays inside its layer box', newGame, (g) async {
    await g.ready();
    final scenes = StageScenes(g.stageFighters);
    final fighters = [...g.stageFighters, ...g.joinFighters];
    var checked = 0;
    for (final item in [MenuItem.survival, MenuItem.twoPlayer, MenuItem.party, MenuItem.howToPlay]) {
      for (var frame = 0; frame < 300; frame++) {
        scenes.update(1 / 60, item, calm: false);
        if (frame % 5 != 0) continue;
        for (final (n, f) in fighters.indexed) {
         for (final right in [true, false]) {
          f.facingRight = right;
          final box = MenuScreens.layerBox(f.size);
          final w = (f.size.x + 2 * margin).toInt(), h = (f.size.y + 2 * margin).toInt();
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder)..translate(margin, margin);
          f.render(canvas);
          final picture = recorder.endRecording();
          final image = await picture.toImage(w, h);
          final data = (await image.toByteData())!.buffer.asUint8List();
          picture.dispose();
          image.dispose();
          final inside = box.shift(const Offset(margin, margin)).inflate(1);
          var outside = 0, drawn = 0;
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              if (data[(y * w + x) * 4 + 3] == 0) continue;
              drawn++;
              if (!inside.contains(Offset(x + .5, y + .5))) outside++;
            }
          }
          expect(drawn, greaterThan(0));
          expect(outside, 0, reason: 'fighter $n (facing ${right ? 'right' : 'left'}) on ${item.name}, frame $frame: $outside pixels outside its box');
          checked++;
         }
        }
      }
    }
    expect(checked, greaterThan(400));
  });

  test('the box is a little bigger than the fighter, far smaller than the screen', () {
    final box = MenuScreens.layerBox(Vector2(60, 120));
    expect(box.contains(Offset.zero) && box.contains(const Offset(60, 120)), isTrue);
    expect(box.width * box.height * 1.45 * 1.45, lessThan(1280 * 720 / 4));
  });
}
