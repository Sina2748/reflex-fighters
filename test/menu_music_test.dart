import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'arena_music_test.dart' show Playing, dt;

// The menu music: music_menu_02 and _03 (01 is the title demo's, see demo_music_test.dart). Each time the menu music
// starts, one of them at random, never the same one twice in a row; it keeps playing (looping) while the menus stay.
// Loaded on demand (the next one ahead). The old music_menu.mp3 plays only if neither can.

const songs = {1: 'music_menu_01.mp3', 2: 'music_menu_02.mp3', 3: 'music_menu_03.mp3'};

/// The two the menus play (01 is the demo's).
const menuOnly = {'music_menu_02.mp3', 'music_menu_03.mp3'};

/// Music with a fake engine; the menu songs [have] (number -> file); [fails]: those that won't load.
class Rig {
  Rig({Map<int, String> have = songs, Set<String> fails = const {}, int seed = 1}) {
    music = Music(
      starter: (file, volume, from) async {
        final p = Playing(file, from, volume);
        started.add(p);
        return p;
      },
      loader: (file) async {
        loads.add(file);
        return !fails.contains(file);
      },
      dropper: dropped.add,
      random: Random(seed),
    )
      ..unlocked = true
      ..found[MusicTrack.menu] = 'music_menu.mp3'
      ..found[MusicTrack.fight] = 'music_fight.mp3';
    music.menuSongs.addAll(have);
    music.songs['japan'] = 'music_fight_japan.mp3';
  }

  late final Music music;
  final started = <Playing>[];
  final loads = <String>[];
  final dropped = <String>[];

  /// The tracks playing now (not stopped), by file.
  Map<String, Playing> get on => {for (final p in started) if (!p.stopped) p.file: p};

  /// The loudest track playing now (what you hear).
  String? get heard {
    final playing = on.values.where((p) => p.volume > 0).toList()..sort((a, b) => b.volume.compareTo(a.volume));
    return playing.firstOrNull?.file;
  }

  Future<void> run(double seconds, {MusicTrack? want, String? song}) async {
    for (var t = 0.0; t < seconds; t += dt) {
      music.update(dt, want: want, song: song);
      await Future<void>.delayed(Duration.zero);
    }
  }
}

void main() {
  test('over 50 starts of the menu music, both menu songs (02 and 03) play, never the same one twice in a row, never the demo\'s 01', () async {
    for (final seed in [1, 2, 3]) {
      final r = Rig(seed: seed);
      await r.run(0.5); // (the title: no music)
      final picks = <String>[];
      for (var i = 0; i < 50; i++) {
        await r.run(2, want: MusicTrack.menu); // the menus...
        picks.add(r.heard!);
        expect(r.heard, r.music.menuSongNow);
        await r.run(1.5, want: MusicTrack.fight, song: 'japan'); // ...a match (or the title: no music)
        if (i.isEven) await r.run(1, want: null);
      }
      expect(picks.toSet(), menuOnly, reason: 'seed $seed');
      for (var i = 1; i < picks.length; i++) {
        expect(picks[i], isNot(picks[i - 1]), reason: 'seed $seed, start ${i + 1}: the same one twice in a row');
      }
    }
  });

  test('staying in the menus, it keeps playing the same song (looping), whatever the screen', () async {
    final r = Rig();
    await r.run(2, want: MusicTrack.menu);
    final song = r.heard;
    expect(menuOnly, contains(song));
    final p = r.on[song]!;
    await r.run(60, want: MusicTrack.menu); // (main menu, How to Play, leaderboard, results...: all the menu music)
    expect(r.heard, song);
    expect(r.on[song], same(p)); // (never stopped and started again)
  });

  test('it changes when the menu music starts again: after a match, and after the title', () async {
    final r = Rig();
    await r.run(2, want: MusicTrack.menu);
    final first = r.heard;
    await r.run(2, want: MusicTrack.fight);
    await r.run(2, want: MusicTrack.menu);
    final second = r.heard;
    expect(second, isNot(first));
    await r.run(2); // (the title: none)
    await r.run(2, want: MusicTrack.menu);
    expect(r.heard, isNot(second));
  });

  test('loaded on demand: not all three at the start, only the one about to play (and the next one, ahead)', () async {
    final r = Rig();
    expect(r.loads, isEmpty);
    await r.run(1); // the title: the first one is loaded ahead
    expect(r.loads, hasLength(1));
    await r.run(2, want: MusicTrack.menu);
    expect(r.heard, r.loads.first); // (the one loaded ahead plays at once)
    expect(r.loads, hasLength(1));
    await r.run(1, want: MusicTrack.fight);
    expect(r.loads, hasLength(2)); // (the next one, loaded during the fight)
  });

  test('the old music_menu.mp3 plays if neither menu song is there, or neither will load', () async {
    final none = Rig(have: const {});
    await none.run(2, want: MusicTrack.menu);
    expect(none.heard, 'music_menu.mp3');
    final broken = Rig(fails: menuOnly);
    await broken.run(3, want: MusicTrack.menu);
    expect(broken.heard, 'music_menu.mp3');
    await broken.run(2, want: MusicTrack.fight);
    await broken.run(3, want: MusicTrack.menu);
    expect(broken.heard, 'music_menu.mp3');
    // One that won't load: the other plays every time (the demo's 01 never stands in).
    final one = Rig(fails: {'music_menu_02.mp3'});
    final picks = <String?>[];
    for (var i = 0; i < 10; i++) {
      await one.run(2, want: MusicTrack.menu);
      picks.add(one.heard);
      await one.run(1.5, want: MusicTrack.fight);
    }
    expect(picks.toSet(), {'music_menu_03.mp3'});
    final onlyDemo = Rig(have: const {1: 'music_menu_01.mp3'});
    await onlyDemo.run(2, want: MusicTrack.menu);
    expect(onlyDemo.heard, 'music_menu.mp3');
  });

  test('the rest is as before: MUSIC OFF silences it, the fight crossfades in, a pause dims, a big sound ducks it', () async {
    final r = Rig();
    await r.run(2, want: MusicTrack.menu);
    final song = r.heard!;
    final full = r.music.volumeOfFile(song);
    expect(full, closeTo(MusicLevel.low.factor, 1e-9));
    r.music.duck(1);
    await r.run(0.2, want: MusicTrack.menu);
    expect(r.music.volumeOfFile(song), closeTo(full * Music.duckFactor, 1e-9));
    await r.run(Music.fadeTime / 2, want: MusicTrack.fight);
    expect(r.music.volumeOfFile(song), greaterThan(0)); // (crossfading out...)
    expect(r.music.volumeOf(MusicTrack.fight), greaterThan(0)); // (...into the fight music)
    await r.run(Music.fadeTime, want: MusicTrack.fight);
    expect(r.on.containsKey(song), isFalse);
    r.music.level = MusicLevel.off;
    await r.run(1, want: MusicTrack.menu);
    expect(r.on, isEmpty);
  });
}
