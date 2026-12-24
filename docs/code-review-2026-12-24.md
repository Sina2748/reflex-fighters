# Code review: Reflex Fighters (24 Dec 2026)

Branch `develop` at `06288f3`. Read-only review: no code was changed. Scores are 1 to 10 (10 = excellent).

| Part | Score | Biggest problem |
|---|---|---|
| Game loop and match rules | 7 | `MatchController` (match.dart, 1517 lines) mixes rules, items, stations, CPU driving and 13 Test Lab hooks; `_startRound` resets every pickup by hand |
| Fighters and moves | 7 | `Fighter` (fighter.dart, 1682 lines) mixes physics, combat, held items and drawing-only state; `step()` is 114 lines |
| CPU / AI | 6 | `CpuBrain` is one 2150-line class (cpu.dart, 2295 lines); `_decide` 194 lines, `travel` 147, `_driveStation` 118 |
| Items and hazards | 7 | One item's life is spread over pickup.dart, match.dart, hazards.dart and about 8 components in fighter_game.dart |
| Stations | 7.5 | `Stations` (stations.dart) holds the simulation, the CPU's questions and the camera targets in one class |
| Arenas | 7.5 | arena_data.dart is 1935 lines of JSON inside Dart strings; the 12 retired arenas still ship and are fully simulated in the tests |
| Art and drawing | 7 | Two art styles kept: the flat "classic" look (fighter_art.dart, 1092 lines, plus flat branches in fighter_game.dart) only runs from the QA Test Lab |
| Camera and game feel | 8 | `_updateCamera` (fighter_game.dart) stacks slow-motion pull, punch, creep, spotlight and shake in one method; `CameraFx.traumaFor` is 120 lines |
| Sound and music | 8 | web_audio.dart (the browser sound engine) has no tests; it is checked only by hand in Chrome |
| Menus, HUD, How to Play, leaderboard, booth reset | 7 | About 15 `TextComponent`s are set by hand every frame in `FighterGame.update`; the title's blinking prompt builds a new `TextPaint` every frame |
| Input | 7.5 | Key and controller routing (`_readPads`, `_padsToFighters`, `onKeyEvent`, `_applyHeldKeys`) is about 250 lines inside `FighterGame`; gamepad_web.dart has no tests |
| Tests | 8 | arena_sim_test.dart takes about 2 of the 2.5 minutes; there are no drawing (golden) tests, and two files have failed once under load |
| Code quality overall | 6 | fighter_game.dart is 4233 lines with about 45 classes; `FighterGame` alone is about 1550 lines and `onLoad` is 314 lines |
| Performance and long-run stability | 7 | `FighterGame.update` doesn't clamp the frame time: after a hidden tab or a sleeping laptop, one frame can be several seconds long |
| Repo presentation | 6 | The README is 54 lines: no gameplay, controls, screenshots or architecture; AI-LOG.md has 86 lines over 1000 characters (the longest is 4679) |

**Overall: 7 / 10**

## Verdict

This is a much better-tested and more carefully engineered game than most hackathon entries. The analyzer is clean, all 1718 tests pass in 2.5 minutes, and every arena is simulated 120 times against hard balance limits. A 200-match soak test guards the booth's long run, and real booth problems were fixed at the root: one shared Web Audio context instead of one per sound, loading music only after the browser allows sound, and corrupt or blocked localStorage handled safely.

Folded paper drawing is done with cached pictures and shared Paints, and the camera and game-feel layer is tuned and tested. What holds the score back is structure, not behaviour. Four files are monoliths: `fighter_game.dart` (4233 lines), `cpu.dart` (2295), `match.dart` (1517) and `fighter.dart` (1682). Feature history is written into the code as "Task 7.4" comments (288 of them). A parked second art style and a parked fan item still have to be carried along. And the public face (README, AI-LOG) undersells the work: a judge opening the repo sees a 54-line README with no picture or controls, and a log of very long run-on paragraphs.

One real booth risk stands out. There is no frame-time clamp, so a laptop that sleeps or a tab that gets hidden mid-demo resumes with one huge step.

## Measured

### Analyzer

