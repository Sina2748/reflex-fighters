import 'dart:ui';

// The menus with a mouse or a finger (plain rules, no drawing). The game hands it the buttons on the screen showing
// ([MenuHit]: the same rectangles the drawing uses) and each pointer event, already turned into the 1280 x 720 view;
// it decides what is highlighted and what is chosen. Choosing goes through the same ScreenFlow code as the keys.

/// What the player used last: the keyboard, a controller, the mouse or a finger.
enum InputKind { keys, pad, mouse, touch }

/// What a pointer did.
enum PointerPhase { down, move, up, cancel }

/// One button on a menu screen: [id] (the same for the same button every frame), where it is, what choosing it
/// does, and what highlighting it does (moving the highlight there, with the move click once per change).
class MenuHit {
  const MenuHit(this.id, this.rect, {required this.choose, this.highlight});

  final Object id;
  final Rect rect;
  final void Function() choose;
  final void Function()? highlight;
}

/// The menus' pointer rules:
/// - a mouse that really moved highlights the button under it (once per change); a mouse lying still never takes the
///   highlight from the keyboard;
/// - a press highlights the button under it; letting go inside the same button chooses it; sliding off first cancels
///   (so a tap highlights and chooses in one go);
/// - one pointer at a time: a second finger is ignored until the first lifts; a cancel forgets the press.
class MenuPointer {
  /// The pointer pressing now (null: none), and the button it pressed (null: none, or it slid off).
  int? _pointer;
  Object? pressedId;

  /// The button the mouse last highlighted by hovering, and where the mouse was last.
  Object? _hoverId;
  Offset? _mouseAt;

  /// The pointer is over a button now (the mouse arrow becomes a hand).
  bool overButton = false;

  /// A button is pressed down now (drawn 3 lower).
  bool isPressed(Object id) => pressedId == id && _pointer != null;

  static MenuHit? hitAt(List<MenuHit> hits, Offset at) {
    for (var i = hits.length - 1; i >= 0; i--) {
      if (hits[i].rect.contains(at)) return hits[i]; // (the last drawn is on top)
    }
    return null;
  }

  /// A pointer event at [at] (the 1280 x 720 view) from pointer [pointer] of [kind], with [hits] the buttons now.
  void handle(PointerPhase phase, {required int pointer, required InputKind kind, required Offset at, required List<MenuHit> hits}) {
    final hit = hitAt(hits, at);
    overButton = hit != null;
    switch (phase) {
      case PointerPhase.move:
        if (_pointer != null) {
          if (pointer != _pointer) return;
          if (pressedId != null && hit?.id != pressedId) pressedId = null; // slid off: the press is cancelled
          return;
        }
        if (kind != InputKind.mouse) return;
        final moved = _mouseAt == null || (at - _mouseAt!).distance > 0.5;
        _mouseAt = at;
        if (!moved || hit == null || hit.id == _hoverId) {
          if (hit == null) _hoverId = null;
          return;
        }
        _hoverId = hit.id;
        hit.highlight?.call();
      case PointerPhase.down:
        if (_pointer != null) return; // one pointer at a time
        _pointer = pointer;
        pressedId = hit?.id;
        if (kind == InputKind.mouse) _mouseAt = at;
        hit?.highlight?.call();
      case PointerPhase.up:
        if (pointer != _pointer) return;
        final chosen = pressedId != null && hit?.id == pressedId ? hit : null;
        _pointer = null;
        pressedId = null;
        _hoverId = hit?.id;
        chosen?.choose();
      case PointerPhase.cancel:
        if (pointer != _pointer) return;
        _pointer = null;
        pressedId = null;
    }
  }

  /// Forget any press (the screen changed under it, a fight started).
  void reset() {
    _pointer = null;
    pressedId = null;
    _hoverId = null;
    overButton = false;
  }
}
