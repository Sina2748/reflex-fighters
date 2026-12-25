import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import 'leaderboard.dart';
import 'ui_text.dart';

// How "King of the Booth" looks, on the in-game leaderboard screen and on the
// second-screen board. Only drawing here; the rules are in leaderboard.dart and board.dart.

const Color boardBlue = Color(0xFF29B6F6); // Prism blue, for first place
const Color boardWhite = Color(0xFFFFFFFF);
const Color boardGrey = Color(0xFFB0BEC5);
const Color boardYellow = Color(0xFFFFEB3B);
const Color crownGold = Color(0xFFFFC107);

const double boardTitleY = 70;
const double boardFirstRowY = 160; // first place, bigger...
const double boardRowsY = 215; // ...then places 2 to 10
const double boardRowGap = 38;
const double boardRankX = 500; // rank numbers end here...
const double boardInitialsX = 540; // ...initials start here...
const double boardScoreX = 780; // ...and the scores end here
const double boardStreakY = 572;
const double flashBlinksPerSecond = 3;

TextPaint _style(double size, Color colour) => UiText.paint(size, colour, title: size >= 56);

void _write(Canvas canvas, String text, double x, double y, double size, Color colour, Anchor anchor) =>
    _style(size, colour).render(canvas, text, Vector2(x, y), anchor: anchor);

/// The board's title, "KING OF THE BOOTH", in the graffiti font.
final TextPaint boardTitlePaint = UiText.paint(56, boardWhite, title: true, display: true);

/// A little crown made of shapes, centred on [centre].
void drawCrown(Canvas canvas, Offset centre) {
  final c = centre;
  final crown = Path()
    ..moveTo(c.dx - 17, c.dy + 10)
    ..lineTo(c.dx - 17, c.dy - 6)
    ..lineTo(c.dx - 8, c.dy + 2)
    ..lineTo(c.dx, c.dy - 12)
    ..lineTo(c.dx + 8, c.dy + 2)
    ..lineTo(c.dx + 17, c.dy - 6)
    ..lineTo(c.dx + 17, c.dy + 10)
    ..close();
  canvas.drawPath(crown, Paint()..color = crownGold);
  for (final p in [Offset(c.dx - 17, c.dy - 8), Offset(c.dx, c.dy - 14), Offset(c.dx + 17, c.dy - 8)]) {
    canvas.drawCircle(p, 3, Paint()..color = crownGold); // the jewels on the points
  }
}

/// The board: "KING OF THE BOOTH", then the top 10 (first place bigger, in
/// blue, with a crown), then the extra lines given. [isFlashing] makes new
/// entries blink; [clock] (seconds) drives the blinking.
void drawBoard(
  Canvas canvas,
  List<LeaderboardEntry> entries, {
  String streakLine = '',
  String nowPlaying = '',
  double nowPlayingY = 620,
  bool Function(LeaderboardEntry)? isFlashing,
  double clock = 0,
}) {
  const cx = 640.0;
  boardTitlePaint.render(canvas, 'KING OF THE BOOTH', Vector2(cx, boardTitleY), anchor: Anchor.center);
  if (entries.isEmpty) {
    _write(canvas, 'No runs yet - be the first!', cx, 300, 34, boardGrey, Anchor.center);
  }
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i];
    final first = i == 0;
    final y = first ? boardFirstRowY : boardRowsY + (i - 1) * boardRowGap;
    final size = first ? 40.0 : 28.0;
    var colour = first ? boardBlue : boardWhite;
    if (isFlashing?.call(e) ?? false) {
      colour = sin(clock * 2 * pi * flashBlinksPerSecond) > 0 ? boardYellow : colour; // a new entry blinks
    }
    _write(canvas, '${i + 1}.', boardRankX, y, size, colour, Anchor.centerRight);
    _write(canvas, e.initials, boardInitialsX, y, size, colour, Anchor.centerLeft);
    _write(canvas, '${e.beaten}', boardScoreX, y, size, colour, Anchor.centerRight);
    if (first) drawCrown(canvas, const Offset(boardRankX - 75, boardFirstRowY));
  }
  if (streakLine.isNotEmpty) _write(canvas, streakLine, cx, boardStreakY, 24, boardGrey, Anchor.center);
  if (nowPlaying.isNotEmpty) _write(canvas, nowPlaying, cx, nowPlayingY, 30, boardYellow, Anchor.center);
}
