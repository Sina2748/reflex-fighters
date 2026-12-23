import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/board.dart';
import 'package:reflex_fighters/game/leaderboard.dart';
import 'package:reflex_fighters/game/sound_list.dart' show soundLengths;
import 'package:reflex_fighters/game/sounds.dart';

// Task 7.7: one list of sounds, stand-ins, variants, gaps, voices, loops, the SOUND setting.

/// A test's Sounds: records what plays (file, volume), with its own clock and the files it says are there.
class Rig {
  Rig({Set<String> files = const {}, bool pools = false, bool brokenPools = false}) {
    sounds = Sounds(
      player: (file, volume) async => played.add((file, volume)),
      loader: (f) async => loaded.addAll(f),
      exists: (file) async => files.contains(file),
      pools: !pools
          ? null
          : (file, size) async {
              if (brokenPools) throw StateError('no pools in this browser');
              poolsMade.add(file);
              return (volume) async => pooled.add((file, volume));
            },
      looper: (file, volume) async {
        looping.add(file);
        return () => looping.remove(file);
      },
      clock: () => now,
      random: Random(7),
    );
  }

  late final Sounds sounds;
  double now = 0;
  final played = <(String, double)>[];
  final pooled = <(String, double)>[];
  final loaded = <String>[];
  final poolsMade = <String>[];
  final looping = <String>{};

  List<String> get files => [for (final (f, _) in [...played, ...pooled]) f];

  /// Let the background starts finish (loops start asynchronously).
  Future<void> settle() => pumpEventQueue();
}

/// Every file every sound names, as .mp3 (all of them are in assets/audio/).
Set<String> allMp3() => {for (final s in Sfx.values) for (final f in s.files) '$f.mp3'};

/// A stand-in engine that counts what it is asked to do.
class CountingBackend implements SoundBackend {
  static int made = 0;
  CountingBackend() {
    made++;
  }
  final played = <String>[];
  var unlocks = 0;
  @override
  void unlock() => unlocks++;
  @override
  Future<void> load(List<String> files) async {}
  @override
  Future<void> play(String file, double volume) async => played.add(file);
  @override
  Future<void Function()> loop(String file, double volume) async => () {};
  @override
  Future<Future<void> Function(double)> Function(String, int)? get makePool => null;
  @override
  Future<MusicHandle?> startMusic(String file, double volume, double from) async => null;
  @override
  Future<bool> loadMusic(String file) async => false;
  @override
  void dropMusic(String file) {}
}

