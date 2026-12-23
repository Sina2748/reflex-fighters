import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import '../fighter.dart';
import 'folded_parts.dart';

// Task 7.2: knockouts in the folded style (drawing only: the round's timing
// and rules are untouched). The knocked-out fighter's facets become paper
// scraps in world space (pixels, y down), reusing the facet paths and their
// shading; at the next round they fly back and become the fighter again.

/// How a folded fighter is knocked out.
enum KoEffect { shred, blast, burn, soggy, cut }

/// The knockout effect for what knocked the fighter out ([KoCause]).
KoEffect koEffectFor(KoCause? cause) => switch (cause) {
      KoCause.bomb || KoCause.mine || KoCause.missile || KoCause.airStrike => KoEffect.blast,
      KoCause.fire => KoEffect.burn, // (burning gasoline too)
      KoCause.sea => KoEffect.soggy,
      KoCause.saw => KoEffect.cut,
      // (A pit's tacks or a spike wall shred too, bursting up from underneath.)
      KoCause.punch || KoCause.stick || KoCause.dart || KoCause.drone || KoCause.booth || KoCause.pit || KoCause.spikes || null => KoEffect.shred,
    };

/// A 2D affine map: x' = a x + c y + tx, y' = b x + d y + ty (the same conventions as Canvas).
class Affine {
  const Affine(this.a, this.b, this.c, this.d, this.tx, this.ty);
  Affine.translate(Offset o)
      : a = 1,
        b = 0,
        c = 0,
        d = 1,
        tx = o.dx,
        ty = o.dy;
  const Affine.scale(double sx, double sy)
      : a = sx,
        b = 0,
        c = 0,
        d = sy,
        tx = 0,
        ty = 0;

  /// Turned by [deg] degrees, as canvas.rotate turns.
  factory Affine.rotate(double deg) {
    final r = deg * pi / 180, cs = cos(r), sn = sin(r);
    return Affine(cs, sn, -sn, cs, 0, 0);
  }

  final double a, b, c, d, tx, ty;

  /// This after [o] (apply [o] first).
  Affine operator *(Affine o) =>
      Affine(a * o.a + c * o.b, b * o.a + d * o.b, a * o.c + c * o.d, b * o.c + d * o.d, a * o.tx + c * o.ty + tx, b * o.tx + d * o.ty + ty);

  Offset apply(Offset p) => Offset(a * p.dx + c * p.dy + tx, b * p.dx + d * p.dy + ty);

  /// Every number moved [t] of the way to [o] (a short morph between two placements).
  Affine lerpTo(Affine o, double t) =>
      Affine(a + (o.a - a) * t, b + (o.b - b) * t, c + (o.c - c) * t, d + (o.d - d) * t, tx + (o.tx - tx) * t, ty + (o.ty - ty) * t);

  /// Into a 4x4 matrix for canvas.transform.
  void writeTo(Float64List m) {
    m.fillRange(0, 16, 0);
    m[0] = a;
    m[1] = b;
    m[4] = c;
    m[5] = d;
    m[10] = 1;
    m[12] = tx;
    m[13] = ty;
    m[15] = 1;
  }
}

/// One paper scrap: a facet (or, when the particle budget is short, a whole part's facets) of the knocked-out
/// fighter, flying, landed, burning or flying back. World pixels.
class Scrap {
  Scrap({required this.facets, required this.part, required this.home, required this.centre}) : at = centre;

  /// Its facets (their paths and shaded paints, in the part's own space).
  final List<Facet> facets;

  /// Which placed part it came from (to fly back to it).
  final int part;

  /// The part's own space to world pixels at the knockout.
  final Affine home;

  /// Its middle in the world at the knockout.
  final Offset centre;

  Offset at; // its middle now
  double turn = 0, size = 1, vx = 0, vy = 0, spin = 0, wobble = 0;
  bool landed = false, gone = false;
  int group = -1; // a clean cut: which half (0, 1)
  double burn = 0, delay = 0, ash = -1; // burning: how far (0..1), when it starts, and its age as an ash flake

  // Flying back at the next round.
  Affine? from; // where it was drawn when the rebuild started
  double dropFrom = 0, dropTo = 0;

  /// Where it is drawn now: its own part space to world pixels.
  Affine get now => Affine.translate(at) * Affine.rotate(turn) * Affine.scale(size, size) * Affine.translate(-centre) * home;
}

/// A bit of confetti (the winner's colours) or a bubble. World pixels.
class KoBit {
  KoBit({required this.x, required this.y, this.vx = 0, this.vy = 0, this.turn = 0, this.spin = 0, required this.color, required this.life});
  double x, y, vx, vy, turn, spin, age = 0;
  final Color color;
  final double life;
}

/// The middle of a facet's path (its own part space).
Offset facetMiddle(List<Facet> facets) {
  var r = facets.first.path.getBounds();
  for (final f in facets.skip(1)) {
    r = r.expandToInclude(f.path.getBounds());
  }
  return r.center;
}
