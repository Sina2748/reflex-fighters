import 'dart:convert';
import 'dart:math';

import 'dart:ui' show Offset, Rect;
import 'arena.dart';
import 'arena_checks.dart';
import 'arena_pieces.dart';
import 'arenas.dart';
import 'fighter.dart';
import 'leaderboard.dart';
import 'pickup.dart';

/// A warning about the arena being built, and the piece it is about (if any).
class BuilderWarning {
  const BuilderWarning(this.text, [this.piece]);
  final String text;

  /// The index of the piece it is about in [ArenaBuilder.pieces], or null.
  final int? piece;
}

/// The arena builder's model (Test Lab, QA and dev only): the arena being
/// built as a list of pieces (see arena_pieces.dart) and its settings, with
/// undo and redo, the 10 px grid and the live warnings. No drawing here: the
/// builder's screen (arena_builder_ui.dart) draws it and sends it the mouse.
class ArenaBuilder {
  ArenaBuilder() {
    newArena();
  }

  // --- Tuning numbers ---
  static const double grid = 10; // everything snaps to this (unless moved freely)
  static const double newWidth = 2400; // a new arena's world...
  static const double newHeight = 1350;
  static const int maxUndo = 200; // undo steps kept

  String id = 'new';
  String name = 'New arena';
  String themeId = 'desk';

  /// Task 12.0: the sky picture, if not the theme's own (null: the theme's). Kept when an arena is opened and saved.
  String? backdropId;
  double width = newWidth;
  double height = newHeight;
  double wind = 1;
  final itemWeights = <ItemKind, double>{};
  final pieces = <Piece>[];

  /// The selected piece (an index in [pieces]), or null.
  int? selected;

  /// Changed since it was last saved (or opened).
  bool dirty = false;

  final _undo = <String>[];
  final _redo = <String>[];

  /// The floor line.
  double get floorY => height - Arena.floorFromBottom;

  /// The highest anything can be above the floor (the top of the world).
  double get ceiling => floorY;

  // --- Whole arenas ---

  /// A new, empty arena: just the floor and the two starts.
  void newArena() {
    _load(Arena.fromPieces(
      id: 'new',
      name: 'New arena',
      width: newWidth,
      height: newHeight,
      pieces: [Piece(Pieces.p1, {'x': 850.0, 'height': 0.0}), Piece(Pieces.p2, {'x': 1550.0, 'height': 0.0})],
    ));
  }

  /// Open [a] to edit ([asCopy]: under a new id and name, e.g. a built-in arena).
  void open(Arena a, {bool asCopy = false}) {
    _load(a);
    if (asCopy) {
      name = '${a.name} copy';
      id = slug(name);
    }
  }

  void _load(Arena a) {
    id = a.id;
    name = a.name;
    themeId = a.themeId;
    backdropId = a.backdropId == a.themeId ? null : a.backdropId;
    width = a.width;
    height = a.height;
    wind = a.layout.windScale;
    itemWeights
      ..clear()
      ..addAll(a.itemWeights);
    pieces
      ..clear()
      ..addAll(a.pieces);
    selected = null;
    dirty = false;
    _undo.clear();
    _redo.clear();
  }

  /// The arena as it stands.
  Arena toArena() => Arena.fromPieces(
      id: id, name: name, themeId: themeId, backdropId: backdropId, width: width, height: height, wind: wind, itemWeights: Map.of(itemWeights), pieces: pieces);

  /// A short id from a name, e.g. 'My Arena 2' -> 'my_arena_2'.
  static String slug(String name) {
    final s = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
    return s.isEmpty ? 'arena' : s;
  }

  // --- Undo and redo ---

  /// Everything being built, pieces in their own order (so a selection still points at the same piece after an undo).
  String _snapshot() => jsonEncode({
        'id': id,
        'name': name,
        'theme': themeId,
        'backdrop': backdropId,
        'width': width,
        'height': height,
        'wind': wind,
        'weights': {for (final e in itemWeights.entries) e.key.name: e.value},
        'pieces': [for (final p in pieces) p.toJson()],
        'selected': selected,
      });

