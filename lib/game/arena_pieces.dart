import 'dart:math';
import 'dart:ui';

import 'arena.dart';

// The piece list: every kind of thing an arena can be built from, in one
// place. Each kind says what the arena builder's palette calls it, how its
// small icon is drawn, its numbers (with their defaults and limits), how it
// is written in an arena's JSON and how it becomes the game's layout
// objects (see arena.dart). To add a new kind later: write one more
// [PieceKind] and add it to [Pieces.all]; the builder, the JSON and the game
// pick it up from there.

/// What kind of value a piece's field holds.
enum FieldType { number, choice, toggle }

/// One editable value of a piece, e.g. a ledge's width.
class PieceField {
  const PieceField(this.key, this.label, {this.min = 0, this.max = 5000, this.type = FieldType.number, this.choices = const [], this.vertical = false});

  /// The key in the piece's values and in the JSON, e.g. 'width'.
  final String key;

  /// What the builder's right panel calls it.
  final String label;
  final FieldType type;

  /// A number's limits (a position is also kept inside the world by the builder).
  final double min, max;

  /// A choice's options, e.g. the fan's directions.
  final List<String> choices;

  /// A height above the floor (dragging up and down changes it), rather than a position across.
  final bool vertical;
}

/// One kind of piece (see the list at the top of the file).
class PieceKind {
  const PieceKind({
    required this.id,
    required this.label,
    required this.fields,
    required this.defaults,
    required this.icon,
    required this.addTo,
    this.xKeys = const ['x'],
    this.heightKeys = const [],
    this.stretchKeys = const [],
    this.unique = false,
  });

  /// Its name in the JSON, e.g. 'ledge'.
  final String id;

  /// Its name in the palette, e.g. 'Ledge'.
  final String label;

  /// Its editable numbers, in the order the right panel lists them.
  final List<PieceField> fields;

  /// The values a new one starts with (from the palette).
  final Map<String, Object> defaults;

  /// Draws its small palette icon inside a box.
  final void Function(Canvas canvas, Rect box) icon;

  /// Puts it into a layout being built.
  final void Function(Map<String, Object> v, LayoutParts parts) addTo;

  /// The fields that move with it sideways (by the same amount) when it is dragged.
  final List<String> xKeys;

  /// The fields that move with it up and down when it is dragged (none: it stays on the floor).
  final List<String> heightKeys;

  /// The two ends that can be dragged on their own (a sea stretch's ends, a lift's path).
  final List<String> stretchKeys;

  /// Exactly one in every arena (the P1 and P2 starts).
  final bool unique;

  /// The field called [key].
  PieceField field(String key) => fields.firstWhere((f) => f.key == key);

  /// Is [key] a height (an up-and-down value)?
  bool isVertical(String key) => fields.any((f) => f.key == key && f.vertical);
}

/// The lists a layout is built from (the order of each list is kept).
class LayoutParts {
  final barriers = <Barrier>[];
  final ledges = <Ledge>[];
  final walls = <Barrier>[];
  final springs = <Spring>[];
  final fans = <Fan>[];
  final pits = <Pit>[];
  final sea = <Sea>[];
  final platforms = <MovingPlatform>[];
  double? p1x, p1h, p2x, p2h;
}

double _n(Map<String, Object> v, String key) => (v[key] as num).toDouble();

/// A piece in an arena: its kind and its values.
class Piece {
  Piece(this.kind, Map<String, Object> values) : values = Map.of(values);

  final PieceKind kind;
  final Map<String, Object> values;

  double num_(String key) => _n(values, key);

  Piece copy() => Piece(kind, values);

  Map<String, Object> toJson() => {'kind': kind.id, ...values};

  /// Two pieces with the same kind and values.
  bool same(Piece o) => o.kind == kind && o.values.length == values.length && values.entries.every((e) => o.values[e.key] == e.value);

