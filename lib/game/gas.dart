import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'fighter.dart';

/// One short stretch of gasoline lying on one surface (the floor or a ledge):
/// the feet poured over everything from [lo] to [hi].
class GasSegment {
  GasSegment(this.ledge, double x, this.startDist)
      : lo = x,
        hi = x;

  /// The ledge it lies on (null: the floor).
  final Ledge? ledge;

  /// The furthest left and right the feet went while pouring it.
  double lo, hi;

  /// How far along the trail (counting only new gasoline, not gaps or going
  /// back over gas already there) it starts: the fuse reaches it in this order.
  final double startDist;

  /// How much of the surface the feet covered while pouring it.
  double get length => hi - lo;

  /// Its ends on the surface (the feet path plus half a puddle each side).
  double get left => lo - GasTrail.puddleWidth / 2;
  double get right => hi + GasTrail.puddleWidth / 2;
}

/// The gasoline poured from one paper gas can, from the first drop until
/// its fire is out and the ash has faded. Every frame the can is pouring,
/// the spot under the pourer's feet gets gasoline (nothing while they are in
/// the air, so a jump leaves a gap). [igniteDelay] after the pour ends it
/// catches fire, the flame running along the trail from the first drop to
/// the last over [fuseTime] like a fuse; each stretch then burns for
/// [burnTime]. Feet on a burning stretch are a KO (the pourer's too).
/// Only rules here; the game draws it.
class GasTrail {
  GasTrail.pouredBy(this.owner) : floorY = owner.floorY {
    pourAt(owner); // the first drop, at the feet
  }

  // --- Tuning numbers ---
  static const double pourTime = Fighter.pourTime; // seconds of pouring from one can (2)
  static const double igniteDelay = 1; // it catches fire this long after the pour ends (was 2 s: too slow to catch anyone)...
  static const double warnTime = 0.5; // ...flickering this long before, as a warning
  static const double fuseTime = 0.3; // the flame runs from the first drop to the last over this long
  static const double burnTime = 6; // each stretch burns this long...
  static const double ashTime = 0.8; // ...then its ash scraps fade over this long
  static const double stripHeight = 12; // how tall the strip of gasoline is drawn on its surface
  static const double puddleWidth = 40; // standing still makes a puddle this wide (every stretch is this much wider than the feet path)
  static const double segmentLength = 40; // the trail is kept as stretches no longer than this (the fuse lights each one whole)
  static const double footHalfWidth = 10; // feet touch gasoline (or fire) this close to the body's middle
  static const double flameHeight = 40; // the fire reaches this high above its surface (for setting off a mine)
  static const double levelSlack = 4; // feet (or a mine) count as on the gasoline's surface within this far of its height

  /// Who poured it (their own fire burns them too).
  final Fighter owner;
  final double floorY;

  /// The stretches of gasoline, in the order they were poured.
  final segments = <GasSegment>[];

  /// [l] (a lift or ferry) moved this frame: the gasoline lying on it moves with it.
  void carry(PlatformLedge l) {
    for (final s in segments) {
      if (s.ledge == l) {
        s.lo += l.dx;
        s.hi += l.dx;
      }
    }
    if (_lastLedge == l && _lastX != null) _lastX = _lastX! + l.dx;
  }

  /// Seconds since the first drop.
  double age = 0;

  /// [age] when the pour ended (null: still pouring).
  double? pourEndedAt;

  /// [age] when the fuse starts (null: still pouring).
  double? igniteAt;

  double _poured = 0; // gasoline poured so far, as distance along the trail
  double? _lastX; // where the feet were last frame (null: in the air, or nothing poured yet)
  Ledge? _lastLedge;

  bool get pouring => pourEndedAt == null;

  /// How long the poured trail is (distance the feet moved while pouring on the ground).
  double get pouredLength => _poured;

  /// The fuse has started (some or all of it is burning, or the fire is out).
  bool get isLit => igniteAt != null && age >= igniteAt!;

  /// Not lit yet, but in the last [warnTime] before it is: the gasoline flickers.
  bool get isWarning => igniteAt != null && !isLit && age >= igniteAt! - warnTime;

  /// When [s] catches fire ([age]), or null while still pouring.
  double? litAt(GasSegment s) {
    final start = igniteAt;
    if (start == null) return null;
    return _poured <= 0 ? start : start + fuseTime * s.startDist / _poured;
  }

  /// Is [s] burning right now?
  bool isBurning(GasSegment s) {
    final lit = litAt(s);
    return lit != null && age >= lit && age < lit + burnTime;
  }

  /// Seconds since [s]'s fire went out (null if it hasn't).
  double? sinceOut(GasSegment s) {
    final lit = litAt(s);
    if (lit == null || age < lit + burnTime) return null;
    return age - lit - burnTime;
  }

  /// Any of it still burning?
  bool get isBurningAnywhere => segments.any(isBurning);

  /// Everything burned out and the ash has faded: the match removes it.
  bool get isDone => segments.every((s) {
        final lit = litAt(s);
        return lit != null && age >= lit + burnTime + ashTime;
      });

  /// The y of the surface [s] lies on.
  double surfaceY(GasSegment s) => floorY - (s.ledge?.height ?? 0);

  /// The strip of gasoline [s] on its surface.
  Rect rect(GasSegment s) => Rect.fromLTRB(s.left, surfaceY(s) - stripHeight, s.right, surfaceY(s));

