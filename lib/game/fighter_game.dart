import 'dart:async';
import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import 'controls.dart';
import 'env.dart';
import 'version.dart';
import 'fighter.dart';
import 'fighter_art.dart';
import 'match.dart';
import 'menu.dart';
import 'sounds.dart';

/// The whole game: arena, two fighters, the match rules and the on-screen text.
class FighterGame extends FlameGame with KeyboardEvents {
  FighterGame({Sounds? sounds})
      : sounds = sounds ?? Sounds(),
        super(camera: CameraComponent.withFixedResolution(width: arenaWidth, height: arenaHeight));

  static const double arenaWidth = 1280;
  static const double arenaHeight = 720;
  static const double floorY = 600;

  static const Color blue = Color(0xFF29B6F6);
  static const Color orange = Color(0xFFFF7043);
  static const Color grey = Color(0xFFB0BEC5);
  static const Color white = Color(0xFFFFFFFF);
  static const double menuFontSize = 38;

  /// Player 2's corner hint in 2 PLAYERS: the full label (with the number pad
  /// keys) would run into the round timer, so the corner leaves those out.
  /// The title screen still shows the full keys.
  static const String p2CornerLabel = 'Arrows move   Up jump   , attack   . block   / dash';

  /// Survival's second corner line: the other key set, short enough to stay clear of the timer.
  static const String soloAltLabel = 'or  Arrows move  Up jump  , attack  . block  / dash';

  // --- Hit feedback tuning ("game feel") ---
  static const double hitShakeStrength = 8; // pixels
  static const double hitShakeTime = 0.2; // seconds
  static const double blockShakeStrength = 3;
  static const double blockShakeTime = 0.1;
  static const double sparkTime = 0.12;

  // --- The stick lying on the floor ---
  static const double stickBobHeight = 5; // pixels it floats up and down
  static const double stickBobsPerSecond = 1.5;
  static const double stickWobble = 0.12; // radians it rocks each way
  static const double stickBlinksPerSecond = 8; // while about to disappear

  final Sounds sounds;
  final p1Input = PlayerInput();
  final p2Input = PlayerInput();
  late final Fighter p1;
  late final Fighter p2;
  late final MatchController match;

  late final TextComponent _banner;
  late final TextComponent _timer;
  late final TextComponent _beaten; // "BEATEN: N" under the timer in Survival
  late final TextComponent _p1Corner;
  late final TextComponent _p2Corner;
  late final TextComponent _p1CornerAlt; // second line of keys in Survival
  late final TextComponent _soundLabel;

  // Title screen text.
  late final TextComponent _title;
  final _menuItems = <GameMode, TextComponent>{};
  late final TextComponent _menuMarker;
  GameMode? _menuShown; // which choice the menu was last drawn with
  late final TextComponent _p1Controls;
  late final TextComponent _p2Controls;

  // Winner screen text.
  late final TextComponent _winner;
  late final TextComponent _finalScore;
  late final TextComponent _streakLine;
  int _winnerColorFor = 0; // which player's colour _winner and _streakLine are drawn in

  /// "Best streak: EMBER 5" and "Best survival run: 3" on the title screen.
  late final TextComponent _bestStreak;
  late final TextComponent _bestRun;

  /// Blinking "Press SPACE or ENTER ..." line, used by the title and winner screens.
  late final TextComponent _prompt;

  /// Counts up while the game runs; drives the blinking prompt.
  double _clock = 0;

  // Screen shake: how hard, how long it lasts in total, and how long is left.
  final _random = Random();
  double _shakeStrength = 0;
  double _shakeTime = 0;
  double _shakeLeft = 0;

  /// Text for the version label: just the number on prod, plus the commit on test builds.
  static String get versionLabel =>
      isProd || buildCommit.isEmpty ? 'v$appVersion' : 'v$appVersion · $buildCommit';

  @override
  Color backgroundColor() => const Color(0xFF0E1A2B);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    unawaited(sounds.preload()); // loads in the background; the game doesn't wait

    world.add(RectangleComponent(
      position: Vector2(0, floorY),
      size: Vector2(arenaWidth, arenaHeight - floorY),
      paint: Paint()..color = const Color(0xFF1F3A5F),
    ));

