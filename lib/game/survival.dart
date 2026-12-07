/// One Survival run: how many CPU opponents the player has beaten, and the
/// best run this session. No drawing code, so it is easy to test.
class SurvivalRun {
  /// Opponents beaten in this run so far (the score).
  int beaten = 0;

  /// The most opponents beaten in one run this session.
  int best = 0;

  /// True on the run-over screen when this run beat the old best.
  bool isNewBest = false;

  /// Which opponent is next: 1, 2, 3 ...
  int get opponent => beaten + 1;

  /// A fresh run, starting at opponent 1. The best stays.
  void start() {
    beaten = 0;
    isNewBest = false;
  }

  /// Forget the best run (Test Lab).
  void resetBest() => best = 0;

  /// The player beat the current opponent.
  void recordWin() => beaten++;

  /// The run is over: keep it as the best if it beat the old best.
  void end() {
    isNewBest = beaten > best;
    if (isNewBest) best = beaten;
  }

  /// "YOU BEAT 3 OPPONENTS" for the run-over screen.
  String get resultText => beaten == 1 ? 'YOU BEAT 1 OPPONENT' : 'YOU BEAT $beaten OPPONENTS';

  /// "NEW BEST!" or "Best run: 5" for the run-over screen ('' while there is no best yet).
  String get bestLine => isNewBest
      ? 'NEW BEST!'
      : best == 0
          ? ''
          : 'Best run: $best';

  /// "Best survival run: 5" for the title screen ('' until someone beats an opponent).
  String get bestText => best == 0 ? '' : 'Best survival run: $best';
}
