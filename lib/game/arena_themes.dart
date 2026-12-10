import 'dart:ui';

/// How an arena looks: its colours (placeholders until the arenas get their
/// own art). Only the look: where things stand is the arena's own (see
/// arenas.dart and arena_data.dart). An arena names its theme by [id].
class ArenaTheme {
  const ArenaTheme({
    required this.id,
    required this.name,
    required this.backgroundColour,
    required this.floorColour,
    this.seaIsLava = false,
  });

  /// A short name for code and saved arenas, e.g. 'volcano'.
  final String id;

  /// The name the arena builder shows, e.g. 'Paper Volcano'.
  final String name;

  /// The sky behind the world, and the floor.
  final Color backgroundColour;
  final Color floorColour;

  /// This place's liquid is lava: the arena builder's palette offers lava
  /// first here (an arena can still have both sea and lava stretches).
  final bool seaIsLava;

  static const desk = ArenaTheme(id: 'desk', name: 'The Desk', backgroundColour: Color(0xFF0E1A2B), floorColour: Color(0xFF1F3A5F));
  static const dungeon = ArenaTheme(
      id: 'dungeon', name: 'Paper Dungeon', backgroundColour: Color(0xFF211B2D), floorColour: Color(0xFF4A405C)); // grey-purple stone
  static const temple = ArenaTheme(
      id: 'temple', name: 'Paper Temple', backgroundColour: Color(0xFF0E2C28), floorColour: Color(0xFF2F6B5D)); // jade
  static const ship = ArenaTheme(
      id: 'ship', name: 'Paper Ship', backgroundColour: Color(0xFF0A2540), floorColour: Color(0xFF2B5B79)); // sea blue
  static const volcano = ArenaTheme(
      id: 'volcano',
      name: 'Paper Volcano',
      backgroundColour: Color(0xFF2A0E0E),
      floorColour: Color(0xFF6B2415),
      seaIsLava: true); // scorched
}

/// Every theme. Adding one is one entry here.
class ArenaThemes {
  static const all = [ArenaTheme.desk, ArenaTheme.dungeon, ArenaTheme.temple, ArenaTheme.ship, ArenaTheme.volcano];

  /// The theme called [id] (The Desk's if there is none).
  static ArenaTheme byId(String id) => all.firstWhere((t) => t.id == id, orElse: () => ArenaTheme.desk);
}