    p1 = Fighter(
      color: blue,
      art: PrismArt(),
      input: p1Input,
      facingRight: true,
      startPosition: Vector2(380, floorY),
    );
    p2 = Fighter(
      color: orange,
      art: EmberArt(),
      input: p2Input,
      facingRight: false,
      startPosition: Vector2(900, floorY),
    );
    p1.onDash = p2.onDash = () => sounds.play(Sounds.dash);
    p1.onJump = p2.onJump = sounds.playJump;
    for (final f in [p1, p2]) {
      f.onStickBreak = () {
        sounds.playCrumple();
        f.art.crumpleStick();
      };
    }
    world.addAll([p1, p2]);
    match = MatchController(p1, p2)
      ..onHit = (defender) {
        sounds.play(Sounds.hit);
        defender.flash();
        _shake(hitShakeStrength, hitShakeTime);
      }
      ..onBlock = (contact) {
        sounds.play(Sounds.block);
        world.add(_Spark(Vector2(contact.dx, contact.dy)));
        _shake(blockShakeStrength, blockShakeTime);
      }
      ..onPickup = ((_) => sounds.playPickup())
      ..onFight = (() => sounds.play(Sounds.start))
      ..onMatchWon = () {
        if (match.celebrates) sounds.play(Sounds.win);
      };

    _banner = _text(Vector2(arenaWidth / 2, 220), 56, anchor: Anchor.center);
    _timer = _text(Vector2(arenaWidth / 2, 40), 44, anchor: Anchor.topCenter);
    world.add(_ScorePips(this)..position = Vector2(arenaWidth / 2, 116));
    world.add(_FloorStick(this));
    _beaten = _text(Vector2(arenaWidth / 2, 100), 26, anchor: Anchor.topCenter);
    _p1Corner = _text(Vector2(40, 40), 22, color: blue);
    _p2Corner = _text(Vector2(arenaWidth - 40, 40), 22, anchor: Anchor.topRight, color: orange);
    _p1CornerAlt = _text(Vector2(40, 70), 22, color: blue);

    // Title screen, top to bottom: title, mode menu, controls, best streak.
    _title = _text(Vector2(arenaWidth / 2, 130), 96, anchor: Anchor.center);
    for (final mode in GameMode.values) {
      _menuItems[mode] = _text(Vector2(arenaWidth / 2, 240 + mode.index * 48.0), menuFontSize, anchor: Anchor.center);
    }
    _menuMarker = _text(Vector2.zero(), menuFontSize, anchor: Anchor.centerRight);
    _p1Controls = _text(Vector2(arenaWidth / 2, 355), 24, anchor: Anchor.center, color: blue);
    _p2Controls = _text(Vector2(arenaWidth / 2, 392), 24, anchor: Anchor.center, color: orange);

    _winner = _text(Vector2(arenaWidth / 2, 230), 88, anchor: Anchor.center);
    _finalScore = _text(Vector2(arenaWidth / 2, 330), 56, anchor: Anchor.center);
    _streakLine = _text(Vector2(arenaWidth / 2, 405), 32, anchor: Anchor.center);
    _bestStreak = _text(Vector2(arenaWidth / 2, 430), 22, anchor: Anchor.center, color: grey);
    _bestRun = _text(Vector2(arenaWidth / 2, 458), 22, anchor: Anchor.center, color: grey);

    _prompt = _text(Vector2(arenaWidth / 2, 660), 30, anchor: Anchor.center, color: grey);

    // Bottom-left, above the QA/DEV label when there is one.
    _soundLabel = _text(Vector2(16, arenaHeight - (isProd ? 16 : 44)), 18, anchor: Anchor.bottomLeft, color: grey);

    if (!isProd) {
      _text(Vector2(16, arenaHeight - 16), 18, anchor: Anchor.bottomLeft, color: const Color(0xFFFFEB3B)).text =
          appEnv.toUpperCase();
    }

