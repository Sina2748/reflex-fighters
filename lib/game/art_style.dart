import 'env.dart';

/// One switch for the whole look (Task 7.3): the folded paper style for the
/// fighters, the items, the hazards and the arenas, or the classic flat one.
/// Folded everywhere, prod included (since 0.19.0). The classic look stays in
/// the code: the Test Lab's "Art style" line flips it in QA and dev (prod has
/// no Test Lab). Drawing only: nothing in the rules looks at it.
abstract final class ArtStyle {
  static bool folded = defaultFor(appEnv);

  /// The starting value for a build environment: folded in every one.
  static bool defaultFor(String env) => true;
}
