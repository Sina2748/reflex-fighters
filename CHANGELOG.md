# Changelog

Every release to prod gets a version number and a short list of what changed.
Newest first. See [version.dart](lib/game/version.dart) for how the numbers work.

## Unreleased (on QA, coming in the next release)

## 0.11.0 (7 Dec 2026)
- Dash shove: dashing into your opponent now shoves them 250 px away, even through their shield, instead of just stopping. They can't do anything until they've slid to a stop (plus a moment), anything they were winding up is cancelled, and they keep what they're holding. It never knocks anyone out by itself, but it can push them onto the thumbtacks, into a mine or off a ledge. Walls stop it. Only on the same floor or ledge, never in the air, and once per dash. The CPU shoves you now and then, mostly when you hide behind your shield or stand with trouble behind you. The controls now say "H dash: shove!" and "/ dash: shove!".
- Rounds now last 60 s instead of 30, in both modes and the demo.
- Two new items. A paper-rocket jetpack: hold attack to fly (1.8 s of fuel, shown on the pack), steer as in a jump, and it falls off when empty; you can't punch while you wear it. A paper mine: attack sets it down at your feet, it arms after 0.8 s with a little blink, and once armed your opponent coming anywhere within its blast (as big as a bomb's) sets it off and is knocked out, so it can't be jumped over; anyone else that close is caught too (you can walk over your own, but don't stand next to it when they come); a bomb blast sets it off too. A mine stays until someone sets it off or the round ends, and with your mine still down you can't pick up another one (it stays on the floor). All items now drop about a third more often and anywhere in the world, on the floor or any ledge (at most 5 lie around at once), and the off-screen arrows show where. The CPU sets mines in your way and backs off out of their blast, flies the jetpack up to higher ledges and keeps clear of your mines. A double knock-out now says DOUBLE KO! DRAW instead of TIME! DRAW.
- Smoother movement: being knocked back after a blocked punch, being pushed back by a blocked stick swing, and sliding off the other fighter's head or the top of a barrier now glide over a few frames instead of jumping sideways in one, which looked like the game skipping frames. Same distances, same stun times.
- Hazards: four new things in the arena, the same on both sides. A tall paper wall near each corner (too tall to jump) breaks after 3 hits (a punch or a dart does 1, a stick 2, a bomb blast breaks it at once), tearing a little more with each hit and crumpling to scraps; walls are whole again every round. A paper spring in each corner throws you high enough to reach the high ledges, and you can steer on the way up and down. Two big desk fans by the outer walls (as tall as the wind they blow) take turns blowing towards the middle (3 s each with 2 s calm, and their blades spin up a second before); the wind pushes you at half walking speed on the ground and harder in the air, and nudges thrown bombs and darts a little. A tray of paper thumbtacks under each low ledge: step, land or get blown onto it and it's a KO ("POP!"), and if both fall in at the same moment it's a draw. The CPU jumps the tacks, punches through walls in its way and uses the springs. QA and dev builds: Test Lab switches for each hazard, a setting to keep one fan blowing, and Repair walls.
- A bigger, taller arena with a camera that follows the fight: the world is now 2400 x 1350, about twice as wide and nearly twice as tall as the screen, with 12 card ledges in four rows going up to 600 px above the floor (every one can be reached with normal jumps, and the layout is the same on both sides). The camera keeps both fighters on screen, zooming out when they are far apart and back in when they are close, and glides smoothly instead of jumping; zoomed right out, the whole world fits on screen. Small pulsing arrows at the screen edge point to items that are off screen, and the screen shake never shows past the edge of the world. The timer, labels, title and menus stay fixed on screen. Fighters start closer together near the middle, and items can appear anywhere across the world. The CPU finds its way up any chain of ledges to reach you or an item. Darts now stop at the side walls and drop, instead of flying off the screen.
- Release PR: #10