    // Version in the bottom-right corner, e.g. "v0.2.0" (prod) or "v0.2.0 · 1a2b3c4" (QA/dev).
    _text(Vector2(arenaWidth - 16, arenaHeight - 16), 18, anchor: Anchor.bottomRight, color: grey).text =
        versionLabel;
  }

  /// Start a screen shake, unless a stronger one is already running.
  void _shake(double strength, double time) {
    if (_shakeLeft > 0 && _shakeStrength > strength) return;
    _shakeStrength = strength;
    _shakeTime = _shakeLeft = time;
  }

  void _updateShake(double dt) {
    if (_shakeLeft <= 0) return;
    _shakeLeft -= dt;
    if (_shakeLeft <= 0) {
      camera.viewfinder.position = Vector2.zero(); // back to normal
      return;
    }
    // Jump to a random offset each frame, getting gentler as the shake ends.
    final s = _shakeStrength * (_shakeLeft / _shakeTime);
    camera.viewfinder.position = Vector2((_random.nextDouble() * 2 - 1) * s, (_random.nextDouble() * 2 - 1) * s);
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
    _clock += dt;
    _updateShake(dt);

    final onTitle = match.phase == MatchPhase.title;
    final onWinner = match.phase == MatchPhase.matchOver;
    _banner.text = onWinner ? '' : match.banner; // the winner screen has its own big text
    // The title, winner and run-over screens show no timer or corner labels.
    final inPlay = !onTitle && !onWinner;
    _timer.text = inPlay ? match.roundTimeLeft.ceil().toString() : '';
    final survival = match.mode == GameMode.survival;
    _beaten.text = inPlay && survival ? 'BEATEN: ${match.run.beaten}' : '';

    // Small control hints in the corners during play; big ones on the title screen.
    if (!inPlay) {
      _p1Corner.text = _p1CornerAlt.text = _p2Corner.text = '';
    } else if (survival) {
      _p1Corner.text = 'YOU  ${player1Keys.label}';
      _p1CornerAlt.text = soloAltLabel;
      _p2Corner.text = 'EMBER (CPU)';
    } else {
      _p1Corner.text = 'P1  ${player1Keys.label}';
      _p1CornerAlt.text = '';
      _p2Corner.text = 'P2  $p2CornerLabel';
    }
    _title.text = onTitle ? 'REFLEX FIGHTERS' : '';
    _updateMenu(onTitle);
    _bestStreak.text = onTitle ? match.streak.bestText : '';
    _bestRun.text = onTitle ? match.run.bestText : '';
    _bestRun.position.y = _bestStreak.text.isEmpty ? 430 : 458; // no gap when there is no best streak yet
    _soundLabel.text = onTitle ? 'Sound: ${sounds.muted ? 'off' : 'on'}  (M)' : '';
    // Controls for the highlighted mode: one line (between the two) for Survival.
    final soloMenu = match.menu.selected == GameMode.survival;
    _p1Controls.text = !onTitle
        ? ''
        : soloMenu
            ? 'YOU (PRISM)   ${soloKeys.label}'
            : 'PRISM (P1)   ${player1Keys.label}';
    _p1Controls.position.y = soloMenu ? 373 : 355;
    _p2Controls.text = onTitle && !soloMenu ? 'EMBER (P2)   ${player2Keys.label}' : '';

    // Winner screen ("PRISM WINS!", score, streak) or Survival's run-over screen
    // ("RUN OVER", opponents beaten, best run).
    _winner.text = onWinner ? match.banner : '';
    _finalScore.text = !onWinner
        ? ''
        : survival
            ? match.run.resultText
            : match.score;
    _streakLine.text = !onWinner
        ? ''
        : survival
            ? match.run.bestLine
            : match.streak.message;
    final colourSide = survival ? 1 : match.matchWinner; // RUN OVER is in Prism blue
    if (onWinner && _winnerColorFor != colourSide) {
      // Draw the big line and the streak line in the winner's colour.
      _winnerColorFor = colourSide;
      final colour = _winnerColorFor == 1 ? blue : orange;
      _winner.textRenderer =
          TextPaint(style: TextStyle(fontSize: 88, color: colour, fontWeight: FontWeight.bold));
      _streakLine.textRenderer =
          TextPaint(style: TextStyle(fontSize: 32, color: colour, fontWeight: FontWeight.bold));
    }

    _prompt.text = onTitle
        ? 'Press SPACE or ENTER to start'
        : onWinner
            ? 'Press SPACE or ENTER to play again'
            : '';
    if (_prompt.text.isNotEmpty) {
      // Gentle blink: fade between 25% and 100% about once a second.
      final alpha = 0.25 + 0.75 * (0.5 + 0.5 * cos(_clock * 2 * pi));
      _prompt.textRenderer = TextPaint(
        style: TextStyle(fontSize: 30, color: grey.withValues(alpha: alpha), fontWeight: FontWeight.bold),
      );
    }
  }

  /// Draw the mode menu: the highlighted choice white with a ">" in front, the other grey.
  void _updateMenu(bool onTitle) {
    if (!onTitle) {
      for (final item in _menuItems.values) {
        item.text = '';
      }
      _menuMarker.text = '';
      _menuShown = null;
      return;
    }
    final selected = match.menu.selected;
    if (_menuShown == selected) return; // nothing changed
    _menuShown = selected;
    for (final entry in _menuItems.entries) {
      final item = entry.value;
      item.text = ModeMenu.labels[entry.key]!;
      item.textRenderer = TextPaint(
        style: TextStyle(fontSize: menuFontSize, color: entry.key == selected ? white : grey, fontWeight: FontWeight.bold),
      );
    }
    final chosen = _menuItems[selected]!;
    _menuMarker.text = '>';
    _menuMarker.position = Vector2(chosen.position.x - chosen.size.x / 2 - 16, chosen.position.y);
  }

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    applyKeys(match.mode, event, keysPressed, p1Input, p2Input);

    // Mode menu: W/S or Up/Down move the highlight on the title screen.
    if (event is KeyDownEvent && match.phase == MatchPhase.title) {
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.arrowUp) match.menu.move(-1);
      if (key == LogicalKeyboardKey.keyS || key == LogicalKeyboardKey.arrowDown) match.menu.move(1);
    }

    if (event is KeyDownEvent) match.noteInput(); // keeps the winner screen up
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyM) sounds.toggleMute();

    final startKey = event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.space || event.logicalKey == LogicalKeyboardKey.enter);
    if (startKey && match.phase == MatchPhase.title) {
      sounds.unlock(); // the browser now allows sound
      match.start();
    }
    if (startKey && match.phase == MatchPhase.matchOver) match.restart();
    return KeyEventResult.handled;
  }
}

