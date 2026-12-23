import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_themes.dart';
import 'package:reflex_fighters/game/sound_list.dart';
import 'package:reflex_fighters/game/sounds.dart';

// Task 11.1: a song for each arena theme that has a music_fight_<theme id> file, loaded when its arena comes up.

const dt = 1 / 60;

/// A track the fake engine plays: where it started from, its volume now, stopped or not.
class Playing implements MusicHandle {
  Playing(this.file, this.from, this.volume);
  final String file;
  final double from;
  double volume;
  bool stopped = false;
  @override
  void setVolume(double v) => volume = v;
  @override
  void stop() => stopped = true;
}

/// Music with a fake engine: songs load when [finish] is called for them (or at once with [instant]).
class Rig {
  Rig({Set<String> songThemes = const {'japan', 'egypt', 'brazil', 'uk', 'romania'}, this.instant = true}) {
    music = Music(
      starter: (file, volume, from) async {
        final p = Playing(file, from, volume);
        started.add(p);
        return p;
      },
      loader: (file) {
        loads.add(file);
        final c = Completer<bool>();
        pending[file] = c;
        if (instant) c.complete(true);
        return c.future;
      },
      dropper: (file) {
        dropped.add(file);
        if (on.containsKey(file)) droppedWhilePlaying.add(file);
      },
    )
      ..unlocked = true
      ..found[MusicTrack.menu] = 'music_menu.mp3'
      ..found[MusicTrack.fight] = 'music_fight.mp3';
    for (final t in songThemes) {
      music.songs[t] = 'music_fight_$t.mp3';
    }
  }

  final bool instant;
  late final Music music;
  final started = <Playing>[];
  final loads = <String>[];
  final dropped = <String>[];
  final droppedWhilePlaying = <String>[]; // (playing or fading in the engine when it was dropped)
  final pending = <String, Completer<bool>>{};

  /// The tracks playing now (not stopped), by file.
  Map<String, Playing> get on => {for (final p in started) if (!p.stopped) p.file: p};

  Future<void> run(double seconds, {MusicTrack? want = MusicTrack.fight, String? song, String? next}) async {
    for (var t = 0.0; t < seconds; t += dt) {
      music.update(dt, want: want, song: song, next: next);
      await Future<void>.delayed(Duration.zero);
    }
  }
}

