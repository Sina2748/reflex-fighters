import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// Task 7.7: the sounds in the real game: loops stop when they must, the demo is silent, the new hooks sound.

const dt = 1 / 60;

final played = <String>[];
final looping = <String>{};

/// A music track the fake engine is playing: its volume now, and whether it was stopped.
class FakeMusic implements MusicHandle {
  FakeMusic(this.file, this.volume);
  final String file;
  double volume;
  bool stopped = false;
  @override
  void setVolume(double v) => volume = v;
  @override
  void stop() => stopped = true;
}

final musicStarted = <FakeMusic>[];

/// The music tracks playing now (not stopped), by file.
Map<String, FakeMusic> get musicOn => {for (final m in musicStarted) if (!m.stopped) m.file: m};

/// A game whose sounds record what plays, with every file of the list there.
FighterGame newGame() {
  played.clear();
  looping.clear();
  musicStarted.clear();
  final all = {for (final s in Sfx.values) for (final f in s.files) '$f.mp3', 'music_menu.mp3', 'music_fight.mp3'};
  return FighterGame(
      sounds: Sounds(
    player: (file, volume) async => played.add(file),
    loader: (_) async {},
    exists: (f) async => all.contains(f),
    looper: (file, volume) async {
      looping.add(file);
      return () => looping.remove(file);
    },
    musicPlayer: (file, volume) async {
      final m = FakeMusic(file, volume);
      musicStarted.add(m);
      return m;
    },
  ));
}

Future<void> ready(FighterGame game) async {
  await game.ready();
  await game.sounds.preload();
  game.sounds.unlock();
}

void run(FighterGame game, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    game.update(dt);
  }
}

/// From the title into a 2 PLAYERS round, past its countdown.
Future<void> fight(FighterGame game) async {
  game.flow.handleKey(FlowKey.choose); // the title -> the main menu
  run(game, 0.5);
  game.flow.handleKey(FlowKey.choose); // 2 PLAYERS
  run(game, MatchController.countdownTime + 0.1);
  expect(game.match.phase, MatchPhase.fighting);
}

/// P1 runs a chainsaw; its loop is playing.
Future<void> runSaw(FighterGame game) async {
  game.p1.pickUpSaw();
  game.p1.input.attack = true;
  run(game, 0.2);
  await pumpEventQueue();
  expect(game.p1.sawRunning, isTrue);
  expect(looping, {'saw_loop.mp3'});
}

