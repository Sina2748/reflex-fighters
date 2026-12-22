import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

// "Folded Light" fighters: the paper parts, copied from limb(), fist(),
// foot(), torso(), belt(), head() and band() in docs/art/reference.html.
// Each part is built ONCE in its own local space (its bone's space): its
// facets' Paths, each facet's gradient Paint, one Path of all its creases and
// its outline (for the shadow). Per frame only the canvas transform changes.

/// One fighter's colours: three tones, the ink (crease lines, eye), the belt/headband and the eye's middle.
class FoldedPalette {
  const FoldedPalette({required this.light, required this.mid, required this.dark, required this.ink, required this.belt, required this.eye});
  final Color light, mid, dark, ink, belt, eye;

  static const prism = FoldedPalette(
    light: Color(0xFFDDF1FC),
    mid: Color(0xFFA3D5F2),
    dark: Color(0xFF64ADDD),
    ink: Color(0xFF1D3D52),
    belt: Color(0xFFEEF8FE),
    eye: Color(0xFFFFFFFF),
  );

  /// Ember (Task 7.2): warm reds, a dark belt and a yellow eye centre.
  static const ember = FoldedPalette(
    light: Color(0xFFFFD0BC),
    mid: Color(0xFFF47C58),
    dark: Color(0xFFCF4A2E),
    ink: Color(0xFF4F160B),
    belt: Color(0xFF5E1B0E),
    eye: Color(0xFFFFD23F),
  );

  /// Moss (Task 10.1): leaf greens, a bark-brown belt and a pale eye.
  static const moss = FoldedPalette(
    light: Color(0xFFD8F2C9),
    mid: Color(0xFF8FD07A),
    dark: Color(0xFF4E9A45),
    ink: Color(0xFF183A16),
    belt: Color(0xFF6B4A2B),
    eye: Color(0xFFF2FFE8),
  );

  /// Violet (Task 10.1): purples, a pale lilac belt and a pink eye.
  static const violet = FoldedPalette(
    light: Color(0xFFEADBFB),
    mid: Color(0xFFB58CEB),
    dark: Color(0xFF7C4FC4),
    ink: Color(0xFF2A1747),
    belt: Color(0xFFE6E1F5),
    eye: Color(0xFFFF9BE8),
  );
}

/// Each fighter's head, so they're easy to tell apart at a glance: Prism's headband, Ember's crest, Moss's crown of
/// folded leaves, Violet's tall folded hood.
enum HeadStyle { band, crest, leaves, hood }

const Color _white = Color(0xFFFFFFFF), _black = Color(0xFF000000);

/// `mix` in the reference: [a] moved [k] of the way to [b].
Color mixColor(Color a, Color b, double k) => Color.lerp(a, b, k)!;

/// Three tones for a part (`T` in the reference): the back limbs use a set one step darker.
class Tones {
  const Tones(this.l, this.m, this.d);
  final Color l, m, d;
}

/// One flat face of a part, with its soft gradient (`grad()` in the
/// reference): a lighter version of its colour at the top left of the facet,
/// its colour in the middle, a little darker at the bottom right.
class Facet {
  Facet(List<Offset> points, this.color)
      : path = _polygon(points),
        paint = Paint()..shader = _gradient(points, color) {
    made++;
  }

  /// How many facets (each with its own gradient shader and Paint) have been made: the tests check this stops
  /// growing once everything has been drawn once (nothing is made per frame).
  static int made = 0;
  final Path path;
  final Paint paint;
  final Color color;

  static Shader _gradient(List<Offset> points, Color c) {
    var l = points.first.dx, t = points.first.dy, r = l, b = t;
    for (final p in points) {
      if (p.dx < l) l = p.dx;
      if (p.dx > r) r = p.dx;
      if (p.dy < t) t = p.dy;
      if (p.dy > b) b = p.dy;
    }
    final w = r - l < 1e-3 ? 1e-3 : r - l, h = b - t < 1e-3 ? 1e-3 : b - t;
    // From (0, 0) to (1, 1) of the facet's box, as SVG's objectBoundingBox gradient.
    final box = Float64List.fromList([w, 0, 0, 0, 0, h, 0, 0, 0, 0, 1, 0, l, t, 0, 1]);
    return Gradient.linear(Offset.zero, const Offset(1, 1), [mixColor(c, _white, 0.18), c, mixColor(c, _black, 0.1)], const [0, 0.5, 1], TileMode.clamp, box);
  }
}

