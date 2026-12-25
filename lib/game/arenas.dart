import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'arena.dart';
import 'arena_data.dart';
import 'arena_pieces.dart';
import 'arena_themes.dart';
import 'pickup.dart';

/// Everything about one arena, as data: its name, its theme (the look), how
/// big the world is, where everything stands (its [layout]), where the
/// fighters start and how often each item drops there. The game's arenas
/// are written as JSON in arena_data.dart (see [toJson] and [fromJson]); the
/// game, the CPU and the tests work from these.
class Arena {
  const Arena({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.layout,
    required this.p1StartX,
    required this.p2StartX,
    this.p1StartHeight = 0,
    this.p2StartHeight = 0,
    this.p3Start,
    this.p4Start,
    this.itemWeights = const {},
    this.themeId = 'desk',
    String? backdropId,
  }) : _backdropId = backdropId; // ignore: prefer_initializing_formals (a named parameter can't be private)

  // --- The same for every arena ---
  static const double floorFromBottom = 120; // the floor line is this far above the bottom of the world
  static const double edgeMargin = 30; // half a body: a fighter's body touches the world's side walls

  /// A short name for code and saved settings, e.g. 'desk'.
  final String id;

  /// The name players see, e.g. 'The Desk'.
  final String name;

  /// Which look it has (see arena_themes.dart): its colours, song and weather.
  final String themeId;

  /// Task 12.0: which picture its folded sky shows (a second arena in a country has its own landmark). Its theme's
  /// own when not given.
  String get backdropId => _backdropId ?? themeId;
  final String? _backdropId;

  /// The world's size (its layout's width and ceiling match).
  final double width;
  final double height;

  /// The barriers, ledges, paper walls, springs, fans, pits, sea, lava and lifts.
  final ArenaLayout layout;

  /// Where player 1 and player 2 start each round, and how high (0: on the floor).
  final double p1StartX;
  final double p2StartX;
  final double p1StartHeight;
  final double p2StartHeight;

  /// Task 10.0: hand-placed starts for players 3 and 4, if any (null: picked automatically, see starts.dart).
  final StartSpot? p3Start, p4Start;

  /// How often each kind of item drops here: 1.0 normal (the default for a
  /// kind not listed), 2.0 twice as often, 0 never.
  final Map<ItemKind, double> itemWeights;

  ArenaTheme get theme => ArenaThemes.byId(themeId);

  /// Its theme's colours.
  Color get backgroundColour => theme.backgroundColour;
  Color get floorColour => theme.floorColour;

  /// The floor line, near the bottom of the world (y grows downwards).
  double get floorY => height - floorFromBottom;

  /// How often [kind] drops here (see [itemWeights]).
  double itemWeight(ItemKind kind) => itemWeights[kind] ?? 1;

  /// Its pieces (see arena_pieces.dart): everything in its layout, kind by kind, and the two starts.
  List<Piece> get pieces =>
      Pieces.fromLayout(layout, p1x: p1StartX, p1h: p1StartHeight, p2x: p2StartX, p2h: p2StartHeight, p3: p3Start, p4: p4Start);

  // --- The game's built-in arenas (from arena_data.dart) ---
  static Arena get desk => Arenas.byId('desk');
  static Arena get dungeon => Arenas.byId('dungeon');
  static Arena get temple => Arenas.byId('temple');
  static Arena get ship => Arenas.byId('ship');
  static Arena get volcano => Arenas.byId('volcano');
  static Arena get volcano2 => Arenas.byId('volcano2');

  /// The arena as JSON data: its settings, the two starts and every piece with its numbers.
  Map<String, Object> toJson() {
    final starts = pieces.where((p) => p.kind.unique);
    return {
      'id': id,
      'name': name,
      'theme': themeId,
      if (_backdropId != null && _backdropId != themeId) 'backdrop': _backdropId, // (Task 12.0; older arenas have none)
      'width': width,
      'height': height,
      'wind': layout.windScale,
      for (final s in starts) s.kind.id: {'x': s.values['x']!, 'height': s.values['height']!},
      'itemWeights': {for (final e in itemWeights.entries) e.key.name: e.value},
      'pieces': [for (final p in pieces) if (!p.kind.unique) p.toJson()],
    };
  }

