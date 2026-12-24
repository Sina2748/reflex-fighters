import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arena.dart';
import 'package:reflex_fighters/game/arena_checks.dart';
import 'package:reflex_fighters/game/arena_playtest.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/bomb.dart';
import 'package:reflex_fighters/game/controls.dart';
import 'package:reflex_fighters/game/cpu.dart';
import 'package:reflex_fighters/game/dart.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/gas.dart';
import 'package:reflex_fighters/game/hazards.dart';
import 'package:reflex_fighters/game/ledge_graph.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/pickup.dart';

// Sea on the ground floor: falling in is a KO (walking, landing, shoved,
// blown), things that land in it float and sink, mines aren't set down on the
// floor over it (on a ledge above it they are), the CPU keeps out of it, and the arena checks keep it fair.

const dt = 1 / 60;
const floor = 600.0;

/// Solid floor from 0 to 500, sea from 500 to 900, an island from 900 to 1280.
const sea = Sea(fromX: 500, toX: 900);
const shore = ArenaLayout(sea: [sea]);

Fighter make(double x, {ArenaLayout layout = shore, Hazards? hazards, bool facingRight = true}) => Fighter(
    color: const Color(0xFF000000),
    input: PlayerInput(),
    facingRight: facingRight,
    startPosition: Vector2(x, floor),
    arena: layout)
  ..hazards = hazards;

void run(Fighter f, Hazards h, double seconds, {Fighter? other, void Function()? each}) {
  final o = other ?? make(f.position.x < 640 ? 1200 : 80, layout: f.arena);
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    each?.call();
    h.update(dt);
    f.step(dt, o);
  }
}

/// A 2 PLAYERS match in [layout] with fighters at [x1] and [x2], skipped to "FIGHT!".
MatchController fight(double x1, double x2, {ArenaLayout layout = shore}) {
  final m = MatchController(make(x1, layout: layout), make(x2, layout: layout, facingRight: false), random: Random(1))
    ..start(GameMode.twoPlayer);
  for (var t = 0.0; t < MatchController.countdownTime + dt; t += dt) {
    m.update(dt);
  }
  return m;
}

/// The game's arenas with sea (or lava) on the floor.
final seaArenas = [for (final a in Arenas.checked) if (a.layout.sea.isNotEmpty) a]; // (the hand-made ones: not those added straight from the builder)

