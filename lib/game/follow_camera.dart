import 'dart:math';
import 'dart:ui';

/// An arrow at the screen edge pointing at something off screen: where it
/// sits on the screen (screen coordinates, 1280 x 720) and which way it
/// points (radians, 0 = right, clockwise because y grows downwards).
class EdgeArrow {
  const EdgeArrow(this.position, this.angle);
  final Offset position;
  final double angle;
}

/// Where the camera looks and how far it zooms, so both fighters are always
/// on screen: it frames the box around both bodies (with some room around
/// them; and around [extras] too, like a third fighter: a station's missile,
/// drone or launcher grenade while it is out), zooming out when they are far apart and in when they are close,
/// and never shows anything outside the world. It glides towards that view
/// a bit each frame instead of jumping. Only rules here; the game moves the
/// real camera.
class FollowCamera {
  FollowCamera({required this.worldWidth, required this.worldHeight});

  // --- Tuning numbers ---
  static const double viewWidth = 1280; // what the screen shows at zoom 1
  static const double viewHeight = 720;
  static const double padSide = 260; // room kept left and right of the fighters...
  static const double padAbove = 220; // ...above them (a jump is ~195 px)...
  static const double padBelow = 120; // ...and below their feet
  static const double maxZoom = 1.0; // the closest it zooms in (the old screen size)
  static const double followRate = 6; // how quickly it catches up: about 6 times the gap per second, so smooth
  static const double arrowInset = 40; // an off-screen arrow sits this far in from the screen edge
  static const double extraRoom = 80; // a station's quadcopter (or missile, grenade) is kept at least this far inside the view (screen pixels)...
  static const double extraLead = 75; // ...plus this (world pixels): how far a fast one (440 px/s) gets ahead of the gliding camera (speed / followRate)

  /// The size of the arena's world (see [resize]).
  double worldWidth;
  double worldHeight;

  /// A new arena: its world's size (call [snap] after).
  void resize(double width, double height) {
    worldWidth = width;
    worldHeight = height;
  }

  /// The middle of what the screen shows, in world coordinates.
  Offset centre = Offset.zero;

  /// How big things are drawn: 1 = like the old fixed screen, smaller = zoomed out.
  double zoom = maxZoom;

  /// The furthest it zooms out: just far enough that the whole world fits
  /// on screen, worked out from the arena's size (0.533 for the 2400 x 1350
  /// Desk, where it fits exactly; a taller or narrower world still fits, with
  /// space beside or above it). Never closer than [maxZoom].
  double get lowestZoom => lowestZoomFor(worldWidth, worldHeight);

  /// [lowestZoom] for a world [width] x [height].
  static double lowestZoomFor(double width, double height) => min(maxZoom, min(viewWidth / width, viewHeight / height));

  /// [extraRoom] in world pixels (enough at any zoom this camera uses: the furthest out needs the most), and [extraLead].
  double get extraRoomInWorld => extraRoom / lowestZoom + extraLead;

  /// The part of the world on screen right now.
  Rect get visible => Rect.fromCenter(center: centre, width: viewWidth / zoom, height: viewHeight / zoom);

  /// The box that should be on screen for fighters with bodies [a] and [b]
  /// (and anything in [extras], with the same room round it, and at least [extraPad] on every side).
  static Rect frame(Rect a, Rect b, [List<Rect> extras = const [], double extraPad = 0]) {
    final fighters = a.expandToInclude(b);
    var box = Rect.fromLTRB(fighters.left - padSide, fighters.top - padAbove, fighters.right + padSide, fighters.bottom + padBelow);
    for (final e in extras) {
      box = box.expandToInclude(Rect.fromLTRB(
          e.left - max(padSide, extraPad), e.top - max(padAbove, extraPad), e.right + max(padSide, extraPad), e.bottom + max(padBelow, extraPad)));
    }
    return box;
  }

  /// The view to aim for: the zoom that fits [frame] (within the limits) and
  /// the centre of the frame, moved in so nothing outside the world shows.
  (Offset, double) target(Rect a, Rect b, [List<Rect> extras = const []]) {
    final box = frame(a, b, extras, extraRoomInWorld);
    final fit = min(viewWidth / box.width, viewHeight / box.height);
    final z = fit.clamp(lowestZoom, maxZoom);
    return (_clamped(box.center, z), z);
  }

  /// Move [c] so a view of zoom [z] centred there stays inside the world.
  Offset _clamped(Offset c, double z) {
    final halfW = viewWidth / z / 2, halfH = viewHeight / z / 2;
    return Offset(
      halfW * 2 >= worldWidth ? worldWidth / 2 : c.dx.clamp(halfW, worldWidth - halfW),
      halfH * 2 >= worldHeight ? worldHeight / 2 : c.dy.clamp(halfH, worldHeight - halfH),
    );
  }

  /// Where the camera actually looks with a screen shake of [offset] on
  /// top: moved back in if the shake would show past the world's edges
  /// (fully zoomed out the view fits the world exactly, so there it can't shake at all).
  Offset shaken(Offset offset) => _clamped(centre + offset, zoom);

  /// Where world point [p] is on the screen.
  Offset toScreen(Offset p) => (p - visible.topLeft) * zoom;

  /// The arrow for something at world point [p], [size] across: null while
  /// any of it is on screen. Otherwise it sits on a rectangle [arrowInset]
  /// in from the screen edge, on the line from the middle of the screen
  /// towards the thing, and points along that line.
  EdgeArrow? arrowTo(Offset p, {double size = 0}) {
    if (visible.inflate(size / 2).contains(p)) return null;
    const middle = Offset(viewWidth / 2, viewHeight / 2);
    final d = toScreen(p) - middle;
    const halfW = viewWidth / 2 - arrowInset, halfH = viewHeight / 2 - arrowInset;
    final t = min(d.dx == 0 ? double.infinity : halfW / d.dx.abs(), d.dy == 0 ? double.infinity : halfH / d.dy.abs());
    return EdgeArrow(middle + d * t, atan2(d.dy, d.dx));
  }

  /// Glide a little towards the target for [dt] seconds (none when [dt] is 0,
  /// e.g. paused). When something in [extras] comes or goes, the target
  /// changes and the camera glides there the same way (never a jump).
  void follow(double dt, Rect a, Rect b, [List<Rect> extras = const []]) {
    final (c, z) = target(a, b, extras);
    final k = 1 - exp(-followRate * dt); // the same feel at any frame rate
    zoom += (z - zoom) * k;
    centre = _clamped(Offset.lerp(centre, c, k)!, zoom); // still inside the world while zooming
  }

  /// Zoom right out, the whole world on screen.
  void showAll() {
    zoom = lowestZoom;
    centre = Offset(worldWidth / 2, worldHeight / 2);
  }

  /// Jump straight to the target (a new round, or the first frame).
  void snap(Rect a, Rect b, [List<Rect> extras = const []]) {
    final (c, z) = target(a, b, extras);
    centre = c;
    zoom = z;
  }
}
