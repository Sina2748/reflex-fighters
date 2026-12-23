import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena_themes.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/gas.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// Task 7.7: the sounds in the real game: loops stop when they must, the demo sounds like a match, the new hooks sound.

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

/// The sounds' clock in these tests: game time, not the real clock. (A test runs many seconds of play in a
/// moment of real time, so on the real clock no sound would ever finish and the 16 voices would fill up.)
double soundTime = 0;

/// The game, with its sounds' clock moving on with every update.
class SoundTestGame extends FighterGame {
  SoundTestGame({super.sounds});

  @override
  void update(double dt) {
    soundTime += dt;
    super.update(dt);
  }
}

/// A game whose sounds record what plays, with every file of the list there (and the arena songs in [songs]).
FighterGame newGame({Set<String> songs = const {}}) {
  played.clear();
  looping.clear();
  musicStarted.clear();
  soundTime = 0;
  final all = {for (final s in Sfx.values) for (final f in s.files) '$f.mp3', 'music_menu.mp3', 'music_fight.mp3', ...songs};
  return SoundTestGame(
      sounds: Sounds(
    clock: () => soundTime,
    player: (file, volume) async => played.add(file),
    loader: (_) async {},
    exists: (f) async => all.contains(f),
    looper: (file, volume) async {
      looping.add(file);
      return () => looping.remove(file);
    },
    musicLoader: (file) async => songs.contains(file),
    musicPlayer: (file, volume, from) async {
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

  testWithGame<FighterGame>('the title screen demo plays its sound effects at the normal SOUND level while the CPUs fight', newGame, (game) async {
    await ready(game);
    // The demo's first countdown starts before sound is unlocked (so its ready.mp3 isn't heard), and a round can
    // last over 30 s: run the demo until a second countdown has started (at most 200 s of game time).
    final m = game.match;
    var countdowns = m.phase == MatchPhase.countdown ? 1 : 0;
    m.onCountdownStart = ((orig) => () {
          countdowns++;
          orig?.call();
        })(m.onCountdownStart);
    for (var t = 0.0; countdowns < 2 && t < 200; t += dt) {
      game.update(dt);
    }
    expect(countdowns, 2, reason: 'a second countdown within 200 s');
    expect(game.flow.demoRunning, isTrue);
    expect(played, containsAll(['ready.mp3', 'fight.mp3'])); // the first round's FIGHT!, the second's countdown
    expect(game.sounds.level, SoundLevel.high);
    expect(game.sounds.silenced, isFalse);
  });

  testWithGame<FighterGame>('the demo plays no win or round-won sound (real matches do)', newGame, (game) async {
    await ready(game);
    final m = game.match;
    var rounds = 0;
    m.onRoundWon = ((orig) => (int w) {
          rounds++;
          orig?.call(w);
        })(m.onRoundWon);
    var matches = 0;
    m.onMatchWon = ((orig) => () {
          matches++;
          orig?.call();
        })(m.onMatchWon);
    while (matches < 2) {
      game.update(dt);
    }
    expect(game.flow.demoRunning, isTrue);
    expect(rounds, greaterThan(2));
    expect(played, contains('fight.mp3')); // (the demo's other sounds play)
    expect(played.where((f) => f == 'round_win.mp3'), isEmpty);
  });

  testWithGame<FighterGame>('the demo plays the loops too (a fire burning), and leaving it for the menu stops them', newGame, (game) async {
    await ready(game);
    while (game.match.phase != MatchPhase.fighting) {
      game.update(dt);
    }
    expect(game.flow.demoRunning, isTrue);
    // (The CPUs steer the fighters, so the test lights a fire itself, then steps P1 out of it, away from P2.)
    game.match.trails.add(GasTrail.pouredBy(game.p1)..light());
    final x = game.p1.position.x;
    game.p1.position.x = game.p2.position.x > x ? x - 150 : x + 150;
    game.update(dt);
    await pumpEventQueue();
    expect(game.match.phase, MatchPhase.fighting);
    expect(looping, contains('fire_loop.mp3'));
    game.flow.handleKey(FlowKey.choose); // the main menu
    game.update(dt);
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

  testWithGame<FighterGame>('the round that takes the match plays round_win.mp3 once (the match-win sound), not twice back to back', newGame, (game) async {
    await ready(game);
    await fight(game);
    game.match.p1Wins = MatchController.roundsToWin - 1; // (P1 one round from the match)
    played.clear();
    game.p2.takeHit();
    while (game.match.phase != MatchPhase.matchOver) {
      game.update(dt);
    }
    run(game, 0.5);
    expect(played.where((f) => f == 'round_win.mp3').length, 1);
  });

  testWithGame<FighterGame>('menus click: move, choose, back; the SOUND line steps the level; "Sound off" shows in a match while muted', newGame, (game) async {
    await ready(game);
    game.flow.handleKey(FlowKey.choose); // the title -> the main menu
    run(game, 0.5);
    expect(played, ['ui_choose.mp3']);
    game.flow.handleKey(FlowKey.down);
    expect(played.last, 'ui_move.mp3');
    game.flow.handleKey(FlowKey.up);
    game.flow.handleKey(FlowKey.up); // (the SCREEN SHAKE line)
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
    expect(lab.shownList.length, Sfx.values.length + 2 + menuSongCount + ArenaThemes.all.length); // (the two music tracks, the three menu songs, then a song per theme)
    expect(lab.shownList[Sfx.values.length + 1].text, 'music_fight  music_fight.mp3  FOUND');
    expect([for (var i = 0; i < menuSongCount; i++) lab.shownList[Sfx.values.length + 2 + i].text], ['music_menu_01 (title demo)  missing', 'music_menu_02 (menus)  missing', 'music_menu_03 (menus)  missing']); // (this test game has none)
    expect(lab.shownList.last.text, '${songName(ArenaThemes.all.last.id)}  missing (plays the fight music)'); // (this test game has no songs)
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
    expect(musicOn, isEmpty); // none on the title
    game.flow.handleKey(FlowKey.choose); // the main menu
    run(game, 0.5);
    await pumpEventQueue();
    expect(musicOn.keys, ['music_menu.mp3']);
    final menu = musicOn['music_menu.mp3'];
    game.flow.handleKey(FlowKey.down);
    game.flow.handleKey(FlowKey.down);
    game.flow.handleKey(FlowKey.down); // (past 4 PLAYERS)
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
    game.flow.handleKey(FlowKey.up); // (past SURVIVAL and 4 PLAYERS)
    game.flow.handleKey(FlowKey.choose); // 2 PLAYERS
    run(game, Music.fadeTime + 0.1);
    await pumpEventQueue();
    expect(game.flow.screen, Screen.playing);
    expect(musicOn.keys, ['music_fight.mp3']);
    expect(menu!.stopped, isTrue);
  });

  testWithGame<FighterGame>('Task 11.1: a match in White Heron Keep plays the Japan song; the next arena\'s song is known and a new match is counted',
      () => newGame(songs: {'music_fight_japan.mp3'}), (game) async {
    await ready(game);
    expect(game.sounds.music.songs, {'japan': 'music_fight_japan.mp3'});
    game.match.pinnedArena = Arenas.byId('heronkeep'); // (as the Test Lab's Arena line: from the next round)
    final begun = game.match.matchesBegun;
    game.flow.handleKey(FlowKey.choose); // the main menu
    run(game, 0.5);
    game.flow.handleKey(FlowKey.choose); // 2 PLAYERS
    for (var i = 0; i < 6; i++) {
      run(game, 0.5);
      await pumpEventQueue();
    }
    expect(game.flow.screen, Screen.playing);
    expect(game.match.matchesBegun, greaterThan(begun)); // (the 2 PLAYERS match, after the title's demo)
    expect(game.match.upcomingArena?.id, 'heronkeep'); // (pinned: the same one next)
    expect(musicOn.keys, ['music_fight_japan.mp3']);
  });

  testWithGame<FighterGame>('the crossfade: the old track fades out while the new fades in over 0.8 s', newGame, (game) async {
    await ready(game);
    game.flow.handleKey(FlowKey.choose); // the main menu
    run(game, 1);
    await pumpEventQueue();
    final music = game.sounds.music;
    final full = MusicLevel.low.factor; // (the default level)
    expect(music.volumeOf(MusicTrack.menu), closeTo(full, 1e-9));
    expect(game.sounds.music.level, MusicLevel.low);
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
    run(game, Sounds.lengthOf('round_win.mp3') - 2 * dt); // still playing
    expect(music.volumeOf(MusicTrack.fight), closeTo(full * Music.duckFactor, 1e-9));
    run(game, 2 * dt + Music.duckBackTime / 2); // half way back
    expect(music.volumeOf(MusicTrack.fight), allOf(greaterThan(full * Music.duckFactor), lessThan(full)));
    run(game, Music.duckBackTime);
    expect(music.volumeOf(MusicTrack.fight), closeTo(full, 1e-9));
  });

  testWithGame<FighterGame>('no music on the title or its demo (its effects still play); the menu music fades in and out over 0.8 s', newGame, (game) async {
    await ready(game);
    final music = game.sounds.music;
    final full = MusicLevel.low.factor;
    run(game, 10);
    await pumpEventQueue();
    expect(game.flow.demoRunning, isTrue);
    expect(musicStarted, isEmpty); // no music...
    expect(played, contains('fight.mp3')); // ...but the demo's sound effects
    // Leaving the title for the menu: the menu music fades in.
    game.flow.handleKey(FlowKey.choose);
    game.update(dt);
    await pumpEventQueue();
    expect(music.volumeOf(MusicTrack.menu), closeTo(full * dt / Music.fadeTime, 1e-6));
    run(game, Music.fadeTime);
    expect(music.volumeOf(MusicTrack.menu), closeTo(full, 1e-9));
    // Back to the title (the demo starts again): it fades out.
    game.flow.handleKey(FlowKey.back);
    game.update(dt);
    expect(game.flow.screen, Screen.title);
    expect(music.volumeOf(MusicTrack.menu), closeTo(full * (1 - dt / Music.fadeTime), 1e-6));
    run(game, Music.fadeTime / 2);
    expect(music.volumeOf(MusicTrack.menu), closeTo(full / 2, 0.01));
    run(game, Music.fadeTime / 2 + 0.05);
    await pumpEventQueue();
    expect(music.volumeOf(MusicTrack.menu), 0);
    expect(musicOn, isEmpty);
    run(game, 5);
    await pumpEventQueue();
    expect(game.flow.demoRunning, isTrue);
    expect(musicOn, isEmpty); // (and it stays off through the demo)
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

