# Folded Light: Reflex Fighters design language (version 1, FINAL, signed off by Sina 14 Dec 2026)

Live page with animated examples: https://claude.ai/artifact/LR3MCrtWPmo19Hf9gDEv9W
Page source (its JS is a working reference renderer): `design-language/index.html`

Everything in the game is a sheet of paper folded into a few flat shapes, lit from the top left, and drawn by code (no sprite images). Style reference: Sina's Scenario image (faceted blue origami fighter, 3 shades of one colour, dark teal background).

## The seven rules
1. **Folded facets, softly lit.** Every shape is a few flat polygons (shapes with straight sides). Each facet gets a gentle gradient (bright top-left to its tone to slightly darker); each fighter casts one soft shadow, plus one under the front arm.
2. **One light, top left.** Faces toward the top left are light, the rest mid or dark.
3. **Three tones per colour** (light, mid, dark) plus one **ink** colour for lines and eyes.
4. **Fighters are the brightest things on screen.** Backgrounds stay darker and duller.
5. **Yellow with ink teeth means danger.** Anything that knocks you out on touch shows it.
6. **Code moves the folds.** A few key poses per move; springs fill the motion in between.
7. **Animation never changes the game.** Hitboxes (60 x 120) and timings stay exactly as now.

## Shapes
- A **facet** is one flat face; a **crease** is the line where two facets meet.
- Circles become octagons/hexagons (pin heads, paper ball, wheels).
- Every part is split by one crease into a light half and a dark half; big parts (torso) up to 4 facets.
- Fold lines at 15 degree steps, mostly 45.
- More facets alone do not make a fighter appealing; the silhouette does (broad shoulders, narrow waist, chunky fists/feet, strong head shape).
- Budgets: fighter ~60 facets (each limb part 4 facets: kite split along the bone and across its widest point); item 4-8; arena block 3 (top, front, underside); smallest facet 6 drawing units.

## Light and colour
- One light, top left. When a fighter turns round, the whole drawing flips (light flips too; fine at speed).
- **Back limbs one step darker** (mid/dark instead of light/mid): cheap depth, punching arm stays readable.
- Ink = very dark version of the colour, never pure black.
- **Reserved colours:** blue = Prism, red-orange = Ember. Items and arenas never use bright blue or bright red-orange (gas can is green).

| Palette | light | mid | dark | ink |
|---|---|---|---|---|
| Prism (P1) | #DDF1FC | #A3D5F2 | #64ADDD | #1D3D52 |
| Prism white (option) | #FFFFFF | #E2E8EF | #A7B4C3 | #34404F |
| Ember (P2) | #FFD0BC | #F47C58 | #CF4A2E | #4F160B |
| Paper items | #FBF4E4 | #F3E9D2 | #CDBB92 | #4A3E28 |

Signals: danger #FFD23F, danger ink #2A2210, hit flash #FFFFFF, armed light #E8251A.

## The fighter
- A **skeleton** (joints like pins in a paper puppet) with a flat paper part on each bone. Code turns bones; parts follow.
- **16 joints:** pelvis (root), neck, head point, and front + back shoulder, elbow, hand, hip, knee, ankle.
- **Draw order:** back arm (upper arm, forearm, fist) → back leg (thigh, shin, foot) → front leg → torso → belt + skirt flaps → head → front arm. Front arm last so punches are never hidden.
- **Proportions** (drawing units, ~165 tall, then x fighterScale): head 30, torso 48, upper arm 24, forearm 22, thigh 38, shin 36 (Sina wanted a bigger lower body).
- **Costume (matches the Scenario image):** gi jacket with a light diagonal crossed lapel band, no shoulder pad (Sina removed it: it looked odd when the arm stretched), belt with knot block and trailing tails, three long skirt panels to mid-thigh (centre one lightest), wide trousers that flare at the ankle, pointed feet. Fists and feet ~1.3x, to read at 64 px.
- Limb part = kite shape (widest at 30% of the bone, pointy at the joint), split along the bone into lit/shaded halves. Fist = chunky hexagon (2 facets). Foot = wedge that stays level. Torso = wide-shoulder trapezoid with a V lapel (gi). Belt band + two skirt flaps.
- **Prism:** plain diamond head, triangle eye with white centre, white belt.
- **Ember:** two folded crest spikes swept back, slanted slash eye, dark belt. Head shapes differ so players tell them apart without colour.