Path _polygon(List<Offset> points) => Path()..addPolygon(points, true);

/// A paper part: its facets, its crease lines (every facet's edges, one Path) and its outline.
class FoldedPart {
  FoldedPart(List<(List<Offset>, Color)> facets, List<Offset> outline)
      : facets = [for (final (pts, c) in facets) Facet(pts, c)],
        outline = _polygon(outline),
        creases = _creases(facets);

  final List<Facet> facets;
  final Path outline, creases;

  static Path _creases(List<(List<Offset>, Color)> facets) {
    final p = Path();
    for (final (pts, _) in facets) {
      p.addPolygon(pts, true);
    }
    return p;
  }

  /// Draw it in its own space. [flat]: every facet in this one paint (the hit flash), instead of its gradient.
  void draw(Canvas canvas, Paint crease, {Paint? flat}) {
    for (final f in facets) {
      canvas.drawPath(f.path, flat ?? f.paint);
    }
    canvas.drawPath(creases, crease);
  }
}

List<Offset> _pts(List<List<double>> xy, [double scale = 1]) => [for (final q in xy) Offset(q[0] * scale, q[1] * scale)];

/// `limb()`: a kite along the bone (local +y), widest at [bulge] of its length, split along the bone and across its widest
/// point into four facets. [lit] (1 or -1) is the side facing the light; the reference picks it from the bone's angle.
FoldedPart limbPart(double len, double w, double w2, double bulge, int lit, Tones t) {
  final a = const Offset(0, -3), c = Offset(0, len * bulge), b = Offset(0, len + 2);
  Offset wide(int s) => Offset(s * w, len * bulge);
  Offset end(int s) => Offset(s * w2, len + 2);
  return FoldedPart([
    ([a, wide(lit), c], t.l),
    ([c, wide(lit), end(lit), b], mixColor(t.l, t.m, 0.45)),
    ([a, wide(-lit), c], t.m),
    ([c, wide(-lit), end(-lit), b], t.d),
  ], [a, wide(1), end(1), end(-1), wide(-1)]);
}

/// Which side of a bone at [degrees] faces the light (top left): `lit` in limb().
int litSide(double degrees) {
  final r = degrees * pi / 180;
  return (-cos(r) + sin(r)) > 0 ? 1 : -1;
}

/// `fist()`: a chunky hexagon (x 1.35) pointing along the forearm (local +y), plus a thumb.
FoldedPart fistPart(Tones t) => FoldedPart([
      (_pts([[-7, -3], [7, -3], [9, 5], [-9, 5]], 1.35), t.l),
      (_pts([[-9, 5], [0, 5], [0, 12], [-6, 12]], 1.35), t.m),
      (_pts([[0, 5], [9, 5], [6, 12], [0, 12]], 1.35), t.d),
      (_pts([[-9, 1], [-13, 6], [-8, 9]], 1.35), t.m),
    ], _pts([[-7, -3], [7, -3], [9, 5], [6, 12], [-6, 12], [-9, 5]], 1.35));

/// `foot()`: a pointed wedge (x 1.15) that stays level, toe forward.
FoldedPart footPart(Tones t) => FoldedPart([
      (_pts([[-6, -4], [6, -5], [19, 3]], 1.15), t.l),
      (_pts([[-6, -4], [19, 3], [-6, 1]], 1.15), t.m),
      (_pts([[-6, 1], [19, 3], [19, 5], [-6, 5]], 1.15), t.d),
    ], _pts([[-6, -4], [6, -5], [19, 3], [19, 5], [-6, 5]], 1.15));

/// `torso()`: a wide-shouldered gi jacket with a light crossed lapel band, from the pelvis up.
FoldedPart torsoPart(FoldedPalette c) {
  final band = mixColor(c.light, _white, 0.35);
  return FoldedPart([
    (_pts([[-23, -42], [-14, -50], [-9, -50], [-16, -20]]), c.light),
    (_pts([[-16, -20], [-9, -50], [7, 2], [-13, 2]]), mixColor(c.light, c.mid, 0.5)),
    (_pts([[-1, -50], [14, -50], [25, -42], [16, -20], [13, -6]]), c.mid),
    (_pts([[16, -20], [13, 2], [13, -6]]), c.dark),
    (_pts([[-9, -50], [-1, -50], [13, -6], [13, 2], [7, 2]]), band),
    (_pts([[-1, -50], [7, -50], [3, -41]]), c.dark),
  ], _pts([[-13, 2], [13, 2], [16, -20], [25, -42], [14, -50], [-14, -50], [-23, -42], [-16, -20]]));
}