void main() {
  testWithGame<FighterGame>('pausing mid-saw stops the saw loop at once; resuming starts it again', newGame, (game) async {
    await ready(game);
    await fight(game);
    await runSaw(game);
    game.flow.handleKey(FlowKey.back); // pause
    game.update(dt);
    expect(game.flow.screen, Screen.paused);
    expect(looping, isEmpty);
    game.flow.handleKey(FlowKey.back); // resume
    run(game, 0.1);
    await pumpEventQueue();
    expect(looping, {'saw_loop.mp3'});
  });

  testWithGame<FighterGame>('"Still there?", the Test Lab panel, muting and leaving to the menu stop the loop too', newGame, (game) async {
    await ready(game);
    await fight(game);
    await runSaw(game);
    game.flow.handleKey(FlowKey.controls); // the controls box (frozen)
    game.update(dt);
    expect(looping, isEmpty);
    game.flow.handleKey(FlowKey.controls);
    run(game, 0.1);
    await pumpEventQueue();
    expect(looping, isNotEmpty);
    game.lab.open = true; // (the game stands still under the panel)
    game.update(dt);
    expect(looping, isEmpty);
    game.lab.open = false;
    run(game, 0.1);
    await pumpEventQueue();
    game.sounds.toggleMute();
    game.update(dt);
    expect(looping, isEmpty);
    game.sounds.toggleMute();
    run(game, 0.1);
    await pumpEventQueue();
    expect(looping, isNotEmpty);
    game.flow.handleKey(FlowKey.back); // pause...
    game.flow.handleKey(FlowKey.down);
    game.flow.handleKey(FlowKey.down);
    game.flow.handleKey(FlowKey.choose); // ...MAIN MENU
    game.update(dt);
    expect(game.flow.screen, Screen.mainMenu);
    expect(looping, isEmpty);
  });

  testWithGame<FighterGame>('the round ending stops every loop', newGame, (game) async {
    await ready(game);
    await fight(game);
    await runSaw(game);
    game.p2.takeHit(); // (the round is over)
    run(game, 0.2);
    expect(game.match.phase, isNot(MatchPhase.fighting));
    expect(looping, isEmpty);
  });

  testWithGame<FighterGame>('the title screen demo stays silent: no sound, no loop, while the CPUs fight for 30 s', newGame, (game) async {
    await ready(game);
    run(game, 30);
    expect(game.flow.demoRunning, isTrue);
    expect(played, isEmpty);
    expect(looping, isEmpty);
  });

  testWithGame<FighterGame>('a knockout plays its own sound once, over the hit: a punch shreds, the sea splashes', newGame, (game) async {
    await ready(game);
    await fight(game);
    played.clear();
    game.p2.takeHit(cause: KoCause.punch);
    game.p2.takeHit(cause: KoCause.sea); // (already down: no second KO sound)
    expect(played.where((f) => f.startsWith('ko_') || f == 'splash.mp3'), ['ko_shred.mp3']);
  });

  testWithGame<FighterGame>('a chainsaw knockout plays only ko_cut, not saw_cut', newGame, (game) async {
    await ready(game);
    await fight(game);
    played.clear();
    game.match.onSawCut?.call(game.p2); // (what the match calls when a running saw cuts a fighter)
    game.p2.takeHit(cause: KoCause.saw);
    expect(played.where((f) => f.startsWith('ko_') || f.startsWith('saw_')), ['ko_cut.mp3']);
  });

  testWithGame<FighterGame>('a jump makes a landing sound when the fighter comes down (a small step does not)', newGame, (game) async {
    await ready(game);
    await fight(game);
    played.clear();
    game.p1.input.jumpPressed = true;
    run(game, 1.5);
    expect(played, contains('jump.mp3'));
    expect(played.where((f) => f.startsWith('land_')).length, 1);
  });

  testWithGame<FighterGame>('the countdown, FIGHT! and a round won have their sounds', newGame, (game) async {
    await ready(game);
    await fight(game);
    expect(played, containsAll(['ready.mp3', 'fight.mp3']));
    played.clear();
    game.p2.takeHit();
    run(game, 0.5);
    expect(played, contains('round_win.mp3'));
  });

  testWithGame<FighterGame>('menus click: move, choose, back; the SOUND line steps the level; "Sound off" shows in a match while muted', newGame, (game) async {
    await ready(game);
    game.flow.handleKey(FlowKey.choose); // the title -> the main menu
    run(game, 0.5);
    expect(played, ['ui_choose.mp3']);
    game.flow.handleKey(FlowKey.down);
    expect(played.last, 'ui_move.mp3');
    game.flow.handleKey(FlowKey.up);
    game.flow.handleKey(FlowKey.up); // (the MUSIC line)
    game.flow.handleKey(FlowKey.up); // the SOUND line
    expect(game.flow.menuLabel(MenuItem.sound), 'SOUND: HIGH');
    game.flow.handleKey(FlowKey.left);
    expect(game.flow.menuLabel(MenuItem.sound), 'SOUND: MEDIUM');
    game.flow.handleKey(FlowKey.choose);
    expect(game.flow.menuLabel(MenuItem.sound), 'SOUND: HIGH');
    game.flow.handleKey(FlowKey.back);
    expect(played.last, 'ui_back.mp3');
    run(game, 0.5); // (the title ignores keys for a moment)
    await fight(game);
    game.sounds.toggleMute();
    game.update(dt);
    expect(game.sounds.muted, isTrue);
    bool noteShown() => game.camera.viewport.children.whereType<TextComponent>().any((t) => t.text == 'Sound off');
    expect(noteShown(), isTrue);
    game.sounds.toggleMute();
    game.update(dt);
    expect(noteShown(), isFalse);
  });

  testWithGame<FighterGame>('the Test Lab sound board lists every sound and plays the highlighted one', newGame, (game) async {
    await ready(game);
    final lab = game.lab;
    final board = lab.lines.indexWhere((l) => l.title == 'Sound board');
    expect(board, isNonNegative);
    lab.open = true;
    lab.selected = board;
    lab.lines[board].change(1); // (Enter on a switch)
    expect(lab.showSoundBoard, isTrue);
    expect(lab.shownList.length, Sfx.values.length + 2); // (the two music tracks at the bottom)
    expect(lab.shownList.last.text, 'music_fight  music_fight.mp3  FOUND');
    expect(lab.shownList.first.text, startsWith('swing  swing_1.mp3, swing_2.mp3  FOUND'));
    lab.soundSelected = Sfx.punch.index;
    lab.shownList[lab.soundSelected].run(0);
    expect(played.last, startsWith('punch_'));
  });

  // --- Task 7.8: music ---

  testWithGame<FighterGame>('the menus play the menu music, a match the fight music; menu to menu keeps it going', newGame, (game) async {
    await ready(game);
    run(game, 1);
    await pumpEventQueue();
    expect(musicOn.keys, ['music_menu.mp3']); // on the title (sound unlocked)
    final menu = musicOn['music_menu.mp3'];
    game.flow.handleKey(FlowKey.choose); // the main menu
    run(game, 0.5);
    game.flow.handleKey(FlowKey.down);
    game.flow.handleKey(FlowKey.down);
    game.flow.handleKey(FlowKey.choose); // HOW TO PLAY
    run(game, 0.5);
    expect(game.flow.screen, Screen.howToPlay);
    await pumpEventQueue();
    expect(musicOn['music_menu.mp3'], same(menu)); // not restarted
    expect(musicStarted.length, 1);
    game.flow.handleKey(FlowKey.back);
    run(game, 0.5);
    game.flow.handleKey(FlowKey.up);
    game.flow.handleKey(FlowKey.up);
    game.flow.handleKey(FlowKey.choose); // 2 PLAYERS
    run(game, Music.fadeTime + 0.1);
    await pumpEventQueue();
    expect(game.flow.screen, Screen.playing);
    expect(musicOn.keys, ['music_fight.mp3']);
    expect(menu!.stopped, isTrue);
  });

  testWithGame<FighterGame>('the crossfade: the old track fades out while the new fades in over 0.8 s', newGame, (game) async {
    await ready(game);
    run(game, 1);
    await pumpEventQueue();
    final music = game.sounds.music;
    final full = MusicLevel.low.factor; // (the default level)
    expect(music.volumeOf(MusicTrack.menu), closeTo(full, 1e-9));
    expect(game.sounds.music.level, MusicLevel.low);
    game.flow.handleKey(FlowKey.choose);
    run(game, 0.5);
    game.flow.handleKey(FlowKey.choose); // 2 PLAYERS
    game.update(dt);
    await pumpEventQueue();
    // The start: the menu music still almost full, the fight music just coming in.
    expect(music.volumeOf(MusicTrack.menu), closeTo(full * (1 - dt / Music.fadeTime), 1e-6));
    expect(music.volumeOf(MusicTrack.fight), closeTo(full * dt / Music.fadeTime, 1e-6));
    expect(musicOn.length, 2); // (both, only during the crossfade)
    run(game, Music.fadeTime / 2 - dt);
    expect(music.volumeOf(MusicTrack.menu), closeTo(full / 2, 0.01));
    expect(music.volumeOf(MusicTrack.fight), closeTo(full / 2, 0.01));
    run(game, Music.fadeTime / 2 + 0.05);
    await pumpEventQueue();
    // The end: only the fight music, at its full level.
    expect(music.volumeOf(MusicTrack.menu), 0);
    expect(music.volumeOf(MusicTrack.fight), closeTo(full, 1e-9));
    expect(musicOn.keys, ['music_fight.mp3']);
    expect(musicOn['music_fight.mp3']!.volume, closeTo(full, 1e-9));
  });

  testWithGame<FighterGame>('pausing drops the fight music to 30% (it keeps playing); resuming brings it back', newGame, (game) async {
    await ready(game);
    await fight(game);
    run(game, 1);
    await pumpEventQueue();
    final full = game.sounds.music.volumeOf(MusicTrack.fight);
    expect(full, closeTo(MusicLevel.low.factor, 1e-9));
    game.flow.handleKey(FlowKey.back); // pause
    run(game, Music.dimTime + 0.05);
    expect(game.flow.screen, Screen.paused);
    expect(musicOn['music_fight.mp3']!.volume, closeTo(full * Music.dimFactor, 1e-9));
    game.flow.handleKey(FlowKey.back); // resume
    run(game, Music.dimTime + 0.05);
    expect(musicOn['music_fight.mp3']!.volume, closeTo(full, 1e-9));
  });

  testWithGame<FighterGame>('the music ducks to 40% while win plays, then comes back over 0.3 s', newGame, (game) async {
    await ready(game);
    await fight(game);
    run(game, 1);
    await pumpEventQueue();
    final music = game.sounds.music;
    final full = music.volumeOf(MusicTrack.fight);
    game.sounds.play(Sfx.win);
    game.update(dt);
    expect(music.volumeOf(MusicTrack.fight), closeTo(full * Music.duckFactor, 1e-9));
    run(game, Sounds.lengthOf('win.mp3') - 2 * dt); // still playing
    expect(music.volumeOf(MusicTrack.fight), closeTo(full * Music.duckFactor, 1e-9));
    run(game, 2 * dt + Music.duckBackTime / 2); // half way back
    expect(music.volumeOf(MusicTrack.fight), allOf(greaterThan(full * Music.duckFactor), lessThan(full)));
    run(game, Music.duckBackTime);
    expect(music.volumeOf(MusicTrack.fight), closeTo(full, 1e-9));
  });

  testWithGame<FighterGame>('the title music fades out after 30 s with no key; a key brings it back', newGame, (game) async {
    await ready(game);
    run(game, Music.titleIdleTime - 1);
    await pumpEventQueue();
    expect(game.flow.screen, Screen.title);
    expect(musicOn.keys, ['music_menu.mp3']);
    run(game, 1 + Music.fadeTime + 0.1);
    await pumpEventQueue();
    expect(musicOn, isEmpty);
    expect(game.sounds.music.volumeOf(MusicTrack.menu), 0);
    game.sounds.unlock(); // (what every key press does)
    run(game, Music.fadeTime + 0.1);
    await pumpEventQueue();
    expect(musicOn.keys, ['music_menu.mp3']);
  });

  testWithGame<FighterGame>('nothing plays before the first key press', newGame, (game) async {
    await game.ready();
    await game.sounds.preload();
    run(game, 3);
    await pumpEventQueue();
    expect(musicStarted, isEmpty);
  });

  testWithGame<FighterGame>('the sound board plays a music track for 5 s, then fades it out', newGame, (game) async {
    await ready(game);
    await fight(game);
    game.sounds.music.preview(MusicTrack.menu);
    run(game, Music.fadeTime + 0.1);
    await pumpEventQueue();
    expect(musicOn.keys, ['music_menu.mp3']); // (the fight music made way)
    run(game, Music.previewTime);
    await pumpEventQueue();
    expect(musicOn.keys, ['music_fight.mp3']);
  });
}

