import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/sounds.dart';

void main() {
  late List<String> played;
  late Sounds sounds;

  setUp(() {
    played = [];
    sounds = Sounds(player: (file) async => played.add(file), loader: (_) async {});
  });

  test('nothing plays until the player unlocks sound with a key press', () {
    sounds.play(Sounds.hit);
    expect(played, isEmpty);
    sounds.unlock();
    sounds.play(Sounds.hit);
    expect(played, [Sounds.hit]);
  });

  test('M mutes and unmutes', () {
    sounds.unlock();
    sounds.toggleMute();
    sounds.play(Sounds.block);
    expect(played, isEmpty);
    sounds.toggleMute();
    sounds.play(Sounds.block);
    expect(played, [Sounds.block]);
  });

  test('a sound that fails to load or play never crashes the game', () async {
    final broken = Sounds(
      player: (file) => file == Sounds.hit ? throw StateError('no audio') : Future.error(StateError('no audio')),
      loader: (_) => Future.error(StateError('missing file')),
    )..unlock();
    await broken.preload();
    broken.play(Sounds.hit); // fails straight away
    broken.play(Sounds.win); // fails later, in the background
    await pumpEventQueue();
  });

  test('preloads every sound file', () async {
    final loaded = <String>[];
    await Sounds(player: (_) async {}, loader: (files) async => loaded.addAll(files)).preload();
    expect(loaded, ['hit.wav', 'block.wav', 'dash.wav', 'start.wav', 'win.wav']);
  });
}