`flutter analyze`: **No issues found** (2.3 s). The lints are the stock `flutter_lints` set. analysis_options.yaml is still the template file, with its comments and nothing stricter switched on.

### Tests

`flutter test`:
- **1718 passed, 0 failed.**
- Wall time 2 min 32 s (279 s of CPU, running in parallel).
- 77 test files, 22,421 lines; that's 0.64 lines of test for every line of lib code (35,288).

Where the time goes:
- arena_sim_test.dart is about **121 s of the run**: 62 arenas × 3 × 40 demo matches, including the 12 retired ones and "test 001 (from the builder)".
- attract_test.dart is about 19 s (the 200-match soak test).
- Every other file takes about a second.

Flaky tests:
- Earlier this week, attract_test.dart and party_test.dart each failed once when the full suite ran under load, then passed on re-run. They didn't fail today.
- Both run long game simulations against wall-clock test timeouts.

### Biggest Dart files (lib/)

| Lines | File | Over ~1500? |
|---|---|---|
| 4233 | lib/game/fighter_game.dart | **yes** (almost 3×) |
| 2295 | lib/game/cpu.dart | **yes** |
| 1935 | lib/game/arena_data.dart | **yes** (data) |
| 1798 | lib/game/folded/folded_prism_art.dart | **yes** |
| 1682 | lib/game/fighter.dart | **yes** |
| 1517 | lib/game/match.dart | **yes** (just) |
| 1207 | lib/game/stations.dart | no |
| 1159 | lib/game/how_to_play.dart | no |
| 1105 | lib/game/arena_builder_ui.dart | no |
| 1092 | lib/game/fighter_art.dart | no |

lib has 81 Dart files and 35,288 lines.

### Longest methods (measured)

| Lines | Method |
|---|---|
| 314 | `FighterGame.onLoad` (fighter_game.dart:625) |
| 194 | `CpuBrain._decide` (cpu.dart:2100) |
| 183 | `Weather.draw` (folded/weather.dart:204) |
| 166 | `ScreenFlow.handleKey` (screens.dart:317) |
| 149 | `FighterGame.update` (fighter_game.dart:1168) |
| 147 | `CpuBrain.travel` (cpu.dart:1376) |
| 143 | `FoldedPrismArt.update` (folded/folded_prism_art.dart:431) |
| 131 | `MatchController._fight` (match.dart:581) |
| 120 | `CameraFx.traumaFor` (camera_fx.dart:63) |
| 118 | `CpuBrain._driveStation` (cpu.dart:653) |
| 114 | `Fighter.step` (fighter.dart:945) |

### Other counts

- `TODO` / `FIXME`: 0.
- `// ignore`: 4, all `prefer_initializing_formals`.
- `print`: 0. There are 29 `debugPrint` calls, all in error paths.
- "Task N.N" references in lib comments: 288.
- Test Lab hooks living in game classes: 13 in match.dart, 7 in screens.dart, 2 in stations.dart and 2 in fighter_game.dart.

## Part by part

### 1. Game loop and match rules: 7

The match is a clean phase machine: `MatchPhase` title, countdown, fighting, roundOver, matchOver in match.dart, with `ScreenFlow` (screens.dart) following it via `syncToMatch`. Rules have named, explained constants (`roundsToWin`, `partyRoundsToWin`, `idleReturnTime`), and the tests (screens_test, party_test, arena_choice_test) are thorough.

But `MatchController` owns far too much: the items, stations, mines, darts, trails, both CPU brains, arena rotation, streaks, Survival and 13 `lab*` methods.

- **Biggest problem:**
  - `_startRound` (match.dart, about line 1296) resets each pickup by name: `stick.reset()`, `bombPickup.reset()`, `dartPickup.reset()`, `fanPickup.reset()`, `jetpackPickup.reset()`, `minePickup.reset()`, `gasCanPickup.reset()`, `sawPickup.reset()`.
  - Meanwhile the `items` getter (match.dart:399) and `_clearFight` use lists instead.
  - So a new item can be forgotten in one of these places.
- **Files:** lib/game/match.dart, lib/game/screens.dart.

### 2. Fighters and moves: 7

