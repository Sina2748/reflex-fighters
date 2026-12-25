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
    this.presets = const [],
    this.snapsOnTop = false,
  });

  /// Dropped or moved, it sits on top of whatever is under it (the floor, a
  /// ledge, a floor block or a branch), whatever height it was let go at (the stations).
  final bool snapsOnTop;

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

  /// Draws its icon for a piece with [values] (a wall or floor block in its material's colour).
  void drawIcon(Canvas canvas, Rect box, Map<String, Object> values) => switch (id) {
        'wall' => _wallIcon(canvas, box, values['material']),
        'floor' => _floorIcon(canvas, box, values['material']),
        _ => icon(canvas, box),
      };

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

  /// The palette's entries for it, each a name and the values that differ
  /// from [defaults] (e.g. "Brick wall" with material brick). None: one entry, [label].
  final List<(String, Map<String, Object>)> presets;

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
  final trees = <Tree>[];
  final spikeWalls = <Barrier>[];
  final stations = <Station>[];
  double? p1x, p1h, p2x, p2h;

  /// Optional hand-placed starts for players 3 and 4 (Task 10.0; null: picked automatically, see starts.dart).
  double? p3x, p3h, p4x, p4h;
}

double _n(Map<String, Object> v, String key) => (v[key] as num).toDouble();

/// A wall's base: 0 if it has none (pieces made before walls had one).
double _base(Map<String, Object> v) => (v['base'] as num? ?? 0).toDouble();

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
        return Rect.fromLTWH(v('x') - v('width') / 2, floorY - v('height'), v('width'), v('height'));
      case 'wall':
      case 'spikes':
        return Rect.fromLTWH(v('x') - ArenaLayout.wallWidth / 2, floorY - _base(values) - ArenaLayout.wallHeight, ArenaLayout.wallWidth, ArenaLayout.wallHeight);
      case 'floor':
        return Rect.fromLTWH(v('x') - SolidLedge.blockWidth / 2, floorY - v('height'), SolidLedge.blockWidth, SolidLedge.thickness);
      case 'tree':
        final t = Pieces.treeOf(values);
        return [t.trunk.rect(floorY), for (final b in t.branches) Rect.fromLTWH(b.left, floorY - b.height, b.width, 20)]
            .reduce((a, b) => a.expandToInclude(b));
      case 'missile':
      case 'quadcopter':
      case 'airstrike':
        return Pieces.stationOf(this).rect(floorY);
      case 'spring':
        return Rect.fromLTWH(v('x') - v('width') / 2, floorY - _base(values) - Spring.height, v('width'), Spring.height);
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

/// A material's colour for the icons.
Color _materialColour(Object? m) => switch (m) {
      'brick' => const Color(0xFFC8664A),
      'cement' => const Color(0xFFA9ABAD),
      _ => _paper,
    };

void _wallIcon(Canvas c, Rect b, [Object? material]) {
  final r = Rect.fromLTWH(b.center.dx - 6, b.top + 4, 12, b.height - 8);
  c.drawRect(r, Paint()..color = _materialColour(material));
  c.drawLine(r.topLeft + const Offset(2, 8), r.bottomRight - const Offset(2, 8), Paint()..color = _line..strokeWidth = 1.5);
}

void _floorIcon(Canvas c, Rect b, [Object? material]) {
  final r = Rect.fromCenter(center: b.center, width: b.width * 0.8, height: 9);
  c.drawRect(r, Paint()..color = _materialColour(material));
  c.drawRect(r, Paint()..color = _line..style = PaintingStyle.stroke..strokeWidth = 1.2);
}

void _treeIcon(Canvas c, Rect b) {
  final bark = Paint()..color = const Color(0xFFB08458);
  c.drawRect(Rect.fromLTWH(b.center.dx - 2.5, b.top + 6, 5, b.height - 8), bark);
  for (var i = 0; i < 3; i++) {
    final y = b.bottom - 8 - i * 8;
    final left = i.isEven;
    c.drawRect(Rect.fromLTWH(left ? b.center.dx - 13 : b.center.dx, y, 13, 2.5), bark);
  }
  c.drawCircle(Offset(b.center.dx, b.top + 6), 5, Paint()..color = const Color(0xFF7DBE6A));
}