void main() {
  test('an arena with a song plays it; one without plays the fight music', () async {
    final r = Rig();
    await r.run(1.5, song: 'japan');
    expect(r.on.keys, ['music_fight_japan.mp3']);
    final r2 = Rig();
    await r2.run(1.5, song: 'desk'); // (no music_fight_desk)
    expect(r2.on.keys, ['music_fight.mp3']);
    expect(r2.loads, isEmpty);
  });

  test('a song that is not ready yet: the fight music plays, then it crossfades to the song once loaded', () async {
    final r = Rig(instant: false);
    await r.run(1, song: 'egypt');
    expect(r.on.keys, ['music_fight.mp3']); // never silence
    expect(r.music.volumeOfFile('music_fight.mp3'), greaterThan(0));
    r.pending['music_fight_egypt.mp3']!.complete(true);
    await r.run(Music.fadeTime / 2, song: 'egypt');
    expect(r.on.keys.toSet(), {'music_fight.mp3', 'music_fight_egypt.mp3'}); // mid crossfade: both
    await r.run(Music.fadeTime, song: 'egypt');
    expect(r.on.keys, ['music_fight_egypt.mp3']);
  });

  test('a song that fails to load: the fight music keeps playing, nothing throws', () async {
    final r = Rig(instant: false);
    await r.run(0.5, song: 'uk');
    r.pending['music_fight_uk.mp3']!.complete(false);
    await r.run(1.5, song: 'uk');
    expect(r.on.keys, ['music_fight.mp3']);
    expect(r.music.describeSong('uk'), contains('would not load'));
    final r2 = Rig(instant: false);
    await r2.run(0.5, song: 'uk');
    r2.pending['music_fight_uk.mp3']!.completeError(StateError('no network'));
    await r2.run(1.5, song: 'uk');
    expect(r2.on.keys, ['music_fight.mp3']);
  });

  test('a late song for an arena already left does not start', () async {
    final r = Rig(instant: false);
    await r.run(0.5, song: 'brazil');
    await r.run(2, song: 'desk'); // moved on (no song there)
    r.pending['music_fight_brazil.mp3']!.complete(true);
    await r.run(2, song: 'desk');
    expect(r.on.keys, ['music_fight.mp3']);
    expect(r.started.where((p) => p.file == 'music_fight_brazil.mp3'), isEmpty);
  });

  test('another arena crossfades over the fade time; the same music twice keeps going (no restart, no dip)', () async {
    final r = Rig();
    await r.run(2, song: 'japan');
    final japan = r.on['music_fight_japan.mp3']!;
    await r.run(Music.fadeTime / 2, song: 'romania');
    expect(r.music.volumeOfFile('music_fight_japan.mp3'), closeTo(Music.fadeTime / 2 / Music.fadeTime * MusicLevel.low.factor, 0.02));
    await r.run(Music.fadeTime, song: 'romania');
    expect(japan.stopped, isTrue);
    expect(r.on.keys, ['music_fight_romania.mp3']);
    // Two arenas in a row without a song: the fight music never restarts or dips.
    await r.run(2, song: 'desk');
    final fight = r.on['music_fight.mp3']!;
    await r.run(1, song: 'dungeon');
    expect(r.on['music_fight.mp3'], same(fight));
    expect(fight.volume, closeTo(MusicLevel.low.factor, 1e-6));
    // The same song twice in a row: one start.
    await r.run(2, song: 'uk');
    await r.run(2, song: 'uk');
    expect(r.started.where((p) => p.file == 'music_fight_uk.mp3').length, 1);
  });

  test('a song coming back in the same match carries on where it was; a new match starts it over', () async {
    final r = Rig();
    await r.run(10, song: 'japan');
    final at = r.music.positionOf('music_fight_japan.mp3');
    expect(at, closeTo(10, 0.2));
    await r.run(5, song: 'egypt');
    await r.run(1, song: 'japan');
    final back = r.started.lastWhere((p) => p.file == 'music_fight_japan.mp3');
    expect(back.from, greaterThanOrEqualTo(at)); // (it played on while fading out, so a little past)
    expect(back.from, lessThan(at + Music.fadeTime + 0.1));
    await r.run(2, want: MusicTrack.menu); // the results, then a new match
    r.music.newMatch();
    await r.run(1, song: 'japan');
    expect(r.started.lastWhere((p) => p.file == 'music_fight_japan.mp3').from, 0);
  });

  test('never more than 3 songs decoded; the one used longest ago goes, never one playing or fading', () async {
    final r = Rig();
    for (final t in ['japan', 'egypt', 'brazil', 'uk', 'romania', 'japan']) {
      await r.run(0.3, song: t); // (short: the last one still fading out when the next comes)
      expect(r.music.songsHeld.length, lessThanOrEqualTo(Music.maxSongs), reason: t);
    }
    expect(r.droppedWhilePlaying, isEmpty);
    expect(r.dropped.first, 'music_fight_japan.mp3'); // the oldest first
    // While a song plays, preparing the next ones never drops it.
    await r.run(2, song: 'brazil', next: 'japan');
    await r.run(2, song: 'brazil', next: 'egypt');
    await r.run(2, song: 'brazil', next: 'uk');
    expect(r.on.keys, ['music_fight_brazil.mp3']);
    expect(r.music.songReady('brazil'), isTrue);
    expect(r.droppedWhilePlaying, isEmpty);
  });

  test('the next arena\'s song loads during this round, once this one is in', () async {
    final r = Rig(instant: false);
    await r.run(0.5, song: 'japan', next: 'egypt');
    expect(r.loads, ['music_fight_japan.mp3']); // its own first
    r.pending['music_fight_japan.mp3']!.complete(true);
    await r.run(0.5, song: 'japan', next: 'egypt');
    expect(r.loads, ['music_fight_japan.mp3', 'music_fight_egypt.mp3']);
  });

  test('menus, the title and the demo, the pause dim, the duck, MUSIC: OFF and M behave as before with a song', () async {
    final r = Rig();
    await r.run(1, want: null, song: 'japan'); // the title and its demo: none (and nothing loaded)
    expect(r.on, isEmpty);
    expect(r.loads, isEmpty);
    await r.run(1, want: MusicTrack.menu, song: 'japan');
    expect(r.on.keys, ['music_menu.mp3']);
    expect(r.loads, isEmpty);
    await r.run(2, song: 'japan');
    for (var i = 0; i < 60; i++) {
      r.music.update(dt, want: MusicTrack.fight, song: 'japan', dim: true);
    }
    expect(r.music.volumeOfFile('music_fight_japan.mp3'), closeTo(MusicLevel.low.factor * Music.dimFactor, 1e-6));
    await r.run(1, song: 'japan');
    r.music.duck(1);
    await r.run(0.1, song: 'japan');
    expect(r.music.volumeOfFile('music_fight_japan.mp3'), closeTo(MusicLevel.low.factor * Music.duckFactor, 1e-6));
    r.music.level = MusicLevel.off; // (M, or MUSIC: OFF)
    await r.run(dt, song: 'japan');
    expect(r.on, isEmpty);
    r.music.level = MusicLevel.low;
    await r.run(2, song: 'japan');
    expect(r.on.keys, ['music_fight_japan.mp3']);
  });

  test('the sound board: a line per theme, FOUND or missing; Enter previews the song', () async {
    final r = Rig(songThemes: {'japan'});
    expect(r.music.describeSong('japan'), 'music_fight_japan  music_fight_japan.mp3  FOUND');
    expect(r.music.describeSong('egypt'), 'music_fight_egypt  missing (plays the fight music)');
    r.music.previewSong('japan');
    await r.run(1, want: null);
    expect(r.on.keys, ['music_fight_japan.mp3']);
    await r.run(Music.previewTime + Music.fadeTime, want: null);
    expect(r.on, isEmpty);
  });

  test('Sounds: the songs are only looked for at start-up (in the asset list), never loaded then', () async {
    final loads = <String>[], musicLoads = <String>[];
    final s = Sounds(
      player: (_, _) async {},
      loader: (f) async => loads.addAll(f),
      exists: (f) async => f.endsWith('.mp3') && (!f.startsWith('music_fight_') || f == 'music_fight_japan.mp3' || f == 'music_fight_uk.mp3'),
      musicPlayer: (_, _, _) async => null,
      musicLoader: (f) async {
        musicLoads.add(f);
        return true;
      },
    );
    await s.preload();
    expect(s.music.songs, {'japan': 'music_fight_japan.mp3', 'uk': 'music_fight_uk.mp3'});
    expect(loads.where((f) => f.startsWith('music_fight_')), isEmpty);
    expect(musicLoads, isEmpty);
    expect([for (final t in ArenaThemes.all) if (s.music.songs.containsKey(t.id)) t.id], ['japan', 'uk']);
    expect(soundLengths, isNotEmpty); // (sound_list still imported for the lengths)
  });
}