The moves are well specified: every timing and distance is a named constant scaled by `fighterScale`, the CPU and players drive the same `PlayerInput`, and hit, block, dash and shove behaviour is pinned by many tests.

`Fighter` is still a 1682-line class with physics, combat, held items, sea-float drawing constants (`floatSinkTime`, `floatBob`, ... at fighter.dart:1591) and art hooks together.

- **Biggest problem:** `Fighter.step` (fighter.dart:945, 114 lines) does movement, collisions, ledges, walls, shoves and states in one pass, which makes changes risky.
- **Files:** lib/game/fighter.dart, lib/game/fighter_art.dart.

### 3. CPU / AI: 6

The behaviour is impressive:
- route finding over a ledge graph (ledge_graph.dart), with jumps, springs, updrafts and lift rides;
- dodging missiles, mines and gas;
- driving all three station types;
- per-level reaction times.

It is guarded by simulations (cpu_stuck_test, cpu_variety_test, arena_sim_test). But it all lives in one `CpuBrain` class with private enums (`_Plan`, `_Dodge`) and very long methods: `_decide` 194 lines, `travel` 147, `_dodgeMissiles` 96, `guardPits` 89.

The only safety net for a change is a 2-minute simulation, so tuning one behaviour often moves another (this week's sims moved Needle Rock's win split from 45/55 to 38/62 with a drone change).

- **Biggest problem:** the monolith. Planning, movement, threat avoidance and station driving can't be read, tested or tuned on their own.
- **Files:** lib/game/cpu.dart (lib/game/ledge_graph.dart is fine).

### 4. Items and hazards: 7

The rules are in sensible homes (pickup.dart, bomb.dart, dart.dart, gas.dart, hazards.dart) and well tested (materials_test, the gas and bomb tests). But one item touches many places:
- its pickup class;
- the lists in `MatchController`, plus the separate `_startRound` resets;
- CPU interest (`itemsFor`, `itemKindsFor`);
- several drawing components in fighter_game.dart: `_FloorItems`, `_ThrownBomb`, `_AimArcs`, `_ThrownDarts`, `_Mines`, `_GasStrips`, `_Flames`, `_DroppedPack`, `_BinnedItem`, `_ItemArrows`.

The parked fan item (`MatchController.fanItemOn = false`, used in 5 places) is dead code carried along.

- **Biggest problem:** there's no single list of items. Adding or removing one means editing about 6 files.
- **Files:** lib/game/pickup.dart, lib/game/match.dart, lib/game/hazards.dart, lib/game/fighter_game.dart.

### 5. Stations: 7.5

The missile, quadcopter and air strike are small, clear data classes (`Missile`, `Drone`, `AirStrike`, `StrikeMissile`) with well-commented limits (`Drone.edgeGap`, `Drone.hoverAbove`). Tests are good: stations_test, drone_edges_test, air_strike_test, camera_shots_test.

- **Biggest problem:** the `Stations` class (stations.dart:311 onward) runs the simulation, but also answers the CPU (`droneEdgeRoom`, target clamping) and the camera (`cameraTargets`), so it is hard to see where one concern ends.
- **Files:** lib/game/stations.dart, lib/game/station_art.dart.

### 6. Arenas: 7.5

Arenas are data (JSON parsed by `Arena.parse`), checked by `ArenaChecks.problems` and simulated against hard limits. The checks include:
- layout rules and fairness;
- route counts;
- 4 PLAYERS start reachability (`partyStartProblems`, new this week);
- sea and lift rules.

That is unusually rigorous. The builder (arena_builder.dart / arena_builder_ui.dart) reuses the same checks.

- **Biggest problem:**
  - arena_data.dart keeps 62 arenas as 1935 lines of raw strings in Dart, with no schema and only a parse-time check.
  - The 12 retired arenas (and test001 "from the builder") still ship in the bundle and get the full simulation in the tests.
  - That costs about a fifth of the slowest test file, and needs special cases like `shorterRounds = {'harbour': 4.5}` in arena_sim_test.dart.
- **Files:** lib/game/arena_data.dart, lib/game/arenas.dart, test/arena_sim_test.dart.

### 7. Art and drawing: 7

