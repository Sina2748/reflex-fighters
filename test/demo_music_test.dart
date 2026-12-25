import 'dart:math';

import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_themes.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'arena_music_test.dart' show Playing;
import 'gamepad_test.dart' show FakePad, keyDown, plugged;

// The title's CPU vs CPU demo plays no music, only its effects (at their normal volume). M mutes everything, on the
// title too; Triangle does nothing there. Music is only loaded once the browser lets sound in (the first key or
// click): before that the web engine refuses, and that must never count as the file being broken. The menus play
// music_menu_02 and _03 (music_menu_01 was removed). The demo still moves to a new arena every round.

const dt = 1 / 60;
const menuSongs = {2: 'music_menu_02.mp3', 3: 'music_menu_03.mp3'};

void main() {
  test('music is never loaded before the first key or click (and the refusal before it doesn\'t count); then the menus play 02 or 03', () async {
    final loads = <String>[];
    var browserReady = false;
    final started = <Playing>[];
    final music = Music(
      starter: (file, volume, from) async {
        final p = Playing(file, from, volume);
        started.add(p);
        return p;
      },
      loader: (file) async {
        loads.add(file);
        return browserReady; // (the web engine: false until the AudioContext exists)
      },
      random: Random(1),
    )..found[MusicTrack.menu] = 'music_menu.mp3';
    music.menuSongs.addAll(menuSongs);
    Future<void> frames(double seconds, {MusicTrack? want}) async {
      for (var t = 0.0; t < seconds; t += dt) {
        music.update(dt, want: want);
        await Future<void>.delayed(Duration.zero);
      }
    }

    await frames(2); // the title
    await frames(2, want: MusicTrack.menu); // (a menu before any key: can't happen, but even then)
    expect(loads, isEmpty);
    browserReady = music.unlocked = true; // the first key
    await frames(2, want: MusicTrack.menu);
    expect(loads, isNotEmpty);
    expect(menuSongs.values, contains(loads.first));
    final on = [for (final p in started) if (!p.stopped && p.volume > 0) p.file];
    expect(on, hasLength(1));
    expect(menuSongs.values, contains(on.single));
    expect(music.describeMenuSong(2), contains('FOUND'));
    expect(music.describeMenuSong(2), isNot(contains('would not load')));
  });

  test('the menu songs are 02 and 03 only', () {
    expect(menuSongNumbers, [2, 3]);
    expect([for (final n in menuSongNumbers) menuSongName(n)], ['music_menu_02', 'music_menu_03']);
  });

  // --- In the game ---

  final musicOn = <String, Playing>{};
  final sfxVolumes = <String, List<double>>{};

  FighterGame newGame() {
    plugged.clear();
    musicOn.clear();
    sfxVolumes.clear();
    final all = {
      for (final s in Sfx.values) for (final f in s.files) '$f.mp3', 'music_menu.mp3', 'music_fight.mp3', ...menuSongs.values,
      for (final t in ArenaThemes.all) '${songName(t.id)}.mp3', // (every arena has its song here: none may play in the demo)
    };
    return FighterGame(
      sounds: Sounds(
        player: (file, volume) async => sfxVolumes.putIfAbsent(file, () => []).add(volume),
        loader: (_) async {},
        exists: (f) async => all.contains(f),
        musicLoader: (file) async => true,
        musicPlayer: (file, volume, from) async {
          final p = Playing(file, from, volume);
          musicOn[file] = p;
          return p;
        },
      ),
      gamepads: Gamepads(reader: () => [for (final p in plugged) p.snapshot]),
    );
  }

  Future<void> run(FighterGame game, double seconds) async {
    for (var t = 0.0; t < seconds - 1e-9; t += dt) {
      game.update(dt);
      if ((t * 60).round() % 30 == 0) await Future<void>.delayed(Duration.zero);
    }
  }

  String? heard() {
    final playing = musicOn.values.where((p) => !p.stopped && p.volume > 0).toList()..sort((a, b) => b.volume.compareTo(a.volume));
    return playing.firstOrNull?.file;
  }

  testWithGame<FighterGame>('the title demo plays no music, only its effects; the first Enter starts a game as before, and the menus play 02 or 03', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    await run(game, 1);
    expect(game.flow.demoRunning, isTrue);
    game.onKeyEvent(keyDown(LogicalKeyboardKey.enter), {LogicalKeyboardKey.enter}); // the very first key...
    expect(game.sounds.unlocked, isTrue);
    await run(game, 0.2);
    expect(game.flow.screen, Screen.mainMenu); // ...goes to the main menu, as before the demo music
    await run(game, 2);
    expect(heard(), isIn(menuSongs.values));
    // Back on the title (Esc): the music fades out and the demo plays in silence.
    game.onKeyEvent(keyDown(LogicalKeyboardKey.escape), {LogicalKeyboardKey.escape});
    await run(game, Music.fadeTime + 0.5);
    expect(game.flow.screen, Screen.title);
    sfxVolumes.clear();
    await run(game, 20);
    expect(game.flow.demoRunning, isTrue);
    expect(heard(), isNull);
    expect(sfxVolumes, isNotEmpty); // (the demo's effects play)
  });

  testWithGame<FighterGame>('the demo\'s effects play at their normal volume (the effect\'s own x the SOUND level, as in a real match)', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    game.sounds.unlock();
    await run(game, 1);
    expect(game.flow.demoRunning, isTrue);
    sfxVolumes.clear();
    game.sounds.play(Sfx.punch);
    expect(sfxVolumes.values.expand((v) => v).single, closeTo(Sfx.punch.volume * game.sounds.level.factor, 1e-9));
    // Everything the demo plays by itself, too.
    final normal = {for (final x in Sfx.values) x.volume * game.sounds.level.factor};
    sfxVolumes.clear();
    await run(game, 20);
    expect(sfxVolumes, isNotEmpty);
    for (final v in sfxVolumes.values.expand((v) => v)) {
      expect(normal.any((n) => (n - v).abs() < 1e-9), isTrue, reason: 'an effect at $v in the demo');
    }
  });

  testWithGame<FighterGame>('a click lets the sound in and starts nothing (the demo plays on, silently)', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    game.pointerDown();
    expect(game.sounds.unlocked, isTrue);
    await run(game, 1.5);
    expect(game.flow.screen, Screen.title);
    expect(heard(), isNull);
  });

  testWithGame<FighterGame>('M on the title mutes everything, as everywhere (the demo carries on, M doesn\'t open the menu); any controller button, Triangle too, opens the menu', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    game.sounds.unlock();
    await run(game, 1);
    game.onKeyEvent(keyDown(LogicalKeyboardKey.keyM), {LogicalKeyboardKey.keyM});
    await run(game, 0.5);
    expect(game.sounds.muted, isTrue);
    expect((game.flow.screen, game.match.demo), (Screen.title, true));
    game.onKeyEvent(keyDown(LogicalKeyboardKey.keyM), {LogicalKeyboardKey.keyM});
    expect(game.sounds.muted, isFalse);
    final pad = FakePad(0);
    plugged.add(pad);
    await run(game, 0.5);
    pad.press(PadButton.triangle);
    await run(game, 0.1);
    pad.release(PadButton.triangle);
    await run(game, 0.5);
    expect(game.flow.screen, Screen.mainMenu); // (any controller button opens the menu now)
    expect(game.sounds.muted, isFalse);
    expect(heard(), startsWith('music_menu')); // (the menu's music, as after any key)
  });

  testWithGame<FighterGame>('idle in the menus: back to the title, and the menu music fades out to silence', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    game.sounds.unlock();
    await run(game, 1);
    game.onKeyEvent(keyDown(LogicalKeyboardKey.enter), {LogicalKeyboardKey.enter});
    await run(game, 2);
    expect(game.flow.screen, Screen.mainMenu);
    final song = heard();
    expect(song, isIn(menuSongs.values));
    await run(game, ScreenFlow.menuIdleTime);
    expect(game.flow.screen, Screen.title);
    await run(game, Music.fadeTime + 0.2);
    expect(heard(), isNull);
  });

  // --- The demo changes arena every round ---

  /// Run the game until [rounds] more demo rounds have started, listing the arena each started in.
  Future<List<String>> demoRounds(FighterGame game, int rounds, {void Function()? each}) async {
    final seen = <String>[];
    var started = game.match.roundsStarted;
    for (var t = 0.0; seen.length < rounds; t += dt) {
      expect(t, lessThan(rounds * 90.0), reason: 'the demo should keep going');
      game.update(dt);
      each?.call();
      if (game.match.roundsStarted != started) {
        started = game.match.roundsStarted;
        seen.add(game.arena.id);
      }
      if ((t * 60).round() % 30 == 0) await Future<void>.delayed(Duration.zero);
    }
    return seen;
  }

  testWithGame<FighterGame>('over 10 demo rounds the arena changes every round, never to a retired one, and no music plays at all', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    game.sounds.unlock();
    await run(game, 2);
    final seen = await demoRounds(game, 10, each: () {
      expect(game.flow.screen, Screen.title);
    });
    expect(seen, hasLength(10));
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], isNot(seen[i - 1]), reason: 'round ${i + 1}: the same arena again');
      final list = game.match.arenas.map((a) => a.id).toList(); // (the page's shuffled order)
      expect(list.indexOf(seen[i]), (list.indexOf(seen[i - 1]) + 1) % list.length); // (the next one)
    }
    expect(seen.where(Arenas.retired.contains), isEmpty);
    await Future<void>.delayed(Duration.zero);
    expect(musicOn.values.where((p) => !p.stopped && p.volume > 0), isEmpty); // (no song, no fight music)
    expect(game.demoPinnedNote, '');
  });

  testWithGame<FighterGame>('a Test Lab arena pinned: the demo stays there every round, and QA shows "Arena pinned (Test Lab)" under DEMO', newGame, (game) async {
    await game.ready();
    game.lab.pickArena(Arenas.byId('carnival'));
    await run(game, 0.5);
    expect(game.match.demo, isTrue);
    expect(game.demoPinnedNote, 'Arena pinned (Test Lab)');
    final seen = await demoRounds(game, 4);
    expect(seen.toSet(), {'carnival'});
    game.lab.pickArena(null); // Normal (rotating)
    await run(game, 0.5);
    expect(game.demoPinnedNote, '');
  });
}