  void _restore(String snap) {
    final j = jsonDecode(snap) as Map<String, Object?>;
    id = j['id'] as String;
    name = j['name'] as String;
    themeId = j['theme'] as String;
    backdropId = j['backdrop'] as String?;
    width = (j['width'] as num).toDouble();
    height = (j['height'] as num).toDouble();
    wind = (j['wind'] as num).toDouble();
    itemWeights
      ..clear()
      ..addAll({
        for (final e in (j['weights'] as Map).entries) ItemKind.values.byName(e.key as String): (e.value as num).toDouble(),
      });
    pieces
      ..clear()
      ..addAll([
        for (final raw in j['pieces'] as List)
          Piece(Pieces.byId((raw as Map)['kind'] as String)!, {
            for (final e in raw.entries)
              if (e.key != 'kind') e.key as String: e.value is num ? (e.value as num).toDouble() : e.value as Object,
          }),
      ]);
    selected = j['selected'] as int?;
    dirty = true;
  }

  /// Remember how things are now, before a change (call once at the start of a drag).
  void checkpoint() {
    _undo.add(_snapshot());
    if (_undo.length > maxUndo) _undo.removeAt(0);
    _redo.clear();
    dirty = true;
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void undo() {
    if (_undo.isEmpty) return;
    final undoStack = [..._undo]..removeLast();
    final redoStack = [..._redo, _snapshot()];
    final snap = _undo.last;
    _restore(snap);
    _undo
      ..clear()
      ..addAll(undoStack);
    _redo
      ..clear()
      ..addAll(redoStack);
  }

  void redo() {
    if (_redo.isEmpty) return;
    final redoStack = [..._redo]..removeLast();
    final undoStack = [..._undo, _snapshot()];
    final snap = _redo.last;
    _restore(snap);
    _undo
      ..clear()
      ..addAll(undoStack);
    _redo
      ..clear()
      ..addAll(redoStack);
  }

  // --- Pieces ---

  /// [v] on the grid (unless [free]).
  static double snap(double v, {bool free = false}) => free ? v.roundToDouble() : (v / grid).roundToDouble() * grid;

  /// [v] for [key] of [kind] inside its limits and the world.
  double _limit(PieceKind kind, String key, double v) {
    final f = kind.field(key);
    var lo = f.min, hi = f.max;
    if (kind.xKeys.contains(key)) {
      lo = 0;
      hi = width;
    } else if (f.vertical) {
      hi = min(hi, ceiling);
    }
    return v.clamp(lo, max(lo, hi)).toDouble();
  }

  /// Add a [kind] at ([x], [height] above the floor), in its palette size
  /// ([values] can change some of it, e.g. a long ledge's width). A start
  /// that is already there moves instead (there is exactly one of each).
  /// Returns its index, and selects it.
  int add(PieceKind kind, double x, double height, {bool free = false, Map<String, Object> values = const {}}) {
    checkpoint();
    if (kind.unique) {
      final i = pieces.indexWhere((p) => p.kind == kind);
      if (i >= 0) {
        _place(pieces[i], x, height, free: free);
        return selected = i;
      }
    }
    final p = Piece(kind, {...kind.defaults, ...values});
    _place(p, x, height, free: free);
    pieces.add(p);
    return selected = pieces.length - 1;
  }

  /// Put [p] with its middle at [x] and its height at [height] (its two ends keep their distance).
  void _place(Piece p, double x, double height, {bool free = false}) {
    final k = p.kind;
    if (k.xKeys.length == 2) {
      final a = p.num_(k.xKeys[0]), b = p.num_(k.xKeys[1]);
      final half = (b - a) / 2;
      final mid = snap(x, free: free);
      p.values[k.xKeys[0]] = mid - half;
      p.values[k.xKeys[1]] = mid + half;
    } else {
      p.values['x'] = _limit(k, 'x', snap(x, free: free));
    }
    if (k.snapsOnTop) {
      p.values[k.heightKeys.single] = supportUnder(p.num_('x'), height, except: p); // (a station or wall sits on whatever is under it)
    } else if (k.heightKeys.length == 1) {
      p.values[k.heightKeys.single] = _limit(k, k.heightKeys.single, snap(height, free: free));
    } else if (k.heightKeys.length == 2) {
      final a = p.num_(k.heightKeys[0]), b = p.num_(k.heightKeys[1]);
      final lo = snap(height, free: free);
      final shift = lo - min(a, b);
      p.values[k.heightKeys[0]] = _limit(k, k.heightKeys[0], a + shift);
      p.values[k.heightKeys[1]] = _limit(k, k.heightKeys[1], b + shift);
    }
    _keepInWorld(p);
  }

  /// A piece with two ends across (sea, lava, a ferry) never goes past the world's sides.
  void _keepInWorld(Piece p) {
    final k = p.kind;
    if (k.xKeys.length != 2) return;
    final a = p.num_(k.xKeys[0]), b = p.num_(k.xKeys[1]);
    final lo = min(a, b), hi = max(a, b);
    var shift = 0.0;
    if (lo < 0) shift = -lo;
    if (hi > width) shift = width - hi;
    if (shift != 0) {
      p.values[k.xKeys[0]] = a + shift;
      p.values[k.xKeys[1]] = b + shift;
    }
  }

  /// Move piece [i] by ([dx] across, [dh] up), on the grid unless [free]. (Call [checkpoint] first, once per drag.)
  void moveBy(int i, double dx, double dh, {bool free = false}) {
    final p = pieces[i], k = p.kind;
    for (final key in k.xKeys) {
      p.values[key] = (p.num_(key) + dx);
    }
    if (k.xKeys.length == 1) p.values['x'] = _limit(k, 'x', snap(p.num_('x'), free: free));
    if (k.xKeys.length == 2) {
      final a = snap(p.num_(k.xKeys[0]), free: free), len = p.num_(k.xKeys[1]) - p.num_(k.xKeys[0]);
      p.values[k.xKeys[0]] = a;
      p.values[k.xKeys[1]] = a + snap(len, free: true);
    }
    for (final key in k.heightKeys) {
      p.values[key] = _limit(k, key, snap(p.num_(key) + dh, free: free));
    }
    if (k.snapsOnTop) p.values[k.heightKeys.single] = supportUnder(p.num_('x'), p.num_(k.heightKeys.single), except: p);
    _keepInWorld(p);
  }

  static const double snapSlack = 30; // let go of a station or wall up to this far below a ledge's top, and it still sits on it

  /// The top of what stands under [x] at height [h] (or a little below, see
  /// [snapSlack]): the highest ledge, floor block, branch, trunk top or wall top there, or the floor (0).
  /// Lifts and ferries don't count: a station or wall doesn't ride. [except] (the piece being placed) is left out.
  double supportUnder(double x, double h, {Piece? except}) {
    final others = [for (final p in pieces) if (!identical(p, except)) p];
    var best = 0.0;
    for (final l in Arena.fromPieces(id: id, name: name, width: width, height: height, pieces: others).layout.surfaces) { // (a wall's top too)
      if (l.isOver(x) && l.height <= h + snapSlack && l.height > best) best = l.height;
    }
    return best;
  }

  /// Move piece [i] so its middle is at ([x], [h] above the floor). (Call [checkpoint] first.)
  void moveTo(int i, double x, double h, {bool free = false}) => _place(pieces[i], x, h, free: free);

  /// Drag one end ([key]: one of its kind's stretch keys) of piece [i] to [value]. (Call [checkpoint] first.)
  void stretch(int i, String key, double value, {bool free = false}) {
    final p = pieces[i];
    if (!p.kind.stretchKeys.contains(key)) return;
    p.values[key] = _limit(p.kind, key, snap(value, free: free));
  }

  /// Type a value into piece [i]'s field [key] (a number is kept inside its limits).
  void setValue(int i, String key, Object value) {
    checkpoint();
    final p = pieces[i];
    final f = p.kind.field(key);
    p.values[key] = f.type == FieldType.number ? _limit(p.kind, key, (value as num).toDouble()) : value;
    _keepInWorld(p);
  }

  /// Remove piece [i] (not P1's or P2's start: there must be one of each; P3's and P4's are optional, Task 10.0).
  bool delete(int i) {
    if (pieces[i].kind == Pieces.p1 || pieces[i].kind == Pieces.p2) return false;
    checkpoint();
    pieces.removeAt(i);
    selected = null;
    return true;
  }

  /// The piece under ([x], [y]) in the world (the topmost: the last added), or null.
  int? pieceAt(double x, double y, {double slack = 8}) {
    for (var i = pieces.length - 1; i >= 0; i--) {
      if (pieces[i].bounds(floorY).inflate(slack).contains(Offset(x, y))) return i;
    }
    return null;
  }

  // --- Settings ---

  void setName(String v) {
    if (v == name) return;
    checkpoint();
    name = v;
  }

  void setTheme(String v) {
    if (v == themeId) return;
    checkpoint();
    themeId = v;
  }

  /// A new world size (at least 800 x 600); pieces past the new edges move in.
  void setSize(double w, double h) {
    checkpoint();
    width = max(800, w.roundToDouble());
    height = max(600, h.roundToDouble());
    for (final p in pieces) {
      _place(p, p.kind.xKeys.length == 2 ? p.x : p.num_('x'), p.kind.heightKeys.isEmpty ? 0 : p.num_(p.kind.heightKeys.first), free: true);
    }
  }

  void setWind(double v) {
    checkpoint();
    wind = v.clamp(0, 3).toDouble();
  }

  /// How often [kind] drops here (1 normal; 0 never).
  void setWeight(ItemKind kind, double v) {
    checkpoint();
    final w = v.clamp(0, 5).toDouble();
    if (w == 1) {
      itemWeights.remove(kind);
    } else {
      itemWeights[kind] = w;
    }
  }

  // --- Warnings (never blocking) ---

  /// What looks wrong with the arena, from the arena checks (without the
  /// slow simulated jumps) plus a few of the builder's own. Each one names
  /// the piece it is about when it can tell.
  List<BuilderWarning> warnings() {
    final a = toArena();
    final texts = <String>[];
    // The builder's own, in plain words.
    for (var i = 0; i < pieces.length; i++) {
      final p = pieces[i], b = p.bounds(floorY);
      if (b.left < -1 || b.right > width + 1 || b.top < floorY - ceiling - 1) texts.add('piece outside the world: ${p.kind.label} at x ${_n(p.x)}');
    }
    // Stations: on something, with room in front of them to stand and get in.
    for (final st in a.layout.stations) {
      final label = '${st.kind.name[0].toUpperCase()}${st.kind.name.substring(1)} station at x ${_n(st.x)}';
      if (st.height > 0 && !a.layout.ledges.any((l) => (l.height - st.height).abs() < 0.5 && l.isOver(st.x))) {
        texts.add('station floating: $label');
      }
      final spot = Rect.fromLTWH(st.x - Fighter.bodyWidth / 2, floorY - st.height - Fighter.bodyHeight, Fighter.bodyWidth, Fighter.bodyHeight);
      final solids = <Solid>[...a.layout.fixedSolids, ...a.layout.walls, ...a.layout.blocks];
      final blocked = solids.any((b) => spot.deflate(1).overlaps(b.rect(floorY))) ||
          (st.height == 0 && (a.layout.seaUnder(st.x) != null || a.layout.pits.any((p) => p.isOver(st.x))));
      if (blocked) texts.add("station's front is blocked: $label");
    }
    // Raised walls and spike walls: resting on a ledge, floor block or branch (never a lift).
    for (final w in a.layout.raisedWalls) {
      final restsOn = a.layout.surfaces.any((l) => (l.height - w.baseHeight).abs() < 0.5 && l.isOver(w.centreX)); // (another wall's top counts)
      if (!restsOn) texts.add('wall floating: ${a.layout.spikeWalls.contains(w) ? 'Spike wall' : 'Wall'} at x ${_n(w.centreX)}');
    }
    // Springs: on something (the floor, a floor block, a ledge, a branch or a wall's top).
    for (final s in a.layout.springs) {
      if (s.raised && !a.layout.surfaces.any((l) => (l.height - s.baseHeight).abs() < 0.5 && l.isOver(s.centreX))) {
        texts.add('spring floating: Spring at x ${_n(s.centreX)}');
      }
    }
    final starts = [(a.p1StartX, 'P1'), (a.p2StartX, 'P2')];
    for (final (x, who) in starts) {
      if (a.layout.seaUnder(x) != null || a.layout.pits.any((p) => p.isOver(x))) texts.add('$who start inside a pit or sea at x ${_n(x)}');
    }
    if ((a.p2StartX - a.p1StartX).abs() < ArenaChecks.minStartGap) {
      texts.add('starts closer than ${ArenaChecks.minStartGap.round()} px (P1 at x ${_n(a.p1StartX)}, P2 at x ${_n(a.p2StartX)})');
    }
    if (ArenaChecks.movesBetween(a, a.p1StartX, a.p2StartX) == null) texts.add("P1 can't reach P2 (start at x ${_n(a.p1StartX)})");
    // The arena checks (as the game's own arenas are tested).
    for (final t in [...ArenaChecks.layoutRules(a), ...ArenaChecks.fairness(a), ...ArenaChecks.problems(a, simulate: false)]) {
      if (!texts.contains(t)) texts.add(_plain(t));
    }
    return [for (final t in texts.toSet()) BuilderWarning(t, _pieceFor(t))];
  }

  static String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// Some checks in plainer words.
  static String _plain(String t) {
    final gap = RegExp(r'^a (\d+(?:\.\d+)?) px gap between').firstMatch(t);
    if (gap != null) return 'gap too small (under ${ArenaChecks.minGap.round()}): $t';
    if (t.contains('cuts through the fan') || t.contains('inside the fan')) return 'fan overlaps a piece: $t';
    if (t == 'one fighter cannot reach the other') return "P1 can't reach P2";
    return t;
  }

  /// The piece a warning is about: the first one whose place is a number the warning names.
  int? _pieceFor(String text) {
    final numbers = [for (final m in RegExp(r'-?\d+(?:\.\d+)?').allMatches(text)) double.parse(m.group(0)!)];
    for (final n in numbers) {
      for (var i = 0; i < pieces.length; i++) {
        final p = pieces[i];
        final places = [for (final k in ['x', 'from', 'to']) if (p.values[k] is num) p.num_(k)];
        if (places.any((v) => (v - n).abs() < 0.51)) return i;
      }
    }
    return null;
  }
}

/// Saved arenas: a list of arena JSON in the browser's storage (key [key]).
class ArenaLibrary {
  ArenaLibrary(this.store);