FoldedPart _flat(List<List<double>> xy, Color c) => FoldedPart([(_pts(xy), c)], _pts(xy));

/// `belt()`, from the pelvis, in drawing order: two trailing tails, three skirt panels, the band and its knot.
/// Each turns by its own angle (see FoldedPrismArt): the tails and panels trail behind with the flap.
class BeltParts {
  BeltParts(FoldedPalette c)
      : tailLow = _flat([[-13, 0], [-12, 4], [-26, 18], [-25, 12]], mixColor(c.belt, _black, 0.18)),
        tailHigh = _flat([[-13, -1], [-12, 3], [-30, 12], [-27, 6]], c.belt),
        panelBack = _flat([[-16, 3], [-3, 3], [-9, 30], [-20, 26]], c.light),
        panelMiddle = _flat([[-3, 3], [7, 3], [5, 32], [-5, 31]], mixColor(c.light, _white, 0.3)),
        panelFront = _flat([[7, 3], [16, 3], [20, 27], [8, 31]], c.dark),
        band = _flat([[-15, -4], [15, -4], [15, 4], [-15, 4]], c.belt),
        knot = _flat([[7, -5], [13, -5], [13, 5], [7, 5]], mixColor(c.belt, _black, 0.1));
  final FoldedPart tailLow, tailHigh, panelBack, panelMiddle, panelFront, band, knot;
}

/// `head()` and `band()` for Prism, from the neck: the neck, the ear fold, the
/// diamond head (4 facets), the triangle eye with its white middle, then the
/// headband's two tails and the band.
class PrismHeadParts {
  PrismHeadParts(FoldedPalette c)
      : neck = _flat([[-4, 2], [4, 2], [3, -6], [-3, -6]], c.dark),
        ear = _flat([[-12, -15], [-17, -24], [-6, -23]], c.dark),
        head = FoldedPart([
          (_pts([[2, -31], [-12, -15], [2, -14]]), c.light),
          (_pts([[2, -31], [14, -16], [2, -14]]), mixColor(c.light, c.mid, 0.5)),
          (_pts([[-12, -15], [3, 1], [2, -14]]), c.mid),
          (_pts([[14, -16], [3, 1], [2, -14]]), c.dark),
        ], _pts([[2, -31], [-12, -15], [3, 1], [14, -16]])),
        eye = FoldedPart([
          (_pts([[5, -20], [5, -10], [12, -15]]), c.ink),
          (_pts([[6.6, -17.4], [6.6, -12.6], [9.6, -15]]), c.eye),
        ], _pts([[5, -20], [5, -10], [12, -15]])),
        bandTailLow = _flat([[-3, -25.5], [-21, -22], [-19, -18]], mixColor(c.belt, _black, 0.15)),
        bandTailHigh = _flat([[-3, -24.5], [-18, -15], [-14, -13]], c.belt),
        band = _flat([[-2.6, -26.5], [6.2, -26.5], [8.6, -22.5], [-4, -22.5]], c.belt);
  final FoldedPart neck, ear, head, eye, bandTailLow, bandTailHigh, band;
}

/// Ember's head (`head()` in the reference, who === 'ember'): no ear fold and no headband; two folded crest spikes
/// swept back from the head (they turn with the flap, so they lag behind movement) and a slanted slash eye.
class EmberHeadParts {
  EmberHeadParts(FoldedPalette c)
      : neck = _flat([[-4, 2], [4, 2], [3, -6], [-3, -6]], c.dark),
        crestHigh = _flat([[1, -29], [-14, -43], [-4, -25]], c.mid),
        crestLow = _flat([[-5, -23], [-23, -30], [-10, -17]], c.dark),
        head = FoldedPart([
          (_pts([[2, -31], [-12, -15], [2, -14]]), c.light),
          (_pts([[2, -31], [14, -16], [2, -14]]), mixColor(c.light, c.mid, 0.5)),
          (_pts([[-12, -15], [3, 1], [2, -14]]), c.mid),
          (_pts([[14, -16], [3, 1], [2, -14]]), c.dark),
        ], _pts([[2, -31], [-12, -15], [3, 1], [14, -16]])),
        eye = FoldedPart([
          (_pts([[3, -20], [13, -17], [4, -12]]), c.ink),
          (_pts([[5, -18], [10, -17], [5.5, -15]]), c.eye),
        ], _pts([[3, -20], [13, -17], [4, -12]]));
  final FoldedPart neck, crestHigh, crestLow, head, eye;
}

