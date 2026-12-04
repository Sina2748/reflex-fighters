# Changelog

Every release to prod gets a version number and a short list of what changed.
Newest first. See [version.dart](lib/game/version.dart) for how the numbers work.

## Unreleased (on QA, coming in the next release)
- Jump: W (P1) or Up (P2) hops about 150 px for 0.6 s. You can steer and punch in the air but not block or dash, a jump can clear a ground punch, and a fighter hit mid-air drops to the floor. Fighters stretch, tuck and squash as they jump and have a shadow on the floor. Harder Survival opponents sometimes jump too.

## 0.6.0 (3 Dec 2026)
- Mode menu on the title screen (W/S or Up/Down, then Space/Enter): 2 PLAYERS or SURVIVAL. In Survival you play alone against a CPU-controlled EMBER, with either key set.
- Survival is now an endless run: each CPU opponent is one round and every new one is a bit tougher (it starts blocking from opponent 4). Lose, draw or run out of time and the run is over. "BEATEN: N" shows under the timer, the run-over screen shows your score and best run, and the title screen shows the best survival run.
- Survival tidy-ups: "KO! NEXT OPPONENT" between opponents, the win jingle only plays for a new best run, no "Best run: 0" line, and the winner and run-over screens no longer show the timer, round dots or corner controls.
- Release PR: #5

## 0.5.0 (3 Dec 2026)
- Win streaks: the winner screen shows how many matches in a row a fighter has won, and the title screen shows the best streak. Banners now use the fighter names ("PRISM WINS!").
- Release PR: #4

## 0.4.0 (3 Dec 2026)
- Hits and blocks feel stronger: a short freeze, white flash and screen shake when a hit lands, and a small shake and spark on a block.
- Sound effects for hits, blocks, dashes, "FIGHT!" and the winner screen. Press M on the title screen to turn sound on or off.
- New fighter designs: angular blue Prism and round orange Ember replace the boxes, with breathing, walking, attack, shield, dash, stun and defeat animations.
- Release PR: #3

## 0.3.0 (2 Dec 2026)
- Version number shown in the bottom-right corner of the screen.
- Winner screen with the winner in their colour, the final score and a blinking "Press SPACE or ENTER to play again"; goes back to the start screen after 8 seconds with no key pressed.
- Release PR: #2

## 0.2.0 (2 Dec 2026)
- Start screen with the title, both players' controls and a blinking "Press SPACE or ENTER to start".
- Release PR: #1

## 0.1.0 (1 Dec 2026)
- Playable prototype: two box fighters on one keyboard with move, attack, block and dash.
- One clean hit wins a round, 30-second timer, best of 3, play again with Space/Enter.
- Automatic tests, and QA/prod publishing to GitHub Pages.
