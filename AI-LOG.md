# AI workflow log

Task 1 (start screen): Added a "title" match phase with a start() method and a title screen showing the game name, both players' controls in their colours and a blinking "Press SPACE or ENTER to start" prompt, plus a test for the new phase.
Task 2 (winner screen): Added a winner screen with "PLAYER N WINS!" in the winner's colour, the final score and a blinking play-again prompt, and an 8-second timer in the match rules that returns to the title screen when nobody presses a key.
Task 3 (hit feedback): Added a 0.08 s hit stop in the match rules, a white flash on the hit fighter, screen shake on hits and blocks and a white spark on blocks, all with tuning constants, plus tests that the hit stop only delays the round end and that blocks report where they land.
Task 4 (sound): Added flame_audio sound effects for hit, block, dash, FIGHT! and the winner screen, preloaded at start, silent until Space/Enter on the title screen, safe if a sound fails, with an M key mute toggle and a "Sound: on/off" label on the title screen, plus tests. I could hear the sounds in test, and they are fine for start.
