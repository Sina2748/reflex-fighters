import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/arenas.dart';
import 'package:reflex_fighters/game/fighter.dart';
import 'package:reflex_fighters/game/fighter_game.dart';
import 'package:reflex_fighters/game/folded/folded_prism_art.dart';
import 'package:reflex_fighters/game/how_to_play.dart';
import 'package:reflex_fighters/game/match.dart';
import 'package:reflex_fighters/game/menu.dart';
import 'package:reflex_fighters/game/screens.dart';
import 'package:reflex_fighters/game/sounds.dart';

// The folded art's particle budgets: the match's fighters, How to Play's demos, the JOIN cards and the winner
// spotlight each have their own (they used to share one static set, so How to Play's card fighters, no longer
// updated once the screen closed, kept their particles counted and a knockout in the next match came out in few or
// no pieces).

const dt = 1 / 60;

FighterGame newGame() => FighterGame(sounds: Sounds(player: (_, _) async {}, loader: (_) async {}));

void run(FighterGame game, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += dt) {
    game.update(dt);
  }
}

/// Every How to Play page, [each] seconds each (the knockout, blast and item cards make plenty of particles); the
/// most How to Play's budget held at once.
int visitHowToPlay(FighterGame game, {double each = 3}) {
  game.flow.labShow(Screen.howToPlay);
  var most = 0;
  for (var page = 0; page < ScreenFlow.howToPages; page++) {
    game.flow.howToPage = page;
    for (var t = 0.0; t < each; t += dt) {
      game.update(dt);
      if (HowToPlay.particles.now > most) most = HowToPlay.particles.now;
    }
  }
  game.flow.labShow(Screen.mainMenu);
  run(game, 0.2);
  return most;
}

/// A 2 PLAYERS round on The Desk, then P2 knocked out by a punch (the shred): P2's pieces 0.2 s later.
Future<int> shredPieces(FighterGame game) async {
  game.match.pinnedArena = Arena.desk;
  game.match.labStartMatch(GameMode.twoPlayer);
  run(game, MatchController.countdownTime + 0.1);
  expect(game.match.phase, MatchPhase.fighting);
  for (final item in game.match.items) {
    item
      ..dropWeight = 0
      ..reset();
  }
  game.p2.takeHit(cause: KoCause.punch, by: game.p1);
  run(game, 0.2);
  return (game.p2.art as FoldedSwitchArt).folded.particleCount;
}

void main() {
  late int baseline;

  testWithGame<FighterGame>('without How to Play: the shred\'s full count of pieces (the baseline)', newGame, (game) async {
    await game.ready();
    baseline = await shredPieces(game);
    expect(baseline, greaterThan(30));
  });

  testWithGame<FighterGame>('after How to Play (its knockouts and blasts making particles): a knockout in the match gets the same full count', newGame, (game) async {
    await game.ready();
    final most = visitHowToPlay(game);
    expect(most, greaterThan(20)); // (the cards really did make particles)
    expect(HowToPlay.particles.now, 0); // closed: its budget is empty
    expect(game.matchParticles.now, 0); // and none of it was ever in the match's
    expect(await shredPieces(game), baseline);
  });

  testWithGame<FighterGame>('in and out of How to Play 20 times: no particle count grows', newGame, (game) async {
    await game.ready();
    for (var i = 0; i < 20; i++) {
      visitHowToPlay(game, each: 0.5);
      expect((HowToPlay.particles.now, HowToPlay.particles.arts), (0, 0), reason: 'visit ${i + 1}');
      expect((game.matchParticles.now, game.joinParticles.now, game.podiumParticles.now, FoldedArt.particlesNow), (0, 0, 0, 0), reason: 'visit ${i + 1}');
    }
  });

  testWithGame<FighterGame>('every group of fighters has its own budget; a new round empties the match\'s of anything stale', newGame, (game) async {
    await game.ready();
    final match = game.fighters.map((f) => (f.art as FoldedSwitchArt).folded.budget).toSet();
    expect(match, {game.matchParticles});
    expect(game.joinFighters.map((f) => (f.art as FoldedSwitchArt).folded.budget).toSet(), {game.joinParticles});
    expect(game.podiumFighters.map((f) => (f.art as FoldedSwitchArt).folded.budget).toSet(), {game.podiumParticles});
    expect({game.matchParticles, game.joinParticles, game.podiumParticles, HowToPlay.particles, FoldedArt.sharedBudget}, hasLength(5));
    // A knockout's pieces, then the next round: the budget starts empty, and only what is still running counts.
    await shredPieces(game);
    expect(game.matchParticles.now, greaterThan(0));
    for (var t = 0.0; t < 5 && game.match.phase != MatchPhase.countdown; t += dt) {
      game.update(dt); // (the knockout's slow motion makes the round's end a little longer in real time)
    }
    expect(game.match.phase, MatchPhase.countdown);
    expect(game.matchParticles.now, lessThanOrEqualTo(game.fighters.fold<int>(0, (n, f) => n + (f.art as FoldedSwitchArt).folded.particleCount)));
  });
}
