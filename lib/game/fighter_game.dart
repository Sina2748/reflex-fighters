import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';

import 'env.dart';

/// The whole game. For now (Phase 0) it only draws the arena and two
/// placeholder fighters, so we can check that building and hosting work.
class FighterGame extends FlameGame {
  FighterGame() : super(camera: CameraComponent.withFixedResolution(width: arenaWidth, height: arenaHeight));

  static const double arenaWidth = 1280;
  static const double arenaHeight = 720;
  static const double floorY = 600;

  @override
  Color backgroundColor() => const Color(0xFF0E1A2B);

  @override
  Future<void> onLoad() async {
    final world = this.world;
    camera.viewfinder.anchor = Anchor.topLeft;

    // Floor.
    world.add(RectangleComponent(
      position: Vector2(0, floorY),
      size: Vector2(arenaWidth, arenaHeight - floorY),
      paint: Paint()..color = const Color(0xFF1F3A5F),
    ));

    // Two placeholder fighters (plain boxes until Phase 2 adds art).
    world.add(_box(Vector2(320, floorY), const Color(0xFF29B6F6)));
    world.add(_box(Vector2(960, floorY), const Color(0xFFFF7043)));

    world.add(TextComponent(
      text: 'REFLEX FIGHTERS',
      position: Vector2(arenaWidth / 2, 120),
      anchor: Anchor.center,
      textRenderer: TextPaint(
        style: const TextStyle(fontSize: 64, color: Color(0xFFFFFFFF), fontWeight: FontWeight.bold),
      ),
    ));

    // Show the environment name on test builds so we never mix them up.
    if (!isProd) {
      world.add(TextComponent(
        text: appEnv.toUpperCase(),
        position: Vector2(16, 16),
        textRenderer: TextPaint(style: const TextStyle(fontSize: 24, color: Color(0xFFFFEB3B))),
      ));
    }
  }

  RectangleComponent _box(Vector2 feet, Color color) => RectangleComponent(
        position: feet,
        size: Vector2(80, 160),
        anchor: Anchor.bottomCenter,
        paint: Paint()..color = color,
      );
}