### Key poses (angles in the page source, `POSE`)
guard, punch wind-up (coil), punch strike, block, walk A/B, jump, hurt/limp. Still to design: dash, shove, stunned, air attack, holding each item (stick, grenade wind-up, darts, mine, gas pour, jetpack, chainsaw), station use.

## Motion
- **Springs between poses:** each joint angle chases its target like a spring: fast, small overshoot, settles (the "wobble"). Stiff springs for punches, loose for hurt.
- **Lag on loose parts:** skirt flaps and Ember's crest trail body movement.
- **Squash and stretch:** landing squash 0.08 s; jump stretch.
- **Walk driven by distance** with **IK** (inverse kinematics: the code works out knee/hip angles from where the foot must be): each foot is planted on the floor while the body passes over it, swing foot lifts on an arc, heel lifts and toe pushes off, hips bob twice per step, arms swing opposite, paper dust each step. Step length 50 units, 2 steps per 100 units moved. In game (440 px/s) it becomes a run.
- **Stretchy punch:** the punching arm stretches to 1.38x its length at the strike (cartoon over-extension), then springs back. Ties the art to the game: the stretched fist lands where the real attack box reaches.
- **Details:** Prism has a white headband with trailing tails (they flap), no wrist wraps, knee pads or chest emblems (Sina removed them, 14 Dec).
- Walk speed in the demo 190 units/s, step 62, lean 12.
- **Smears + impact stars:** pale smear shoulder-to-fist for 0.09 s on a punch; 8-triangle burst at the fist on contact.
- **Dash:** pose lean 28, arms swept back, back leg kicked up; 3 fading white afterimages (draw the pose again in flat white at ~30% then fading, every 0.02 s, live 0.16 s) + speed lines; dust puff at start, skid pose (wide stance, arms out for balance) + dust at the end, small squash.
- **Shove (dash into opponent):** attacker uses a CHARGE pose (lead shoulder, forearm up, head tucked). Contact = small white burst + light shake. Pushed fighter: SHOVED pose (body whips back, arms flung up/forward, toes up) on a loose spring, slides on heels with a dust trail during the 0.17 s slide, then skid pose to regain balance during the 0.1 s no-act time, then guard.
- **Idle breathes:** weight shift, fists bob out of step, head nods; Ember on a different beat. Winner throws a fist up after a KO.
- No real ragdoll physics (would mean a rewrite); all faked.