  /// An arena from its JSON data (see [toJson]). Throws a [FormatException] saying what is wrong if it is broken.
  factory Arena.fromJson(Map<String, Object?> j) {
    T field<T>(String key) {
      final v = j[key];
      if (v is! T) throw FormatException('"$key" is missing or not a ${T == num ? 'number' : T == String ? 'text' : 'list'}');
      return v;
    }

    final width = field<num>('width').toDouble(), height = field<num>('height').toDouble();
    if (width < 400 || height < 300) throw const FormatException('the world is too small (at least 400 x 300)');
    final pieces = <Piece>[];
    for (final key in ['p1', 'p2']) {
      final s = j[key];
      if (s is! Map || s['x'] is! num) throw FormatException('"$key" (the start) is missing its x');
      pieces.add(Piece(Pieces.byId(key)!, {'x': (s['x'] as num).toDouble(), 'height': ((s['height'] ?? 0) as num).toDouble()}));
    }
    for (final key in ['p3', 'p4']) {
      final s = j[key]; // (optional, Task 10.0: older arenas have none)
      if (s == null) continue;
      if (s is! Map || s['x'] is! num) throw FormatException('"$key" (the start) is missing its x');
      pieces.add(Piece(Pieces.byId(key)!, {'x': (s['x'] as num).toDouble(), 'height': ((s['height'] ?? 0) as num).toDouble()}));
    }
    for (final raw in field<List>('pieces')) {
      if (raw is! Map || raw['kind'] is! String) throw const FormatException('a piece has no "kind"');
      final kind = Pieces.byId(raw['kind'] as String);
      if (kind == null || kind.unique) throw FormatException('unknown piece kind "${raw['kind']}"');
      final values = <String, Object>{};
      for (final f in kind.fields) {
        final v = raw[f.key] ?? kind.defaults[f.key];
        switch (f.type) {
          case FieldType.number:
            if (v is! num) throw FormatException('a ${kind.id} has no number "${f.key}"');
            values[f.key] = v.toDouble();
          case FieldType.choice:
            if (v is! String || !f.choices.contains(v)) throw FormatException('a ${kind.id} has a bad "${f.key}": $v');
            values[f.key] = v;
          case FieldType.toggle:
            if (v is! bool) throw FormatException('a ${kind.id} has a bad "${f.key}": $v');
            values[f.key] = v;
        }
      }
      pieces.add(Piece(kind, values));
    }
    final weights = <ItemKind, double>{};
    final rawWeights = j['itemWeights'] ?? const {};
    if (rawWeights is! Map) throw const FormatException('"itemWeights" is not a list of item: number');
    for (final e in rawWeights.entries) {
      final kind = ItemKind.values.where((k) => k.name == e.key);
      if (kind.isEmpty || e.value is! num) throw FormatException('bad item weight "${e.key}"');
      weights[kind.single] = (e.value as num).toDouble();
    }
    return Arena.fromPieces(
      id: field<String>('id'),
      name: field<String>('name'),
      themeId: (j['theme'] ?? 'desk') as String,
      backdropId: j['backdrop'] as String?,
      width: width,
      height: height,
      wind: ((j['wind'] ?? 1) as num).toDouble(),
      itemWeights: weights,
      pieces: pieces,
    );
  }

  /// An arena built from [pieces] (exactly one P1 and one P2 start among them).
  factory Arena.fromPieces({
    required String id,
    required String name,
    String themeId = 'desk',
    String? backdropId,
    required double width,
    required double height,
    double wind = 1,
    Map<ItemKind, double> itemWeights = const {},
    required List<Piece> pieces,
  }) {
    final p = Pieces.parts(pieces);
    final floorY = height - floorFromBottom;
    return Arena(
      id: id,
      name: name,
      themeId: themeId,
      backdropId: backdropId,
      width: width,
      height: height,
      p1StartX: p.p1x ?? width * 0.35,
      p1StartHeight: p.p1h ?? 0,
      p2StartX: p.p2x ?? width * 0.65,
      p2StartHeight: p.p2h ?? 0,
      p3Start: p.p3x == null ? null : StartSpot(p.p3x!, p.p3h ?? 0),
      p4Start: p.p4x == null ? null : StartSpot(p.p4x!, p.p4h ?? 0),
      itemWeights: itemWeights,
      layout: ArenaLayout(
        width: width,
        edgeMargin: edgeMargin,
        ceiling: floorY,
        windScale: wind,
        barriers: p.barriers,
        walls: p.walls,
        springs: p.springs,
        fans: p.fans,
        pits: p.pits,
        sea: p.sea,
        platforms: p.platforms,
        trees: p.trees,
        spikeWalls: p.spikeWalls,
        stations: p.stations,
        ledges: p.ledges,
      ),
    );
  }

