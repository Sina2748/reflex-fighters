import 'leaderboard.dart';
import 'streak.dart';

/// The line under the logo on the title screen while the demo plays: it
/// changes every [lineTime] seconds between a tip, the current
/// "King of the Booth" and the best streak today. Only rules here; the game draws it.
class TitleTicker {
  static const double lineTime = 6; // seconds each line shows

  /// The lines to cycle through: the tip always, the board's #1 if there is
  /// one ([top]), and the session's best 2 player streak if there is one.
  static List<String> lines({LeaderboardEntry? top, required WinStreak streak}) => [
        'One clean hit wins!',
        if (top != null) 'King of the Booth: ${top.initials} - ${top.beaten}',
        if (streak.bestCount > 0) 'Best streak today: ${fighterNames[streak.bestSide]} ${streak.bestCount}',
      ];

  /// The line showing [seconds] after the title appeared.
  static String lineAt(double seconds, List<String> lines) => lines[(seconds ~/ lineTime) % lines.length];
}
