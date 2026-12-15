import 'env.dart';

/// One switch for the whole look (Task 7.3): the folded paper style for the
/// fighters, the items and the hazards, or the classic flat one. Folded in QA
/// and dev, classic in prod (until every part is done). The Test Lab's "Art
/// style" line flips it. Drawing only: nothing in the rules looks at it.
abstract final class ArtStyle {
  static bool folded = defaultFor(appEnv);

  /// The starting value for a build environment: folded everywhere but prod.
  static bool defaultFor(String env) => env != 'prod';
}