  /// Roughly where it is in the world (for picking it with the mouse and
  /// for the builder's warnings), for a floor at [floorY].
  Rect bounds(double floorY) {
    double v(String k) => num_(k);
    switch (kind.id) {
      case 'ledge':
        return Rect.fromLTWH(v('x') - v('width') / 2, floorY - v('height'), v('width'), 20);
      case 'barrier':
      case 'wall':
        return Rect.fromLTWH(v('x') - v('width') / 2, floorY - v('height'), v('width'), v('height'));
      case 'spring':
        return Rect.fromLTWH(v('x') - v('width') / 2, floorY - Spring.height, v('width'), Spring.height);
      case 'fan':
        return Pieces.fanOf(values).body(floorY);
      case 'pit':
        return Rect.fromLTWH(v('x') - v('width') / 2, floorY - Pit.tackHeight, v('width'), Pit.tackHeight + 10);
      case 'sea':
      case 'lava':
        return Rect.fromLTRB(min(v('from'), v('to')), floorY - 10, max(v('from'), v('to')), floorY + 40);
      case 'liftV':
        final lo = min(v('from'), v('to')), hi = max(v('from'), v('to'));
        return Rect.fromLTRB(v('x') - v('width') / 2, floorY - hi, v('x') + v('width') / 2, floorY - lo + 20);
      case 'liftH':
        final w2 = v('width') / 2;
        return Rect.fromLTRB(min(v('from'), v('to')) - w2, floorY - v('height'), max(v('from'), v('to')) + w2, floorY - v('height') + 20);
      case 'p1':
      case 'p2':
        return Rect.fromLTWH(v('x') - 30, floorY - v('height') - 120, 60, 120);
    }
    return Rect.fromCenter(center: Offset(values.containsKey('x') ? v('x') : 0, floorY - 20), width: 40, height: 40);
  }

  /// Its sideways position, for warnings that name a place ("at x 560").
  double get x => values.containsKey('x') ? num_('x') : (values.containsKey('from') ? (num_('from') + num_('to')) / 2 : 0);
}

// --- The icons (small drawings for the palette) ---
const Color _paper = Color(0xFFF3E9D2);
const Color _line = Color(0xFFB3A27F);

void _ledgeIcon(Canvas c, Rect b, double frac) {
  final w = b.width * frac;
  final r = Rect.fromCenter(center: b.center, width: w, height: b.height * 0.22);
  c.drawRect(r.translate(0, r.height * 0.6), Paint()..color = const Color(0xFF8C7A55));
  c.drawRect(r, Paint()..color = _paper);
}

void _screenIcon(Canvas c, Rect b) =>
    c.drawRect(Rect.fromLTWH(b.center.dx - 4, b.top + b.height * 0.45, 8, b.height * 0.5), Paint()..color = _paper);

void _wallIcon(Canvas c, Rect b) {
  final r = Rect.fromLTWH(b.center.dx - 6, b.top + 4, 12, b.height - 8);
  c.drawRect(r, Paint()..color = _paper);
  c.drawLine(r.topLeft + const Offset(2, 8), r.bottomRight - const Offset(2, 8), Paint()..color = _line..strokeWidth = 1.5);
}

void _springIcon(Canvas c, Rect b) {
  final p = Paint()
    ..color = _paper
    ..strokeWidth = 2.5
    ..style = PaintingStyle.stroke;
  final path = Path()..moveTo(b.center.dx - 10, b.bottom - 6);
  for (var i = 0; i < 4; i++) {
    path.lineTo(b.center.dx + (i.isEven ? 10 : -10), b.bottom - 10 - i * 5);
  }
  c.drawPath(path, p);
}

void _fanIcon(Canvas c, Rect b) {
  c.drawCircle(b.center.translate(0, -3), b.height * 0.3, Paint()..color = _paper);
  c.drawCircle(b.center.translate(0, -3), b.height * 0.3, Paint()..color = _line..style = PaintingStyle.stroke..strokeWidth = 1.5);
  c.drawLine(b.center.translate(0, 4), Offset(b.center.dx, b.bottom - 3), Paint()..color = _paper..strokeWidth = 3);
}

void _pitIcon(Canvas c, Rect b) {
  final p = Paint()..color = _paper;
  for (var i = 0; i < 5; i++) {
    final x = b.left + 6 + i * (b.width - 12) / 4;
    c.drawPath(Path()..moveTo(x - 3, b.bottom - 6)..lineTo(x, b.bottom - 16)..lineTo(x + 3, b.bottom - 6)..close(), p);
  }
}