/// Moss's and Violet's heads (Task 10.1), from the neck: the neck, what sits behind the head ([behind]: Moss's three
/// leaf facets, Violet's tall hood point; they turn with the flap a little), the diamond head and the eye.
class CrownHeadParts {
  CrownHeadParts(FoldedPalette c, HeadStyle style)
      : neck = _flat([[-4, 2], [4, 2], [3, -6], [-3, -6]], c.dark),
        behind = switch (style) {
          // Three pointed leaves fanning up from the crown: back (darkest), middle, front (lightest, lit top left).
          HeadStyle.leaves => [
              _flat([[-5, -25], [-19, -42], [-10, -22]], c.dark),
              FoldedPart([
                (_pts([[-2, -29], [-5, -52], [2, -30]]), c.mid),
                (_pts([[2, -30], [-5, -52], [5, -29]]), mixColor(c.mid, c.dark, 0.5)),
              ], _pts([[-2, -29], [-5, -52], [5, -29]])),
              FoldedPart([
                (_pts([[4, -29], [13, -46], [8, -27]]), c.light),
                (_pts([[8, -27], [13, -46], [11, -24]]), mixColor(c.light, c.mid, 0.5)),
              ], _pts([[4, -29], [13, -46], [11, -24]])),
            ],
          // A tall cowl: a point standing up and back over the head, folded down its middle, draping to the neck.
          _ => [
              FoldedPart([
                (_pts([[-15, -13], [-8, -52], [1, -31], [-4, -6]]), c.mid),
                (_pts([[1, -31], [-8, -52], [16, -17], [6, -8]]), c.dark),
              ], _pts([[-15, -13], [-8, -52], [16, -17], [6, -8], [-4, -6]])),
            ],
        },
        head = FoldedPart([
          (_pts([[2, -31], [-12, -15], [2, -14]]), c.light),
          (_pts([[2, -31], [14, -16], [2, -14]]), mixColor(c.light, c.mid, 0.5)),
          (_pts([[-12, -15], [3, 1], [2, -14]]), c.mid),
          (_pts([[14, -16], [3, 1], [2, -14]]), c.dark),
        ], _pts([[2, -31], [-12, -15], [3, 1], [14, -16]])),
        eye = style == HeadStyle.leaves
            ? FoldedPart([
                (_pts([[4, -20], [12, -16], [5, -11]]), c.ink),
                (_pts([[6, -17.5], [9.5, -16], [6.3, -13.5]]), c.eye),
              ], _pts([[4, -20], [12, -16], [5, -11]]))
            : FoldedPart([
                (_pts([[3, -18], [13, -18], [4, -14]]), c.ink),
                (_pts([[5, -17], [10, -17], [5.5, -15.5]]), c.eye),
              ], _pts([[3, -18], [13, -18], [4, -14]]));
  final FoldedPart neck, head, eye;
  final List<FoldedPart> behind;
}

