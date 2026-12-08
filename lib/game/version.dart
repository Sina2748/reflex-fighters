/// The game's version number, shown in the corner of the screen.
///
/// We use "semantic versioning": MAJOR.MINOR.PATCH
///   - MINOR goes up when a release adds something new (a new screen, a feature)
///   - PATCH goes up for a release that only fixes bugs
///   - MAJOR becomes 1 for the version we submit to the hackathon
///
/// When you change this, also change `version:` in pubspec.yaml (a test checks
/// they match) and add a section to CHANGELOG.md.
const String appVersion = '0.13.0';

/// Short code of the exact commit this build came from. Filled in by the
/// automatic build on GitHub; empty when you run the game on your computer.
const String buildCommit = String.fromEnvironment('GIT_SHA');