  static const String key = 'rf_arenas';
  final ScoreStore store;

  /// Every saved arena (broken entries are skipped).
  List<Arena> load() {
    try {
      final raw = jsonDecode(store.read(key) ?? '[]');
      if (raw is! List) return [];
      return [
        for (final j in raw)
          if (j is Map<String, Object?>) ...?_tryParse(j),
      ];
    } on FormatException {
      return [];
    }
  }

  static List<Arena>? _tryParse(Map<String, Object?> j) {
    try {
      return [Arena.fromJson(j)];
    } on FormatException {
      return null;
    }
  }

  /// Save [a] (replacing the saved one with the same id).
  void save(Arena a) => _write([...load().where((s) => s.id != a.id), a]);

  /// Forget the saved arena [id].
  void delete(String id) => _write(load().where((s) => s.id != id).toList());

  void _write(List<Arena> all) => store.write(key, jsonEncode([for (final a in all) a.toJson()]));
}

/// The text the builder's Export gives and Import reads: a ready-to-paste
/// block for arena_data.dart (a Dart const holding the arena's JSON).
class ArenaExport {
  /// The block for [a], e.g. `const myArenaJson = r'''{ ... }''';`.
  static String block(Arena a) {
    final camel = ArenaBuilder.slug(a.id).split('_').indexed.map((e) => e.$1 == 0 ? e.$2 : '${e.$2[0].toUpperCase()}${e.$2.substring(1)}').join();
    final dartName = RegExp(r'^[a-z]').hasMatch(camel) ? camel : 'arena$camel';
    return "// ${a.name}: paste this into arena_data.dart and add ${dartName}Json to arenaData.\n"
        "const ${dartName}Json = r'''\n${a.toJsonText()}\n''';\n";
  }

  /// The arena in [text]: an exported block, or plain JSON. Throws a
  /// [FormatException] with a short message if it can't be read.
  static Arena read(String text) {
    var t = text.trim();
    if (t.isEmpty) throw const FormatException('nothing to import');
    final start = t.indexOf("r'''");
    if (start >= 0) {
      final end = t.indexOf("'''", start + 4);
      if (end < 0) throw const FormatException("the block has no closing '''");
      t = t.substring(start + 4, end);
    }
    return Arena.parse(t);
  }
}
