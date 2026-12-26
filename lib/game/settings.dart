// The SETTINGS screen's four settings (plain rules, no drawing): what each row is called, its values, its help line,
// and the store behind it. The game wires them to the real sound, music, camera shake and controller rumble
// ([GameSettings]); the tests use [MemorySettings].

/// The SETTINGS screen's rows, top to bottom (then RESET SETTINGS and BACK, see SettingsLine).
enum SettingItem {
  sound('SOUND EFFECTS', ['OFF', 'LOW', 'MEDIUM', 'HIGH'], 'Punches, blasts and menu clicks.'),
  music('MUSIC', ['OFF', 'LOW', 'MEDIUM', 'HIGH'], 'Menu music and each arena\'s own song.'),
  shake('SCREEN SHAKE', ['OFF', 'LOW', 'FULL'], 'OFF also calms the menus and the weather.'),
  rumble('CONTROLLER RUMBLE', ['OFF', 'ON'], 'Your controller buzzes on hits and blasts.');

  const SettingItem(this.label, this.choices, this.help);

  /// The row's name, its choices in words (lowest first), and the help line under the rows.
  final String label;
  final List<String> choices;
  final String help;

  /// The tip after SOUND EFFECTS' help line with a keyboard or controller (a phone has no M key).
  static const muteKeyTip = 'M turns all sound on or off.';

  /// The help line under the rows, for a player on a phone ([touch]) or not.
  String helpFor({required bool touch}) => this == sound && !touch ? '$help $muteKeyTip' : help;
}

/// Where the settings live: each is an index into its [SettingItem.choices].
abstract class GameSettings {
  /// The value of [item] now (an index into its choices).
  int valueOf(SettingItem item);

  /// Set [item] to [value] (already within its choices).
  void setValue(SettingItem item, int value);

  /// What a first visit has (the same defaults the game starts with).
  int defaultOf(SettingItem item);

  /// Back to the defaults, every one.
  void reset() {
    for (final item in SettingItem.values) {
      setValue(item, defaultOf(item));
    }
  }
}

/// Settings kept in memory (the tests, and a ScreenFlow made without the game): HIGH sound, LOW music, FULL shake,
/// rumble ON.
class MemorySettings extends GameSettings {
  static const Map<SettingItem, int> defaults = {SettingItem.sound: 3, SettingItem.music: 1, SettingItem.shake: 2, SettingItem.rumble: 1};

  final Map<SettingItem, int> _values = Map.of(defaults);

  @override
  int valueOf(SettingItem item) => _values[item]!;

  @override
  void setValue(SettingItem item, int value) => _values[item] = value;

  @override
  int defaultOf(SettingItem item) => defaults[item]!;
}

/// [GameSettings] made of four getters and setters (the game's: the sound, the music, SCREEN SHAKE and the rumble).
class LinkedSettings extends GameSettings {
  LinkedSettings({required this.get, required this.set, required this.defaults});

  final int Function(SettingItem item) get;
  final void Function(SettingItem item, int value) set;
  final int Function(SettingItem item) defaults;

  @override
  int valueOf(SettingItem item) => get(item);

  @override
  void setValue(SettingItem item, int value) => set(item, value);

  @override
  int defaultOf(SettingItem item) => defaults(item);
}
