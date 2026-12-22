// Task 10.1: 4 PLAYERS. The JOIN screen's rules: four slots (Prism, Ember, Moss, Violet, in that order); each
// controller and each keyboard key set can take one; joined players press attack again to be READY; with at least
// two joined and all of them ready, a 3 s countdown starts the match. Only rules here (the game reads the keys and
// controllers and draws it), so the tests can drive it.

/// Where one player's buttons come from.
enum SourceKind { keysA, keysB, pad }

/// One input that can join a slot: keyboard set A (W A S D + F G H), keyboard set B (the arrows + , . /), or the
/// controller in browser slot [pad].
class InputSource {
  const InputSource.keysA()
      : kind = SourceKind.keysA,
        pad = -1;
  const InputSource.keysB()
      : kind = SourceKind.keysB,
        pad = -1;
  const InputSource.pad(this.pad) : kind = SourceKind.pad;

  final SourceKind kind;

  /// The controller's browser slot (-1 for a key set).
  final int pad;

  bool get isPad => kind == SourceKind.pad;

  @override
  bool operator ==(Object other) => other is InputSource && other.kind == kind && other.pad == pad;

  @override
  int get hashCode => Object.hash(kind, pad);

  @override
  String toString() => switch (kind) { SourceKind.keysA => 'keys A', SourceKind.keysB => 'keys B', SourceKind.pad => 'pad $pad' };
}

/// One of the four slots: who joined it (null: free) and whether they are ready.
class JoinSlot {
  InputSource? source;
  bool ready = false;

  bool get joined => source != null;
}

class PartyJoin {
  // --- Tuning numbers ---
  static const int slotCount = 4;
  static const int minPlayers = 2;
  static const double countdownTime = 3; // "FIGHT IN 3..." once at least two have joined and all are ready

  final List<JoinSlot> slots = List.generate(slotCount, (_) => JoinSlot());

  /// Seconds of the "FIGHT IN" countdown left (null: not counting down).
  double? countdownLeft;

  /// How many have joined.
  int get joinedCount => slots.where((s) => s.joined).length;

  bool get empty => joinedCount == 0;

  /// Everyone who joined is ready (and at least [minPlayers] did).
  bool get allReady => joinedCount >= minPlayers && slots.every((s) => !s.joined || s.ready);

  /// The slot [source] has (null: none).
  int? slotOf(InputSource source) {
    for (var i = 0; i < slots.length; i++) {
      if (slots[i].source == source) return i;
    }
    return null;
  }

  /// The joined slots' numbers (0 = Prism...), in order.
  List<int> get joinedSlots => [for (var i = 0; i < slots.length; i++) if (slots[i].joined) i];

  /// [source] pressed attack (or a controller's jump): it takes the next free slot, or if it already has one it is
  /// READY. Returns the slot, or null if every slot is taken.
  int? press(InputSource source) {
    final mine = slotOf(source);
    if (mine != null) {
      if (!slots[mine].ready) {
        slots[mine].ready = true;
        _checkCountdown();
      }
      return mine;
    }
    for (var i = 0; i < slots.length; i++) {
      if (!slots[i].joined) {
        slots[i]
          ..source = source
          ..ready = false;
        countdownLeft = null; // a new join cancels the countdown
        return i;
      }
    }
    return null;
  }

  /// [source] pressed block or back: it leaves its slot (which is free again). Returns false if it had none.
  bool leave(InputSource source) {
    final mine = slotOf(source);
    if (mine == null) return false;
    slots[mine]
      ..source = null
      ..ready = false;
    countdownLeft = null; // a leave cancels the countdown
    _checkCountdown();
    return true;
  }

  void _checkCountdown() {
    if (allReady) {
      countdownLeft ??= countdownTime;
    } else {
      countdownLeft = null;
    }
  }

  /// Every frame on the join screen. Returns true on the frame the countdown runs out: start the match.
  bool update(double dt) {
    final left = countdownLeft;
    if (left == null) return false;
    if (!allReady) {
      countdownLeft = null;
      return false;
    }
    countdownLeft = left - dt;
    if (countdownLeft! > 0) return false;
    countdownLeft = null;
    return true;
  }

  /// "FIGHT IN 3...", or '' when not counting down.
  String get countdownText {
    final left = countdownLeft;
    return left == null ? '' : 'FIGHT IN ${left.ceil()}...';
  }

  /// After a match: the same players stay, none of them ready.
  void clearReady() {
    for (final s in slots) {
      s.ready = false;
    }
    countdownLeft = null;
  }

  /// Everyone leaves (back to the menu).
  void reset() {
    for (final s in slots) {
      s
        ..source = null
        ..ready = false;
    }
    countdownLeft = null;
  }
}
