import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/sounds.dart';

void main() {
  late List<String> played;
  late Sounds sounds;

  setUp(() {
    played = [];
    sounds = Sounds(player: (file, volume) async => played.add(file), loader: (_) async {});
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
      player: (file, volume) => file == Sounds.hit ? throw StateError('no audio') : Future.error(StateError('no audio')),
      loader: (_) => Future.error(StateError('missing file')),
    )..unlock();
    await broken.preload();
    broken.play(Sounds.hit); // fails straight away
    broken.play(Sounds.win); // fails later, in the background
    await pumpEventQueue();
  });

  test('preloads every sound file', () async {
    final loaded = <String>[];
    await Sounds(player: (file, volume) async {}, loader: (files) async => loaded.addAll(files), exists: (_) async => false)
        .preload();
    expect(loaded, ['hit.wav', 'block.wav', 'dash.wav', 'start.wav', 'win.wav']);
  });

  test('a jump plays the dash sound quietly when there is no jump.wav', () async {
    final heard = <(String, double)>[];
    final s = Sounds(
      player: (file, volume) async => heard.add((file, volume)),
      loader: (_) async {},
      exists: (_) async => false,
    );
    await s.preload();
    s
      ..unlock()
      ..playJump();
    expect(heard, [(Sounds.dash, Sounds.quietVolume)]);
  });

  test('a jump plays jump.wav once it is added to assets/audio/', () async {
    final heard = <String>[];
    final loaded = <String>[];
    final s = Sounds(
      player: (file, volume) async => heard.add(file),
      loader: (files) async => loaded.addAll(files),
      exists: (file) async => file == Sounds.jump,
    );
    await s.preload();
    s
      ..unlock()
      ..playJump();
    expect(loaded, contains(Sounds.jump));
    expect(heard, [Sounds.jump]);
  });

  test('pickup and crumple use stand-ins until pickup.wav and crumple.wav are added', () async {
    final heard = <(String, double)>[];
    final s = Sounds(player: (file, volume) async => heard.add((file, volume)), loader: (_) async {}, exists: (_) async => false);
    await s.preload();
    s
      ..unlock()
      ..playPickup()
      ..playCrumple();
    expect(heard, [(Sounds.block, Sounds.volume), (Sounds.dash, Sounds.quietVolume)]);

    final withFiles = <String>[];
    final s2 = Sounds(player: (file, volume) async => withFiles.add(file), loader: (_) async {}, exists: (_) async => true);
    await s2.preload();
    s2
      ..unlock()
      ..playPickup()
      ..playCrumple();
    expect(withFiles, [Sounds.pickup, Sounds.crumple]);
  });

  test('a throw is the dash sound played quietly; a burst is the hit sound until burst.wav is added', () async {
    final heard = <(String, double)>[];
    final s = Sounds(player: (file, volume) async => heard.add((file, volume)), loader: (_) async {}, exists: (_) async => false);
    await s.preload();
    s
      ..unlock()
      ..playThrow()
      ..playBurst();
    expect(heard, [(Sounds.dash, Sounds.quietVolume), (Sounds.hit, Sounds.volume)]);

    final withFile = <String>[];
    final s2 = Sounds(player: (file, volume) async => withFile.add(file), loader: (_) async {}, exists: (f) async => f == Sounds.burst);
    await s2.preload();
    s2
      ..unlock()
      ..playBurst();
    expect(withFile, [Sounds.burst]);
  });

  test('a dart throw is the dash sound played quietly until dart.wav is added', () async {
    final heard = <(String, double)>[];
    final s = Sounds(player: (file, volume) async => heard.add((file, volume)), loader: (_) async {}, exists: (_) async => false);
    await s.preload();
    s
      ..unlock()
      ..playDart();
    expect(heard, [(Sounds.dash, Sounds.quietVolume)]);

    final withFile = <String>[];
    final s2 = Sounds(player: (file, volume) async => withFile.add(file), loader: (_) async {}, exists: (f) async => f == Sounds.dart);
    await s2.preload();
    s2
      ..unlock()
      ..playDart();
    expect(withFile, [Sounds.dart]);
  });
}