/// A quick white burst where a blocked fist meets the shield.
class _Spark extends PositionComponent {
  _Spark(Vector2 position) : super(position: position, priority: 10);

  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= FighterGame.sparkTime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / FighterGame.sparkTime).clamp(0.0, 1.0); // 0 at start, 1 at the end
    final paint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 1 - t)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    // Eight short lines shooting outwards.
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      final dir = Offset(cos(a), sin(a));
      canvas.drawLine(dir * (6 + 18 * t), dir * (16 + 26 * t), paint);
    }
  }
}

/// The rolled-paper stick lying on the floor: it bobs and rocks a little so
/// players notice it, and blinks just before it disappears.
class _FloorStick extends PositionComponent {
  _FloorStick(this.game) : super(priority: -1); // behind the fighters
  final FighterGame game;
  double _clock = 0;

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    final stick = game.match.stick;
    if (!stick.onFloor || game.match.phase == MatchPhase.title) return;
    if (stick.isBlinking && (_clock * FighterGame.stickBlinksPerSecond).floor().isOdd) return;
    final bob = FighterGame.stickBobHeight * (0.5 + 0.5 * sin(2 * pi * FighterGame.stickBobsPerSecond * _clock));
    canvas.save();
    canvas.translate(stick.x!, FighterGame.floorY - stickThickness / 2 - bob);
    canvas.rotate(FighterGame.stickWobble * sin(2 * pi * 1.2 * _clock));
    drawPaperStick(canvas);
    canvas.restore();
  }
}

/// Round-win markers under the timer: filled circle = round won.
class _ScorePips extends PositionComponent {
  _ScorePips(this.game);
  final FighterGame game;

  @override
  void render(Canvas canvas) {
    // Only shown during 2 PLAYERS play (not on the title or winner screen, not in Survival).
    final phase = game.match.phase;
    if (phase == MatchPhase.title || phase == MatchPhase.matchOver || game.match.mode == GameMode.survival) return;

    void pip(double x, bool won, Color c) {
      final paint = Paint()
        ..color = c
        ..style = won ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawCircle(Offset(x, 0), 10, paint);
    }

    for (var i = 0; i < MatchController.roundsToWin; i++) {
      pip(-40 - i * 30, game.match.p1Wins > i, FighterGame.blue);
      pip(40 + i * 30, game.match.p2Wins > i, FighterGame.orange);
    }
  }
}
