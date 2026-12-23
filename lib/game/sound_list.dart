// Task 7.7: every game moment that makes a sound, in one list.
//
// Each sound names 1 to 3 files in assets/audio/ (variants: one is picked at
// random each time, never the same one twice in a row), without the
// extension: name.mp3 is used if it is there, otherwise name.wav. Until a
// sound's files are added, its stand-in plays: one of the 5 files that have
// always shipped (hit, block, dash, start, win .wav), usually quieter. A
// stand-in at volume 0 means "silent": nothing played there before.

/// Where the SOUND setting is kept in browser storage (the board window's staff reset writes it too).
const String soundSettingKey = 'rf_sound';

/// The 5 sound files that have always shipped (made with jsfxr): the stand-ins.
abstract final class ShippedSound {
  static const String hit = 'hit.wav';
  static const String block = 'block.wav';
  static const String dash = 'dash.wav';
  static const String start = 'start.wav';
  static const String win = 'win.wav';
  static const List<String> all = [hit, block, dash, start, win];
}

/// What plays when none of a sound's files are there.
class StandIn {
  const StandIn(this.file, this.volume);

  /// Silent: nothing played at this moment before (the file is only a placeholder).
  const StandIn.silent() : file = ShippedSound.dash, volume = 0;

  final String file;
  final double volume;

  bool get silent => volume <= 0;
}

const _loud = 0.8; // the old sounds' volume
const _quiet = 0.35; // the old quiet stand-ins (the dash sound for a jump, a crumple, a throw)

/// One value per game moment (see Task 7.7's table).
enum Sfx {
  // --- Moves ---
  swing(['swing_1', 'swing_2'], 0.4, StandIn.silent(), pooled: true),
  punch(['punch_1', 'punch_2', 'punch_3'], 0.9, StandIn(ShippedSound.hit, _loud), pooled: true, mustPlay: true),
  block(['block_1', 'block_2'], 0.8, StandIn(ShippedSound.block, _loud), pooled: true, mustPlay: true),
  dash(['dash'], 0.7, StandIn(ShippedSound.dash, _loud)),
  shove(['shove'], 0.7, StandIn(ShippedSound.block, _quiet)),
  jump(['jump'], 0.5, StandIn(ShippedSound.dash, _quiet)),
  land(['land_1', 'land_2'], 0.35, StandIn.silent(), pooled: true, minGap: 0.08),
  spring(['spring'], 0.8, StandIn(ShippedSound.dash, _quiet)),

  // --- Items ---
  pickup(['pickup'], 0.7, StandIn(ShippedSound.block, _loud)),
  throwAway(['crumple'], 0.7, StandIn(ShippedSound.dash, _quiet)),
  stickHit(['stick_hit'], 0.9, StandIn(ShippedSound.hit, _loud)),
  stickBreak(['stick_break'], 0.7, StandIn(ShippedSound.dash, _quiet)),
  grenadeThrow(['throw'], 0.6, StandIn(ShippedSound.dash, _quiet)),
  blast(['burst_1', 'burst_2'], 0.9, StandIn(ShippedSound.hit, _loud)),
  mineSet(['mine_set'], 0.6, StandIn.silent()),
  fizzle(['fizzle'], 0.6, StandIn(ShippedSound.block, _quiet)),
  nope(['nope'], 0.6, StandIn(ShippedSound.block, _loud), minGap: 0.3),
  dart(['dart'], 0.6, StandIn(ShippedSound.dash, _quiet), pooled: true, minGap: 0.06),
  jetpack(['jetpack_loop'], 0.5, StandIn.silent(), loop: true),
  sputter(['sputter'], 0.7, StandIn(ShippedSound.dash, _quiet)),
  pour(['pour'], 0.6, StandIn.silent()),
  ignite(['ignite'], 0.7, StandIn(ShippedSound.dash, _quiet)),
  fire(['fire_loop'], 0.5, StandIn.silent(), loop: true),
  sawStart(['saw_start'], 0.8, StandIn(ShippedSound.dash, _loud)),
  saw(['saw_loop'], 0.55, StandIn.silent(), loop: true),
  sawCut(['saw_cut'], 0.8, StandIn(ShippedSound.block, _loud), minGap: 0.1),

  // --- Arena ---
  wallHit(['wall_hit'], 0.7, StandIn(ShippedSound.block, _loud), minGap: 0.08),
  wallBreak(['wall_break'], 0.8, StandIn(ShippedSound.dash, _quiet)),
  wind(['wind'], 0.6, StandIn(ShippedSound.dash, _loud), minGap: 0.2),

  // --- Stations ---
  stationEnter(['station_enter'], 0.7, StandIn(ShippedSound.block, _loud)),
  stationExit(['station_exit'], 0.7, StandIn(ShippedSound.dash, _loud)),
  missile(['missile'], 0.8, StandIn(ShippedSound.dash, _quiet)),
  airStrike(['launcher'], 0.8, StandIn(ShippedSound.dash, _quiet)), // (Task 10.4: calling an air strike; the old launcher's thunk until a siren is made)
  readyDing(['ready_ding'], 0.4, StandIn.silent()),
  droneEmpty(['ui_move'], 0.5, StandIn.silent(), minGap: 0.12), // (Task 10.7: attack with no darts left; the menu's click until a dry 'empty' sound is made)

