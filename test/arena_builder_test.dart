import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_builder.dart';
import 'package:reflex_fighters/game/arena_pieces.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/leaderboard.dart';
import 'package:reflex_fighters/game/pickup.dart';

// Task 6.0: the arena builder's model (no screen): pieces, the grid, undo, saving, export and import, warnings.

const dt = 1 / 60;

/// The pieces of [b] of [kind].
List<Piece> of(ArenaBuilder b, PieceKind kind) => [for (final p in b.pieces) if (p.kind == kind) p];

void main() {
  test('a new arena is the floor and the two starts', () {
    final b = ArenaBuilder();
    expect([for (final p in b.pieces) p.kind.id], ['p1', 'p2']);
    expect((b.width, b.height, b.themeId, b.dirty), (2400, 1350, 'desk', false));
    final a = b.toArena();
    expect((a.p1StartX, a.p2StartX), (850, 1550));
    expect(a.layout.ledges, isEmpty);
  });

  test('adding a piece puts it in its palette size, snapped to the 10 px grid (unless free), and selects it', () {
    final b = ArenaBuilder();
    final i = b.add(Pieces.ledge, 604, 147, values: {'width': Pieces.ledgeLong});
    expect(b.selected, i);
    expect(b.pieces[i].values, {'x': 600.0, 'height': 150.0, 'width': 320.0});
    final j = b.add(Pieces.ledge, 604, 147, free: true);
    expect((b.pieces[j].num_('x'), b.pieces[j].num_('height'), b.pieces[j].num_('width')), (604, 147, Pieces.ledgeMedium));
    final s = b.add(Pieces.spring, 333, 400); // (nothing under it: a spring sits on the floor)
    expect((b.pieces[s].num_('x'), b.pieces[s].num_('width'), b.pieces[s].num_('base')), (330, 60, 0));
    expect(b.toArena().layout.ledges.length, 2);
    expect(b.dirty, isTrue);
  });

  test('moving: by the mouse or the arrow keys, on the grid (1 px with Shift); pieces stay inside the world', () {
    final b = ArenaBuilder();
    final i = b.add(Pieces.ledge, 600, 150);
    b.checkpoint();
    b.moveBy(i, 10, 0);
    b.moveBy(i, 0, -10);
    expect((b.pieces[i].num_('x'), b.pieces[i].num_('height')), (610, 140));
    b.moveBy(i, 1, 1, free: true);
    expect((b.pieces[i].num_('x'), b.pieces[i].num_('height')), (611, 141));
    b.moveTo(i, 1234, 288);
    expect((b.pieces[i].num_('x'), b.pieces[i].num_('height')), (1230, 290));
    b.moveTo(i, -500, 99999);
    expect((b.pieces[i].num_('x'), b.pieces[i].num_('height')), (0, b.ceiling)); // kept inside the world
    final sea = b.add(Pieces.sea, 2300, 0); // 400 wide: from 2100 to 2500 would poke out
    expect((b.pieces[sea].num_('from'), b.pieces[sea].num_('to')), (2000, 2400));
  });

  test('stretching: a sea and a lava stretch by either end, a lift and a ferry by either end of their path', () {
    final b = ArenaBuilder();
    final sea = b.add(Pieces.sea, 400, 0), lava = b.add(Pieces.lava, 1800, 0);
    b.checkpoint();
    b.stretch(sea, 'to', 763);
    b.stretch(sea, 'from', 121);
    b.stretch(lava, 'from', 1502);
    expect((b.pieces[sea].num_('from'), b.pieces[sea].num_('to')), (120, 760));
    expect(b.pieces[lava].num_('from'), 1500);
    final v = b.add(Pieces.liftV, 1000, 90), h = b.add(Pieces.liftH, 1300, 60);
    b.checkpoint();
    b.stretch(v, 'to', 612);
    b.stretch(h, 'to', 1777);
    expect((b.pieces[v].num_('from'), b.pieces[v].num_('to')), (90, 610));
    expect((b.pieces[h].num_('from'), b.pieces[h].num_('to')), (1100, 1780)); // (dropped with its middle at 1300, then stretched)
    b.stretch(v, 'width', 999); // (not a stretch key: nothing happens)
    expect(b.pieces[v].num_('width'), 200);
    final a = b.toArena();
    expect((a.layout.sea.where((s) => s.lava).length, a.layout.sea.where((s) => !s.lava).length), (1, 1));
    expect([for (final p in a.layout.platforms) p.isLift], [true, false]);
  });

  test('typed values keep to their limits', () {
    final b = ArenaBuilder();
    final i = b.add(Pieces.ledge, 600, 150);
    b.setValue(i, 'width', 5);
    expect(b.pieces[i].num_('width'), Pieces.ledge.field('width').min);
    b.setValue(i, 'width', 410);
    expect(b.pieces[i].num_('width'), 410);
    final l = b.add(Pieces.liftV, 900, 100);
    b.setValue(l, 'speed', 999);
    expect(b.pieces[l].num_('speed'), 200);
    final f = b.add(Pieces.fan, 300, 0);
    b.setValue(f, 'direction', 'up');
    expect(b.toArena().layout.fans.single.isUp, isTrue);
  });

  test('exactly one P1 and one P2 start: adding another moves it, and a start can\'t be deleted', () {
    final b = ArenaBuilder();
    final i = b.add(Pieces.p1, 400, 0);
    expect(of(b, Pieces.p1).length, 1);
    expect(b.pieces[i].num_('x'), 400);
    expect(b.delete(i), isFalse);
    expect(of(b, Pieces.p1).length, 1);
    final ledge = b.add(Pieces.ledge, 900, 150);
    expect(b.delete(ledge), isTrue);
    expect(b.toArena().layout.ledges, isEmpty);
  });

  test('Task 10.0: an optional P3 or P4 start can be placed (one of each, moved like P1) and deleted again', () {
    final b = ArenaBuilder();
    final i = b.add(Pieces.p3, 1200, 0);
    b.add(Pieces.p3, 1300, 0); // (a second one moves it)
    expect(of(b, Pieces.p3).length, 1);
    expect(b.toArena().p3Start?.x, 1300);
    expect(b.delete(i), isTrue);
    expect(b.toArena().p3Start, isNull);
  });

  test('undo and redo, step by step (a whole drag is one step)', () {
    final b = ArenaBuilder();
    final i = b.add(Pieces.ledge, 600, 150);
    b.checkpoint();
    for (var k = 0; k < 5; k++) {
      b.moveBy(i, 10, 0); // a drag: five little moves, one undo step
    }
    b.add(Pieces.pit, 1200, 0);
    expect(b.pieces.length, 4);
    b.undo();
    expect(b.pieces.length, 3);
    expect(b.pieces[2].num_('x'), 650);
    b.undo();
    expect(b.pieces[2].num_('x'), 600);
    b.undo();
    expect(b.pieces.length, 2);
    expect(b.canUndo, isFalse);
    b.redo();
    b.redo();
    expect(b.pieces[2].num_('x'), 650);
    b.redo();
    expect(b.pieces.length, 4);
    expect(b.canRedo, isFalse);
    b.undo();
    b.add(Pieces.spring, 100, 0); // a new change forgets what could be redone
    expect(b.canRedo, isFalse);
  });

  test('opening an arena: the built-in ones open as a copy under a new name', () {
    final b = ArenaBuilder()..open(Arena.ship, asCopy: true);
    expect((b.name, b.id, b.themeId, b.wind), ('Paper Ship copy', 'paper_ship_copy', 'ship', 1.4));
    expect(b.toArena().layout.platforms.length, Arena.ship.layout.platforms.length);
    expect(b.toArena().itemWeights, Arena.ship.itemWeights);
  });

  test('export gives a ready-to-paste block for arena_data.dart; importing it gives the same arena; broken text says why', () {
    final b = ArenaBuilder()..open(Arena.volcano2, asCopy: true);
    b.add(Pieces.sea, 1500, 0);
    final arena = b.toArena();
    final block = ArenaExport.block(arena);
    expect(block, contains("const paperVolcanoIiCopyJson = r'''"));
    expect(block.trim(), endsWith("''';"));
    final back = ArenaExport.read(block);
    expect(back.toJsonText(), arena.toJsonText());
    expect(ArenaExport.read(arena.toJsonText()).toJsonText(), arena.toJsonText()); // plain JSON works too
    for (final broken in ['', 'hello', "const x = r'''{\"id\": 1", "const x = r'''{\"id\": \"x\"}''';"]) {
      expect(() => ArenaExport.read(broken), throwsA(isA<FormatException>()), reason: broken);
    }
  });

  test('saved arenas live in the browser storage under rf_arenas, as a list of JSON', () {
    final store = MemoryScoreStore();
    final lib = ArenaLibrary(store);
    expect(lib.load(), isEmpty);
    final a = (ArenaBuilder()..open(Arena.desk, asCopy: true)).toArena();
    final c = (ArenaBuilder()..open(Arena.dungeon, asCopy: true)).toArena();
    lib
      ..save(a)
      ..save(c)
      ..save(a); // saving again replaces it
    expect(store.read(ArenaLibrary.key), startsWith('[{'));
    expect([for (final s in ArenaLibrary(store).load()) s.id], ['paper_dungeon_copy', 'the_desk_copy']);
    expect(ArenaLibrary(store).load().last.toJsonText(), a.toJsonText());
    lib.delete(c.id);
    expect([for (final s in lib.load()) s.id], ['the_desk_copy']);
    store.write(ArenaLibrary.key, 'broken');
    expect(lib.load(), isEmpty); // (never a crash)
  });

  group('warnings', () {
    test('the game\'s own arenas have none (but The Desk\'s little step ledge, made before the 180 px rule; and not the ones added straight from the builder)', () {
      for (final a in Arenas.checked) {
        final b = ArenaBuilder()..open(a);
        expect([for (final w in b.warnings()) w.text], a.id == 'desk' ? ['the ledge at x 1200.0 h 120.0 is only 120.0 wide'] : isEmpty,
            reason: a.id);
      }
    });

    test('starts too close, P1 unable to reach P2, a tiny gap; a warning names the piece it is about', () {
      final b = ArenaBuilder();
      b.add(Pieces.p2, 1200, 0); // 350 from P1
      expect(b.warnings().any((w) => w.text.startsWith('starts closer than 600 px')), isTrue);
      b.add(Pieces.p2, 1600, 0);
      final brick = b.add(Pieces.wall, 1200, 0, values: const {'material': 'brick'}); // a brick wall: it gets broken on the way
      expect(b.warnings().any((w) => w.text.startsWith("P1 can't reach P2")), isFalse);
      b.delete(brick);
      final wall = b.add(Pieces.wall, 1200, 0, values: const {'material': 'cement'}); // cement: too tall to jump, never breaks, nothing to climb over it
      expect(b.warnings().any((w) => w.text.startsWith("P1 can't reach P2")), isTrue);
      b.delete(wall);
      final screen = b.add(Pieces.barrier, 1200, 0);
      b.setValue(screen, 'height', 600); // far too tall to jump
      expect(b.warnings().firstWhere((w) => w.text.contains('too tall to jump')).piece, screen);
      b.delete(screen);
      final l1 = b.add(Pieces.ledge, 500, 150), l2 = b.add(Pieces.ledge, 800, 150); // 500 +- 120 and 800 +- 120: a 60 px gap
      final gap = b.warnings().firstWhere((w) => w.text.startsWith('gap too small (under 140)'));
      expect([l1, l2], contains(gap.piece));
    });

    test('a start inside a pit or the sea, and a piece outside the world', () {
      final b = ArenaBuilder();
      b.add(Pieces.pit, 850, 0);
      expect(b.warnings().any((w) => w.text.startsWith('P1 start inside a pit or sea')), isTrue);
      final l = b.add(Pieces.ledge, 2390, 150); // half of it past the right side
      expect(b.warnings().firstWhere((w) => w.text.startsWith('piece outside the world')).piece, l);
    });
  });

  test('a lift and a ferry built in the builder both carry a rider, like the game\'s', () {
    final b = ArenaBuilder();
    final v = b.add(Pieces.liftV, 1000, 90);
    b.stretch(v, 'to', 400);
    final h = b.add(Pieces.liftH, 600, 100);
    b.setValue(h, 'from', 400);
    b.setValue(h, 'to', 800);
    final layout = b.toArena().layout;
    final floor = b.floorY;
    final hz = Hazards(layout);
    Fighter rider(double x, double height) => Fighter(
        color: const Color(0xFF000000), input: PlayerInput(), facingRight: true, startPosition: Vector2(x, floor), arena: layout)
      ..hazards = hz
      ..position.y = floor - height;
    final onLift = rider(1000, 90), onFerry = rider(400, 100), other = rider(2300, 0);
    for (var t = 0.0; t < 3; t += dt) {
      hz.update(dt);
      onLift.step(dt, other);
      onFerry.step(dt, other);
    }
    expect(onLift.heightAboveFloor, greaterThan(250)); // carried up
    expect(onFerry.position.x, greaterThan(650)); // carried across
    expect(onLift.state, isNot(FighterState.defeated));
  });

  test('item weights: 1 is the default (not stored); 0 never drops', () {
    final b = ArenaBuilder();
    b.setWeight(ItemKind.saw, 0);
    b.setWeight(ItemKind.stick, 1);
    expect(b.toArena().itemWeights, {ItemKind.saw: 0.0});
    expect(b.toArena().itemWeight(ItemKind.stick), 1);
  });

  test('Task 6.1: each new palette entry adds its piece with its material; the material drop-down changes it; undo puts it back', () {
    final b = ArenaBuilder();
    for (final k in [Pieces.wall, Pieces.floor]) {
      for (final (label, values) in k.presets) {
        final i = b.add(k, 600, k == Pieces.floor ? 150 : 0, values: values);
        expect(b.pieces[i].values['material'], values['material'], reason: label);
      }
    }
    final w = b.add(Pieces.wall, 1000, 0, values: const {'material': 'paper'});
    b.setValue(w, 'material', 'cement');
    expect(b.toArena().layout.walls.last.material, WallMaterial.cement);
    b.undo();
    expect(b.pieces[w].values['material'], 'paper');
    final t = b.add(Pieces.tree, 1400, 0);
    b.setValue(t, 'flip', true);
    expect(b.toArena().layout.trees.single.flipped, isTrue);
    b.add(Pieces.spikes, 2200, 0);
    final a = b.toArena();
    expect((a.layout.walls.length, a.layout.blocks.length, a.layout.trees.length, a.layout.spikeWalls.length), (4, 3, 1, 1));
    expect(Arena.parse(a.toJsonText()).toJsonText(), a.toJsonText());
  });
}
