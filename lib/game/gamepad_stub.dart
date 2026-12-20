import 'gamepad.dart' show PadSnapshot;

/// Outside a browser (the tests) there are no controllers.
List<PadSnapshot> readGamepads() => const [];

/// Outside a browser: no rumble (Task 9.1).
void playRumble(int pad, double strong, double weak, int ms) {}

/// Outside a browser: nothing to stop.
void stopRumble(int pad) {}

/// Outside a browser the page always counts as focused.
bool pageHasFocus() => true;