void _liquidIcon(Canvas c, Rect b, Color deep, Color light) {
  final r = Rect.fromLTRB(b.left + 3, b.center.dy, b.right - 3, b.bottom - 4);
  c.drawRect(r, Paint()..color = deep);
  final wave = Path()..moveTo(r.left, r.top);
  for (var x = r.left; x < r.right; x += 8) {
    wave.lineTo(x + 4, r.top - 4);
    wave.lineTo(x + 8, r.top);
  }
  c.drawPath(wave, Paint()..color = light..style = PaintingStyle.stroke..strokeWidth = 2);
}

void _liftIcon(Canvas c, Rect b, bool vertical) {
  final dots = Paint()..color = const Color(0xFF8FA3B8);
  for (var i = 0; i < 5; i++) {
    final t = i / 4;
    c.drawCircle(vertical ? Offset(b.center.dx, b.top + 4 + t * (b.height - 8)) : Offset(b.left + 4 + t * (b.width - 8), b.center.dy), 1.6, dots);
  }
  final r = Rect.fromCenter(center: b.center, width: b.width * 0.55, height: 7);
  c.drawRect(r.translate(0, 5), Paint()..color = const Color(0xFF6C7F94));
  c.drawRect(r, Paint()..color = _paper);
}

void _startIcon(Canvas c, Rect b, Color colour, String label) {
  final body = Path()
    ..moveTo(b.center.dx - 10, b.top + 6)
    ..lineTo(b.center.dx + 10, b.top + 6)
    ..lineTo(b.center.dx, b.bottom - 4)
    ..close();
  c.drawPath(body, Paint()..color = colour);
}

/// Every kind of piece (see the top of the file).
class Pieces {
  static const double ledgeShort = 180, ledgeMedium = 240, ledgeLong = 320; // the palette's ledge widths

  static const _x = PieceField('x', 'X', max: 10000);

  static final ledge = PieceKind(
    id: 'ledge',
    label: 'Ledge',
    fields: const [_x, PieceField('height', 'Height', min: 30, max: 3000, vertical: true), PieceField('width', 'Width', min: 60, max: 2000)],
    defaults: const {'x': 0, 'height': 150, 'width': ledgeMedium},
    heightKeys: const ['height'],
    icon: (c, b) => _ledgeIcon(c, b, 0.8),
    addTo: (v, p) => p.ledges.add(Ledge(centreX: _n(v, 'x'), width: _n(v, 'width'), height: _n(v, 'height'))),
  );

  static final barrier = PieceKind(
    id: 'barrier',
    label: 'Low screen',
    fields: const [_x, PieceField('width', 'Width', min: 10, max: 400), PieceField('height', 'Height', min: 20, max: 3000)],
    defaults: const {'x': 0, 'width': 24, 'height': 80},
    icon: _screenIcon,
    addTo: (v, p) => p.barriers.add(Barrier(centreX: _n(v, 'x'), width: _n(v, 'width'), height: _n(v, 'height'))),
  );

  static final wall = PieceKind(
    id: 'wall',
    label: 'Paper wall',
    fields: const [_x, PieceField('width', 'Width', min: 10, max: 400), PieceField('height', 'Height', min: 20, max: 3000)],
    defaults: const {'x': 0, 'width': ArenaLayout.wallWidth, 'height': ArenaLayout.wallHeight},
    icon: _wallIcon,
    addTo: (v, p) => p.walls.add(Barrier(centreX: _n(v, 'x'), width: _n(v, 'width'), height: _n(v, 'height'))),
  );

  static final spring = PieceKind(
    id: 'spring',
    label: 'Spring',
    fields: const [_x, PieceField('width', 'Width', min: 30, max: 200)],
    defaults: const {'x': 0, 'width': 60},
    icon: _springIcon,
    addTo: (v, p) => p.springs.add(Spring(centreX: _n(v, 'x'), width: _n(v, 'width'))),
  );

