import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'arena_builder.dart';
import 'arena_pieces.dart';
import 'arena_playtest.dart';
import 'arena_themes.dart';
import 'arenas.dart';
import 'fighter_game.dart';
import 'pickup.dart';
import 'test_lab.dart';

/// The arena builder's screen (Test Lab, QA and dev only): a Flutter overlay
/// over the game. The middle is the game's own world, showing the arena being
/// built exactly as it will look (the game draws it; this screen moves its
/// camera and draws the grid, the selection and the handles on top). Left:
/// the pieces to drag in. Right: the arena's settings, the selected piece's
/// numbers and the warnings. Top: the buttons. The rules are in arena_builder.dart.
class ArenaBuilderScreen extends StatefulWidget {
  const ArenaBuilderScreen({super.key, required this.game});
  final FighterGame game;

  @override
  State<ArenaBuilderScreen> createState() => _ArenaBuilderScreenState();
}

/// A thing in the palette: a kind, and for ledges the size it comes in.
class _PaletteItem {
  const _PaletteItem(this.kind, this.label, [this.values = const {}]);
  final PieceKind kind;
  final String label;
  final Map<String, Object> values;
}

enum _Drag { none, move, stretch, pan }

class _ArenaBuilderScreenState extends State<ArenaBuilderScreen> {
  // --- Tuning numbers ---
  static const double paletteWidth = 180, panelWidth = 300, barHeight = 46;
  static const double handleRadius = 9; // a stretch handle, in screen pixels
  static const Color panel = Color(0xF0101826), ink = Color(0xFFE8EEF5), faint = Color(0xFF8A98AA), accent = Color(0xFFFFD54F);
  static const Color warn = Color(0xFFFFA94D);

  FighterGame get game => widget.game;
  ArenaBuilder get model => game.builder;

  final _focus = FocusNode(debugLabel: 'builder');
  List<BuilderWarning> _warnings = const [];
  Timer? _warnTimer;

  // Dragging on the canvas.
  _Drag _drag = _Drag.none;
  Offset _dragStart = Offset.zero; // screen
  Map<String, Object> _startValues = const {};
  String? _stretchKey;
  Offset _focusAtStart = Offset.zero;

  // A box over everything (Open, Export, Import, Save as, "Leave without saving?"), or null.
  Widget Function()? _modal;
  String _status = '';

  // Quick check.
  PlaytestRun? _check;
  Timer? _checkTimer;
  String _checkText = '';

  static final _palette = [
    for (final k in Pieces.all)
      if (k.presets.isEmpty) _PaletteItem(k, k.label) else for (final (label, values) in k.presets) _PaletteItem(k, label, values),
  ];

  @override
  void initState() {
    super.initState();
    _refreshWarnings();
  }

