import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/version.dart';

void main() {
  test('appVersion matches the version in pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    final pubspecVersion = line.split(':')[1].trim().split('+').first;
    expect(appVersion, pubspecVersion);
  });

  test('CHANGELOG.md has a section for the current version', () {
    expect(File('CHANGELOG.md').readAsStringSync(), contains('## $appVersion'));
  });
}
