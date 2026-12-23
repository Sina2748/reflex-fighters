import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'fighter_art.dart' show stickPaper, stickLines;
import 'stations.dart';
import 'art_style.dart';
import 'folded/folded_hazards_art.dart';

// How the stations look (rules in stations.dart): folded-paper booths with
// a roof in the arena's colours and a sign for what they send out, the
// missile, the quadcopter. The game draws them with these.

const Color boothShade = Color(0xFFD9CBAA); // the inside of a booth (the paper turned away from the light)
const Color missileRed = Color(0xFFD9483B);
const Color missileFlame = Color(0xFFFF8A3D);
const Color dronePaper = Color(0xFFCFD8DC); // a pale grey-blue folded drone...
const Color droneFolds = Color(0xFF7D8C96); // ...with darker folds
const Color droneEye = Color(0xFF29B6F6);
const Color strikeRed = Color(0xFFD9483B); // the air strike booth's bullseye and flag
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
  if (kind == StationKind.airStrike) drawStrikeFlag(canvas, r);
  if (counter) drawBoothFront(canvas, r, kind, strikes: strikes, facingRight: facingRight);
}

/// Task 10.4: the air strike booth's top: a small red pennant on a pole at its roof's peak, so it reads as different.
void drawStrikeFlag(Canvas canvas, Rect r) {
  final base = Offset(r.center.dx, r.top + 1);
  canvas.drawLine(base, base - const Offset(0, 22), Paint()
    ..color = stickLines
    ..strokeWidth = 1.6);
  final flag = Path()
    ..moveTo(base.dx, base.dy - 22)
    ..lineTo(base.dx + 15, base.dy - 18)
    ..lineTo(base.dx, base.dy - 13)
    ..close();
  canvas.drawPath(flag, Paint()..color = strikeRed);
  canvas.drawPath(
      Path()
        ..moveTo(base.dx, base.dy - 22)
        ..lineTo(base.dx + 15, base.dy - 18)
        ..lineTo(base.dx + 5, base.dy - 17)
        ..close(),
      Paint()..color = const Color(0x33FFFFFF)); // (a fold catching the light)
}

/// The front of a booth: the counter (the lower half) with its sign, and a crack for every strike.
/// ([facingRight]: the way the sign points.)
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

/// The sign on a booth: a missile, a drone or a bullseye with a missile falling on it, about 30 px wide.
void drawStationSign(Canvas canvas, Offset c, StationKind kind) {
  switch (kind) {
    case StationKind.missile:
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(0.75);
      drawMissile(canvas, 0, flame: 0);
      canvas.restore();
    case StationKind.quadcopter:
      canvas.save();
      canvas.translate(c.dx, c.dy + 8);
      canvas.scale(0.8);
      drawDrone(canvas, facingRight: true, spin: 0.6);
      canvas.restore();
    case StationKind.airStrike:
      final ring = Paint()
        ..color = strikeRed
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      final eye = c + const Offset(0, 6);
      canvas.drawCircle(eye, 10, ring);
      canvas.drawCircle(eye, 5, ring);
      canvas.drawCircle(eye, 1.8, Paint()..color = strikeRed);
      canvas.save();
      canvas.translate(c.dx + 9, c.dy - 10);
      canvas.scale(0.45);
      drawMissile(canvas, pi / 2 + 0.25, flame: 0); // (nose down, falling onto it)
      canvas.restore();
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

/// A small folded-paper quadcopter (Task 8.6), [Drone.width] x [Drone.height], the middle of its bottom at 0,0: a
/// paper body with arms in the arena's [trim], four rotors spinning by [spin] (radians), a dart gun forwards. [tilt]
/// leans it (radians, + clockwise).
void drawDrone(Canvas canvas, {required bool facingRight, double tilt = 0, double spin = 0, double alpha = 1, Color trim = droneFolds}) {
  if (ArtStyle.folded) return foldedDrone(canvas, Drone.width, Drone.height, facingRight: facingRight, tilt: tilt, spin: spin, alpha: alpha, trim: trim);
  const w = Drone.width, h = Drone.height;
  canvas.save();
  canvas.translate(0, -h / 2);
  canvas.rotate(tilt);
  final paper = Paint()..color = dronePaper.withValues(alpha: alpha);
  final folds = Paint()
    ..color = droneFolds.withValues(alpha: alpha)
    ..strokeWidth = 1.4
    ..style = PaintingStyle.stroke;
  final arm = Paint()
    ..color = trim.withValues(alpha: alpha)
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(const Offset(-w * 0.4, -h * 0.15), const Offset(w * 0.4, -h * 0.15), arm);
  final body = Rect.fromCenter(center: Offset(0, h * 0.1), width: w * 0.42, height: h * 0.5);
  canvas.drawRect(body, paper);
  canvas.drawRect(body, folds);
  final dir = facingRight ? 1.0 : -1.0;
  canvas.drawCircle(Offset(dir * w * 0.1, h * 0.08), 2.2, Paint()..color = droneEye.withValues(alpha: alpha));
  canvas.drawRect(Rect.fromLTWH(facingRight ? w * 0.18 : -w * 0.18 - 8, h * 0.18, 8, 3), Paint()..color = droneFolds.withValues(alpha: alpha));
  // Four rotors (two seen from the side at each end, one behind the other): blurred blades that spin.
  final blade = Paint()
    ..color = droneFolds.withValues(alpha: alpha * 0.8)
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;
  for (final x in [-w * 0.4, w * 0.4]) {
    for (final k in [0.0, pi / 2]) {
      final reach = 8 * cos(spin + k + x).abs();
      canvas.drawLine(Offset(x - reach, -h * 0.4 - k), Offset(x + reach, -h * 0.4 - k), blade);
    }
    canvas.drawLine(Offset(x, -h * 0.15), Offset(x, -h * 0.4), folds);
  }
  canvas.restore();
}