## 0.10.0 (7 Dec 2026)
- Demo on the title screen: while nobody is playing, Prism and Ember both play themselves in the real arena, one match after another. The demo CPUs have their own style to show the game off: they block a lot, attack less, grab and use every item (climbing the ledges for them) and move around for a moment before the first attack, so a demo round lasts about 7 seconds, silently and with a small DEMO label. The line under the logo changes every 6 seconds between a tip, the King of the Booth #1 and today's best streak. Any choose key stops the demo and opens the main menu, and the players' match starts clean. Demo matches never count for streaks, best runs or the leaderboard. QA and dev builds: Test Lab "Demo stats" shows the demo matches played and the number of game components, to check the game stays steady when left running.
- King of the Booth leaderboard: the 10 best Survival runs are saved on this computer (no internet needed). A run that makes the board asks for three initials (Up/Down change a letter, Left/Right move, Enter confirms) and then shows its rank. LEADERBOARD in the menu shows the board. Open the game's address with ?board at the end in a second window (for example on a second monitor) to show only the board, which updates by itself, flashes new scores and shows what is being played right now.
- New menus: any choose key on the title screen opens a main menu with 2 PLAYERS, SURVIVAL, HOW TO PLAY, LEADERBOARD and SOUND on/off. How to Play shows every move with both players' keys and the three items. Esc pauses a match (RESUME, RESTART, MAIN MENU). If nobody presses a key for 20 seconds during a match it pauses itself and asks "STILL THERE?", going back to the title after 10 more. The winner and run-over screens offer PLAY AGAIN or MAIN MENU. Everything works with Up/Down, Enter (or Space or an attack key) and Esc. Menus and the results screen ignore keys for their first 0.4 seconds, so someone still mashing attack can't pick something by accident.
- QA and dev builds only (prod is unchanged): a hidden Test Lab. ` opens a panel (the game pauses) to jump to any screen (title, a 2 players fight, Survival at opponent 1-15, round over, winner screen, run over), drop an item on the floor or a ledge, hand an item to a fighter, let the CPU play both sides, freeze the CPU, or reset the bests. 8 toggles slow motion, 9 shows hitboxes and 0 shows an FPS counter.
- Release PR: #9

## 0.9.0 (6 Dec 2026)
- Smaller fighters, bigger arena: the fighters and everything they carry are 25% smaller (bodies, punch and stick reach, push-backs, jump height, the stick, bomb and darts, and the bomb's blast), while the arena, speeds and timings stay the same. Fighters now start further apart (x 300 and 980), so there's more room to move and it takes a bit longer to reach each other. Darts and bombs still fly as far as before.
- A paper screen and ledges: a folded paper screen stands in the middle of the arena. You can't walk or dash through it, so jump over it. Darts stop at it, so you can hide behind it, and a water bomb bounces back off it, but its blast still reaches over. Card ledges: two high ones at mid-screen height, one on each side, and a small low one over the screen as the step up (a jump can't reach the high ones from the floor). Jump up through a ledge from below to land on it, and walk off an end to drop down. Items sometimes appear on a ledge, and only someone standing on it can pick them up. The CPU jumps the screen, climbs the ledges to reach you or an item, and comes back down to fight. It only throws darts at you when you're on its level with nothing in the way, and only throws a bomb when you're level with it or below.
- Faster, floatier movement: jumps stay in the air longer (about 0.7 s instead of 0.5 s, same height) and you can steer further while in the air (about 280 px per jump instead of 170), and walking is about 30% faster.
- Weapons drop about twice as often: the stick first comes 1 to 3 seconds into a round (later ones 3 to 6 s after the last is gone), the water bomb 2 to 4 s (later 4 to 7 s) and the darts 3 to 5 s (later 4 to 7 s).
- Release PR: #8

## 0.8.0 (5 Dec 2026)
- The Survival CPU now blocks from the very first opponent, against punches, stick swings and darts: about 30% of the time at opponent 1, rising to about 70% by opponent 10. Before, opponents 1 to 3 reacted too slowly to ever block a punch.
- Paper darts: 5 to 8 seconds into each round a bundle of three folded paper darts lands on the floor (later ones 8 to 12 seconds after the last bundle is used up or gone), on its own timer. Walk over it to pick it up; then each attack throws one dart (a short pause between throws), and after the third you punch again. A dart flies straight for a moment, then curves down and lands about 550 px away. One that touches the other fighter knocks them out, unless they block facing it: then it bounces off. Jumping over one works too. The CPU picks darts up, throws them from a distance and blocks incoming ones (harder opponents block more).
- Paper water bomb: 4 to 7 seconds into each round an origami water bomb lands on the floor (later ones 8 to 12 seconds after the last one is gone), on its own timer, so it can lie there next to a stick. Walk over it to pick it up (you hold one item at a time), then attack throws it in an arc about 380 px forward. 0.7 seconds after the throw (just after it lands) it bursts: everyone within reach of the blast is knocked out, including the thrower, and blocking doesn't help, so run or jump clear. It flashes red faster and faster and shows its blast circle just before it pops. The CPU picks bombs up, throws them from a safe distance and runs from them.
- Release PR: #7

## 0.7.0 (5 Dec 2026)
- Rolled-paper stick: 2 to 4 seconds into each round a stick lands on the floor, and later ones follow every 6 to 10 seconds after the last is gone (it blinks before it disappears). Walk over it to pick it up; attack then swings it instead of punching: longer reach, a bit slower, and a blocked swing pushes the blocker back instead of stunning you. It lasts 3 swings (notches show what's left) and is knocked away if you're hit. The CPU goes for a stick when it's closer to it.
- Walking and dashing are 30% faster.
- Jump: W (P1) or Up (P2) is a quick hop, about 260 px high and 0.51 s in the air. You can steer in the air but not attack, block or dash. A ground punch passes under a high jump, a fighter hit mid-air drops to the floor, and if the other fighter dashes underneath you, you land on the other side and both turn round. Fighters stretch, tuck and squash as they jump and have a shadow on the floor.
- Release PR: #6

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
