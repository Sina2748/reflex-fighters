import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';

void main() {
  testWithGame<FighterGame>('arena loads with two fighters', FighterGame.new, (game) async {
    await game.ready();
    expect(game.world.children.whereType<RectangleComponent>().length, 1); // floor
    expect(game.p1.position.x < game.p2.position.x, isTrue);
  });
}
