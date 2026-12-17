import 'gamepad.dart' show PadSnapshot;

/// Outside a browser (the tests) there are no controllers.
List<PadSnapshot> readGamepads() => const [];