  @override
  void dispose() {
    _warnTimer?.cancel();
    _checkTimer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  // --- Changes ---

  /// Something changed: show it in the game's world, and recheck soon.
  void _changed({bool recheck = true}) {
    game.showBuilderArena();
    if (recheck) _refreshWarnings();
    setState(() {});
  }

  void _refreshWarnings() {
    _warnTimer?.cancel();
    _warnTimer = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() => _warnings = model.warnings());
    });
  }

  // --- The view: screen <-> world (the game's camera follows these, see FighterGame.builderFocus) ---

  Rect _canvasRect(Size size) => Rect.fromLTWH(paletteWidth, barHeight, size.width - paletteWidth - panelWidth, size.height - barHeight);

  Offset _toWorld(Offset screen) => game.builderFocus + (screen - game.builderView.center) / game.builderScale;
  Offset _toScreen(Offset world) => game.builderView.center + (world - game.builderFocus) * game.builderScale;

  /// Fit the whole world into the canvas.
  void _fit() {
    final r = game.builderView;
    game.builderScale = min(r.width / model.width, r.height / model.height) * 0.94;
    game.builderFocus = Offset(model.width / 2, model.height / 2);
  }

  /// A world point's height above the floor.
  double _heightAt(Offset world) => model.floorY - world.dy;

  // --- Mouse on the canvas ---

  bool get _shift => HardwareKeyboard.instance.isShiftPressed;

  void _down(PointerDownEvent e) {
    _focus.requestFocus();
    final w = _toWorld(e.localPosition + game.builderView.topLeft);
    _dragStart = e.localPosition;
    // A stretch handle of the selected piece first.
    final sel = model.selected;
    if (sel != null) {
      for (final (key, at) in _handles(sel)) {
        if ((_toScreen(at) - (e.localPosition + game.builderView.topLeft)).distance <= handleRadius + 3) {
          model.checkpoint();
          _drag = _Drag.stretch;
          _stretchKey = key;
          return;
        }
      }
    }
    final i = model.pieceAt(w.dx, w.dy, slack: 6 / game.builderScale);
    if (i != null) {
      setState(() => model.selected = i);
      model.checkpoint();
      _drag = _Drag.move;
      _startValues = Map.of(model.pieces[i].values);
      return;
    }
    setState(() => model.selected = null);
    _drag = _Drag.pan;
    _focusAtStart = game.builderFocus;
  }

  void _move(PointerMoveEvent e) {
    final screen = e.localPosition + game.builderView.topLeft;
    switch (_drag) {
      case _Drag.none:
        return;
      case _Drag.pan:
        game.builderFocus = _focusAtStart - (e.localPosition - _dragStart) / game.builderScale;
        setState(() {});
      case _Drag.move:
        final i = model.selected!;
        final d = (e.localPosition - _dragStart) / game.builderScale;
        model.pieces[i].values
          ..clear()
          ..addAll(_startValues);
        model.moveBy(i, d.dx, -d.dy, free: _shift);
        _changed(recheck: false);
      case _Drag.stretch:
        final i = model.selected!, key = _stretchKey!;
        final w = _toWorld(screen);
        model.stretch(i, key, model.pieces[i].kind.isVertical(key) ? _heightAt(w) : w.dx, free: _shift);
        _changed(recheck: false);
    }
  }

  void _up(PointerUpEvent e) {
    if (_drag == _Drag.move || _drag == _Drag.stretch) _refreshWarnings();
    _drag = _Drag.none;
  }

  void _wheel(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final screen = e.localPosition + game.builderView.topLeft;
    final before = _toWorld(screen);
    game.builderScale = (game.builderScale * pow(0.999, e.scrollDelta.dy)).clamp(0.08, 3.0);
    final after = _toWorld(screen);
    game.builderFocus += before - after; // zoom around the mouse
    setState(() {});
  }

  /// Where the selected piece's stretch handles are, in the world: (its key, the point).
  List<(String, Offset)> _handles(int i) {
    final p = model.pieces[i];
    final floor = model.floorY;
    switch (p.kind.id) {
      case 'sea':
      case 'lava':
        return [
          for (final k in ['from', 'to']) (k, Offset(p.num_(k), floor + 10)),
        ];
      case 'liftV':
        return [
          for (final k in ['from', 'to']) (k, Offset(p.num_('x'), floor - p.num_(k))),
        ];
      case 'liftH':
        return [
          for (final k in ['from', 'to']) (k, Offset(p.num_(k), floor - p.num_('height'))),
        ];
    }
    return const [];
  }

  // --- Keys ---

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    if (FocusManager.instance.primaryFocus != _focus) return KeyEventResult.ignored; // (typing in a box)
    final k = e.logicalKey;
    final cmd = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;
    if (k == LogicalKeyboardKey.escape) {
      if (_modal != null) {
        setState(() => _modal = null);
      } else if (model.selected != null) {
        setState(() => model.selected = null);
      } else {
        _leave();
      }
      return KeyEventResult.handled;
    }
    if (_modal != null) return KeyEventResult.ignored;
    if (cmd && k == LogicalKeyboardKey.keyZ) {
      _shift ? model.redo() : model.undo();
      _changed();
      return KeyEventResult.handled;
    }
    final sel = model.selected;
    if (sel == null) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.delete || k == LogicalKeyboardKey.backspace) {
      if (!model.delete(sel)) _status = 'There must be one P1 start and one P2 start.';
      _changed();
      return KeyEventResult.handled;
    }
    final step = _shift ? 1.0 : ArenaBuilder.grid;
    final nudge = {
      LogicalKeyboardKey.arrowLeft: Offset(-step, 0),
      LogicalKeyboardKey.arrowRight: Offset(step, 0),
      LogicalKeyboardKey.arrowUp: Offset(0, step),
      LogicalKeyboardKey.arrowDown: Offset(0, -step),
    }[k];
    if (nudge != null) {
      model.checkpoint();
      model.moveBy(sel, nudge.dx, nudge.dy, free: _shift);
      _changed();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // --- The bar's buttons ---

  void _leave() {
    if (!model.dirty) return game.closeBuilder();
    _ask('Leave without saving?', 'Your changes to "${model.name}" are not saved.', 'Leave', game.closeBuilder);
  }

  void _ask(String title, String text, String yes, VoidCallback onYes) => setState(
    () => _modal = () => _box(title, [
      Text(text, style: const TextStyle(color: ink)),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          _button('Cancel', () => setState(() => _modal = null)),
          const SizedBox(width: 8),
          _button(yes, () {
            setState(() => _modal = null);
            onYes();
          }, strong: true),
        ],
      ),
    ]),
  );

  void _new() {
    void go() {
      model.newArena();
      _fit();
      _changed();
    }

    model.dirty ? _ask('Start a new arena?', 'Your changes to "${model.name}" are not saved.', 'New', go) : go();
  }

  /// An id for the arena being saved: from its name, never one of the game's own (they open as copies).
  String _freeId(String wanted) {
    final builtIn = {for (final a in Arenas.all) a.id};
    var id = ArenaBuilder.slug(wanted), n = 2;
    while (builtIn.contains(id)) {
      id = '${ArenaBuilder.slug(wanted)}_${n++}';
    }
    return id;
  }

  void _save() {
    if (model.id == 'new' || Arenas.all.any((a) => a.id == model.id)) model.id = _freeId(model.name);
    game.arenaLibrary.save(model.toArena());
    model.dirty = false;
    setState(() => _status = 'Saved "${model.name}".');
  }

  void _saveAs({bool duplicate = false}) {
    final names = TextEditingController(text: duplicate ? '${model.name} copy' : model.name);
    setState(
      () => _modal = () => _box(duplicate ? 'Duplicate' : 'Save as', [
        TextField(
          controller: names,
          autofocus: true,
          style: const TextStyle(color: ink),
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: _button('Save', () {
            final name = names.text.trim().isEmpty ? 'Arena' : names.text.trim();
            model.name = name;
            model.id = _freeId(name);
            _modal = null;
            _save();
          }, strong: true),
        ),
      ]),
    );
  }

  void _delete() {
    final saved = game.arenaLibrary.load().any((a) => a.id == model.id);
    if (!saved) return setState(() => _status = '"${model.name}" isn\'t saved, so there is nothing to delete.');
    _ask('Delete "${model.name}"?', 'It is removed from your saved arenas. This can\'t be undone.', 'Delete', () {
      game.arenaLibrary.delete(model.id);
      model.newArena();
      _fit();
      _changed();
      _status = 'Deleted.';
    });
  }

  void _open() {
    final saved = game.arenaLibrary.load();
    Widget row(String title, String sub, VoidCallback onTap) => ListTile(
      dense: true,
      title: Text(title, style: const TextStyle(color: ink)),
      subtitle: Text(sub, style: const TextStyle(color: faint)),
      onTap: onTap,
    );
    void openIt(void Function() load) {
      void go() {
        load();
        _fit();
        _modal = null;
        _changed();
      }

      model.dirty ? _ask('Open another arena?', 'Your changes to "${model.name}" are not saved.', 'Open', go) : go();
    }

    setState(
      () => _modal = () => _box('Open', [
        SizedBox(
          height: 420,
          width: 420,
          child: ListView(
            children: [
              const Padding(
                padding: EdgeInsets.all(6),
                child: Text(
                  'MY ARENAS',
                  style: TextStyle(color: accent, fontWeight: FontWeight.bold),
                ),
              ),
              if (saved.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('None saved yet.', style: TextStyle(color: faint)),
                ),
              for (final a in saved)
                row(
                  a.name,
                  '${ArenaThemes.byId(a.themeId).name}, ${a.width.round()} x ${a.height.round()}',
                  () => openIt(() => model.open(a)),
                ),
              const Padding(
                padding: EdgeInsets.all(6),
                child: Text(
                  'THE GAME\'S ARENAS (open as a copy)',
                  style: TextStyle(color: accent, fontWeight: FontWeight.bold),
                ),
              ),
              for (final a in Arenas.all)
                row(
                  Arenas.listName(a), // (the retired ones marked "(retired)")
                  '${ArenaThemes.byId(a.themeId).name}, ${a.width.round()} x ${a.height.round()}',
                  () => openIt(() => model.open(a, asCopy: true)),
                ),
            ],
          ),
        ),
      ]),
    );
  }

  void _export() {
    final text = ArenaExport.block(model.toArena());
    Clipboard.setData(ClipboardData(text: text)).catchError((Object _) {});
    setState(
      () => _modal = () => _box('Export', [
        const Text('Copied. Paste it into lib/game/arena_data.dart and add its name to arenaData:', style: TextStyle(color: faint)),
        const SizedBox(height: 8),
        SizedBox(
          width: 560,
          height: 360,
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              style: const TextStyle(color: ink, fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
      ]),
    );
  }

  void _import() {
    final box = TextEditingController();
    String error = '';
    setState(
      () => _modal = () => StatefulBuilder(
        builder: (context, set) => _box('Import', [
          const Text('Paste an exported block (or plain JSON):', style: TextStyle(color: faint)),
          const SizedBox(height: 8),
          SizedBox(
            width: 560,
            height: 300,
            child: TextField(
              controller: box,
              maxLines: null,
              expands: true,
              autofocus: true,
              style: const TextStyle(color: ink, fontFamily: 'monospace', fontSize: 11),
            ),
          ),
          if (error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(error, style: const TextStyle(color: warn)),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: _button('Import', () {
              try {
                final a = ArenaExport.read(box.text);
                model.open(a);
                model.dirty = true;
                _fit();
                _modal = null;
                _changed();
              } on FormatException catch (e) {
                set(() => error = "Can't read it: ${e.message}");
              }
            }, strong: true),
          ),
        ]),
      ),
    );
  }

  void _quickCheck() {
    _checkTimer?.cancel();
    final run = _check = PlaytestRun(model.toArena(), matches: 20);
    setState(() => _checkText = 'Quick check: playing 20 matches...');
    _checkTimer = Timer.periodic(const Duration(milliseconds: 16), (t) {
      final started = DateTime.now();
      while (!run.done && DateTime.now().difference(started).inMilliseconds < 10) {
        run.step(120);
      }
      if (!mounted) return t.cancel();
      final s = run.stats;
      if (!run.done) return setState(() => _checkText = 'Quick check: ${s.matches} of 20 matches...');
      t.cancel();
      final ends = (s.endings.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .map((e) => '${e.key} ${(100 * e.value / max(1, s.rounds)).round()}%')
          .join(', ');
      setState(
        () => _checkText = s.rounds == 0
            ? 'Quick check: no rounds finished.'
            : 'Quick check (20 matches): average round ${s.averageRound.toStringAsFixed(1)} s, '
                  'time-outs ${(100 * s.timeOuts / s.rounds).round()}%, left/right wins ${(100 * s.winSplit.$1).round()}/${(100 * s.winSplit.$2).round()}%.\nKOs: $ends',
      );
      _check = null;
    });
  }

  // --- Building the screen ---

  Widget _button(String label, VoidCallback? onTap, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: strong ? Colors.black : ink,
        backgroundColor: strong ? accent : const Color(0xFF1E2A3C),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4), // (small: the whole bar fits at 1280 wide)
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 12),
      ),
      child: Text(label),
    ),
  );

  Widget _box(String title, List<Widget> children) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Material(
        color: panel,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            border: Border.all(color: faint),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 40),
                  const Spacer(),
                  IconButton(
                    onPressed: () => setState(() => _modal = null),
                    icon: const Icon(Icons.close, color: faint, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );

  Widget _bar() => Container(
    height: barHeight,
    color: panel,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        const Text(
          'ARENA BUILDER',
          style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _button('New', _new),
                _button('Open', _open),
                _button('Save', _save),
                _button('Save as', _saveAs),
                _button('Duplicate', () => _saveAs(duplicate: true)),
                _button('Delete', _delete),
                _button('Export', _export),
                _button('Import', _import),
                const SizedBox(width: 6),
                _button(
                  'Undo',
                  model.canUndo
                      ? () {
                          model.undo();
                          _changed();
                        }
                      : null,
                ),
                _button(
                  'Redo',
                  model.canRedo
                      ? () {
                          model.redo();
                          _changed();
                        }
                      : null,
                ),
                const SizedBox(width: 6),
                _button('Watch CPU vs CPU', () => game.startBuilderTest(BuilderTest.watch), strong: true),
                _button('Play vs CPU', () => game.startBuilderTest(BuilderTest.vsCpu), strong: true),
                _button('2 players', () => game.startBuilderTest(BuilderTest.twoPlayers), strong: true),
                _button('Quick check', _check == null ? _quickCheck : null), // (20 matches)
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        _button('Leave', _leave), // (outside the scrolling part: always on screen)
      ],
    ),
  );

  Widget _paletteView() => Container(
    width: paletteWidth,
    color: panel,
    child: ListView(
      padding: const EdgeInsets.all(6),
      children: [
        const Padding(
          padding: EdgeInsets.all(4),
          child: Text('PIECES (drag in)', style: TextStyle(color: faint, fontSize: 12)),
        ),
        for (final item in _palette)
          Draggable<_PaletteItem>(
            data: item,
            dragAnchorStrategy: pointerDragAnchorStrategy, // (the piece lands right under the mouse)
            feedback: Material(color: Colors.transparent, child: _paletteTile(item, dragging: true)),
            child: _paletteTile(item),
          ),
      ],
    ),
  );

  Widget _paletteTile(_PaletteItem item, {bool dragging = false}) => Container(
    width: paletteWidth - 12,
    margin: const EdgeInsets.symmetric(vertical: 2),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    decoration: BoxDecoration(color: dragging ? const Color(0xCC1E2A3C) : const Color(0xFF162131), borderRadius: BorderRadius.circular(6)),
    child: Row(
      children: [
        SizedBox(width: 34, height: 28, child: CustomPaint(painter: _IconPainter(item))),
        const SizedBox(width: 6),
        Expanded(
          child: Text(item.label, style: const TextStyle(color: ink, fontSize: 12)),
        ),
      ],
    ),
  );

  Widget _canvas(Size size) {
    final r = _canvasRect(size);
    return Positioned.fromRect(
      rect: r,
      child: DragTarget<_PaletteItem>(
        onAcceptWithDetails: (d) {
          final w = _toWorld(d.offset); // (the pointer: see the palette's dragAnchorStrategy)
          model.add(d.data.kind, w.dx, _heightAt(w), free: _shift, values: d.data.values);
          _focus.requestFocus();
          _changed();
        },
        builder: (context, _, _) => Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerSignal: _wheel,
          child: CustomPaint(painter: _OverlayPainter(this), size: r.size),
        ),
      ),
    );
  }

  Widget _panel() {
    final sel = model.selected;
    return Container(
      width: panelWidth,
      color: panel,
      child: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          _heading('ARENA'),
          _TextBox(
            key: ValueKey('name ${model.name}'),
            label: 'Name',
            value: model.name,
            onDone: (v) {
              model.setName(v.trim().isEmpty ? model.name : v.trim());
              _changed();
            },
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: ArenaThemes.all.any((t) => t.id == model.themeId) ? model.themeId : 'desk',
            dropdownColor: panel,
            decoration: const InputDecoration(labelText: 'Theme', isDense: true),
            style: const TextStyle(color: ink, fontSize: 13),
            items: [for (final t in ArenaThemes.all) DropdownMenuItem(value: t.id, child: Text(t.name))],
            onChanged: (v) {
              model.setTheme(v!);
              _changed(recheck: false);
            },
          ),
          Row(
            children: [
              Expanded(
                child: _NumberBox(
                  key: ValueKey('w ${model.width}'),
                  label: 'Width',
                  value: model.width,
                  onDone: (v) {
                    model.setSize(v, model.height);
                    _fit();
                    _changed();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NumberBox(
                  key: ValueKey('h ${model.height}'),
                  label: 'Height',
                  value: model.height,
                  onDone: (v) {
                    model.setSize(model.width, v);
                    _fit();
                    _changed();
                  },
                ),
              ),
            ],
          ),
          _NumberBox(
            key: ValueKey('wind ${model.wind}'),
            label: 'Wind strength (fans; 1 normal)',
            value: model.wind,
            onDone: (v) {
              model.setWind(v);
              _changed();
            },
          ),
          const SizedBox(height: 8),
          _heading('ITEMS (how often each drops: 1 normal, 0 never)'),
          Wrap(
            spacing: 6,
            children: [
              for (final k in ItemKind.values.where((k) => k != ItemKind.fan))
                SizedBox(
                  width: 86,
                  child: _NumberBox(
                    key: ValueKey('item $k ${model.itemWeights[k]}'),
                    label: _itemName(k),
                    value: model.itemWeights[k] ?? 1,
                    onDone: (v) {
                      model.setWeight(k, v);
                      _changed(recheck: false);
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (sel != null)
            ..._pieceFields(sel)
          else
            const Text('Click a piece to edit its numbers.', style: TextStyle(color: faint, fontSize: 12)),
          const SizedBox(height: 12),
          _heading(_warnings.isEmpty ? 'WARNINGS: none' : 'WARNINGS (${_warnings.length}; click to select)'),
          for (final w in _warnings)
            InkWell(
              onTap: w.piece == null ? null : () => setState(() => model.selected = w.piece),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text('• ${w.text}', style: TextStyle(color: w.piece == null ? warn : accent, fontSize: 12)),
              ),
            ),
          if (_checkText.isNotEmpty) ...[const SizedBox(height: 12), Text(_checkText, style: const TextStyle(color: ink, fontSize: 12))],
          if (_status.isNotEmpty) ...[const SizedBox(height: 12), Text(_status, style: const TextStyle(color: faint, fontSize: 12))],
          const SizedBox(height: 12),
          const Text(
            'Drag pieces in from the left. Drag a piece to move it (Shift: off the grid). Drag a lift\'s or a sea\'s yellow end to stretch it. '
            'Arrows nudge 10 px (Shift: 1). Delete removes. Ctrl/Cmd+Z undo, +Shift redo. Wheel zooms, drag empty space to pan. Esc: clear, then leave.',
            style: TextStyle(color: faint, fontSize: 11),
          ),
        ],
      ),
    );
  }

  static String _itemName(ItemKind k) => switch (k) {
    ItemKind.stick => 'Stick',
    ItemKind.bomb => 'Grenade',
    ItemKind.darts => 'Darts',
    ItemKind.fan => 'Fan',
    ItemKind.jetpack => 'Jetpack',
    ItemKind.mine => 'Mines',
    ItemKind.gasCan => 'Gas can',
    ItemKind.saw => 'Chainsaw',
  };

  Widget _heading(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 4, top: 2),
    child: Text(
      t,
      style: const TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.bold),
    ),
  );

  List<Widget> _pieceFields(int i) {
    final p = model.pieces[i];
    return [
      _heading(p.kind.label.toUpperCase()),
      for (final f in p.kind.fields)
        switch (f.type) {
          FieldType.number => _NumberBox(
            key: ValueKey('$i ${f.key} ${p.values[f.key]}'),
            label: f.label,
            value: p.num_(f.key),
            onDone: (v) {
              model.setValue(i, f.key, v);
              _changed();
            },
          ),
          FieldType.choice => DropdownButtonFormField<String>(
            key: ValueKey('$i ${f.key} ${p.values[f.key]}'),
            initialValue: p.values[f.key] as String,
            dropdownColor: panel,
            decoration: InputDecoration(labelText: f.label, isDense: true),
            style: const TextStyle(color: ink, fontSize: 13),
            items: [for (final c in f.choices) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) {
              model.setValue(i, f.key, v!);
              _changed();
            },
          ),
          FieldType.toggle => SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(f.label, style: const TextStyle(color: ink, fontSize: 13)),
            value: p.values[f.key] as bool,
            onChanged: (v) {
              model.setValue(i, f.key, v);
              _changed();
            },
          ),
        },
      if (!p.kind.unique)
        Align(
          alignment: Alignment.centerLeft,
          child: _button('Delete piece', () {
            model.delete(i);
            _changed();
          }),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      color: Colors.transparent,
      theme: ThemeData.dark().copyWith(
        canvasColor: panel,
        inputDecorationTheme: const InputDecorationTheme(labelStyle: TextStyle(color: faint)),
      ),
      home: Material(
        type: MaterialType.transparency,
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _key,
          child: LayoutBuilder(
            builder: (context, c) {
              final size = Size(c.maxWidth, c.maxHeight);
              final view = _canvasRect(size);
              if (view != game.builderView) {
                final first = game.builderView == Rect.zero;
                game.builderView = view;
                if (first) _fit();
              }
              return Stack(
                children: [
                  _canvas(size),
                  Positioned(left: 0, top: barHeight, bottom: 0, child: _paletteView()),
                  Positioned(right: 0, top: barHeight, bottom: 0, child: _panel()),
                  Positioned(left: 0, right: 0, top: 0, child: _bar()),
                  if (_modal != null) ...[
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: () {},
                        child: Container(color: const Color(0x88000000)),
                      ),
                    ),
                    Positioned.fill(child: _modal!()),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A palette item's icon (drawn by its kind, see arena_pieces.dart).
class _IconPainter extends CustomPainter {
  _IconPainter(this.item);
  final _PaletteItem item;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    if (item.kind == Pieces.ledge) {
      final w = (item.values['width'] as num).toDouble();
      final r = Rect.fromCenter(center: box.center, width: size.width * w / Pieces.ledgeLong, height: 6);
      canvas.drawRect(r.translate(0, 4), Paint()..color = const Color(0xFF8C7A55));
      canvas.drawRect(r, Paint()..color = const Color(0xFFF3E9D2));
      return;
    }
    item.kind.drawIcon(canvas, box, {...item.kind.defaults, ...item.values});
    if (item.kind.unique) {
      final tp = TextPainter(
        text: TextSpan(
          text: item.kind.id.toUpperCase(),
          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, box.center - Offset(tp.width / 2, tp.height));
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.item != item;
}

/// Over the game's world: the 10 px grid, the floor line, the world's edge,
/// the two starts, the selected piece's outline and its stretch handles.
class _OverlayPainter extends CustomPainter {
  _OverlayPainter(this.s);
  final _ArenaBuilderScreenState s;

  @override
  void paint(Canvas canvas, Size size) {
    final m = s.model, view = s.game.builderView;
    canvas.save();
    canvas.translate(-view.left, -view.top);
    final world = Rect.fromPoints(s._toScreen(Offset.zero), s._toScreen(Offset(m.width, m.height)));
    // The grid: every 10 px when it isn't too dense, otherwise every 50 or 100.
    final k = s.game.builderScale;
    final step = [10.0, 50.0, 100.0, 500.0].firstWhere((g) => g * k >= 6, orElse: () => 500);
    final grid = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipRect(world.intersect(view));
    for (var x = 0.0; x <= m.width; x += step) {
      final sx = s._toScreen(Offset(x, 0)).dx;
      canvas.drawLine(Offset(sx, world.top), Offset(sx, world.bottom), grid);
    }
    for (var y = m.floorY; y >= 0; y -= step) {
      final sy = s._toScreen(Offset(0, y)).dy;
      canvas.drawLine(Offset(world.left, sy), Offset(world.right, sy), grid);
    }
    canvas.restore();
    canvas.drawRect(
      world,
      Paint()
        ..color = const Color(0x55FFFFFF)
        ..style = PaintingStyle.stroke,
    );
    final floor = s._toScreen(Offset(0, m.floorY)).dy;
    canvas.drawLine(
      Offset(world.left, floor),
      Offset(world.right, floor),
      Paint()
        ..color = const Color(0x66FFFFFF)
        ..strokeWidth = 1.5,
    );
    // The starts (the fighters are hidden while building).
    for (final p in m.pieces.where((p) => p.kind.unique)) {
      final r = p.bounds(m.floorY);
      final sr = Rect.fromPoints(s._toScreen(r.topLeft), s._toScreen(r.bottomRight));
      final colour = switch (p.kind.id) {
        'p1' => const Color(0xFF29B6F6),
        'p2' => const Color(0xFFFF7043),
        'p3' => const Color(0xFF8FD07A), // (optional: Moss green and Violet purple, as their palette icons)
        _ => const Color(0xFFB58CEB),
      };
      canvas.drawRect(sr, Paint()..color = colour.withValues(alpha: 0.35));
      canvas.drawRect(
        sr,
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: p.kind.id.toUpperCase(),
          style: TextStyle(color: colour, fontSize: 14, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(sr.center.dx - tp.width / 2, sr.top - tp.height - 2));
    }
    // The selected piece: an outline and its stretch handles.
    final sel = m.selected;
    if (sel != null && sel < m.pieces.length) {
      final r = m.pieces[sel].bounds(m.floorY);
      canvas.drawRect(
        Rect.fromPoints(s._toScreen(r.topLeft), s._toScreen(r.bottomRight)).inflate(4),
        Paint()
          ..color = _ArenaBuilderScreenState.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      for (final (_, at) in s._handles(sel)) {
        final c = s._toScreen(at);
        canvas.drawCircle(c, _ArenaBuilderScreenState.handleRadius, Paint()..color = _ArenaBuilderScreenState.accent);
        canvas.drawCircle(
          c,
          _ArenaBuilderScreenState.handleRadius,
          Paint()
            ..color = Colors.black
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OverlayPainter old) => true;
}

/// A text box that hands its value over when Enter is pressed or it loses focus.
class _TextBox extends StatefulWidget {
  const _TextBox({super.key, required this.label, required this.value, required this.onDone});
  final String label, value;
  final void Function(String) onDone;

  @override
  State<_TextBox> createState() => _TextBoxState();
}

class _TextBoxState extends State<_TextBox> {
  late final _c = TextEditingController(text: widget.value);
  final _f = FocusNode();

  @override
  void initState() {
    super.initState();
    _f.addListener(() {
      if (!_f.hasFocus && _c.text != widget.value) widget.onDone(_c.text);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    focusNode: _f,
    style: const TextStyle(color: _ArenaBuilderScreenState.ink, fontSize: 13),
    decoration: InputDecoration(labelText: widget.label, isDense: true),
    onSubmitted: widget.onDone,
  );
}

/// A number box: like [_TextBox], for numbers (a value that isn't a number is ignored).
class _NumberBox extends StatelessWidget {
  const _NumberBox({super.key, required this.label, required this.value, required this.onDone});
  final String label;
  final double value;
  final void Function(double) onDone;

  @override
  Widget build(BuildContext context) => _TextBox(
    label: label,
    value: value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString(),
    onDone: (t) {
      final v = double.tryParse(t.trim());
      if (v != null) onDone(v);
    },
  );
}