  static final fan = PieceKind(
    id: 'fan',
    label: 'Fan',
    fields: const [
      _x,
      PieceField('height', 'Height', max: 3000, vertical: true),
      PieceField('direction', 'Direction', type: FieldType.choice, choices: ['left', 'right', 'up', 'down']),
      PieceField('alwaysOn', 'Always on', type: FieldType.toggle),
      PieceField('length', 'Wind length (up/down)', min: 100, max: Fan.verticalLength),
    ],
    defaults: const {'x': 0, 'height': 0, 'direction': 'right', 'alwaysOn': false, 'length': Fan.verticalLength},
    heightKeys: const ['height'],
    icon: _fanIcon,
    addTo: (v, p) => p.fans.add(fanOf(v)),
  );

  static final pit = PieceKind(
    id: 'pit',
    label: 'Spike pit',
    fields: const [_x, PieceField('width', 'Width', min: 40, max: 800)],
    defaults: const {'x': 0, 'width': 150},
    icon: _pitIcon,
    addTo: (v, p) => p.pits.add(Pit(centreX: _n(v, 'x'), width: _n(v, 'width'))),
  );

  static final sea = PieceKind(
    id: 'sea',
    label: 'Sea',
    fields: const [PieceField('from', 'From x', max: 10000), PieceField('to', 'To x', max: 10000)],
    defaults: const {'from': 0, 'to': 400},
    xKeys: const ['from', 'to'],
    stretchKeys: const ['from', 'to'],
    icon: (c, b) => _liquidIcon(c, b, const Color(0xFF2C6E9E), const Color(0xFF7FC4E8)),
    addTo: (v, p) => p.sea.add(Sea(fromX: _n(v, 'from'), toX: _n(v, 'to'))),
  );

  static final lava = PieceKind(
    id: 'lava',
    label: 'Lava',
    fields: const [PieceField('from', 'From x', max: 10000), PieceField('to', 'To x', max: 10000)],
    defaults: const {'from': 0, 'to': 400},
    xKeys: const ['from', 'to'],
    stretchKeys: const ['from', 'to'],
    icon: (c, b) => _liquidIcon(c, b, const Color(0xFFB8320F), const Color(0xFFFF7A1A)),
    addTo: (v, p) => p.sea.add(Sea(fromX: _n(v, 'from'), toX: _n(v, 'to'), lava: true)),
  );

  static final liftV = PieceKind(
    id: 'liftV',
    label: 'Lift (up/down)',
    fields: const [
      _x,
      PieceField('from', 'Start height', min: 20, max: 3000, vertical: true),
      PieceField('to', 'Other end height', min: 20, max: 3000, vertical: true),
      PieceField('width', 'Width', min: MovingPlatform.minWidth, max: MovingPlatform.maxWidth),
      PieceField('speed', 'Speed', min: MovingPlatform.minSpeed, max: MovingPlatform.maxSpeed),
    ],
    defaults: const {'x': 0, 'from': 90, 'to': 400, 'width': 200, 'speed': 150},
    heightKeys: const ['from', 'to'],
    stretchKeys: const ['from', 'to'],
    icon: (c, b) => _liftIcon(c, b, true),
    addTo: (v, p) => p.platforms.add(MovingPlatform(
        fromX: _n(v, 'x'), fromHeight: _n(v, 'from'), toX: _n(v, 'x'), toHeight: _n(v, 'to'), width: _n(v, 'width'), speed: _n(v, 'speed'))),
  );

  static final liftH = PieceKind(
    id: 'liftH',
    label: 'Ferry (left/right)',
    fields: const [
      PieceField('from', 'Start x', max: 10000),
      PieceField('to', 'Other end x', max: 10000),
      PieceField('height', 'Height', min: 20, max: 3000, vertical: true),
      PieceField('width', 'Width', min: MovingPlatform.minWidth, max: MovingPlatform.maxWidth),
      PieceField('speed', 'Speed', min: MovingPlatform.minSpeed, max: MovingPlatform.maxSpeed),
    ],
    defaults: const {'from': 0, 'to': 400, 'height': 60, 'width': 200, 'speed': 150},
    xKeys: const ['from', 'to'],
    heightKeys: const ['height'],
    stretchKeys: const ['from', 'to'],
    icon: (c, b) => _liftIcon(c, b, false),
    addTo: (v, p) => p.platforms.add(MovingPlatform(
        fromX: _n(v, 'from'), fromHeight: _n(v, 'height'), toX: _n(v, 'to'), toHeight: _n(v, 'height'), width: _n(v, 'width'), speed: _n(v, 'speed'))),
  );