void main() {
  test('200 sounds in a row go through ONE engine (no new engine per sound, no pools)', () async {
    CountingBackend.made = 0;
    CountingBackend? engine;
    var now = 0.0;
    final sounds = Sounds(
      backend: () => engine = CountingBackend(),
      exists: (f) async => allMp3().contains(f),
      clock: () => now,
    );
    await sounds.preload();
    for (var i = 0; i < 200; i++) {
      sounds.unlock(); // (every key press)
      now += 1;
      sounds.play(i.isEven ? Sfx.punch : Sfx.dash);
    }
    expect(CountingBackend.made, 1);
    expect(engine!.played.length, 200);
    expect(engine!.unlocks, 200);
  });

  test('every sound has 1 to 3 files and a stand-in that ships today', () {
    for (final s in Sfx.values) {
      expect(s.files.length, inInclusiveRange(1, 3), reason: s.name);
      expect(ShippedSound.all, contains(s.standIn.file), reason: s.name);
      expect(s.volume, inInclusiveRange(0, 1), reason: s.name);
      expect(s.minGap, greaterThanOrEqualTo(0), reason: s.name);
    }
    expect(Sfx.values.where((s) => s.loop).toSet(), {Sfx.saw, Sfx.jetpack, Sfx.fire}); // only three loops
  });

  test('every file the list names is in assets/audio/ (as .mp3), and every shipped stand-in too', () {
    final there = {for (final f in Directory('assets/audio').listSync()) f.uri.pathSegments.last};
    for (final f in allMp3()) {
      expect(there, contains(f));
    }
    for (final f in ShippedSound.all) {
      expect(there, contains(f));
    }
  });

  test('nothing plays until the player unlocks sound with a key press', () async {
    final r = Rig();
    await r.sounds.preload();
    r.sounds.play(Sfx.punch);
    expect(r.played, isEmpty);
    r.sounds.unlock();
    r.sounds.play(Sfx.punch);
    expect(r.files, [ShippedSound.hit]);
  });

  test('a missing file plays its stand-in (at its volume); a silent stand-in plays nothing', () async {
    final r = Rig()..sounds.unlock();
    await r.sounds.preload();
    r.sounds
      ..play(Sfx.punch)
      ..play(Sfx.jump)
      ..play(Sfx.land); // (nothing played on a landing before)
    expect(r.played, [(ShippedSound.hit, 0.8), (ShippedSound.dash, 0.35)]);
  });

  test('a file that is there plays instead of its stand-in, the .mp3 before a .wav of the same name', () async {
    final r = Rig(files: {'jump.mp3', 'dash.mp3', 'dash.wav', 'win.wav'})..sounds.unlock();
    await r.sounds.preload();
    r.sounds
      ..play(Sfx.jump)
      ..play(Sfx.dash)
      ..play(Sfx.win);
    expect(r.files, ['jump.mp3', 'dash.mp3', 'win.wav']);
    expect(r.loaded, containsAll(['jump.mp3', 'dash.mp3', ...ShippedSound.all]));
    expect(r.sounds.hasFile(Sfx.jump), isTrue);
    expect(r.sounds.hasFile(Sfx.punch), isFalse);
    expect(r.sounds.describe(Sfx.jump), 'jump  jump.mp3  FOUND');
    expect(r.sounds.describe(Sfx.punch), 'punch  punch_1, punch_2, punch_3  stand-in (hit.wav)');
  });

  test('variants are picked at random, never the same one twice in a row', () async {
    final r = Rig(files: allMp3())..sounds.unlock();
    await r.sounds.preload();
    for (var i = 0; i < 200; i++) {
      r.now += 1;
      r.sounds.play(Sfx.punch);
    }
    final f = r.files;
    expect(f.toSet(), {'punch_1.mp3', 'punch_2.mp3', 'punch_3.mp3'});
    for (var i = 1; i < f.length; i++) {
      expect(f[i], isNot(f[i - 1]));
    }
  });

  test('a sound does not play again within its minimum gap', () async {
    final r = Rig()..sounds.unlock();
    await r.sounds.preload();
    r.sounds.play(Sfx.punch);
    r.now += Sfx.punch.minGap / 2;
    r.sounds.play(Sfx.punch); // too soon
    r.now += Sfx.punch.minGap;
    r.sounds.play(Sfx.punch);
    expect(r.files, [ShippedSound.hit, ShippedSound.hit]);
  });

  test('at most 16 sounds at once: past that the quietest new one is skipped, a louder one still plays', () async {
    final r = Rig(files: allMp3())..sounds.unlock();
    await r.sounds.preload();
    final sixteen = [
      Sfx.dash, Sfx.shove, Sfx.jump, Sfx.spring, Sfx.pickup, Sfx.throwAway, Sfx.stickBreak, Sfx.grenadeThrow, //
      Sfx.fizzle, Sfx.nope, Sfx.sputter, Sfx.ignite, Sfx.sawStart, Sfx.sawCut, Sfx.wallHit, Sfx.wallBreak,
    ];
    expect(sixteen.length, Sounds.maxVoices);
    for (final s in sixteen) {
      r.sounds.play(s);
    }
    expect(r.played.length, 16);
    r.sounds.play(Sfx.uiMove); // quieter than all of them: skipped
    expect(r.played.length, 16);
    r.sounds.play(Sfx.blast); // louder than the quietest: plays in its place
    expect(r.played.length, 17);
    expect(r.sounds.playingNow, 16);
    r.now += 1; // they have all finished (the longest is under a second)
    r.sounds.play(Sfx.uiMove);
    expect(r.played.length, 18);
  });

  test('a one-shot counts as playing only for its own length (0.3 s if it is not known)', () async {
    expect(Sounds.lengthOf('dash.mp3'), closeTo(0.24, 0.01));
    expect(Sounds.lengthOf('round_win.mp3'), closeTo(1.54, 0.01));
    expect(Sounds.lengthOf('not_measured.mp3'), 0.3);
    final r = Rig(files: allMp3())..sounds.unlock();
    await r.sounds.preload();
    r.sounds
      ..play(Sfx.dash)
      ..play(Sfx.win);
    expect(r.sounds.playingNow, 2);
    r.now += 0.25; // the dash is over, the win tune is not
    expect(r.sounds.playingNow, 1);
    r.now += 1.3;
    expect(r.sounds.playingNow, 0);
  });

  test('every measured length matches a file in assets/audio/, and every file there is measured', () {
    final files = Directory('assets/audio').listSync().map((f) => f.uri.pathSegments.last).where((f) => (f.endsWith('.mp3') || f.endsWith('.wav')) && !f.startsWith('music_')); // (music isn't an effect)
    expect(soundLengths.keys.toSet(), files.toSet());
  });

  test('punch, block, the KO sounds, FIGHT!, win, round won and record are never skipped for the voice limit', () async {
    final must = Sfx.values.where((s) => s.mustPlay).toSet();
    expect(must, {
      Sfx.punch, Sfx.block, Sfx.koShred, Sfx.koBlast, Sfx.koBurn, Sfx.splash, Sfx.sizzle, Sfx.koPin, Sfx.koCut, //
      Sfx.fight, Sfx.win, Sfx.roundWin, Sfx.record,
    });
    final r = Rig(files: allMp3())..sounds.unlock();
    await r.sounds.preload();
    // Fill every voice with sounds louder than any of the must-plays.
    for (var i = 0; i < Sounds.maxVoices; i++) {
      r.now += 0.051; // (past the minimum gap; a burst lasts 0.84 s, so all 16 are still playing)
      r.sounds.play(Sfx.blast);
    }
    expect(r.sounds.playingNow, Sounds.maxVoices);
    r.sounds.play(Sfx.wallHit); // an ordinary quieter sound: skipped
    expect(r.files.where((f) => f.startsWith('wall_')), isEmpty);
    for (final s in must) {
      r.sounds.play(s);
    }
    final ownFiles = {for (final s in must) for (final f in s.files) '$f.mp3'};
    expect(r.files.where(ownFiles.contains).length, must.length);
    expect(r.sounds.playingNow, Sounds.maxVoices + must.length);
  });

  test('a skipped sound is told in one line with the reason (QA and dev only)', () async {
    final lines = <String>[];
    var now = 0.0;
    final sounds = Sounds(player: (_, _) async {}, loader: (_) async {}, exists: (f) async => allMp3().contains(f), clock: () => now, log: lines.add);
    await sounds.preload();
    sounds.play(Sfx.dash); // before a key press
    sounds.unlock();
    sounds.play(Sfx.dash);
    sounds.play(Sfx.dash); // too soon
    now += 1;
    sounds.silenced = true;
    sounds.play(Sfx.dash);
    sounds.silenced = false;
    sounds.toggleMute();
    sounds.play(Sfx.dash);
    sounds.toggleMute();
    for (var i = 0; i < Sounds.maxVoices; i++) {
      now += 0.051;
      sounds.play(Sfx.blast);
    }
    sounds.play(Sfx.uiMove);
    expect(lines, [
      '[sound] skipped dash: not unlocked',
      '[sound] skipped dash: minGap',
      '[sound] skipped dash: silenced',
      '[sound] skipped dash: muted',
      '[sound] skipped uiMove: voices full',
    ]);
  });

  test('skipped sounds are not told by default (nothing in the console); logSkips turns it on', () async {
    final quiet = Sounds(player: (_, _) async {}, loader: (_) async {}, exists: (_) async => false);
    expect(quiet.logSkips, isFalse);
    final lines = <String>[];
    final sounds = Sounds(player: (_, _) async {}, loader: (_) async {}, exists: (_) async => false, log: lines.add)..logSkips = false;
    sounds.play(Sfx.dash); // (not unlocked: skipped, but not told)
    expect(lines, isEmpty);
    sounds.logSkips = true; // (what the Test Lab's "Log skipped sounds" does, see test_lab_test.dart)
    sounds.play(Sfx.dash);
    expect(lines, ['[sound] skipped dash: not unlocked']);
  });

  test('pooled sounds (punch, block, land, dart, swing) play through a pool; one that fails falls back to plain play', () async {
    final r = Rig(files: allMp3(), pools: true)..sounds.unlock();
    await r.sounds.preload();
    expect(r.poolsMade.toSet(), {
      for (final s in Sfx.values)
        if (s.pooled) for (final f in s.files) '$f.mp3'
    });
    r.sounds
      ..play(Sfx.block)
      ..play(Sfx.win);
    expect(r.pooled.single.$1, startsWith('block_'));
    expect(r.played.single.$1, 'round_win.mp3'); // (the match won plays round_win.mp3)

    final broken = Rig(files: allMp3(), pools: true, brokenPools: true)..sounds.unlock();
    await broken.sounds.preload(); // never throws
    broken.sounds.play(Sfx.block);
    expect(broken.played.single.$1, startsWith('block_'));
  });

  test('a sound that fails to load or play never crashes the game', () async {
    final broken = Sounds(
      player: (file, volume) => file == ShippedSound.hit ? throw StateError('no audio') : Future.error(StateError('no audio')),
      loader: (_) => Future.error(StateError('missing file')),
      exists: (_) => Future.error(StateError('no asset list')),
      looper: (file, volume) => Future.error(StateError('no loops')),
    )..unlock();
    await broken.preload();
    broken.play(Sfx.punch); // fails straight away
    broken.play(Sfx.win); // fails later, in the background
    broken.setLoops({Sfx.saw});
    await pumpEventQueue();
  });

  test('the SOUND level multiplies every volume: LOW 0.35, MEDIUM 0.65, HIGH 1; OFF plays nothing', () async {
    final r = Rig(files: {'round_win.mp3'})..sounds.unlock();
    await r.sounds.preload();
    final heard = <double>[];
    for (final level in [SoundLevel.high, SoundLevel.medium, SoundLevel.low, SoundLevel.off]) {
      r.sounds.level = level;
      r.played.clear();
      r.now += 1;
      r.sounds.play(Sfx.win);
      heard.add(r.played.isEmpty ? 0 : r.played.single.$2);
    }
    expect(heard[0], closeTo(0.8, 1e-9));
    expect(heard[1], closeTo(0.8 * 0.65, 1e-9));
    expect(heard[2], closeTo(0.8 * 0.35, 1e-9));
    expect(heard[3], 0);
  });

  test('M mutes and un-mutes back to the last level; the menu steps OFF -> LOW -> MEDIUM -> HIGH -> OFF', () {
    final s = Rig().sounds;
    expect(s.level, SoundLevel.high); // the default: booths are noisy
    s.level = SoundLevel.medium;
    s.toggleMute();
    expect(s.muted, isTrue);
    s.toggleMute();
    expect(s.level, SoundLevel.medium);
    s.stepLevel(1);
    expect(s.level, SoundLevel.high);
    s.stepLevel(1);
    expect(s.level, SoundLevel.off);
    s.stepLevel(1);
    expect(s.level, SoundLevel.low);
    s.stepLevel(-1);
    expect(s.level, SoundLevel.off);
  });

  test('the SOUND setting is saved in rf_sound and read back; the board staff reset puts it back to HIGH', () {
    final store = MemoryScoreStore();
    final a = Rig().sounds..useStore(store);
    a.level = SoundLevel.low;
    expect(store.read('rf_sound'), 'low');
    final b = Rig().sounds..useStore(store);
    expect(b.level, SoundLevel.low);

    final view = BoardView(store);
    final t0 = DateTime(2026, 12, 16);
    for (var i = 0; i < BoardView.resetPresses; i++) {
      view.staffResetKey(t0.add(Duration(milliseconds: 100 * i)));
    }
    expect(store.read('rf_sound'), 'high');
    b.readSetting(); // (the game reads it again on its next title)
    expect(b.level, SoundLevel.high);
  });

  test('the MUSIC setting is LOW at first, saved in rf_music and read back; the booth reset puts it back to LOW', () {
    final store = MemoryScoreStore();
    final a = Rig().sounds..useStore(store);
    expect(a.music.level, MusicLevel.low);
    a.music.stepLevel(1);
    expect(store.read('rf_music'), 'medium');
    a.music.level = MusicLevel.high;
    final b = Rig().sounds..useStore(store);
    expect(b.music.level, MusicLevel.high);
    expect([for (final l in MusicLevel.values) l.factor], [0, 0.25, 0.45, 0.7]);

    final view = BoardView(store);
    final t0 = DateTime(2026, 12, 16);
    for (var i = 0; i < BoardView.resetPresses; i++) {
      view.staffResetKey(t0.add(Duration(milliseconds: 100 * i)));
    }
    expect(store.read('rf_music'), 'low');
    b.readSetting();
    expect(b.music.level, MusicLevel.low);
  });

  test('M mutes effects and music together, and un-mutes both to their last levels; SOUND: OFF leaves the music', () {
    final s = Rig().sounds..music.level = MusicLevel.medium;
    s.toggleMute();
    expect((s.level, s.music.level), (SoundLevel.off, MusicLevel.off));
    s.toggleMute();
    expect((s.level, s.music.level), (SoundLevel.high, MusicLevel.medium));
    s.level = SoundLevel.off; // the menu's SOUND: OFF
    expect(s.music.level, MusicLevel.medium);
    s.level = SoundLevel.high;
    s.music.level = MusicLevel.off; // the menu's MUSIC: OFF
    expect(s.level, SoundLevel.high);
  });

  test('missing music files: silent, no errors, and the effects still play', () async {
    final started = <String>[];
    final r = Rig(files: allMp3()); // (no music_*.mp3)
    final s = Sounds(
      player: (file, volume) async => r.played.add((file, volume)),
      loader: (_) async {},
      exists: (f) async => allMp3().contains(f),
      musicPlayer: (file, volume, from) async {
        started.add(file);
        return null;
      },
    )..unlock();
    await s.preload();
    expect(s.music.found, isEmpty);
    expect(s.music.describe(MusicTrack.menu), 'music_menu  missing (silent)');
    for (var i = 0; i < 120; i++) {
      s.music.update(1 / 60, want: MusicTrack.menu);
    }
    expect(started, isEmpty);
    expect(s.music.volumeOf(MusicTrack.menu), 0);
    s.play(Sfx.dash);
    expect(r.played.single.$1, 'dash.mp3');
  });

  test('the music files load after every effect file', () async {
    final loads = <String>[];
    final s = Sounds(
      player: (_, _) async {},
      loader: (f) async => loads.addAll(f),
      exists: (f) async => allMp3().contains(f) || f.startsWith('music_') && f.endsWith('.mp3'),
    );
    await s.preload();
    expect(loads.sublist(loads.length - 2), ['music_menu.mp3', 'music_fight.mp3']);
    expect(loads.where((f) => f.startsWith('music_')).length, 2);
  });

  test('loops: start while wanted, stop at once when not; muted, silenced (the demo) or locked: none', () async {
    final r = Rig(files: allMp3());
    await r.sounds.preload();
    r.sounds.setLoops({Sfx.saw});
    await r.settle();
    expect(r.looping, isEmpty); // before unlock
    r.sounds.unlock();
    r.sounds.setLoops({Sfx.saw, Sfx.fire});
    await r.settle();
    expect(r.looping, {'saw_loop.mp3', 'fire_loop.mp3'});
    r.sounds.setLoops({Sfx.fire});
    expect(r.looping, {'fire_loop.mp3'});
    r.sounds.toggleMute();
    expect(r.looping, isEmpty);
    r.sounds.toggleMute();
    r.sounds.setLoops({Sfx.jetpack});
    await r.settle();
    expect(r.looping, {'jetpack_loop.mp3'});
    r.sounds.silenced = true;
    expect(r.looping, isEmpty);
    r.sounds.setLoops({Sfx.jetpack});
    await r.settle();
    expect(r.looping, isEmpty);
  });

  test('a loop stopped before it had started never keeps playing', () async {
    final r = Rig(files: allMp3())..sounds.unlock();
    await r.sounds.preload();
    r.sounds.setLoops({Sfx.saw});
    r.sounds.setLoops({}); // stopped in the same frame
    await r.settle();
    expect(r.looping, isEmpty);
  });

  test('a loop with no file plays nothing (its stand-in is silent)', () async {
    final r = Rig()..sounds.unlock();
    await r.sounds.preload();
    r.sounds.setLoops({Sfx.saw});
    await r.settle();
    expect(r.looping, isEmpty);
    expect(r.sounds.isLooping(Sfx.saw), isFalse);
  });

  test('the sound board plays a loop for 2 s, even while silenced', () async {
    final r = Rig(files: allMp3())..sounds.unlock();
    await r.sounds.preload();
    r.sounds.silenced = true;
    r.sounds.play(Sfx.saw, force: true);
    r.sounds.setLoops({});
    await r.settle();
    expect(r.looping, {'saw_loop.mp3'});
    r.now += Sounds.previewLoopTime + 0.1;
    r.sounds.setLoops({});
    expect(r.looping, isEmpty);
    r.sounds.play(Sfx.punch, force: true); // a one-shot preview too
    expect(r.files.last, startsWith('punch_'));
    r.sounds.play(Sfx.punch); // (not a preview: the title stays silent)
    expect(r.files.length, 1);
  });
}
