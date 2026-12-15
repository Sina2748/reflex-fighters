import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'fighter_art.dart' show stickPaper, stickLines, bombFuseRed;
import 'stations.dart';
import 'art_style.dart';
import 'folded/folded_hazards_art.dart';

// How the stations look (rules in stations.dart): folded-paper booths with
// a roof in the arena's colours and a sign for what they send out, the
// missile, the robot. The game draws them with these.

const Color boothShade = Color(0xFFD9CBAA); // the inside of a booth (the paper turned away from the light)
const Color missileRed = Color(0xFFD9483B);
const Color missileFlame = Color(0xFFFF8A3D);
const Color robotPaper = Color(0xFFCFD8DC); // a pale grey-blue folded robot...
const Color robotFolds = Color(0xFF7D8C96); // ...with darker folds
const Color robotEye = Color(0xFF29B6F6);
const Color catapultWood = Color(0xFFB08458);
const Color chargeGreen = Color(0xFF7BD389);
const Color crackInk = Color(0xFF3A3328);

/// A lighter shade of the theme's floor for a booth's roof and posts.
Color boothTrim(Color floor) => Color.lerp(floor, const Color(0xFFFFFFFF), 0.35)!;

/// The back of a booth (behind a fighter inside): its inside wall, posts and roof, and its sign.
/// [counter]: also draw the front counter (it is empty, so nothing stands in it).
void drawBoothBack(Canvas canvas, Rect r, StationKind kind, Color trim, {required bool counter, int strikes = 0, bool facingRight = true}) {
  if (ArtStyle.folded) return foldedBoothBack(canvas, r, kind, trim, counter: counter, strikes: strikes, facingRight: facingRight);
  final roofH = r.height * 0.18;
  canvas.drawRect(Rect.fromLTRB(r.left + 4, r.top + roofH, r.right - 4, r.bottom), Paint()..color = boothShade);
  final post = Paint()..color = trim;
  canvas.drawRect(Rect.fromLTWH(r.left, r.top + roofH, 6, r.height - roofH), post);
  canvas.drawRect(Rect.fromLTWH(r.right - 6, r.top + roofH, 6, r.height - roofH), post);
  // A folded roof: a low peak with a crease down the middle.
  final roof = Path()
    ..moveTo(r.left - 6, r.top + roofH)
    ..lineTo(r.center.dx, r.top)
    ..lineTo(r.right + 6, r.top + roofH)
    ..close();
  canvas.drawPath(roof, Paint()..color = trim);
  canvas.drawLine(Offset(r.center.dx, r.top), Offset(r.center.dx, r.top + roofH), Paint()
    ..color = stickLines
    ..strokeWidth = 1.2);
  if (counter) drawBoothFront(canvas, r, kind, strikes: strikes, facingRight: facingRight);
}

/// The front of a booth: the counter (the lower half) with its sign, and a crack for every strike.
/// ([facingRight]: the way the sign points; a launcher's shows the way it throws.)
void drawBoothFront(Canvas canvas, Rect r, StationKind kind, {int strikes = 0, bool facingRight = true}) {
  if (ArtStyle.folded) return foldedBoothFront(canvas, r, kind, strikes: strikes, facingRight: facingRight);
  final front = Rect.fromLTRB(r.left + 2, r.top + r.height * 0.5, r.right - 2, r.bottom);
  canvas.drawRect(front, Paint()..color = stickPaper);
  canvas.drawRect(front, Paint()
    ..color = stickLines
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5);
  canvas.drawLine(Offset(front.left, front.top + 6), Offset(front.right, front.top + 6), Paint()
    ..color = stickLines.withValues(alpha: 0.6)
    ..strokeWidth = 1);
  final c = Offset(front.center.dx, front.center.dy + 3);
  canvas.save();
  if (!facingRight) {
    canvas.translate(2 * c.dx, 0);
    canvas.scale(-1, 1);
  }
  drawStationSign(canvas, c, kind);
  canvas.restore();
  drawCracks(canvas, r, strikes);
}

/// The sign on a booth: a missile, a robot or a catapult, about 30 px wide.
void drawStationSign(Canvas canvas, Offset c, StationKind kind) {
  switch (kind) {
    case StationKind.missile:
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(0.75);
      drawMissile(canvas, 0, flame: 0);
      canvas.restore();
    case StationKind.robot:
      canvas.save();
      canvas.translate(c.dx, c.dy + 14);
      canvas.scale(0.45);
      drawRobot(canvas, facingRight: true);
      canvas.restore();
    case StationKind.launcher:
      final wood = Paint()
        ..color = catapultWood
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(c + const Offset(-14, 10), c + const Offset(14, 10), wood);
      canvas.drawLine(c + const Offset(-6, 10), c + const Offset(10, -10), wood);
      canvas.drawCircle(c + const Offset(12, -12), 4.5, Paint()..color = const Color(0xFF8BA36B));
  }
}

/// One jagged crack for each strike, spread over the booth (up to [Stations.strikesToBreak]).
void drawCracks(Canvas canvas, Rect r, int strikes) {
  if (strikes <= 0) return;
  final tear = Paint()
    ..color = crackInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  for (var i = 0; i < strikes; i++) {
    final x = r.left + 8 + ((i * 37) % (r.width - 16));
    final y = r.top + r.height * 0.25 + ((i * 23) % (r.height * 0.65));
    final crack = Path()..moveTo(x, y);
    for (var k = 1; k <= 3; k++) {
      crack.lineTo(x + (k.isOdd ? 6 : -4) * (i.isEven ? 1 : -1), y + k * 6);
    }
    canvas.drawPath(crack, tear);
  }
}