  // --- Knockouts (layered on the hit, which still plays: so their stand-ins are silent, not a second hit) ---
  koShred(['ko_shred'], 0.9, StandIn.silent(), mustPlay: true),
  koBlast(['ko_blast'], 0.9, StandIn.silent(), mustPlay: true),
  koBurn(['ko_burn'], 0.9, StandIn.silent(), mustPlay: true),
  splash(['splash'], 0.9, StandIn.silent(), mustPlay: true),
  sizzle(['sizzle'], 0.9, StandIn.silent(), mustPlay: true),
  koPin(['ko_pin'], 0.9, StandIn.silent(), mustPlay: true),
  koCut(['ko_cut'], 0.9, StandIn.silent(), mustPlay: true),

  // --- Round and match ---
  ready(['ready'], 0.6, StandIn.silent()),
  fight(['fight'], 0.8, StandIn(ShippedSound.start, _loud), mustPlay: true),
  roundWin(['round_win'], 0.7, StandIn.silent(), mustPlay: true),
  win(['round_win'], 0.8, StandIn(ShippedSound.win, _loud), mustPlay: true), // (the match won: round_win.mp3 too, louder)
  timeUp(['time_up'], 0.7, StandIn.silent()),
  tick(['ui_move'], 0.25, StandIn.silent()), // (Task 9.1: each of a round's last 5 seconds; the menu's click, quietly)

  // --- Menus ---
  uiMove(['ui_move'], 0.35, StandIn.silent(), minGap: 0.03),
  uiChoose(['ui_choose'], 0.5, StandIn.silent()),
  uiBack(['ui_back'], 0.4, StandIn.silent()),
  uiPause(['ui_pause'], 0.5, StandIn.silent()),
  record(['record'], 0.8, StandIn(ShippedSound.win, _loud), mustPlay: true);

  const Sfx(this.files, this.volume, this.standIn,
      {this.minGap = 0.05, this.pooled = false, this.loop = false, this.mustPlay = false});

  /// 1 to 3 file names in assets/audio/ (no extension: .mp3, else .wav).
  final List<String> files;

  /// 0 to 1 (times the SOUND level).
  final double volume;

  /// Plays when none of [files] is there.
  final StandIn standIn;

  /// Seconds that must pass before it plays again (10 darts at once aren't a wall of noise).
  final double minGap;

  /// Happens many times a second: kept ready in a small pool of players, so it starts with no delay.
  final bool pooled;

  /// Repeats while its thing lasts (the chainsaw running, the jetpack flying, a fire burning).
  final bool loop;

  /// Never skipped because too many sounds are playing (a hit, a knockout, FIGHT!, a win).
  final bool mustPlay;
}

/// How long each sound file lasts, in seconds (measured from the files in
/// assets/audio/). A one-shot counts as playing only this long. Measure a new
/// or replaced file and put it here; one that is not listed counts as
/// [defaultSoundLength].
const double defaultSoundLength = 0.3;
const Map<String, double> soundLengths = {
  'block_1.mp3': 0.34,
  'block_2.mp3': 0.34,
  'burst_1.mp3': 0.84,
  'burst_2.mp3': 0.84,
  'crumple.mp3': 0.62,
  'dart.mp3': 0.24,
  'dash.mp3': 0.24,
  'fight.mp3': 1.03,
  'fire_loop.mp3': 2.04,
  'fizzle.mp3': 0.53,
  'ignite.mp3': 0.62,
  'jetpack_loop.mp3': 1.54,
  'jump.mp3': 0.34,
  'ko_blast.mp3': 1.03,
  'ko_burn.mp3': 0.84,
  'ko_cut.mp3': 0.53,
  'ko_pin.mp3': 0.43,
  'ko_shred.mp3': 0.62,
  'land_1.mp3': 0.24,
  'land_2.mp3': 0.24,
  'launcher.mp3': 0.43,
  'mine_set.mp3': 0.43,
  'missile.mp3': 0.84,
  'nope.mp3': 0.34,
  'pickup.mp3': 0.24,
  'pour.mp3': 1.03,
  'punch_1.mp3': 0.34,
  'punch_2.mp3': 0.34,
  'punch_3.mp3': 0.34,
  'ready.mp3': 0.62,
  'ready_ding.mp3': 0.43,
  'record.mp3': 1.54,
  'round_win.mp3': 1.54,
  'saw_cut.mp3': 0.62,
  'saw_loop.mp3': 1.54,
  'saw_start.mp3': 0.84,
  'shove.mp3': 0.34,
  'sizzle.mp3': 0.84,
  'splash.mp3': 0.84,
  'spring.mp3': 0.53,
  'sputter.mp3': 0.74,
  'station_enter.mp3': 0.43,
  'station_exit.mp3': 0.43,
  'stick_break.mp3': 0.43,
  'stick_hit.mp3': 0.34,
  'swing_1.mp3': 0.24,
  'swing_2.mp3': 0.24,
  'throw.mp3': 0.34,
  'time_up.mp3': 1.54,
  'ui_back.mp3': 0.14,
  'ui_choose.mp3': 0.24,
  'ui_move.mp3': 0.14,
  'ui_pause.mp3': 0.34,
  'wall_break.mp3': 0.84,
  'wall_hit.mp3': 0.34,
  'wind.mp3': 0.62,
  'block.wav': 0.09,
  'dash.wav': 0.19,
  'hit.wav': 0.15,
  'start.wav': 0.10,
  'win.wav': 0.21,
};

