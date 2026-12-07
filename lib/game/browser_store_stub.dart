import 'leaderboard.dart';

/// Outside a browser there is no localStorage: scores live in memory.
ScoreStore createBrowserStore() => MemoryScoreStore();
