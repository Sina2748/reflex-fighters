import 'dart:math';

import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/gamepad.dart';
import 'package:reflex_fighters/game/key_chips.dart';
import 'package:reflex_fighters/game/leaderboard.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

import 'arena_music_test.dart' show Playing;
import 'gamepad_test.dart' show FakePad, keyDown, plugged;

// The title's CPU vs CPU demo plays music_menu_01 (looping); the menus play 02 and 03. M on the title (or Triangle / Y on
// a controller) turns the demo's music off and on without leaving the demo; the choice is kept in the browser
// (rf_demo_music) and a booth reset turns it back on. Only the demo's music: the MUSIC setting still rules over it.

const dt = 1 / 60;
const demo = 'music_menu_01.mp3';
const menuSongs = {1: demo, 2: 'music_menu_02.mp3', 3: 'music_menu_03.mp3'};

/// Music with a fake engine and every menu song.
class Rig {
  Rig({ScoreStore? store}) {
    music = Music(
      starter: (file, volume, from) async {
        final p = Playing(file, from, volume);
        started.add(p);
        return p;
      },
      loader: (file) async => true,
      random: Random(1),
    )
      ..unlocked = true
      ..found[MusicTrack.menu] = 'music_menu.mp3'
      ..found[MusicTrack.fight] = 'music_fight.mp3';
    music.menuSongs.addAll(menuSongs);
    if (store != null) music.useStore(store);
  }

  late final Music music;
  final started = <Playing>[];

  Map<String, Playing> get on => {for (final p in started) if (!p.stopped) p.file: p};

  String? get heard {
    final playing = on.values.where((p) => p.volume > 0).toList()..sort((a, b) => b.volume.compareTo(a.volume));
    return playing.firstOrNull?.file;
  }

  /// The title with its demo ([title]), or a screen wanting [want].
  Future<void> run(double seconds, {MusicTrack? want, bool title = false}) async {
    for (var t = 0.0; t < seconds; t += dt) {
      music.update(dt, want: want, demo: title);
      await Future<void>.delayed(Duration.zero);
    }
  }
}

