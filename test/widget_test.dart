import 'package:flutter_test/flutter_test.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flame/components.dart';
import 'package:reflex_fighters/game/fighter_game.dart';

void main() {
  testWithGame<FighterGame>('arena loads with two fighters', FighterGame.new, (game) async {
    await game.ready();
    final boxes = game.world.children.whereType<RectangleComponent>();
    expect(boxes.length, 3); // floor + two fighters
  });
}