The folded look is engineered for speed:
- `FoldedSky` and `FoldedPlay` cache pictures per arena and backdrop (the tests check rebuilds don't happen per frame);
- live effects reuse one `_life` Paint and `_shape` Path;
- weather is in folded/weather.dart.

- **Biggest problem:**
  - The classic flat style is still all in the code: fighter_art.dart is 1092 lines, and there are flat branches in `_ArenaPieces.render` (fighter_game.dart around 2203-2240) and other components.
  - Prod never reaches it (`ArtStyle.defaultFor` always returns true); only the QA Test Lab does.
  - Those flat branches create new `Paint()`s every frame (for example `Paint()..color = FighterGame.ledgeFace` at fighter_game.dart:2220).
  - `Weather.draw` is one 183-line method.
- **Files:** lib/game/art_style.dart, lib/game/fighter_art.dart, lib/game/fighter_game.dart, lib/game/folded/weather.dart.

### 8. Camera and game feel: 8

This is the most polished layer:
- trauma-based shake, kick, zoom punch, slow-motion pull, final-seconds creep and vignette (camera_fx.dart);
- a follow camera that never shows past the world (follow_camera.dart);
- rumble with focus loss and strength rules (rumble.dart);
- all of it tested (camera_fx_test, camera_shots_test).

SCREEN SHAKE OFF is respected everywhere, including the new spotlight.

- **Biggest problem:**
  - `_updateCamera` (fighter_game.dart, about line 944) piles each new effect into one method with nested "keep everyone in view" loops (`CameraFx.zoomKeeping` called up to 3 times).
  - `CameraFx.traumaFor` is a 120-line function.
- **Files:** lib/game/fighter_game.dart, lib/game/camera_fx.dart.

### 9. Sound and music: 8

The web engine (web_audio.dart) uses one shared `AudioContext` with throwaway buffer sources: this fixed the real "runs out of sounds after a while" bug. There are separate effect and music gain nodes, and decoding waits for the first gesture.

`Music` handles crossfades, ducking and dimming, on-demand song loading with at most 3 decoded at once (`maxSongs`), and the rule that music only loads after the first key or click. Everything except the browser engine is tested (sound_game_test, menu_music_test, demo_music_test, arena_music_test).

- **Biggest problem:**
  - web_audio.dart (199 lines) and the `FlameAudioBackend` path in sound_backend.dart have no tests at all. Every bug there (like the "music never loads" one this week) was found by hand in Chrome.
  - Decoded songs are 15-70 MB each.
- **Files:** lib/game/web_audio.dart, lib/game/sound_backend.dart.

### 10. Menus, HUD, How to Play, leaderboard, idle / booth reset: 7

The screens are rule-driven (`ScreenFlow`, with guards `keyGuardTime` / `winnerGuardTime`), idle timers return to the demo, the leaderboard survives corrupt JSON (leaderboard.dart has 6 `catch` blocks), and the second-screen board and its staff reset work.

- **Biggest problem:**
  - `FighterGame.update` sets about 15 HUD `TextComponent`s by hand every frame (fighter_game.dart, about lines 1260-1320).
  - The title's blinking "Press SPACE or ENTER" prompt builds a new `TextPaint` every frame (`_prompt.textRenderer = UiText.paint(...)`, fighter_game.dart:1315). The title runs for hours at the booth, so that's a lot of throwaway objects.
  - `ScreenFlow.handleKey` is a 166-line switch.
- **Files:** lib/game/fighter_game.dart, lib/game/screens.dart, lib/game/how_to_play.dart.

### 11. Input: 7.5

`KeyMap` and `keysFor` (controls.dart) are clean. `Gamepads` handles PlayStation, Xbox and Nintendo label styles, menu repeats and the 2 PLAYERS one-controller rule. The 4 PLAYERS join (party.dart) is tested end to end (party_test, gamepad_test).

- **Biggest problem:**
  - All routing (`_readPads`, `_padsToFighters`, `onKeyEvent`, `_applyHeldKeys`, `_padFramesOf`, `_keysOf`) sits inside `FighterGame`, about 250 lines, mixed with Test Lab and builder key handling.
  - gamepad_web.dart, the real browser controller API, is untested.
- **Files:** lib/game/fighter_game.dart, lib/game/gamepad.dart, lib/game/gamepad_web.dart.

### 12. Tests: 8

There are 1718 tests and the analyzer is clean. Balance has hard numeric limits (arena_sim_test), stability has the 200-match soak (attract_test), and there are behaviour tests for almost every rule. CI runs `flutter analyze` and `flutter test` before every deploy (.github/workflows/ci.yml).

- **Biggest problem:**
  - Speed: arena_sim_test.dart is about 121 s of a 152 s run, including the 13 arenas that are never played.
  - Nothing tests drawing (no golden tests), and the browser-only files have no tests: web_audio.dart, gamepad_web.dart, browser_store_web.dart, board_game.dart, board_art.dart, arena_builder_ui.dart.
  - attract_test and party_test have each failed once under load (long simulations against default timeouts).
- **Files:** test/arena_sim_test.dart, test/attract_test.dart, test/party_test.dart.

### 13. Code quality overall: 6

The naming is good and the constants are named and commented (almost no unexplained numbers in the rules). There are no TODOs and no stray prints, and only 4 lint ignores. The code reads well for a newcomer.

But:
- fighter_game.dart holds about 45 classes: the HUD, every world component, the Test Lab overlays, the hazard gallery, the backdrop, the floor, the confetti.
- `FighterGame` itself is about 1550 lines, with a 314-line `onLoad`.
- The 288 "Task N.N" comments record history rather than explain the code, and the blow-by-blow already lives in AI-LOG.md and git.
- Test Lab hooks (`labWinnerScreen`, `labEndRound`, `labPartyTest`, ...) sit in production classes.
- Comments are often longer than the code they describe.

- **Biggest problem:** fighter_game.dart. It is the file a judge is most likely to open, and at 4233 lines it reads as a god object.
- **Files:** lib/game/fighter_game.dart, lib/game/match.dart, lib/game/cpu.dart.

### 14. Performance and long-run stability: 7

Good:
- The soak test keeps components bounded (51 at start, at most 57 over 200 matches).
- Pictures are cached, folded art uses shared Paints, and audio nodes are freed.
- Songs are dropped beyond 3.
- Storage failures are caught.
- 75 FPS in every Chrome check this week.

- **Biggest problem:**
  - `FighterGame.update` (fighter_game.dart:1168) passes Flame's `dt` straight to the match. Only the pose springs clamp long frames (`PoseSpring.maxFrame` = 0.1 in folded/folded_skeleton.dart:340).
  - So when the browser pauses the page (hidden tab, sleeping laptop, a modal) and resumes, the match can take one multi-second step.
  - Possible effects: round timers jumping, fighters stepping past ledges, a demo round ending at once. Not reproduced in this review, but nothing in the code prevents it.
- Also:
  - The per-frame `TextPaint` on the title and the per-frame `Paint`s in the flat style.
  - No automated FPS or memory check over hours; only the logic soak.
- **Files:** lib/game/fighter_game.dart, lib/game/folded/folded_skeleton.dart.

### 15. Repo presentation: 6

There's an MIT LICENSE, CHANGELOG.md is kept per release with PR links, assets/audio/CREDITS.md credits every sound and song, and the font licence is included. CI deploys prod and QA. Releases have screenshots.

- **Biggest problem:**
  - README.md (54 lines) says nothing about what the game is like: no screenshot or GIF, no controls, no modes (2 PLAYERS, 4 PLAYERS, Survival), no feature list (50 arenas, stations, weather), no architecture map, and nothing on how JetBrains tools and the AI workflow were used, which is the hackathon's angle.
  - AI-LOG.md is 161 lines but 86 of them are over 1000 characters (the longest is 4679), so it can't be skimmed.
  - pubspec.yaml and analysis_options.yaml still carry Flutter's template comments.
- **Files:** README.md, AI-LOG.md, pubspec.yaml, analysis_options.yaml.

## The 10 most valuable improvements (ranked)

| # | What | Why | Effort | Risk | Raises |
|---|---|---|---|---|---|
| 1 | **Rewrite README.md** with a hero screenshot or GIF, a one-line pitch, controls per mode, features, play links, an architecture map (which file does what), how it was built (JetBrains IDE, AI workflow, link to AI-LOG), and a booth-setup section | Judges open the README first; today it hides the work | S | None | Repo presentation 6 → 8 |
| 2 | **Clamp the frame time** at the top of `FighterGame.update`, e.g. `dt = min(dt, 1 / 15)`, and test it with one 10 s frame | Booth safety after a hidden tab, a sleeping laptop or a modal | S | Low: slow motion and the Test Lab's time scale act on top | Performance and stability 7 → 8 |
| 3 | **Split fighter_game.dart** into `part` files by job: hud_screens.dart (`_Screens`, `_TitleBand`, `_ScorePips`), world_items.dart, world_hazards.dart, effects.dart (`_Spark`, `_Burst`, `_Shockwave`, `_Splash`, `WinnerConfetti`), lab_overlays.dart, backdrop.dart; and move input routing into its own class | It's the single file that drags code quality down; `part` keeps private access, so behaviour can't change | M | Low (mechanical; the tests cover it) | Code quality 6 → 7.5; Input +0.5; Menus +0.5 |
| 4 | **One item registry** in `MatchController` (a single `List<FloorPickup>`), used by `_startRound`, `_clearFight`, `items` and the CPU's item queries | Stops the "forgot to reset the new item" class of bug | M | Medium (round start and reset order) | Items and hazards 7 → 8; Match 7 → 7.5 |
| 5 | **Speed up the tests:** tag arena_sim_test and the soak test `slow`, skip retired arenas in the simulation (they keep their layout checks), run `flutter test -x slow` locally and everything in CI | 2.5 min → about 30 s per local run; fewer timeouts under load | S | Low | Tests 8 → 8.5 |
| 6 | **Retire the flat art style** (or move it behind a separate import that prod never loads): delete fighter_art.dart's flat drawing and the `ArtStyle.folded` branches once the Test Lab line goes | About 1500+ lines and every per-frame `Paint()` in the flat path gone; one look to maintain | M | Medium (shared helpers like `itemPaper` and `stickPaper` need sorting out) | Art 7 → 8; Code quality +0.5 |
| 7 | **Move the Test Lab hooks** (`lab*` in match.dart, screens.dart and stations.dart) into extensions in a `lab_hooks.dart` next to test_lab.dart | Production classes read as production; prod's code stays the same | S | Low | Code quality +0.5; Match +0.5 |
| 8 | **Cache the title prompt's paints:** build 8-16 alpha steps once and pick one per frame, or fade with an opacity decorator | No per-frame `TextPaint` over hours of demo | S | None | Menus 7 → 7.5; Performance +0.5 |
| 9 | **Split `CpuBrain`** into a planner (`_decide`), a mover (`travel`, `guardPits`), threat avoidance (`_dodgeMissiles`, mines, gas) and a station pilot (`_driveStation`), sharing one state object | The AI becomes readable and testable piece by piece, and tuning stops leaking between behaviours | L | High (every simulation must stay inside its limits) | CPU 6 → 7.5 |
| 10 | **Tidy the logs:** turn AI-LOG.md into one short line per task with a link to the commit or PR (move the detail into commit bodies), strip the template comments from pubspec.yaml and analysis_options.yaml, and enable a few stricter lints (`prefer_final_locals`, `unawaited_futures`, `avoid_dynamic_calls`) | The repo reads as deliberate; the AI story is skimmable | S | None (lints may flag a few lines) | Repo presentation +1 |

## Notes on method

- Measured on this machine: `flutter analyze`, `flutter test` (the expanded reporter, timed), line counts from `wc -l`, and method lengths from a script that counts each 2-space-indented method from its opening line to its closing brace.
- Test time per file is worked out from the reporter's timestamps; the files run in parallel, so these are approximate.
- The frame-time point comes from reading the code: no clamp exists in `FighterGame.update`, `MatchController.update` or `Fighter.step`. Whether Flame clamps internally was not checked in Flame's source, and the effect wasn't reproduced in a browser.
- The flaky-test note refers to failures seen earlier this week; today's run was clean.