  /// Where [s]'s fire reaches.
  Rect fireRect(GasSegment s) => Rect.fromLTRB(s.left, surfaceY(s) - flameHeight, s.right, surfaceY(s));

  /// Pour at [f]'s feet (the match calls this every frame of the pour).
  /// On the ground the trail grows from where the feet were last frame to
  /// where they are now; in the air nothing is poured (a gap).
  void pourAt(Fighter f) {
    if (!pouring) return;
    final ledge = f.standingLedge;
    // (Feet holding on just past a ledge's end, see Fighter.edgeGrip: the gasoline still only goes on the ledge.)
    final x = ledge == null ? f.position.x : f.position.x.clamp(ledge.left, ledge.right).toDouble();
    // In the air, or on the floor over the sea (only for the moment they fall in): no gasoline is poured there.
    if (f.isAirborne || (ledge == null && f.arena.seaUnder(x) != null)) {
      _lastX = null; // the next drop starts a new stretch where they land
      return;
    }
    final last = _lastX;
    if (last == null || ledge != _lastLedge || segments.isEmpty) {
      segments.add(GasSegment(ledge, x, _poured)); // a new surface (or after a jump): a new stretch
    } else {
      _extend(last, x);
    }
    _lastX = x;
    _lastLedge = ledge;
  }

  /// Grow the trail as the feet go from [a] to [b] on the same surface. The
  /// newest stretch grows either way up to [segmentLength] wide, then a new
  /// one starts; going back over gasoline already in it adds nothing (so
  /// turning round a lot never piles up stretches).
  void _extend(double a, double b) {
    var at = a;
    while (at != b) {
      final seg = segments.last;
      final right = b > at;
      final edge = right ? seg.hi : seg.lo;
      if (right ? at < edge : at > edge) {
        at = right ? min(b, edge) : max(b, edge); // over gasoline already poured
        continue;
      }
      final room = segmentLength - seg.length;
      if (room <= 1e-9) {
        segments.add(GasSegment(seg.ledge, at, _poured)); // this one is full: a new stretch
        continue;
      }
      final rest = (b - at).abs();
      final step = min(rest, room);
      at = rest <= room ? b : at + (right ? step : -step); // (lands exactly on b at the end)
      _poured += step;
      if (right) {
        seg.hi = at;
      } else {
        seg.lo = at;
      }
    }
  }

  /// The pour is over (the can is empty, or the pourer was knocked out): it lights [igniteDelay] from now.
  void endPour() {
    if (!pouring) return;
    pourEndedAt = age;
    igniteAt = age + igniteDelay;
  }

  /// Light it now (a bomb blast, or the Test Lab), unless it is already lit.
  /// A trail still being poured stops growing.
  void light() {
    if (isLit) return;
    pourEndedAt ??= age;
    igniteAt = age;
  }

  void update(double dt) => age += dt;

  /// Do [f]'s feet touch [s]? On the ground, at the height of the surface it lies on (within [levelSlack]:
  /// never a ledge, block, wall top, branch or lift above floor gasoline, nor the floor under a ledge's), and
  /// the feet (the body's middle, give or take [footHalfWidth]) over it. (Task 8.3: by height, not by which
  /// surface object the fighter reports standing on, so a wrong one can never put it in the fire.)
  bool touches(Fighter f, GasSegment s) =>
      !f.isAirborne &&
      (f.position.y - surfaceY(s)).abs() <= levelSlack &&
      f.position.x + footHalfWidth > s.left &&
      f.position.x - footHalfWidth < s.right;

  /// Are [f]'s feet in this trail's fire? (In the air is always safe.)
  bool burns(Fighter f) =>
      f.state != FighterState.defeated && segments.any((s) => isBurning(s) && touches(f, s));

  /// Does its fire reach [r] (something lying on a surface, like a mine)? Only fire on that surface's level: [r]'s
  /// bottom within [levelSlack] of the gasoline's surface (a mine on a ledge over floor fire is safe).
  bool fireReaches(Rect r) =>
      segments.any((s) => isBurning(s) && (r.bottom - surfaceY(s)).abs() <= levelSlack && fireRect(s).overlaps(r));

  /// Does [reaches] (a bomb blast) touch any of its unlit gasoline?
  bool gasReachedBy(bool Function(Rect r) reaches) => !isLit && segments.any((s) => reaches(rect(s)));

  /// Where to keep the middle of a body out of: the stretches that are
  /// burning or will catch fire within [within] seconds, joined where they
  /// overlap, as (left, right, on which ledge). Each reaches [footHalfWidth]
  /// past the gasoline, since the feet are that wide.
  List<(double, double, Ledge?)> dangerZones(double within) {
    final spans = <(double, double, Ledge?)>[];
    for (final s in segments) {
      final lit = litAt(s);
      if (lit == null || lit - age > within || age >= lit + burnTime) continue;
      spans.add((s.left - footHalfWidth, s.right + footHalfWidth, s.ledge));
    }
    spans.sort((a, b) => a.$1.compareTo(b.$1));
    final joined = <(double, double, Ledge?)>[];
    for (final s in spans) {
      final i = joined.lastIndexWhere((j) => j.$3 == s.$3);
      if (i >= 0 && joined[i].$2 >= s.$1) {
        joined[i] = (joined[i].$1, max(joined[i].$2, s.$2), s.$3);
      } else {
        joined.add(s);
      }
    }
    return joined;
  }
}