void main() {
  test('the title demo plays music_menu_01, looping (never stopped and restarted)', () async {
    final r = Rig();
    await r.run(2, title: true);
    expect(r.heard, demo);
    final p = r.on[demo]!;
    await r.run(60, title: true);
    expect(r.on[demo], same(p));
    expect(r.music.volumeOfFile(demo), closeTo(MusicLevel.low.factor, 1e-9));
  });

  test('the menus never play 01: a key crossfades from the demo\'s 01 into 02 or 03', () async {
    final r = Rig();
    for (var i = 0; i < 20; i++) {
      await r.run(2, title: true);
      expect(r.heard, demo);
      await r.run(Music.fadeTime / 2, want: MusicTrack.menu); // (a key: the main menu)
      expect(r.music.volumeOfFile(demo), greaterThan(0)); // (crossfading out...)
      await r.run(2, want: MusicTrack.menu);
      expect(r.heard, isIn(['music_menu_02.mp3', 'music_menu_03.mp3']));
      expect(r.on.containsKey(demo), isFalse);
      await r.run(1.5, want: MusicTrack.fight);
    }
  });

  test('M (toggleDemoMusic) turns only the demo\'s music off and on; the menus and fights still play', () async {
    final r = Rig();
    await r.run(2, title: true);
    r.music.toggleDemoMusic();
    expect(r.music.demoMusicOn, isFalse);
    await r.run(Music.fadeTime + 0.1, title: true);
    expect(r.on, isEmpty);
    await r.run(2, want: MusicTrack.menu);
    expect(r.heard, isIn(['music_menu_02.mp3', 'music_menu_03.mp3'])); // (the menus don't follow it)
    await r.run(2, want: MusicTrack.fight);
    expect(r.heard, 'music_fight.mp3');
    await r.run(2, title: true);
    expect(r.on, isEmpty); // (still off back on the title)
    r.music.toggleDemoMusic();
    await r.run(2, title: true);
    expect(r.heard, demo);
  });

  test('the choice survives a reload (rf_demo_music), and a booth reset turns it back on', () async {
    final store = MemoryScoreStore();
    final r = Rig(store: store);
    expect(r.music.demoMusicOn, isTrue); // (nothing saved yet: on)
    r.music.toggleDemoMusic();
    expect(store.read(demoMusicKey), 'off');
    final reloaded = Rig(store: store); // (the page reloaded)
    expect(reloaded.music.demoMusicOn, isFalse);
    await reloaded.run(2, title: true);
    expect(reloaded.on, isEmpty);
    Music.resetSetting(store); // the booth reset (Shift+R three times)
    expect(store.read(demoMusicKey), 'on');
    reloaded.music.readSetting(); // (as the game does back on the title)
    expect(reloaded.music.demoMusicOn, isTrue);
    await reloaded.run(2, title: true);
    expect(reloaded.heard, demo);
  });

  test('nothing is loaded before the first key or click (the browser would refuse, and it must not count as failed); then the demo\'s song loads and plays', () async {
    final loads = <String>[];
    var unlocked = false;
    final started = <Playing>[];
    final music = Music(
      starter: (file, volume, from) async {
        final p = Playing(file, from, volume);
        started.add(p);
        return p;
      },
      loader: (file) async {
        loads.add(file);
        return unlocked; // (the web engine: false until the AudioContext exists)
      },
    )..found[MusicTrack.menu] = 'music_menu.mp3';
    music.menuSongs.addAll(menuSongs);
    for (var t = 0.0; t < 2; t += dt) {
      music.update(dt, demo: true);
      await Future<void>.delayed(Duration.zero);
    }
    expect(loads, isEmpty);
    unlocked = music.unlocked = true; // the first key
    for (var t = 0.0; t < 2; t += dt) {
      music.update(dt, demo: true);
      await Future<void>.delayed(Duration.zero);
    }
    expect(loads.first, demo);
    expect([for (final p in started) if (!p.stopped) p.file], [demo]);
  });

  test('MUSIC OFF silences the demo too (whatever M says)', () async {
    final r = Rig();
    await r.run(2, title: true);
    r.music.level = MusicLevel.off;
    await r.run(0.5, title: true);
    expect(r.on, isEmpty);
    r.music.level = MusicLevel.high;
    await r.run(2, title: true);
    expect(r.heard, demo);
    expect(r.music.volumeOfFile(demo), closeTo(MusicLevel.high.factor, 1e-9));
  });

  // --- In the game ---

  final musicOn = <String, Playing>{};

  FighterGame newGame() {
    plugged.clear();
    musicOn.clear();
    final all = {for (final s in Sfx.values) for (final f in s.files) '$f.mp3', 'music_menu.mp3', 'music_fight.mp3', ...menuSongs.values};
    return FighterGame(
      sounds: Sounds(
        player: (_, _) async {},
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
      await Future<void>.delayed(Duration.zero);
    }
  }

  String? heard() {
    final playing = musicOn.values.where((p) => !p.stopped && p.volume > 0).toList()..sort((a, b) => b.volume.compareTo(a.volume));
    return playing.firstOrNull?.file;
  }

  testWithGame<FighterGame>('on the title: the first key only lets the sound in (the demo\'s music starts), it doesn\'t start a game; then Enter does', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    await run(game, 1);
    expect(heard(), isNull); // (the browser hasn't let it play yet)
    game.onKeyEvent(keyDown(LogicalKeyboardKey.enter), {LogicalKeyboardKey.enter});
    expect(game.sounds.unlocked, isTrue);
    await run(game, 1.5);
    expect((game.flow.screen, game.match.demo), (Screen.title, true)); // (still the demo)
    expect(heard(), demo);
    game.onKeyEvent(keyDown(LogicalKeyboardKey.enter), {LogicalKeyboardKey.enter});
    await run(game, 0.2);
    expect(game.flow.screen, Screen.mainMenu);
    await run(game, 2);
    expect(heard(), isIn(['music_menu_02.mp3', 'music_menu_03.mp3']));
  });

  testWithGame<FighterGame>('a click lets the sound in too (the demo\'s music starts), and starts nothing', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    game.pointerDown();
    await run(game, 1.5);
    expect(game.flow.screen, Screen.title);
    expect(heard(), demo);
  });

  testWithGame<FighterGame>('M on the title turns the demo\'s music off and on, never leaving the demo; the corner hint says which; M elsewhere still mutes everything', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    game.sounds.unlock();
    await run(game, 1.5);
    expect(heard(), demo);
    expect(game.demoMusicHint, 'M  music on');
    game.onKeyEvent(keyDown(LogicalKeyboardKey.keyM), {LogicalKeyboardKey.keyM});
    await run(game, 1);
    expect((game.flow.screen, game.match.demo), (Screen.title, true));
    expect(heard(), isNull);
    expect(game.demoMusicHint, 'M  music off');
    expect(game.sounds.muted, isFalse); // (the demo's effects are untouched)
    game.onKeyEvent(keyDown(LogicalKeyboardKey.keyM), {LogicalKeyboardKey.keyM});
    await run(game, 1.5);
    expect(heard(), demo);
    // In the menus M is the old mute (everything), and the demo's setting is untouched.
    game.onKeyEvent(keyDown(LogicalKeyboardKey.enter), {LogicalKeyboardKey.enter});
    await run(game, 0.5);
    expect(game.flow.screen, Screen.mainMenu);
    game.onKeyEvent(keyDown(LogicalKeyboardKey.keyM), {LogicalKeyboardKey.keyM});
    expect(game.sounds.muted, isTrue);
    expect(game.sounds.music.demoMusicOn, isTrue);
  });

  testWithGame<FighterGame>('Triangle (Y) on the title turns the demo\'s music off and on, never leaving the demo', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    game.sounds.unlock();
    final pad = FakePad(0);
    plugged.add(pad);
    await run(game, 1.5);
    expect(heard(), demo);
    pad.press(PadButton.triangle);
    await run(game, 0.1);
    pad.release(PadButton.triangle);
    await run(game, 1);
    expect((game.flow.screen, game.match.demo), (Screen.title, true));
    expect(game.sounds.music.demoMusicOn, isFalse);
    expect(heard(), isNull);
    pad.press(PadButton.triangle);
    await run(game, 0.1);
    pad.release(PadButton.triangle);
    await run(game, 1.5);
    expect(game.sounds.music.demoMusicOn, isTrue);
    expect(heard(), demo);
    expect(game.flow.screen, Screen.title);
    // The corner hint shows the controller's button now (a pad was used last; its own symbol, Y on Xbox), and M again
    // after a key press.
    expect(game.padUsedLast, isTrue);
    expect(game.demoMusicHintParts, [const KeyPart('Triangle'), const KeyPart.text('music on')]);
    expect(game.demoMusicHint, 'Triangle  music on');
    expect(KeyChips.label('Triangle', PadStyle.xbox), 'Y');
    game.onKeyEvent(keyDown(LogicalKeyboardKey.keyM), {LogicalKeyboardKey.keyM});
    expect(game.padUsedLast, isFalse);
    expect(game.demoMusicHintParts, [const KeyPart('M'), const KeyPart.text('music off')]);
  });
}
