# Reflex Fighters

A quick two-player fighting minigame for event booths, built with Flutter and
[Flame](https://flame-engine.org) for the Cloud9 × JetBrains "Sky's the Limit"
hackathon. (Working title.)

## Play

- **Prod:** https://sina2748.github.io/reflex-fighters/
- **QA (test build):** https://sina2748.github.io/reflex-fighters/qa/

## Environments

| Env  | Where it runs              | How it updates                      |
|------|----------------------------|-------------------------------------|
| dev  | your computer              | `flutter run -d chrome`             |
| qa   | `/qa/` on GitHub Pages     | push to the `develop` branch        |
| prod | root of GitHub Pages       | merge `develop` into `main`         |

The environment name is set at build time with `--dart-define=ENV=...` and is
shown in the corner of dev and QA builds.

## Releasing a new version

1. Finish and test the tasks on `develop` (they show up on the QA link).
2. Bump the version in `lib/game/version.dart` and `pubspec.yaml`, and move the
   "Unreleased" notes in `CHANGELOG.md` under the new version number.
3. Open a pull request from `develop` to `main` with the changes and screenshots.
4. Merge it, then tag the merge commit (for example `v0.3.0`) and create a
   GitHub Release with the same notes.

## Run locally

```sh
flutter pub get
flutter run -d chrome
flutter test
```

## License

MIT, see [LICENSE](LICENSE).
