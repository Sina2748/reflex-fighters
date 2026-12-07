/// The name of each side, used in on-screen text (side 1 = P1, side 2 = P2).
const Map<int, String> fighterNames = {1: 'PRISM', 2: 'EMBER'};

/// "King of the Booth": how many matches in a row one side has won, and the
/// best run this session. No drawing code, so it is easy to test.
class WinStreak {
  /// The side on a streak right now: 1, 2, or 0 when nobody is.
  int side = 0;

  /// How many matches in a row [side] has won.
  int count = 0;

  /// The longest streak this session, and who had it (0 until there is one).
  int bestSide = 0;
  int bestCount = 0;

  /// A side won a match: its streak grows, or a new one starts at 1.
  void recordWin(int winner) {
    if (winner == side) {
      count++;
    } else {
      side = winner;
      count = 1;
    }
    // Only a longer streak takes the best; a tie keeps the first one.
    if (count > bestCount) {
      bestSide = side;
      bestCount = count;
    }
  }

  /// Forget the best streak (Test Lab).
  void resetBest() {
    bestSide = 0;
    bestCount = 0;
  }

  /// The players have left: the current streak ends, the best stays.
  void end() {
    side = 0;
    count = 0;
  }

  /// Line for the winner screen, e.g. "PRISM: 3 WINS IN A ROW!".
  String get message {
    if (count == 0) return '';
    final name = fighterNames[side];
    return count == 1 ? '$name STAYS ON! Next challenger, step up!' : '$name: $count WINS IN A ROW!';
  }

  /// Line for the title screen, e.g. "Best streak: EMBER 5" ('' until there is one).
  String get bestText => bestCount == 0 ? '' : 'Best streak: ${fighterNames[bestSide]} $bestCount';
}