| Moment | Time (s) |
|---|---|
| Punch wind-up / strike / recover | 0.10 / 0.08 / 0.28 (game's own timings) |
| Block up | 0.05 |
| Landing squash | 0.08 |
| Hit flash | 0.15 |
| Knockout hit-stop (freeze, KO only) | 0.06 |
| Knockout flop / crumple to ball | 0.45 / 0.35 |
| Refold next round | 0.30 |
| Screen fold (menus) | 0.25 |
| Idle breathing loop | 1.2 |

### Hits and knockouts
- Blocked hit: guard arms flash light, 2 px shake 0.08 s, 4 paper chips.
- KO hit: hit-stop 0.06 s, white flash, 6 px shake 0.2 s, 14 confetti triangles in the winner's colour.
- Punch / stick / shove KO: **shreds to pieces** (Sina, 14 Dec): every facet becomes its own paper scrap, flying away from the hit with spin, then flutters down (slow fall + side sway) and lies flat. Only when EVERY scrap is on the floor (plus a 0.5 s pause) do they fly back together (Sina, 14 Dec). Cheap: facets already exist. Crumple-into-a-ball kept as an alternative.
- Grenade / mine / missile: parts fly apart as separate paper pieces, flutter down.
- Fire / lava: parts curl and darken from the feet up, sparks, ash flakes.
- Sea: soggy: colours one step darker, droop, sink.
- Spikes / pits: **unfolds flat** into a square sheet, pinned.
- Chainsaw: clean cut along a crease, two halves slide apart, confetti, no gore.
- Next round: scraps fly back together and refold into the fighter in 0.35 s.

## Items and hazards
- Pickups: cream paper with fine creases + soft shading (same as fighters); on the floor bob 4 px, white glint every 2 s.
- **Danger** (KO on touch) = yellow with ink teeth: chainsaw blade, spikes, thumbtack pits, armed mine ring, grenade landing cross. Fire/lava/sea also danger and animated.
- **Pushers** (fans, springs) use the arena accent + motion lines, never yellow.
- Walls show strength: paper = cream with one crease (1 hit); brick = terracotta blocks cracking in stages (3 hits); cement = grey, flat, bolted, no creases (never breaks).
- Shapes: stick = rolled paper tube; grenade = origami water bomb with a yellow pin; darts = shuriken; mine = flat hexagon disc, yellow teeth, red light; gas can = green folded box; jetpack = two cream tanks with flame triangles; chainsaw = cream body, yellow toothed blade.

## Arenas
Three layers; nothing drawn in front of fighters except effects.
1. **Sky:** darkest flat colour + 2-3 huge folded shapes, parallax (moves slower than the camera), drawn once and cached.
2. **Play layer:** floors, ledges, walls. Each block: light top (where you stand), mid front, dark underside. Cached as a picture.
3. **Live things:** fighters, items, hazards, effects.

| Theme | sky | far | surface light / mid / dark | accent |
|---|---|---|---|---|
| The Desk | #0E1A2B | #1B2D45 | #D9B98A / #B98F5A / #7A5A35 | #2F7D5B (cutting mat) |
| Paper Dungeon | #18131F | #2A2238 | #9C91B5 / #6E6488 / #463E5A | #FFB347 (torch) |
| Paper Temple | #0C221E | #173B34 | #8CC7B0 / #5E9C86 / #386454 | #E8C35A (gold) |
| Paper Ship | #0A1D30 | #15344F | #D2A26A / #A6763F / #6B4A25 | #EFE3C8 (sails); sea #2E78A8 / #5FA8D3 |
| Paper Volcano | #1E0B0A | #351612 | #8E7A72 / #5B4A45 / #3A2E2B | lava #FFB21A / #FF7A1A |
| Paper Volcano II | #120707 | #2A100D | same as Volcano | same |

## Menus and HUD
- Cream paper cards, folded top-right corner, hard shadow down-right. Fredoka stays.
- Selected option = folded tab in the player's colour. Screen change = card folds shut and the next opens, 0.25 s.
- HUD: small cream text on a dark strip; P1 blue, P2 red.

## Booth readability (check before merging any art)
1. **Small size:** fighter ~64 px tall at max zoom-out; can you see who is punching?
2. **Greyscale:** fighters still stand out from the background.
3. **Silhouette:** all black, Prism and Ember still different (head shapes).
Plus: the punch wind-up pose must clearly differ from guard (0.10 s to read it).

## Keep it cheap (web)
- Gradients: one per colour, made once and reused (nearly as cheap as flat).
- Soft shadows: one blurred shadow per fighter + one under the front arm, never per part. Ground shadow = a pre-made blurred oval.
- Build each part's Path once (cache); per frame only transform.
- Sky + play layer drawn once into a picture; redraw only when the arena changes.
- Max 80 particles; under ~150 filled shapes per frame for fighters + items + effects.
- Check Test Lab FPS after every art step (baseline 75 FPS).

## Build plan (~14 working days at 3 h/day, done ~30 Dec)
1. Prism fighter slice: skeleton, parts, springs; guard/walk/punch/block; Test Lab pose viewer; old art behind a switch (2 days).
2. Every other move + holding each item (2 days).
3. Knockouts and juice: flop/crumple, per-cause KOs, hit-stop, shake, confetti, refold (2 days).
4. Ember: new head, colours (half a day).
5. Items, hazards, walls, stations in the facet style (2 days).
6. Arenas: cached sky + play layers; The Desk first, then the other five (3 days).
7. Menus and HUD: cards, tabs, screen fold, leaderboard screen (1.5 days).
8. Booth check: size/greyscale/silhouette, FPS, 200-match soak (1 day).

## Final decisions (Sina, 14 Dec 2026)
1. Lines: **creases only** (Sina chose 14 Dec: fine crease lines between facets, no outline) / thin outline + creases / thick ink outline / none.
2. Prism colour: **blue** / white.
3. Background: **dark** / light paper.
4. Shading: **soft gradients + shadows** (Sina chose 14 Dec) / flat.