void main() {
  group('the recipe', () {
    test('sea is stretches of the floor; the solid floor is what is left', () {
      expect(shore.seaUnder(700), sea);
      expect((shore.seaUnder(500), shore.seaUnder(900), shore.seaUnder(400)), (null, null, null)); // (its edges are still land)
      expect(shore.solidFloor, [(0.0, 500.0), (900.0, 1280.0)]);
      expect(const ArenaLayout().solidFloor, [(0.0, 1280.0)]);
      expect(const ArenaLayout(sea: [Sea(fromX: 0, toX: 300)]).solidFloor, [(300.0, 1280.0)]);
    });

    test('an arena writes its sea and lava stretches as JSON pieces, and reads them back', () {
      final a = Arena.volcano;
      final text = a.toJsonText();
      expect(text, contains('{"kind":"lava","from":'));
      expect(Arena.parse(text).layout.sea.every((w) => w.lava), isTrue);
      expect(Arena.ship.toJsonText(), contains('{"kind":"sea","from":'));
    });

    test('one arena can have both a sea and a lava stretch, and falling into either is a KO', () {
      const both = ArenaLayout(sea: [Sea(fromX: 200, toX: 400), Sea(fromX: 800, toX: 1000, lava: true)]);
      final h = Hazards(both);
      for (final (x, lava) in [(300.0, false), (900.0, true)]) {
        final f = make(x, layout: both, hazards: h);
        run(f, h, dt);
        expect((f.state, f.koCause, f.fellInSea), (FighterState.defeated, KoCause.sea, true), reason: 'x $x');
        expect(both.seaUnder(x)!.lava, lava);
        expect(ArenaPlaytest.endingName(KoCause.sea, both, x), lava ? 'lava' : 'sea');
      }
    });
  });

  group('falling in is a KO', () {
    test('walking in', () {
      final h = Hazards(shore);
      final f = make(450, hazards: h)..input.right = true;
      run(f, h, 1);
      expect((f.state, f.koCause, f.fellInSea), (FighterState.defeated, KoCause.sea, true));
      expect(f.position.x, greaterThan(500));
    });

    test('landing in, from a jump', () {
      final h = Hazards(shore);
      final f = make(420, hazards: h)
        ..input.right = true
        ..input.jumpPressed = true;
      var flewOver = false;
      run(f, h, 1.5, each: () => flewOver |= f.isAirborne && sea.isOver(f.position.x));
      expect(flewOver, isTrue);
      expect((f.state, f.fellInSea), (FighterState.defeated, true));
    });

    test('being shoved in', () {
      const gap = Fighter.bodyWidth + 40;
      final m = fight(300, 300 + gap);
      m.p1.input.dashPressed = true;
      for (var t = 0.0; t < 1; t += dt) {
        m.update(dt);
      }
      expect((m.p2.state, m.p2.fellInSea), (FighterState.defeated, true));
      expect((m.phase, m.lastRoundWinner), (MatchPhase.roundOver, 1));
    });

    test('being blown in by a fan', () {
      const windy = ArenaLayout(sea: [sea], fans: [Fan(x: 40, blowsRight: true)]);
      final h = Hazards(windy)..fanMode = FanMode.alwaysLeft;
      final f = make(420, layout: windy, hazards: h);
      run(f, h, 1.5);
      expect((f.state, f.fellInSea), (FighterState.defeated, true));
    });

    test('standing on solid floor (an island too) or on a ledge over the water is safe', () {
      const bridge = Ledge(centreX: 700, width: 520, height: 140);
      const layout = ArenaLayout(sea: [sea], ledges: [bridge]);
      final h = Hazards(layout);
      for (final x in [100.0, 499.0, 901.0, 1200.0]) {
        final f = make(x, layout: layout, hazards: h);
        run(f, h, 0.5);
        expect(f.state, isNot(FighterState.defeated), reason: '$x');
      }
      final onBridge = make(700, layout: layout, hazards: h)..position.y = floor - bridge.height;
      run(onBridge, h, 0.5);
      expect(onBridge.state, isNot(FighterState.defeated));
      expect(onBridge.standingLedge, bridge);
    });

    test('both falling in on the same frame is a draw', () {
      const two = ArenaLayout(sea: [Sea(fromX: 0, toX: 400), Sea(fromX: 880, toX: 1280)]);
      final m = fight(520, 760, layout: two);
      m.p1.input.left = true;
      m.p2.input.right = true;
      while (m.phase == MatchPhase.fighting) {
        m.update(dt);
      }
      expect((m.lastRoundWinner, m.p1.fellInSea, m.p2.fellInSea), (0, true, true));
      expect(m.banner, 'DOUBLE KO! DRAW');
    });

    test('the Test Lab can switch the sea off; a lava sea ends the round as "lava"', () {
      final h = Hazards(shore)..seaOn = false;
      final f = make(450, hazards: h)..input.right = true;
      run(f, h, 0.5);
      expect(f.state, isNot(FighterState.defeated));
      expect(ArenaPlaytest.endingName(KoCause.sea, shore, (sea.fromX + sea.toX) / 2), 'sea');
      const lavaLake = Sea(fromX: 600, toX: 1000, lava: true);
      expect(ArenaPlaytest.endingName(KoCause.sea, const ArenaLayout(sea: [lavaLake]), 800), 'lava');
    });
  });

  group('things that fall in', () {
    test('a dart that lands in the sea floats for 1 s, then sinks and is gone', () {
      final thrower = make(300, facingRight: true); // it lands ~537 px away, in the water
      final d = Dart.thrownBy(thrower);
      while (!d.landed) {
        d.update(dt);
      }
      expect((d.inSea, sea.isOver(d.x)), (true, true));
      for (var t = 0.0; t < Dart.floatTime - 0.05; t += dt) {
        d.update(dt);
      }
      expect((d.done, d.sunk), (false, 0.0)); // still floating
      d.update(0.2);
      expect(d.sunk, greaterThan(0)); // sinking
      d.update(Dart.sinkTime);
      expect(d.done, isTrue);
      // On solid floor it lies there the usual time and isn't "in the sea".
      final dry = Dart.thrownBy(make(1000, facingRight: true));
      while (!dry.landed) {
        dry.update(dt);
      }
      expect(dry.inSea, isFalse);
    });

    test('a bomb that lands in the sea fizzles out: no blast, it floats, then sinks', () {
      final b = Bomb.thrownBy(make(300, facingRight: true), hold: Bomb.holdFor(384)); // lands ~384 px ahead, in the water
      expect(b.landsInSea, isTrue);
      var burst = false;
      for (var t = 0.0; t < 3; t += dt) {
        burst |= b.update(dt);
      }
      expect((burst, b.inSea, b.sunkAway), (false, true, true));
      expect(Bomb.thrownBy(make(1100, facingRight: true), hold: Bomb.holdFor(384)).landsInSea, isFalse); // (bounced off the wall: on the island)
    });

    test('in a match, the fizzled bomb knocks nobody out and is cleared away', () {
      final m = fight(300, 920); // P2 on the island, right by where the bomb comes down
      m.p1.holdsBomb = true;
      m.p1.input.attackPressed = true;
      for (var t = 0.0; t < 3 && m.phase == MatchPhase.fighting; t += dt) {
        m.update(dt);
      }
      expect([m.p1.koCause, m.p2.koCause], [null, null]);
      expect(m.bomb, isNull);
    });

    test('items never appear over the sea', () {
      for (var i = 0; i < 40; i++) {
        final item = StickPickup(random: Random(i));
        final a = make(100), b = make(1200);
        for (var t = 0.0; t < 6 && !item.onFloor; t += dt) {
          item.update(dt, [a, b], arena: shore);
        }
        expect(item.onFloor, isTrue);
        expect(shore.seaUnder(item.x!), isNull, reason: 'seed $i at ${item.x}');
      }
    });

    test('gasoline is never poured on the water (only the moment someone falls in)', () {
      final f = make(450);
      final trail = GasTrail.pouredBy(f);
      f.position.x = 600; // over the water
      trail.pourAt(f);
      expect(trail.segments.every((s) => s.right < 500 + GasTrail.puddleWidth), isTrue);
    });
  });

  group('mines', () {
    test('on the floor over the sea one can\'t be set down: refused, with a little shake; on a ledge above it, it goes down', () {
      const bridge = Ledge(centreX: 700, width: 520, height: 140);
      const layout = ArenaLayout(sea: [sea], ledges: [bridge]);
      final h = Hazards(layout);
      final f = make(700, layout: layout, hazards: h); // (on the floor, in the water: the moment before falling in)
      var refused = 0;
      f
        ..onMineRefused = (() => refused++)
        ..pickUpMine()
        ..input.attackPressed = true;
      expect(f.canSetMineHere, isFalse);
      run(f, h, dt);
      expect((f.placedMine, refused), (false, 1)); // (then it falls in: the KO empties the pack)
      expect(f.mineRefusedLeft, greaterThan(0));
      // On the ledge above the water it goes down as usual...
      final e = make(700, layout: layout, hazards: h)..position.y = floor - bridge.height;
      e
        ..pickUpMine()
        ..input.attackPressed = true;
      run(e, h, dt);
      expect((e.minesLeft, e.placedMine), (Fighter.minesPerPack - 1, true));
      // ...and over solid floor.
      final g = make(200, layout: layout, hazards: h)
        ..pickUpMine()
        ..input.attackPressed = true;
      run(g, h, dt);
      expect((g.minesLeft, g.placedMine), (Fighter.minesPerPack - 1, true));
    });
  });

  group('the CPU', () {
    test('treats the sea like a pit it can\'t jump: it stops at the edge, always (no "notice" chance)', () {
      final h = Hazards(shore);
      final me = make(300, hazards: h);
      final brain = CpuBrain(const CpuLevel(reactionTime: 0.05, blockChance: 0, attackRange: 100, aggression: 1, noticeChance: 0),
          random: Random(1));
      for (var t = 0.0; t < 3; t += dt) {
        brain.travel(me, 1100, null);
        brain.guardPits(me);
        h.update(dt);
        me.step(dt, make(1250));
      }
      expect(me.state, isNot(FighterState.defeated));
      expect(me.position.x, lessThan(500));
    });

    test('the ledge graph treats each island as a level; the way across the water is over a bridge', () {
      const bridge = Ledge(centreX: 700, width: 560, height: 140); // 420-980: over land at both ends
      const layout = ArenaLayout(sea: [sea], ledges: [bridge]);
      final g = LedgeGraph(layout);
      expect(g.islands.map((i) => (i.left, i.right)), [(0.0, 500.0), (900.0, 1280.0)]);
      final (left, right) = (g.islandAt(100)!, g.islandAt(1000)!);
      expect(g.route(left, right)!.map((m) => m.to), [bridge, right]);
      const short = Ledge(centreX: 600, width: 300, height: 140); // 450-750: the right end drops into the water
      final h = LedgeGraph(const ArenaLayout(sea: [sea], ledges: [short]));
      expect((h.walkOffIntoSea(short, left: false), h.canWalkOff(short, left: false)), (true, false));
      expect(h.route(h.islandAt(100), h.islandAt(1000)), isNull);
    });

    test('never falls in the sea in 50 walks across the world', () {
      var walks = 0, reached = 0;
      for (final a in seaArenas) {
        final graph = LedgeGraph.of(a.layout);
        final places = <(double, Ledge?)>[
          for (final i in graph.islands) (i.centreX, null),
          for (final l in a.layout.ledges) (l.centreX, l),
        ];
        final r = Random(Arenas.all.indexOf(a) + 1);
        for (var i = 0; i < 13 && walks < 50; i++, walks++) { // (13 in each of the 4 sea arenas)
          final h = Hazards(a.layout);
          final from = i.isEven ? a.p1StartX : a.p2StartX;
          final me = Fighter(
              color: const Color(0xFF000000),
              input: PlayerInput(),
              facingRight: true,
              startPosition: Vector2(from, a.floorY),
              arena: a.layout)
            ..hazards = h;
          final other = Fighter(
              color: const Color(0xFF000000),
              input: PlayerInput(),
              facingRight: false,
              startPosition: Vector2(i.isEven ? a.p2StartX : a.p1StartX, a.floorY),
              arena: a.layout);
          final (x, ledge) = places[r.nextInt(places.length)];
          final brain = CpuBrain(CpuLevel.forOpponent(1), random: Random(i));
          var there = false;
          for (var t = 0.0; t < 15 && !there; t += dt) {
            brain.travel(me, x, ledge);
            brain.guardPits(me);
            h.update(dt);
            me.step(dt, other);
            there = !me.isAirborne && me.standingLedge == ledge && (me.position.x - x).abs() < 60;
            expect(me.fellInSea, isFalse, reason: '${a.name}: from $from to $x ${ledge?.height ?? 'floor'}');
          }
          if (there) reached++;
        }
      }
      expect(walks, 50);
      // (And it gets there, nearly always. Since Task 6.0 these are the game's own sea arenas, not generated ones:
      // a few trips up to the Temple's and the Volcano's highest ledges take it longer than the 15 s allowed.)
      expect(reached, greaterThanOrEqualTo(40));
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('the checks', () {
    Arena arena(ArenaLayout layout, {double p1 = 300, double p2 = 1000}) => Arena(
        id: 'test',
        name: 'Test',
        width: layout.width,
        height: 720,
        layout: layout,
        p1StartX: p1,
        p2StartX: p2);

    test('each rule says what is wrong', () {
      // An island under 300 wide.
      expect(ArenaChecks.seaProblems(arena(const ArenaLayout(sea: [Sea(fromX: 500, toX: 700), Sea(fromX: 900, toX: 1100)]))).join(),
          contains('the solid floor from 700.0 to 900.0 is only 200.0 wide'));
      // A start too close to the water.
      expect(ArenaChecks.seaProblems(arena(shore, p1: 400, p2: 1150)), contains('start 400.0 is only 100 px from the sea at 500.0-900.0'));
      // A walk-off into the sea.
      const short = Ledge(centreX: 340, width: 280, height: 140); // 200-480: walking off its right end lands right at the water
      expect(ArenaChecks.seaProblems(arena(const ArenaLayout(sea: [sea], ledges: [short]), p1: 100, p2: 1150)).join(' | '),
          contains('lands right at the water'));
      const over = Ledge(centreX: 600, width: 300, height: 140); // 450-750
      expect(ArenaChecks.seaProblems(arena(const ArenaLayout(sea: [sea], ledges: [over]), p1: 100, p2: 1150)).join(' | '),
          contains('right end of x 600.0 h 140.0 drops into the sea'));
      // An island nobody can get to.
      expect(ArenaChecks.seaProblems(arena(shore, p1: 100, p2: 280)).join(' | '), contains('no way to the island at 900.0-1280.0'));
      // With a bridge it's fine.
      const bridge = Ledge(centreX: 700, width: 560, height: 140);
      expect(ArenaChecks.seaProblems(arena(const ArenaLayout(sea: [sea], ledges: [bridge]), p1: 200, p2: 1100)), isEmpty);
      expect(ArenaChecks.seaProblems(arena(const ArenaLayout())), isEmpty); // (no sea: nothing to say)
    });

    test('the sea counts like a pit in the fairness check', () {
      final a = arena(const ArenaLayout(width: 2000, sea: [Sea(fromX: 0, toX: 300)]), p1: 520, p2: 1300);
      expect(ArenaChecks.fairness(a).join(), contains('the nearest pit, sea or spike wall is 220 px from the left start'));
    });

    test('every arena in the game passes them', () {
      for (final a in Arenas.checked) {
        expect(ArenaChecks.seaProblems(a), isEmpty, reason: a.name);
        expect(ArenaChecks.problems(a, simulate: false), isEmpty, reason: a.name);
      }
      for (final a in seaArenas) {
        expect(ArenaChecks.layoutRules(a), isEmpty, reason: a.name);
        expect(ArenaChecks.fairness(a), isEmpty, reason: a.name);
      }
    });
  });

  group('the arenas', () {
    test('Ship: sea but for a deck (both starts on it) and a crate island at each wall; Temple: one side; both Volcanoes: lava both sides', () {
      expect([for (final a in seaArenas) a.id], ['temple', 'ship', 'volcano', 'volcano2', 'carnival', 'chimes', 'marblemoon', 'liberty', 'coathanger', 'bosphorus', 'echoes', 'windmills', 'rootsofstone', 'riverofdawn', 'stonegiants', 'explorer', 'longship', 'tabletop', 'floatinggate', 'abbeyisland', 'devilsthroat', 'twelvestacks', 'rooftopcanal', 'needlerock', 'thirtythreearches', 'trollstongue', 'fujimirror', 'endlesssteps', 'drawbridge', 'rialtosteps', 'thousandpools', 'deepgorge', 'skinnybridge', 'floatingmarket', 'dyevats', 'saltcathedral', 'sinkhole', 'buriedbelfry', 'reedislands', 'thunderfalls', 'doubledeck', 'capeofstorms', 'harbourgate', 'lostlighthouse', 'giantsstairs', 'underthevolcano']);
      for (final a in seaArenas) {
        final solid = a.layout.solidFloor;
        switch (a.id) {
          case 'ship':
            expect(solid.length, 3);
            expect((solid.first.$1, solid.last.$2), (0.0, a.width));
            final deck = solid[1];
            expect(a.p1StartX > deck.$1 && a.p2StartX < deck.$2, isTrue);
            expect(a.layout.sea.any((w) => w.lava), isFalse);
          case 'temple':
            expect(a.layout.sea.length, 1);
            expect(a.layout.sea.single.left == 0 || a.layout.sea.single.right == a.width, isTrue);
            expect(a.layout.sea.any((w) => w.lava), isFalse);
          case 'volcano':
          case 'volcano2':
            expect(a.layout.sea.length, 2);
            expect(a.layout.sea.every((w) => w.lava), isTrue);
          case 'carnival': // (Task 11.0: the bay between the two hills, a low bridge over it)
            expect(a.layout.sea.length, 1);
            expect(a.layout.sea.single.left > 0 && a.layout.sea.single.right < a.width, isTrue);
            expect(a.p1StartX < a.layout.sea.single.left && a.p2StartX > a.layout.sea.single.right, isTrue);
          case 'chimes': // (Task 11.0: the river at the far right)
            expect(a.layout.sea.length, 1);
            expect(a.layout.sea.single.right, a.width);
        }
      }
      expect(Arena.dungeon.layout.sea, isEmpty);
      expect(Arena.desk.layout.sea, isEmpty);
    });
  });
}
