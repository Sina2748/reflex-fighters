import 'dart:ui';

import 'controls.dart' show Move;
import 'gamepad.dart' show PadStyle;
import 'key_chips.dart';

// New players' keys: in the first round of the first match after the page opens (1 PLAYER or 2 PLAYERS), a small row
// of key chips for each human player in the floor band at the bottom, on their side: move, jump, attack, block, dash.
// The same labels as How to Play (that player's keys, or the controller's buttons). Shown from the start of the
// countdown until a few seconds into the fight, then it fades out. Never on touch (the buttons are on the screen), in
// the demo, in PARTY 2-4 or in later rounds. Plain rules here; FighterGame draws it.

/// One human player's row: who, what it says, its controller's labels (null: keys), and the middle of the row.
typedef KeyRow = ({int player, List<KeyGroup> groups, PadStyle? pad, double x});

abstract final class FirstMatchKeys {
  // --- Tuning numbers ---
  static const double showFor = 4; // seconds into the fight it stays...
  static const double fadeTime = 0.5; // ...then fades out over this long
  static const double size = 16; // the chips' text size
  static const double y = 676; // the middle of the rows: in the floor band at the bottom, over the corner labels (DEV, the version)
  static const double sideX = 320; // each row's middle: a quarter of the screen in from its side
  static const double backPadX = 12, backPadY = 6; // the dark strip behind a row: this much bigger than its chips
  static const Color back = Color(0xB80A1422); // (the How to Play cards' dark, a bit see-through)

  /// The moves shown, in order.
  static const moves = [Move.move, Move.jump, Move.attack, Move.block, Move.dash];

  /// How much of the rows shows now: all of it through the countdown and for [showFor] seconds of the fight, then
  /// fading over [fadeTime]; [countdown] / [fighting]: the round's phase, [fightAge]: seconds since FIGHT!.
  static double opacity({required bool countdown, required bool fighting, required double fightAge}) {
    if (countdown) return 1;
    if (!fighting) return 0;
    return (1 - (fightAge - showFor) / fadeTime).clamp(0.0, 1.0);
  }

  /// A player's row in [colour]: each move's chips, then its word ("move", "jump"...). [keys]: that player's keys
  /// for each move (How to Play's: A D, W, F...); null: the controller's buttons (stick, Cross, Square...).
  static List<KeyGroup> row(Color colour, {List<String> Function(Move m)? keys}) => [
        for (final m in moves) ([...KeyChips.chips(keys == null ? [m.pad] : keys(m)), KeyPart.text(m.short)], colour),
      ];

  /// Where player [player]'s row sits: player 1 on the left, player 2 on the right.
  static double xFor(int player) => player == 1 ? sideX : 1280 - sideX;

  /// Draw [rows] at [opacity] (a dark strip behind each, so they read over any floor).
  static void draw(Canvas canvas, List<KeyRow> rows, double opacity) {
    if (opacity <= 0 || rows.isEmpty) return;
    final before = KeyChips.style;
    canvas.saveLayer(Rect.fromLTRB(0, y - 40, 1280, y + 40), Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    for (final r in rows) {
      KeyChips.style = r.pad ?? before;
      final w = KeyChips.width(r.groups, size), h = KeyChips.chipHeight(size);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(r.x, y), width: w + 2 * backPadX, height: h + 2 * backPadY), const Radius.circular(10)),
          Paint()..color = back);
      KeyChips.draw(canvas, r.groups, r.x, y, size);
    }
    canvas.restore();
    KeyChips.style = before;
  }
}