  /// An arena from JSON text (see [toJson]). Throws a [FormatException] if it is broken.
  static Arena parse(String text) {
    final Object? data;
    try {
      data = jsonDecode(text);
    } on FormatException catch (e) {
      throw FormatException('not valid JSON: ${e.message}');
    }
    if (data is! Map<String, Object?>) throw const FormatException('not an arena (expected { ... })');
    return Arena.fromJson(data);
  }

  /// The arena as JSON text, one piece per line (easy to read and to compare).
  String toJsonText() {
    String enc(Object? v) => jsonEncode(_whole(v));
    final j = toJson();
    final top = [for (final e in j.entries) if (e.key != 'pieces') '  ${jsonEncode(e.key)}: ${enc(e.value)}'];
    final pieces = [for (final p in j['pieces'] as List) '    ${enc(p)}'];
    return '{\n${top.join(',\n')},\n  "pieces": [\n${pieces.join(',\n')}\n  ]\n}';
  }

  /// Whole numbers written without ".0".
  static Object? _whole(Object? v) => switch (v) {
        double d when d == d.roundToDouble() && d.abs() < 1e15 => d.toInt(),
        Map m => {for (final e in m.entries) e.key: _whole(e.value)},
        List l => [for (final x in l) _whole(x)],
        _ => v,
      };
}

/// The game's arenas, in the order the arena loop goes through them (see arena_data.dart).
class Arenas {
  static final List<Arena> all = [for (final text in arenaData) Arena.parse(text)];

  /// Arenas made in the arena builder and added as they are, without being
  /// made to pass the arena checks' layout rules (see arena_checks.dart): they
  /// only have to play well in the simulations (see test/arena_sim_test.dart).
  static const Set<String> builderMade = {'test001', 'treehouse', 'mall'};

  /// The arenas that pass every layout check and the play test's limits (all but [builderMade]).
  static List<Arena> get checked => [for (final a in all) if (!builderMade.contains(a.id)) a];

  /// The 12 original arenas, retired from play: the game only ever picks [playable] ones (the country arenas). They
  /// stay in [all] for the tests, the arena builder and the Test Lab's "Arena" line (marked "(retired)").
  static const Set<String> retired = {'desk', 'dungeon', 'temple', 'ship', 'volcano', 'volcano2', 'test001', 'treehouse', 'mall', 'harbour', 'jadesteps', 'keep'};

  /// The arenas the game plays: all but the [retired] ones, in their fixed order (the Test Lab, the arena builder and
  /// the tests; the game itself plays them [shuffled]).
  static List<Arena> get playable => [for (final a in all) if (!retired.contains(a.id)) a];

  /// [playable] in a random order from [random] (the game makes one each time the page opens), with no two arenas of
  /// the same country ([Arena.themeId]: the same song) next to each other, the last and the first included (the loop
  /// goes round). It shuffles again until that holds, up to 1000 tries.
  static List<Arena> shuffled(Random random) {
    final order = playable;
    bool clashes() {
      for (var i = 0; i < order.length; i++) {
        if (order.length > 1 && order[i].themeId == order[(i + 1) % order.length].themeId) return true;
      }
      return false;
    }

    for (var tries = 0; tries < 1000; tries++) {
      order.shuffle(random);
      if (!clashes()) break;
    }
    return order;
  }

  /// [a]'s name, with "(retired)" after it for a [retired] one (the Test Lab and the arena builder list them all).
  static String listName(Arena a) => retired.contains(a.id) ? '${a.name} (retired)' : a.name;

  /// The arena called [id] (the first playable one if there is none).
  static Arena byId(String id) => all.firstWhere((a) => a.id == id, orElse: () => playable.first);
}
