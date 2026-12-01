import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import 'controls.dart';
import 'env.dart';
import 'fighter.dart';
import 'match.dart';

/// The whole game: arena, two fighters, the match rules and the on-screen text.
class FighterGame extends FlameGame with KeyboardEvents {
  FighterGame()
      : super(camera: CameraComponent.withFixedResolution(width: arenaWidth, height: arenaHeight));

  static const double arenaWidth = 1280;
  static const double arenaHeight = 720;
  static const double floorY = 600;

  final p1Input = PlayerInput();
  final p2Input = PlayerInput();
  late final Fighter p1;
  late final Fighter p2;
  late final MatchController match;

  late final TextComponent _banner;
  late final TextComponent _timer;
  late final TextComponent _hint;

  @override
  Color backgroundColor() => const Color(0xFF0E1A2B);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;

    world.add(RectangleComponent(
      position: Vector2(0, floorY),
      size: Vector2(arenaWidth, arenaHeight - floorY),
      paint: Paint()..color = const Color(0xFF1F3A5F),
    ));

    p1 = Fighter(
      color: const Color(0xFF29B6F6),
      input: p1Input,
      facingRight: true,
      startPosition: Vector2(380, floorY),
    );
    p2 = Fighter(
      color: const Color(0xFFFF7043),
      input: p2Input,
      facingRight: false,
      startPosition: Vector2(900, floorY),
    );
    world.addAll([p1, p2]);
    match = MatchController(p1, p2);

    _banner = _text(Vector2(arenaWidth / 2, 220), 56, anchor: Anchor.center);
    _timer = _text(Vector2(arenaWidth / 2, 40), 44, anchor: Anchor.topCenter);
    world.add(_ScorePips(this)..position = Vector2(arenaWidth / 2, 116));
    _hint = _text(Vector2(arenaWidth / 2, arenaHeight - 24), 20,
        anchor: Anchor.bottomCenter, color: const Color(0xFFB0BEC5));
    _text(Vector2(40, 40), 22, color: const Color(0xFF29B6F6)).text = 'P1  ${player1Keys.label}';
    _text(Vector2(arenaWidth - 40, 40), 22, anchor: Anchor.topRight, color: const Color(0xFFFF7043)).text =
        'P2  ${player2Keys.label}';

    if (!isProd) {
      _text(Vector2(16, arenaHeight - 16), 18, anchor: Anchor.bottomLeft, color: const Color(0xFFFFEB3B)).text =
          appEnv.toUpperCase();
    }
  }

  TextComponent _text(Vector2 pos, double fontSize,
      {Anchor anchor = Anchor.topLeft, Color color = const Color(0xFFFFFFFF)}) {
    final t = TextComponent(
      text: '',
      position: pos,
      anchor: anchor,
      textRenderer: TextPaint(style: TextStyle(fontSize: fontSize, color: color, fontWeight: FontWeight.bold)),
    );
    world.add(t);
    return t;
  }

  @override
  void update(double dt) {
    super.update(dt);
    match.update(dt);
    _banner.text = match.banner;
    _timer.text = match.roundTimeLeft.ceil().toString();
    _hint.text = match.phase == MatchPhase.matchOver ? 'Press SPACE or ENTER to play again' : '';
  }

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    player1Keys.apply(event, keysPressed, p1Input);
    player2Keys.apply(event, keysPressed, p2Input);

    if (event is KeyDownEvent &&
        match.phase == MatchPhase.matchOver &&
        (event.logicalKey == LogicalKeyboardKey.space || event.logicalKey == LogicalKeyboardKey.enter)) {
      match.restart();
    }
    return KeyEventResult.handled;
  }
}

/// Round-win markers under the timer: filled circle = round won.
class _ScorePips extends PositionComponent {
  _ScorePips(this.game);
  final FighterGame game;

  @override
  void render(Canvas canvas) {
    void pip(double x, bool won, Color c) {
      final paint = Paint()
        ..color = c
        ..style = won ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawCircle(Offset(x, 0), 10, paint);
    }

    const blue = Color(0xFF29B6F6);
    const orange = Color(0xFFFF7043);
    for (var i = 0; i < MatchController.roundsToWin; i++) {
      pip(-40 - i * 30, game.match.p1Wins > i, blue);
      pip(40 + i * 30, game.match.p2Wins > i, orange);
    }
  }
}
