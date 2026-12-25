import 'dart:math';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';

import 'fighter_game.dart';
import 'menu_pointer.dart' show InputKind;
import 'touch_controls.dart';
import 'touch_icons.dart';

// The phone's touch buttons (Part C), drawn as a Flutter layer over the whole phone screen (not inside the 1280 x 720
// view: they sit partly over the dark strips beside it), inside the safe area. Drawing only: the touches reach the
// game through main.dart's Listener, which hands them to the rules in touch_controls.dart. The layer also covers the
// game when the phone is held upright ("Turn your phone sideways").

/// The touch buttons' layer over [game].
class TouchLayer extends StatefulWidget {
  const TouchLayer({super.key, required this.game});
  final FighterGame game;

  @override
  State<TouchLayer> createState() => _TouchLayerState();
}

class _TouchLayerState extends State<TouchLayer> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  Size? _lastSize;
  bool _upright = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      _repaint.value++; // (repaint each frame: the buttons follow the game)
      final shouldBeUpright = _isUpright();
      if (shouldBeUpright != _upright) setState(() {});
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  /// A phone (or the last input was a finger), held taller than wide. Never on a computer with a tall window.
  bool _isUpright() {
    final size = _lastSize;
    if (size == null) return false;
    final touchish = widget.game.lastInput == InputKind.touch || defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;
    return touchish && size.height > size.width;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), safe = MediaQuery.viewPaddingOf(context), game = widget.game;
    if (_lastSize != size) {
      if (_lastSize != null) game.touchReleaseAll(); // (the phone turned: nothing stays held)
      _lastSize = size;
    }
    final upright = _isUpright();
    if (upright && !_upright) game.phoneUpright(); // (a match being played pauses)
    _upright = upright;
    game.touchLayout = TouchLayout(size, safe, pauseUnder: TouchLayout.pauseSpot(size)); // (from this size: not the camera, which may not know it yet)
    return IgnorePointer(
      child: upright
          ? ColoredBox(color: const Color(0xFF0C1420), child: CustomPaint(painter: _UprightPainter(_repaint), size: size))
          : CustomPaint(painter: _TouchPainter(game, _repaint), size: size),
    );
  }
}

/// The buttons: light see-through circles with a thin white rim (20% white at rest, 50% while pressed), and their
/// folded-paper icons.
class _TouchPainter extends CustomPainter {
  _TouchPainter(this.game, Listenable repaint) : super(repaint: repaint);
  final FighterGame game;

  static final Paint _rest = Paint()..color = const Color(0x33FFFFFF), _pressed = Paint()..color = const Color(0x80FFFFFF);
  static final Paint _rim = Paint()
    ..color = const Color(0xCCFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final TextPainter _getIn = TextPainter(
      text: const TextSpan(text: 'GET IN', style: TextStyle(fontFamily: 'Fredoka', fontSize: 22, fontWeight: FontWeight.w600, color: Color(0xFFFFFFFF))),
      textDirection: TextDirection.ltr)
    ..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final l = game.touchLayout;
    if (l == null || !game.touchControlsShown) return;
    final t = game.touch;
    // The stick: its base (where the finger put it down, or at rest), the knob pushed out.
    final base = t.stickCentre ?? l.stickRest;
    canvas.drawCircle(base, TouchLayout.stickBase / 2, t.holds(TouchTarget.stick) ? _pressed : _rest);
    canvas.drawCircle(base, TouchLayout.stickBase / 2, _rim);
    canvas.drawCircle(base + t.stick * (TouchLayout.stickBase / 2 - TouchLayout.stickKnob / 2), TouchLayout.stickKnob / 2, _pressed);
    // The right-hand buttons.
    void button(TouchTarget which, Offset c, double r, TouchIcon icon, double iconWidth) {
      canvas.drawCircle(c, r, t.holds(which) ? _pressed : _rest);
      canvas.drawCircle(c, r, _rim);
      icon.draw(canvas, c, iconWidth);
    }

    button(TouchTarget.attack, l.attack, TouchLayout.attackSize / 2, TouchIcon.attack, 62);
    button(TouchTarget.jump, l.jump, TouchLayout.jumpSize / 2, TouchIcon.jump, 62); // (as big as ATTACK, its icon too)
    button(TouchTarget.block, l.block, TouchLayout.buttonSize / 2, TouchIcon.block, 44);
    button(TouchTarget.dash, l.dash, TouchLayout.dashSize / 2, TouchIcon.dash, 42);
    // GET IN (a pill) or DROP (round), above the stick, while it applies.
    switch (t.action) {
      case TouchAction.getIn:
        final r = RRect.fromRectAndRadius(l.actionRect(TouchAction.getIn), const Radius.circular(TouchLayout.pillHeight / 2));
        canvas.drawRRect(r, t.holds(TouchTarget.action) ? _pressed : _rest);
        canvas.drawRRect(r, _rim);
        _getIn.paint(canvas, l.action - Offset(_getIn.width / 2, _getIn.height / 2));
      case TouchAction.drop:
        button(TouchTarget.action, l.action, TouchLayout.actionSize / 2, TouchIcon.drop, 54);
      case TouchAction.none:
        break;
    }
    button(TouchTarget.pause, l.pause, TouchLayout.pauseSize / 2, TouchIcon.pause, 26);
  }

  @override
  bool shouldRepaint(_TouchPainter old) => true;
}

/// Held upright: a phone icon turning, and "Turn your phone sideways".
class _UprightPainter extends CustomPainter {
  _UprightPainter(this.ticks) : super(repaint: ticks);
  final ValueNotifier<int> ticks;

  static final Paint _phone = Paint()
    ..color = const Color(0xFFF3E9D2)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  static final TextPainter _text = TextPainter(
      text: const TextSpan(text: 'Turn your phone sideways', style: TextStyle(fontFamily: 'Fredoka', fontSize: 24, fontWeight: FontWeight.w600, color: Color(0xFFF3E9D2))),
      textDirection: TextDirection.ltr)
    ..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 - 40);
    final turn = (sin(ticks.value / 60 * 1.6) * 0.5 + 0.5) * pi / 2; // (upright to sideways and back)
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 56, height: 96), const Radius.circular(10)), _phone);
    canvas.restore();
    _text.paint(canvas, Offset(size.width / 2 - _text.width / 2, c.dy + 80));
  }

  @override
  bool shouldRepaint(_UprightPainter old) => true;
}