/// A booth after it broke: a crumpled heap of its paper on the ground ([age]: seconds since; the scraps settle).
void drawBrokenBooth(Canvas canvas, Rect r, Color trim, double age) {
  final t = (age / Stations.crumbleTime).clamp(0.0, 1.0);
  final base = r.bottom;
  final heap = Path()
    ..moveTo(r.left - 6, base)
    ..lineTo(r.left + 8, base - 18 - 30 * (1 - t))
    ..lineTo(r.center.dx - 6, base - 12 - 20 * (1 - t))
    ..lineTo(r.center.dx + 10, base - 26 - 30 * (1 - t))
    ..lineTo(r.right - 4, base - 10)
    ..lineTo(r.right + 6, base)
    ..close();
  canvas.drawPath(heap, Paint()..color = boothShade);
  canvas.drawPath(heap, Paint()
    ..color = stickLines
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5);
  canvas.drawPath(
      Path()
        ..moveTo(r.left + 2, base - 4)
        ..lineTo(r.center.dx, base - 22 - 10 * (1 - t))
        ..lineTo(r.right - 10, base - 6),
      Paint()..color = trim);
}

/// The charge bar over a booth in use: [left] of it still to go (1 full, 0 empty).
void drawChargeBar(Canvas canvas, Rect r, double left) {
  final bar = Rect.fromLTWH(r.left, r.top - 16, r.width, 7);
  canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(3)), Paint()..color = const Color(0x99000000));
  canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, bar.width * left.clamp(0.0, 1.0), bar.height), const Radius.circular(3)),
      Paint()..color = chargeGreen);
}

/// The countdown ring over a recharging booth: [left] of the recharge still to go.
void drawRechargeRing(Canvas canvas, Offset c, double left) {
  const radius = 13.0;
  canvas.drawCircle(c, radius, Paint()..color = const Color(0x99000000));
  canvas.drawArc(Rect.fromCircle(center: c, radius: radius), -pi / 2, 2 * pi * (1 - left.clamp(0.0, 1.0)), false, Paint()
    ..color = chargeGreen
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5);
}

/// A guided paper missile, nose at [angle] (radians, 0 = right), centred on 0,0; [flame] flickers its tail fire (0..1).
void drawMissile(Canvas canvas, double angle, {double flame = 1}) {
  if (ArtStyle.folded) return foldedMissile(canvas, angle, Missile.length, flame: flame);
  const half = Missile.length / 2;
  canvas.save();
  canvas.rotate(angle);
  if (flame > 0) {
    final f = Path()
      ..moveTo(-half, -4)
      ..lineTo(-half - 10 - 8 * flame, 0)
      ..lineTo(-half, 4)
      ..close();
    canvas.drawPath(f, Paint()..color = missileFlame);
  }
  final body = Path()
    ..moveTo(half, 0)
    ..lineTo(half - 9, -5)
    ..lineTo(-half, -5)
    ..lineTo(-half, 5)
    ..lineTo(half - 9, 5)
    ..close();
  canvas.drawPath(body, Paint()..color = stickPaper);
  canvas.drawPath(
      Path()
        ..moveTo(half, 0)
        ..lineTo(half - 9, -5)
        ..lineTo(half - 9, 5)
        ..close(),
      Paint()..color = missileRed);
  final fin = Paint()..color = missileRed;
  canvas.drawPath(Path()..moveTo(-half, -5)..lineTo(-half - 5, -10)..lineTo(-half + 7, -5)..close(), fin);
  canvas.drawPath(Path()..moveTo(-half, 5)..lineTo(-half - 5, 10)..lineTo(-half + 7, 5)..close(), fin);
  canvas.drawLine(const Offset(-half, 0), const Offset(half - 9, 0), Paint()
    ..color = stickLines
    ..strokeWidth = 1);
  canvas.restore();
}

/// A small folded-paper robot, [Robot.width] x [Robot.height], its feet's middle at 0,0. [step] swings its legs (radians).
void drawRobot(Canvas canvas, {required bool facingRight, double step = 0, double alpha = 1}) {
  if (ArtStyle.folded) return foldedRobot(canvas, Robot.width, Robot.height, facingRight: facingRight, step: step, alpha: alpha);
  const w = Robot.width, h = Robot.height;
  final paper = Paint()..color = robotPaper.withValues(alpha: alpha);
  final folds = Paint()
    ..color = robotFolds.withValues(alpha: alpha)
    ..strokeWidth = 1.4
    ..style = PaintingStyle.stroke;
  final legs = Paint()
    ..color = robotFolds.withValues(alpha: alpha)
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  final swing = sin(step) * 5;
  canvas.drawLine(Offset(-7, -h * 0.28), Offset(-7 + swing, 0), legs);
  canvas.drawLine(Offset(7, -h * 0.28), Offset(7 - swing, 0), legs);
  final body = Rect.fromLTWH(-w / 2, -h * 0.72, w, h * 0.45);
  canvas.drawRect(body, paper);
  canvas.drawRect(body, folds);
  final head = Rect.fromLTWH(-w * 0.35, -h, w * 0.7, h * 0.26);
  canvas.drawRect(head, paper);
  canvas.drawRect(head, folds);
  final dir = facingRight ? 1.0 : -1.0;
  canvas.drawCircle(Offset(dir * 5, -h * 0.87), 3, Paint()..color = robotEye.withValues(alpha: alpha));
  canvas.drawLine(Offset(0, -h), Offset(0, -h - 8), folds);
  canvas.drawCircle(Offset(0, -h - 9), 2.5, Paint()..color = bombFuseRed.withValues(alpha: alpha));
  // Its little dart gun, pointing forwards.
  canvas.drawRect(Rect.fromLTWH(facingRight ? w / 2 - 2 : -w / 2 - 10, -h * 0.55, 12, 5), Paint()..color = robotFolds.withValues(alpha: alpha));
}