  static final p1 = PieceKind(
    id: 'p1',
    label: 'P1 start',
    fields: const [_x, PieceField('height', 'Height', max: 3000, vertical: true)],
    defaults: const {'x': 0, 'height': 0},
    heightKeys: const ['height'],
    unique: true,
    icon: (c, b) => _startIcon(c, b, const Color(0xFF29B6F6), 'P1'),
    addTo: (v, p) => p
      ..p1x = _n(v, 'x')
      ..p1h = _n(v, 'height'),
  );

  static final p2 = PieceKind(
    id: 'p2',
    label: 'P2 start',
    fields: const [_x, PieceField('height', 'Height', max: 3000, vertical: true)],
    defaults: const {'x': 0, 'height': 0},
    heightKeys: const ['height'],
    unique: true,
    icon: (c, b) => _startIcon(c, b, const Color(0xFFFF7043), 'P2'),
    addTo: (v, p) => p
      ..p2x = _n(v, 'x')
      ..p2h = _n(v, 'height'),
  );

  /// Every kind, in the palette's order.
  static final all = [ledge, barrier, wall, spring, fan, pit, sea, lava, liftV, liftH, p1, p2];

  /// The kind called [id], or null.
  static PieceKind? byId(String id) {
    for (final k in all) {
      if (k.id == id) return k;
    }
    return null;
  }

  /// The game's fan for a fan piece's values.
  static Fan fanOf(Map<String, Object> v) {
    final dir = v['direction'] as String;
    final sideways = dir == 'left' || dir == 'right';
    return Fan(
      x: _n(v, 'x'),
      blowsRight: dir != 'left', // (ignored by an up or down fan, but kept as the old arenas had it)
      direction: sideways ? null : (dir == 'up' ? FanDirection.up : FanDirection.down),
      height: _n(v, 'height'),
      alwaysOn: v['alwaysOn'] as bool,
      length: _n(v, 'length'),
    );
  }

  /// The pieces a layout is made of, kind by kind (each list's order kept), plus the two starts.
  static List<Piece> fromLayout(ArenaLayout l, {required double p1x, double p1h = 0, required double p2x, double p2h = 0}) => [
        for (final b in l.barriers) Piece(barrier, {'x': b.centreX, 'width': b.width, 'height': b.height}),
        for (final w in l.walls) Piece(wall, {'x': w.centreX, 'width': w.width, 'height': w.height}),
        for (final s in l.springs) Piece(spring, {'x': s.centreX, 'width': s.width}),
        for (final f in l.fans)
          Piece(fan, {'x': f.x, 'height': f.height, 'direction': f.blows.name, 'alwaysOn': f.alwaysOn, 'length': f.length}),
        for (final p in l.pits) Piece(pit, {'x': p.centreX, 'width': p.width}),
        for (final s in l.sea) Piece(s.lava ? lava : sea, {'from': s.fromX, 'to': s.toX}),
        for (final m in l.platforms)
          m.isLift
              ? Piece(liftV, {'x': m.fromX, 'from': m.fromHeight, 'to': m.toHeight, 'width': m.width, 'speed': m.speed})
              : Piece(liftH, {'from': m.fromX, 'to': m.toX, 'height': m.fromHeight, 'width': m.width, 'speed': m.speed}),
        for (final e in l.ledges) Piece(ledge, {'x': e.centreX, 'height': e.height, 'width': e.width}),
        Piece(p1, {'x': p1x, 'height': p1h}),
        Piece(p2, {'x': p2x, 'height': p2h}),
      ];

  /// Build the game's layout (and find the starts) from [pieces].
  static LayoutParts parts(List<Piece> pieces) {
    final out = LayoutParts();
    for (final p in pieces) {
      p.kind.addTo(p.values, out);
    }
    return out;
  }
}