/// Every part of one fighter, built once (see [FoldedBody.of]).
class FoldedBody {
  FoldedBody(this.palette, {bool ember = false, HeadStyle? style})
      : style = style ?? (ember ? HeadStyle.crest : HeadStyle.band),
        back = Tones(palette.mid, mixColor(palette.mid, palette.dark, 0.5), palette.dark),
        front = Tones(palette.light, palette.mid, palette.dark),
        torso = torsoPart(palette),
        belt = BeltParts(palette),
        head = (style ?? (ember ? HeadStyle.crest : HeadStyle.band)) == HeadStyle.band ? PrismHeadParts(palette) : null,
        emberHead = (style ?? (ember ? HeadStyle.crest : HeadStyle.band)) == HeadStyle.crest ? EmberHeadParts(palette) : null,
        crownHead = switch (style) { HeadStyle.leaves || HeadStyle.hood => CrownHeadParts(palette, style!), _ => null },
        shield = shieldPart(palette) {
    for (final lit in [1, -1]) {
      upperArmB[lit] = limbPart(24, 8, 6, 0.3, lit, back);
      forearmB[lit] = limbPart(22, 7, 4.5, 0.35, lit, back);
      thighB[lit] = limbPart(38, 12.5, 9, 0.25, lit, back);
      shinB[lit] = limbPart(36, 9, 11, 0.3, lit, back);
      upperArmF[lit] = limbPart(24, 8, 6, 0.3, lit, front);
      forearmF[lit] = limbPart(22, 7, 4.5, 0.35, lit, front);
      thighF[lit] = limbPart(38, 12.5, 9, 0.25, lit, front);
      shinF[lit] = limbPart(36, 9, 11, 0.3, lit, front);
    }
    fistB = fistPart(back);
    fistF = fistPart(front);
    footB = footPart(back);
    footF = footPart(front);
    crease = Paint()
      ..color = palette.ink.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.round;
    shieldCrease = Paint()
      ..color = mixColor(palette.light, _white, 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;
  }

  final FoldedPalette palette;
  final Tones back, front;
  final FoldedPart torso;
  final BeltParts belt;
  /// Which head it has.
  final HeadStyle style;

  /// Ember's look (its crest).
  bool get ember => style == HeadStyle.crest;

  /// Prism's head, Ember's head, Moss's or Violet's (only the one for [style]; the others are null).
  final PrismHeadParts? head;
  final EmberHeadParts? emberHead;
  final CrownHeadParts? crownHead;
  final FoldedPart shield;
  final Map<int, FoldedPart> upperArmB = {}, forearmB = {}, thighB = {}, shinB = {}, upperArmF = {}, forearmF = {}, thighF = {}, shinF = {};
  late final FoldedPart fistB, fistF, footB, footF;
  late final Paint crease, shieldCrease;

  static final Map<(FoldedPalette, HeadStyle), FoldedBody> _made = {};

  /// The parts for [palette] (and its head), made the first time they're asked for and shared after that.
  static FoldedBody of(FoldedPalette palette, {bool ember = false, HeadStyle? style}) {
    final s = style ?? (ember ? HeadStyle.crest : HeadStyle.band);
    return _made.putIfAbsent((palette, s), () => FoldedBody(palette, style: s));
  }

  /// Every part in [_place]'s drawing order would be long to list; this is the count of facets per fighter (tests).
  int get facetCount {
    final heads = switch (style) {
      HeadStyle.crest => [emberHead!.neck, emberHead!.crestHigh, emberHead!.crestLow, emberHead!.head, emberHead!.eye],
      HeadStyle.band => [head!.neck, head!.ear, head!.head, head!.eye, head!.bandTailLow, head!.bandTailHigh, head!.band],
      _ => [crownHead!.neck, ...crownHead!.behind, crownHead!.head, crownHead!.eye],
    };
    final parts = [
      upperArmB[1]!, forearmB[1]!, fistB, thighB[1]!, shinB[1]!, footB, thighF[1]!, shinF[1]!, footF, torso, //
      belt.tailLow, belt.tailHigh, belt.panelBack, belt.panelMiddle, belt.panelFront, belt.band, belt.knot, ...heads,
      upperArmF[1]!, forearmF[1]!, fistF,
    ];
    return parts.fold(0, (n, p) => n + p.facets.length);
  }
}

/// The block shield: a tall pale paper hexagon around (0, 0), folded into six facets that meet at a point a little
/// above and behind its middle (so it reads as paper, not glass). Lit from the top left like the body.
FoldedPart shieldPart(FoldedPalette c, {double rx = shieldHalfWidth, double ry = shieldHalfHeight}) {
  const fold = Offset(-3, -12);
  final top = Offset(0, -ry), upR = Offset(rx, -ry / 2), lowR = Offset(rx, ry / 2), bottom = Offset(0, ry), lowL = Offset(-rx, ry / 2), upL = Offset(-rx, -ry / 2);
  final pale = mixColor(c.light, _white, 0.6), soft = mixColor(c.light, _white, 0.25), shade = mixColor(c.light, c.mid, 0.5);
  return FoldedPart([
    ([upL, top, fold], pale),
    ([top, upR, fold], soft),
    ([upR, lowR, fold], c.light),
    ([lowR, bottom, fold], shade),
    ([bottom, lowL, fold], c.light),
    ([lowL, upL, fold], soft),
  ], [top, upR, lowR, bottom, lowL, upL]);
}

/// The shield's size (feet units, before the figure scale): about as tall as the classic glowing one.
const double shieldHalfWidth = 18, shieldHalfHeight = 62;
