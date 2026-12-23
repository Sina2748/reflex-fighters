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

  // Task 11.0: five country themes (classic look: their sky as the background, their dark tone as the floor).
  static const japan = ArenaTheme(id: 'japan', name: 'Japan', backgroundColour: Color(0xFF1C1424), floorColour: Color(0xFF5E5248));
  static const egypt = ArenaTheme(id: 'egypt', name: 'Egypt', backgroundColour: Color(0xFF1D150E), floorColour: Color(0xFF6A5232));
  static const brazil = ArenaTheme(id: 'brazil', name: 'Brazil', backgroundColour: Color(0xFF0B1F1A), floorColour: Color(0xFF4D5A3C));
  static const uk = ArenaTheme(id: 'uk', name: 'United Kingdom', backgroundColour: Color(0xFF141A1A), floorColour: Color(0xFF4C4A42));
  static const romania = ArenaTheme(id: 'romania', name: 'Romania', backgroundColour: Color(0xFF1A0E14), floorColour: Color(0xFF453836));

  // Task 11.2: five more country themes (the same pattern).
  static const china = ArenaTheme(id: 'china', name: 'China', backgroundColour: Color(0xFF14241F), floorColour: Color(0xFF5D574B));
  static const india = ArenaTheme(id: 'india', name: 'India', backgroundColour: Color(0xFF1C1424), floorColour: Color(0xFF584960));
  static const france = ArenaTheme(id: 'france', name: 'France', backgroundColour: Color(0xFF1A1721), floorColour: Color(0xFF625446));
  static const italy = ArenaTheme(id: 'italy', name: 'Italy', backgroundColour: Color(0xFF241B14), floorColour: Color(0xFF615447));
  static const us = ArenaTheme(id: 'us', name: 'USA', backgroundColour: Color(0xFF142423), floorColour: Color(0xFF4B5D57));

  // Task 11.3: five more country themes (the same pattern).
  static const australia = ArenaTheme(id: 'australia', name: 'Australia', backgroundColour: Color(0xFF122626), floorColour: Color(0xFF505659));
  static const greece = ArenaTheme(id: 'greece', name: 'Greece', backgroundColour: Color(0xFF151723), floorColour: Color(0xFF505458));
  static const mexico = ArenaTheme(id: 'mexico', name: 'Mexico', backgroundColour: Color(0xFF201523), floorColour: Color(0xFF605649));
  static const peru = ArenaTheme(id: 'peru', name: 'Peru', backgroundColour: Color(0xFF152317), floorColour: Color(0xFF545B4D));
  static const russia = ArenaTheme(id: 'russia', name: 'Russia', backgroundColour: Color(0xFF23151E), floorColour: Color(0xFF625446));

  // Task 11.4: five more country themes (the same pattern).
  static const turkey = ArenaTheme(id: 'turkey', name: 'Turkey', backgroundColour: Color(0xFF161A22), floorColour: Color(0xFF605449));
  static const germany = ArenaTheme(id: 'germany', name: 'Germany', backgroundColour: Color(0xFF1D1B1B), floorColour: Color(0xFF615647));
  static const spain = ArenaTheme(id: 'spain', name: 'Spain', backgroundColour: Color(0xFF231519), floorColour: Color(0xFF624D46));
  static const netherlands = ArenaTheme(id: 'netherlands', name: 'Netherlands', backgroundColour: Color(0xFF182018), floorColour: Color(0xFF605849));
  static const jordan = ArenaTheme(id: 'jordan', name: 'Jordan', backgroundColour: Color(0xFF221816), floorColour: Color(0xFF644C44));

  // Task 11.5: five more country themes (the same pattern).
  static const cambodia = ArenaTheme(id: 'cambodia', name: 'Cambodia', backgroundColour: Color(0xFF172315), floorColour: Color(0xFF5A584F));
  static const thailand = ArenaTheme(id: 'thailand', name: 'Thailand', backgroundColour: Color(0xFF221622), floorColour: Color(0xFF625446));
  static const korea = ArenaTheme(id: 'korea', name: 'South Korea', backgroundColour: Color(0xFF15231C), floorColour: Color(0xFF5D4B4E));
  static const iran = ArenaTheme(id: 'iran', name: 'Iran', backgroundColour: Color(0xFF1C1523), floorColour: Color(0xFF625646));
  static const canada = ArenaTheme(id: 'canada', name: 'Canada', backgroundColour: Color(0xFF142422), floorColour: Color(0xFF595450));

  // Task 11.6: five more country themes (the same pattern).
  static const chile = ArenaTheme(id: 'chile', name: 'Chile', backgroundColour: Color(0xFF161C22), floorColour: Color(0xFF565B4D));
  static const portugal = ArenaTheme(id: 'portugal', name: 'Portugal', backgroundColour: Color(0xFF15231E), floorColour: Color(0xFF5D574B));
  static const norway = ArenaTheme(id: 'norway', name: 'Norway', backgroundColour: Color(0xFF171E21), floorColour: Color(0xFF605249));
  static const morocco = ArenaTheme(id: 'morocco', name: 'Morocco', backgroundColour: Color(0xFF231A15), floorColour: Color(0xFF645144));
  static const southafrica = ArenaTheme(id: 'southafrica', name: 'South Africa', backgroundColour: Color(0xFF1A1622), floorColour: Color(0xFF5D544B));
}

/// Every theme. Adding one is one entry here.
class ArenaThemes {
  static const all = [
    ArenaTheme.desk, ArenaTheme.dungeon, ArenaTheme.temple, ArenaTheme.ship, ArenaTheme.volcano, //
    ArenaTheme.japan, ArenaTheme.egypt, ArenaTheme.brazil, ArenaTheme.uk, ArenaTheme.romania, //
    ArenaTheme.china, ArenaTheme.india, ArenaTheme.france, ArenaTheme.italy, ArenaTheme.us, //
    ArenaTheme.australia, ArenaTheme.greece, ArenaTheme.mexico, ArenaTheme.peru, ArenaTheme.russia, //
    ArenaTheme.turkey, ArenaTheme.germany, ArenaTheme.spain, ArenaTheme.netherlands, ArenaTheme.jordan, //
    ArenaTheme.cambodia, ArenaTheme.thailand, ArenaTheme.korea, ArenaTheme.iran, ArenaTheme.canada, //
    ArenaTheme.chile, ArenaTheme.portugal, ArenaTheme.norway, ArenaTheme.morocco, ArenaTheme.southafrica,
  ];

  /// The theme called [id] (The Desk's if there is none).
  static ArenaTheme byId(String id) => all.firstWhere((t) => t.id == id, orElse: () => ArenaTheme.desk);
}