void _spikeIcon(Canvas c, Rect b) {
  final r = Rect.fromLTWH(b.center.dx - 6, b.top + 4, 12, b.height - 8);
  c.drawRect(r, Paint()..color = _paper);
  final pin = Paint()..color = const Color(0xFF9E9E9E)..strokeWidth = 1.5;
  for (var y = r.top + 4; y < r.bottom; y += 6) {
    c.drawLine(Offset(r.left, y), Offset(r.left - 4, y), pin);
    c.drawLine(Offset(r.right, y), Offset(r.right + 4, y), pin);
    c.drawCircle(Offset(r.center.dx, y), 1.8, Paint()..color = const Color(0xFFD9483B));
  }
}

/// A station's icon: a small paper booth with its own sign on the front.
void _stationIcon(Canvas c, Rect b, StationKind kind) {
  final booth = Rect.fromLTWH(b.center.dx - 11, b.top + 5, 22, b.height - 8);
  c.drawRect(booth, Paint()..color = _paper);
  c.drawRect(booth, Paint()..color = _line..style = PaintingStyle.stroke..strokeWidth = 1.2);
  final mark = Paint()..color = const Color(0xFF5C6F87);
  final m = Offset(booth.center.dx, booth.top + 9);
  switch (kind) {
    case StationKind.missile:
      c.drawPath(Path()..moveTo(m.dx + 7, m.dy)..lineTo(m.dx - 5, m.dy - 4)..lineTo(m.dx - 5, m.dy + 4)..close(), Paint()..color = const Color(0xFFD9483B));
    case StationKind.quadcopter:
      c.drawRect(Rect.fromCenter(center: m + const Offset(0, 1), width: 6, height: 4), mark);
      c.drawLine(m + const Offset(-7, -1), m + const Offset(7, -1), mark..strokeWidth = 1.5);
      c.drawLine(m + const Offset(-10, -4), m + const Offset(-4, -4), mark);
      c.drawLine(m + const Offset(4, -4), m + const Offset(10, -4), mark);
    case StationKind.airStrike:
      // A little bullseye.
      final ring = Paint()
        ..color = const Color(0xFFD9483B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      c.drawCircle(m, 5, ring);
      c.drawCircle(m, 1.8, Paint()..color = const Color(0xFFD9483B));
  }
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
  static const _material = PieceField('material', 'Material', type: FieldType.choice, choices: ['paper', 'brick', 'cement']);

  /// The material called [name] (brick if it isn't one).
  static WallMaterial materialOf(Object? name) =>
      WallMaterial.values.firstWhere((m) => m.name == name, orElse: () => WallMaterial.brick);

  static final ledge = PieceKind(
    id: 'ledge',
    label: 'Ledge',
    fields: const [_x, PieceField('height', 'Height', min: 30, max: 3000, vertical: true), PieceField('width', 'Width', min: 60, max: 2000)],
    defaults: const {'x': 0, 'height': 150, 'width': ledgeMedium},
    heightKeys: const ['height'],
    icon: (c, b) => _ledgeIcon(c, b, 0.8),
    presets: const [
      ('Ledge short (180)', {'width': ledgeShort}),
      ('Ledge medium (240)', {'width': ledgeMedium}),
      ('Ledge long (320)', {'width': ledgeLong}),
    ],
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

  /// A breakable wall, 30 x 220 (ArenaLayout.wallWidth x wallHeight): paper breaks in 1 hit, brick in 3, cement never.
  static final wall = PieceKind(
    id: 'wall',
    label: 'Wall',
    icon: _wallIcon,
    presets: const [('Paper wall', {'material': 'paper'}), ('Brick wall', {'material': 'brick'}), ('Cement wall', {'material': 'cement'})],
    fields: const [_x, _baseField, _material],
    defaults: const {'x': 0, 'base': 0, 'material': 'brick'},
    heightKeys: const ['base'],
    snapsOnTop: true,
    addTo: (v, p) => p.walls.add(Barrier(
        centreX: _n(v, 'x'), width: ArenaLayout.wallWidth, height: ArenaLayout.wallHeight, material: materialOf(v['material']), baseHeight: _base(v))),
  );

  /// A wall's or spike wall's base: the height of what it stands on (0: the floor; the builder snaps it onto what's under it).
  static const _baseField = PieceField('base', 'Base height (what it stands on)', max: 3000, vertical: true);

  /// A floor block: a 240 x 30 slab to stand on that is solid from below and the sides, and breaks like a wall.
  static final floor = PieceKind(
    id: 'floor',
    label: 'Floor block',
    fields: const [_x, PieceField('height', 'Height', min: 30, max: 3000, vertical: true), _material],
    defaults: const {'x': 0, 'height': 150, 'material': 'brick'},
    heightKeys: const ['height'],
    icon: _floorIcon,
    presets: const [('Paper floor', {'material': 'paper'}), ('Brick floor', {'material': 'brick'}), ('Cement floor', {'material': 'cement'})],
    addTo: (v, p) => p.ledges.add(SolidLedge(centreX: _n(v, 'x'), height: _n(v, 'height'), material: materialOf(v['material']))),
  );

  /// A tree: a trunk (40 x 400, background: nothing bumps into it; its top to stand on) with three branches like ledges.
  static final tree = PieceKind(
    id: 'tree',
    label: 'Tree',
    fields: const [_x, PieceField('flip', 'Flip (lowest branch on the right)', type: FieldType.toggle)],
    defaults: const {'x': 0, 'flip': false},
    icon: _treeIcon,
    addTo: (v, p) {
      final t = treeOf(v);
      p.trees.add(t);
      p.ledges.addAll([...t.branches, t.top]);
    },
  );

  /// A spike wall, the size of a wall: never breaks, and touching it is a KO.
  static final spikes = PieceKind(
    id: 'spikes',
    label: 'Spike wall',
    fields: const [_x, _baseField],
    defaults: const {'x': 0, 'base': 0},
    heightKeys: const ['base'],
    snapsOnTop: true,
    icon: _spikeIcon,
    addTo: (v, p) => p.spikeWalls.add(Barrier(
        centreX: _n(v, 'x'), width: ArenaLayout.wallWidth, height: ArenaLayout.wallHeight, material: WallMaterial.cement, baseHeight: _base(v))),
  );

  static const _height = PieceField('height', 'Height (what it stands on)', max: 3000, vertical: true);

  /// A station: a booth 80 x 100 on the floor, a ledge, a floor block or a branch (see stations.dart).
  static PieceKind _station(String id, String label, StationKind kind) => PieceKind(
        id: id,
        label: label,
        fields: const [_x, _height],
        defaults: const {'x': 0, 'height': 0},
        heightKeys: const ['height'],
        snapsOnTop: true,
        icon: (c, b) => _stationIcon(c, b, kind),
        addTo: (v, p) => p.stations.add(Station(kind: kind, x: _n(v, 'x'), height: _n(v, 'height'))),
      );

  static final missile = _station('missile', 'Missile station', StationKind.missile);
  static final quadcopter = _station('quadcopter', 'Quadcopter station', StationKind.quadcopter);
  static final airStrike = _station('airstrike', 'Air strike station', StationKind.airStrike);

  /// The game's station for a station piece.
  static Station stationOf(Piece p) => Station(
      kind: switch (p.kind.id) { 'missile' => StationKind.missile, 'quadcopter' => StationKind.quadcopter, _ => StationKind.airStrike },
      x: p.num_('x'),
      height: p.num_('height'));

  /// The game's tree for a tree piece's values.
  static Tree treeOf(Map<String, Object> v) => Tree(x: _n(v, 'x'), flipped: v['flip'] == true);

  static final spring = PieceKind(
    id: 'spring',
    label: 'Spring',
    fields: const [_x, PieceField('width', 'Width', min: 30, max: 200), _baseField],
    defaults: const {'x': 0, 'width': 60, 'base': 0},
    heightKeys: const ['base'],
    snapsOnTop: true, // (on the floor, a floor block, a ledge, a branch or a wall's top; never a lift)
    icon: _springIcon,
    addTo: (v, p) => p.springs.add(Spring(centreX: _n(v, 'x'), width: _n(v, 'width'), baseHeight: _base(v))),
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

  /// Task 10.0: optional starts for players 3 and 4 (the builder still needs only P1 and P2; without them the game
  /// picks spots itself, see starts.dart).
  static final p3 = PieceKind(
    id: 'p3',
    label: 'P3 start',
    fields: const [_x, PieceField('height', 'Height', max: 3000, vertical: true)],
    defaults: const {'x': 0, 'height': 0},
    heightKeys: const ['height'],
    unique: true,
    icon: (c, b) => _startIcon(c, b, const Color(0xFF8FD07A), 'P3'), // (Moss green)
    addTo: (v, p) => p
      ..p3x = _n(v, 'x')
      ..p3h = _n(v, 'height'),
  );

  static final p4 = PieceKind(
    id: 'p4',
    label: 'P4 start',
    fields: const [_x, PieceField('height', 'Height', max: 3000, vertical: true)],
    defaults: const {'x': 0, 'height': 0},
    heightKeys: const ['height'],
    unique: true,
    icon: (c, b) => _startIcon(c, b, const Color(0xFFB58CEB), 'P4'), // (Violet purple: yellow means danger)
    addTo: (v, p) => p
      ..p4x = _n(v, 'x')
      ..p4h = _n(v, 'height'),
  );

  /// Every kind, in the palette's order.
  static final all = [ledge, barrier, wall, floor, tree, spikes, missile, quadcopter, airStrike, spring, fan, pit, sea, lava, liftV, liftH, p1, p2, p3, p4];

  /// Old piece ids still loaded, as the kind that replaced them (Task 8.6: the robot station is a quadcopter station).
  static const renamed = {'robot': 'quadcopter', 'launcher': 'airstrike'}; // (Task 10.4: every launcher station became an air strike station)

  /// The kind called [id] (or an old name for it, see [renamed]), or null.
  static PieceKind? byId(String id) {
    id = renamed[id] ?? id;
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
  static List<Piece> fromLayout(ArenaLayout l,
      {required double p1x, double p1h = 0, required double p2x, double p2h = 0, StartSpot? p3, StartSpot? p4}) {
    final treeLedges = l.treeLedges;
    return [
        for (final b in l.barriers) Piece(barrier, {'x': b.centreX, 'width': b.width, 'height': b.height}),
        for (final w in l.walls) Piece(wall, {'x': w.centreX, 'base': w.baseHeight, 'material': w.material.name}),
        for (final b in l.blocks) Piece(floor, {'x': b.centreX, 'height': b.height, 'material': b.material.name}),
        for (final t in l.trees) Piece(tree, {'x': t.x, 'flip': t.flipped}),
        for (final w in l.spikeWalls) Piece(spikes, {'x': w.centreX, 'base': w.baseHeight}),
        for (final st in l.stations)
          Piece(switch (st.kind) { StationKind.missile => missile, StationKind.quadcopter => quadcopter, StationKind.airStrike => airStrike },
              {'x': st.x, 'height': st.height}),
        for (final s in l.springs) Piece(spring, {'x': s.centreX, 'width': s.width, 'base': s.baseHeight}),
        for (final f in l.fans)
          Piece(fan, {'x': f.x, 'height': f.height, 'direction': f.blows.name, 'alwaysOn': f.alwaysOn, 'length': f.length}),
        for (final p in l.pits) Piece(pit, {'x': p.centreX, 'width': p.width}),
        for (final s in l.sea) Piece(s.lava ? lava : sea, {'from': s.fromX, 'to': s.toX}),
        for (final m in l.platforms)
          m.isLift
              ? Piece(liftV, {'x': m.fromX, 'from': m.fromHeight, 'to': m.toHeight, 'width': m.width, 'speed': m.speed})
              : Piece(liftH, {'from': m.fromX, 'to': m.toX, 'height': m.fromHeight, 'width': m.width, 'speed': m.speed}),
        for (final e in l.ledges)
          if (e is! SolidLedge && !treeLedges.contains(e)) Piece(ledge, {'x': e.centreX, 'height': e.height, 'width': e.width}),
        Piece(p1, {'x': p1x, 'height': p1h}),
        Piece(p2, {'x': p2x, 'height': p2h}),
        if (p3 != null) Piece(Pieces.p3, {'x': p3.x, 'height': p3.height}),
        if (p4 != null) Piece(Pieces.p4, {'x': p4.x, 'height': p4.height}),
      ];
  }

  /// Build the game's layout (and find the starts) from [pieces].
  static LayoutParts parts(List<Piece> pieces) {
    final out = LayoutParts();
    for (final p in pieces) {
      p.kind.addTo(p.values, out);
    }
    return out;
  }
}
