import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';
import 'package:reflex_fighters/game/arenas.dart';

// The arena checks (arena_checks.dart): the arena builder shows them as warnings, and every arena in the game must pass them.
// (Moved here from the old generator's tests in Task 6.0.)

void main() {
  test('nothing may cut through a fan\'s drawing: a ledge, a wall or a spring (the ledge it stands on or hangs from is fine)', () {
    Arena withFan(Fan fan, {List<Ledge> ledges = const [], List<Barrier> walls = const [], List<Spring> springs = const []}) => Arena(
      id: 't',
      name: 'T',
      width: 2000,
      height: 1350,
      p1StartX: 600,
      p2StartX: 1400,
      layout: ArenaLayout(width: 2000, edgeMargin: 30, ceiling: 1230, fans: [fan], ledges: ledges, walls: walls, springs: springs),
    );
    const side = Fan(x: 40, blowsRight: true); // its guard: 115 +- 105 across, 25-235 up
    expect(
      ArenaChecks.fanOverlaps(withFan(side, ledges: const [Ledge(centreX: 120, width: 200, height: 130)])).single,
      contains('cuts through the fan'),
    );
    expect(ArenaChecks.fanOverlaps(withFan(side, ledges: const [Ledge(centreX: 120, width: 200, height: 300)])), isEmpty); // above it
    expect(
      ArenaChecks.fanOverlaps(withFan(side, walls: const [Barrier(centreX: 150, width: 30, height: 220)])).single,
      contains('the wall'),
    );
    expect(
      ArenaChecks.fanOverlaps(withFan(side, springs: const [Spring(centreX: 120)])),
      isEmpty,
    ); // under the round guard's edge, like The Desk
    expect(ArenaChecks.fanOverlaps(withFan(side, springs: const [Spring(centreX: 60)])).single, contains('spring')); // on its base
    const hanging = Fan(x: 1000, direction: FanDirection.down, height: 400, length: 400);
    expect(
      ArenaChecks.fanOverlaps(withFan(hanging, ledges: const [Ledge(centreX: 1000, width: 300, height: 400)])),
      isEmpty,
    ); // hangs from it
    expect(
      ArenaChecks.fanOverlaps(withFan(hanging, ledges: const [Ledge(centreX: 1000, width: 300, height: 360)])).single,
      contains('cuts through'),
    ); // just under it: through the guard
    for (final a in Arenas.checked) {
      expect(ArenaChecks.fanOverlaps(a), isEmpty, reason: a.id);
    }
  });

  test('the layout rules catch a narrow ledge, small gaps and an unfair start', () {
    const bad = Arena(
      id: 'bad',
      name: 'Bad',
      width: 2000,
      height: 1350,
      p1StartX: 800,
      p2StartX: 1300,
      layout: ArenaLayout(
        width: 2000,
        edgeMargin: 30,
        ceiling: 1230,
        walls: [Barrier(centreX: 500, width: 30, height: 220)],
        pits: [Pit(centreX: 1000), Pit(centreX: 1700)],
        ledges: [
          Ledge(centreX: 160, width: 150, height: 130), // narrow, and 85 px from the left wall
          Ledge(centreX: 380, width: 200, height: 130), // 45 px from the one before
          Ledge(centreX: 1200, width: 200, height: 130),
        ],
      ),
    );
    final rules = ArenaChecks.layoutRules(bad).join(' | ');
    expect(rules, contains('only 150.0 wide'));
    expect(rules, contains('85.0 px gap between the left wall'));
    expect(rules, contains('45 px gap between the ledges'));
    expect(rules, contains('too close to the wall at 500.0')); // (the ledge at 380 ends 105 px from it)
    final fair = ArenaChecks.fairness(bad).join(' | ');
    expect(fair, contains('only 500.0 px apart'));
    expect(fair, contains('the nearest pit, sea or spike wall is')); // 125 px from the left start, 225 from the right
  });

  test('every arena in the game passes the checks, The Desk included (not the ones added straight from the builder)', () {
    expect(Arenas.checked.map((a) => a.id), ['desk', 'dungeon', 'temple', 'ship', 'volcano', 'volcano2', 'harbour', 'jadesteps', 'keep', 'heronkeep', 'sphinx', 'carnival', 'chimes', 'dracula', 'dragonwall', 'marblemoon', 'ironlace', 'gladiator', 'liberty', 'coathanger', 'heroeshill', 'serpentsteps', 'cloudcity', 'candydomes', 'bosphorus', 'thundergate', 'echoes', 'windmills', 'rosecanyon', 'rootsofstone', 'riverofdawn', 'lanternpalace', 'hallofkings', 'frozentower', 'stonegiants', 'explorer', 'longship', 'sandcastle', 'tabletop', 'floatinggate', 'clayarmy', 'palaceofwinds', 'colossuscourt', 'abbeyisland', 'offbalance', 'solsticestones', 'canyonedge', 'devilsthroat', 'twelvestacks', 'whitecaldera', 'balloonvalley', 'twinspires', 'aqueductrun', 'rooftopcanal', 'needlerock', 'thirtythreearches', 'howlingtowers', 'trollstongue', 'nightmarket', 'fujimirror', 'pillarforest', 'endlesssteps', 'forestofcolumns', 'drawbridge', 'foggate', 'doublewalls', 'rialtosteps', 'thousandpools', 'threesisters', 'pillarsofthesky', 'labyrinth', 'cottonterraces', 'lostlibrary', 'fairytalecrag', 'deepgorge', 'skinnybridge', 'floatingmarket', 'windcatchers', 'paintedhill', 'crookedwharf', 'dyevats', 'ravensbridge', 'saltcathedral', 'sinkhole', 'buriedbelfry', 'desertdrawings', 'reedislands', 'woodendomes', 'grandcascade', 'valleyofthemoon', 'ovalplaza', 'stiltvillage', 'sevensteps', 'sunrisecrater', 'moonlitrampart', 'copperroofs', 'thunderfalls', 'doubledeck', 'caveoflight', 'capeofstorms', 'roundhouses', 'thatchedvalley', 'forbiddencourt', 'harbourgate', 'lostlighthouse', 'giantsstairs', 'geyserfield', 'twelveroads', 'underthevolcano']);
    expect(Arenas.builderMade, {'test001', 'treehouse', 'mall'});
    for (final a in Arenas.checked) {
      expect(ArenaChecks.problems(a), isEmpty, reason: a.id);
    }
  });

  test('the checks catch a broken arena', () {
    const broken = Arena(
      id: 'broken',
      name: 'Broken',
      width: 1600,
      height: 1350,
      p1StartX: 500,
      p2StartX: 1100,
      layout: ArenaLayout(
        width: 1600,
        edgeMargin: 30,
        ceiling: 1230,
        barriers: [Barrier(centreX: 800, width: 24, height: 200)],
        pits: [Pit(centreX: 560)],
        ledges: [Ledge(centreX: 300, width: 200, height: 400)],
      ),
    );
    final problems = ArenaChecks.problems(broken);
    expect(problems.any((p) => p.contains('no way up')), isTrue); // a ledge far too high
    expect(problems.any((p) => p.contains('near the pit')), isTrue); // a pit right by a start
    expect(problems.any((p) => p.contains('too tall to jump')), isTrue); // a tall screen between the starts
  });

  test('the play rules: each side wins 35-65% and rounds last 5-12 s on average', () {
    ArenaPlaytest stats(int left, int right, double seconds) => ArenaPlaytest()
      ..leftWins = left
      ..rightWins = right
      ..rounds = left + right
      ..fightTime = seconds * (left + right);
    expect(ArenaChecks.playProblems(stats(10, 10, 9)), isEmpty);
    expect(ArenaChecks.playProblems(stats(7, 13, 9)), isEmpty); // 35% is fine
    expect(ArenaChecks.playProblems(stats(6, 14, 9)), ['left/right wins 30/70% (want 35-65%)']);
    expect(ArenaChecks.playProblems(stats(10, 10, 13)), ['average round 13.0 s (want 5-12 s)']);
    expect(ArenaChecks.playProblems(stats(10, 10, 4)).single, contains('4.0 s'));
  });
}
