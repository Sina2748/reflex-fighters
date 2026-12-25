import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart' show Color, Canvas;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import 'board.dart';
import 'frame_time.dart';
import 'board_art.dart';
import 'browser_store.dart';
import 'leaderboard.dart';

/// The second-screen board: the game's page opened with ?board shows only
/// this, full screen. It reads the scores the game saves on this computer.
/// Staff can clear the board here (and only here) with Shift+R three times in 2 s.
class BoardGame extends FlameGame with KeyboardEvents {
  BoardGame({ScoreStore? store})
      : view = BoardView(store ?? createBrowserStore()),
        super(camera: CameraComponent.withFixedResolution(width: 1280, height: 720));

  final BoardView view;

  /// Seconds since the board opened (drives the blinking of new entries).
  double clock = 0;

  @override
  Color backgroundColor() => const Color(0xFF0E1A2B);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    world.add(_BoardPicture(this));
  }

  @override
  void update(double dt) {
    dt = min(dt, maxFrameTime); // (a hidden tab's long gap counts as one short frame, as in the game)
    super.update(dt);
    clock += dt;
    view.update(dt, DateTime.now());
  }

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    final shift = keysPressed.contains(LogicalKeyboardKey.shiftLeft) || keysPressed.contains(LogicalKeyboardKey.shiftRight);
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyR && shift) {
      view.staffResetKey(DateTime.now());
    }
    return KeyEventResult.handled;
  }
}

class _BoardPicture extends PositionComponent {
  _BoardPicture(this.game);
  final BoardGame game;

  @override
  void render(Canvas canvas) {
    final now = DateTime.now();
    drawBoard(
      canvas,
      game.view.entries,
      nowPlaying: BoardView.nowPlaying(game.view.live, now),
      isFlashing: (e) => game.view.isFlashing(e, now),
      clock: game.clock,
    );
  }
}
