import 'dart:ui';

import 'fighter_art.dart' show FighterArt;
import 'folded/folded_parts.dart' show FoldedPalette;
import 'folded/folded_prism_art.dart' show FoldedSwitchArt;

// Task 10.0: who can fight, in player order (index 0 = player 1, ...): each one's name, colours, art and where their
// name sits on the screen. Everything that shows a fighter's name or colour reads it from here. Only Prism and Ember
// for now (Task 10.1 adds two more).

/// Which top corner of the screen a fighter's name sits in during a match.
enum HudCorner { topLeft, topRight, bottomLeft, bottomRight }

/// One fighter of the roster.
class RosterEntry {
  const RosterEntry({required this.name, required this.colour, required this.palette, required this.makeArt, required this.corner});

  /// "PRISM": in the banners, the winner screen, the streak lines and the corner label.
  final String name;

  /// Their colour for text and the HUD (the corner label, the score pips, the winner screen).
  final Color colour;

  /// The folded look's four tones and ink (see FoldedPalette).
  final FoldedPalette palette;

  /// Their art: the folded one and the classic one, switched live (Test Lab "Art style").
  final FighterArt Function() makeArt;

  /// Where their name sits during a match.
  final HudCorner corner;
}

/// Prism's and Ember's colours (also FighterGame.blue and .orange).
const Color prismColour = Color(0xFF29B6F6), emberColour = Color(0xFFFF7043);

/// The fighters, in player order.
final List<RosterEntry> roster = [
  RosterEntry(name: 'PRISM', colour: prismColour, palette: FoldedPalette.prism, makeArt: FoldedSwitchArt.new, corner: HudCorner.topLeft),
  RosterEntry(name: 'EMBER', colour: emberColour, palette: FoldedPalette.ember, makeArt: FoldedSwitchArt.ember, corner: HudCorner.topRight),
];

/// Player [player]'s entry (1-based: player 1 is Prism).
RosterEntry rosterFor(int player) => roster[player - 1];

/// The name of each player number, used in on-screen text (1 = PRISM, 2 = EMBER).
final Map<int, String> fighterNames = {for (var i = 0; i < roster.length; i++) i + 1: roster[i].name};
