import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui show Gradient;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart' as g show PointerEvent, PointerDownEvent, PointerUpEvent, PointerCancelEvent, PointerMoveEvent, PointerHoverEvent, PointerDeviceKind;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import 'arena.dart';
import 'frame_time.dart' as frame;
import 'arena_builder.dart';
import 'arenas.dart';
import 'bomb.dart';
import 'browser_store.dart';
import 'controls.dart';
import 'dart.dart';
import 'env.dart';
import 'version.dart';
import 'fighter.dart';
import 'fighter_art.dart';
import 'first_match_keys.dart';
import 'follow_camera.dart';
import 'gamepad.dart';
import 'gas.dart';
import 'hazards.dart';
import 'how_to_play.dart';
import 'items.dart';
import 'key_chips.dart';
import 'leaderboard.dart';
import 'match.dart';
import 'menu.dart';
import 'pickup.dart';
import 'scale.dart';
import 'screens.dart';
import 'sounds.dart';
import 'station_art.dart';
import 'stations.dart';
import 'test_lab.dart';
import 'camera_fx.dart';
import 'rumble.dart';
import 'menu_pointer.dart';
import 'menu_screens.dart';
import 'settings.dart';
import 'touch_controls.dart';
import 'fullscreen.dart';
import 'roster.dart';
import 'party.dart';
import 'starts.dart';
import 'ui_text.dart';
import 'art_style.dart';
import 'flags.dart';
import 'folded/folded_hazards_art.dart';
import 'folded/folded_prism_art.dart' show ParticleBudget, useParticleBudget;
import 'folded/folded_items_art.dart';
import 'folded/folded_arena_art.dart';
import 'folded/weather.dart';

/// The whole game: the world (arena, two fighters, items), a camera that
/// follows the fighters, the match rules and the on-screen text. The world is
/// bigger than the screen; everything fixed on screen (HUD, title, menus,
/// Test Lab) is drawn in the camera's viewport instead of the world.
class FighterGame extends FlameGame with KeyboardEvents {
  FighterGame({Sounds? sounds, Arena? arena, Gamepads? gamepads, Rumble? rumble, ScoreStore? store})
      : _givenStore = store,
        sounds = sounds ?? Sounds(),
        rumble = rumble ?? Rumble(),
        pads = gamepads ?? Gamepads(),
        _arena = arena ?? Arena.desk,
        super(camera: CameraComponent.withFixedResolution(width: arenaWidth, height: arenaHeight));

  static const double arenaWidth = 1280; // the screen (the world is bigger, see arena.dart)
  static const double arenaHeight = 720;

  static const Color blue = prismColour; // (Prism's and Ember's colours: the roster's, see roster.dart)
  static const Color orange = emberColour;

  /// [f]'s colour (the roster's, by player number).
  Color colourOf(Fighter f) => rosterFor(match.playerOf(f)).colour;
  static const Color grey = Color(0xFFB0BEC5);
  static const Color white = Color(0xFFFFFFFF);
  static const double menuFontSize = 38;
  static const double menuTopY = 235; // the main menu's first line...
  static const double menuGap = 45; // ...and the space between its lines
  static const double resultsChoicesY = 632; // PLAY AGAIN / MAIN MENU, under the winner or run-over text

  // --- The title screen over the demo ---
  static const double titleY = 130; // "FOLDED FIGHTERS" (also over the main menu)
  static const double titleLineY = 218; // the changing line under it
  static const double bannerY = 220; // "ROUND 1", "FIGHT!"... during a match
  static const int labelPriority = 160; // the small corner labels (QA / DEV, the version, DEMO / Sound off): over the menus
  static const double arenaLabelGap = 58; // the arena's name sits this far under the banner
  // Once the fight starts, the arena's name moves up under the timer and its score pips, smaller and a bit see-through.
  static const double arenaNameFightY = 152;
  static const double arenaNameFightScale = 0.7;
  static const double arenaNameFightOpacity = 0.7;
  static const double arenaNameMoveTime = 0.3; // (it glides up over this long)
  static const double demoArenaY = 54; // the title demo's arena line (the middle of it), under DEMO, in the fight's look
  static const double demoPinnedNoteY = 72; // QA's "Arena pinned (Test Lab)" (its top), under that line
  static const double titleBandTop = 20; // a soft dark band behind the title text...
  static const double titleBandBottom = 245;
  static const Color titleBandColour = Color(0x99000000); // ...this dark in its middle

  // --- Hit feedback tuning ("game feel") ---
  static const double sparkTime = 0.12;

  // --- The stick lying on the floor ---
  static const double stickBobHeight = 5; // pixels it floats up and down
  static const double stickBobsPerSecond = 1.5;
  static const double stickWobble = 0.12; // radians it rocks each way
  static const double stickBlinksPerSecond = 8; // while about to disappear (the bomb too)

  // --- The thrown bomb and its burst ---
  // --- The air strike (Task 10.4) ---
  static const Color crosshairRed = Color(0xFFE8362A); // the air strike crosshair...
  static const double crosshairSize = 70; // ...this many screen pixels across (its outer ring), at any zoom...
  static const double crosshairAimPulse = 0.05, crosshairAimSpeed = 4; // ...pulsing gently while aimed (size, radians per second)...
  static const double crosshairLockPulse = 0.09, crosshairLockSpeed = 14; // ...faster once called...
  static const double crosshairRingGrow = 2.5; // ...the countdown ring this many radii further out at the call, shrinking to it
  static const double strikeAreaAlpha = 0.18; // the band the missiles fly along: this see-through (stronger as they come)
  static const double strikeStreak = 40; // the white speed streak behind a flying missile

  static const double dangerCircleTime = 0.5; // a grenade this close to landing shows its blast circle where it will come down
  static const double bombSpin = 4; // radians per second while a grenade flies (a slow spin)
  static const double aimDotGap = 4; // the aiming arc: a dot every this many steps of the flight...
  static const double aimDotSize = 2.5; // ...this big...
  static const double aimCrossSize = 9; // ...ending in a cross this big where it first touches the ground
  static const double droneRotorSpin = 40; // a quadcopter's rotors spin this fast (radians per second, as drawn)...
  static const double droneShadowFade = 600; // ...and its shadow fades out by this high over the ground
  static const double missileAimLine = 150; // a station's missile: a faint dotted line this far ahead of it...
  static const double missileAimGap = 16; // ...a dot every this many pixels
  static const double ringTime = 0.25; // the splash ring grows to the blast radius in this time
  static const int scrapCount = 10; // paper scraps flying out of a burst
  static const double scrapTime = 0.6; // seconds they fall and fade
  static const Color splashBlue = Color(0xFFB3E5FC);

  // --- Gasoline and its fire ---
  static const double whooshTime = 0.7; // the "WHOOSH!" stays this long
  static const double flameFlickerSpeed = 14; // how fast the paper flames flicker
  static const double flameGrowTime = 0.15; // a stretch's flame shoots up over this long as the fuse reaches it
  static const double flameShrinkTime = 0.4; // ...and dies down over the last of its burn
  static const double gasWarnFlashes = 12; // flickers per second in the warning before it lights


  // --- How the paper screen and the card ledges look ---
  static const int screenPanels = 3; // the barrier is a little folding screen of this many panels...
  static const double screenZigZag = 5; // ...whose top edge zig-zags up and down this much
  static const Color paperShade = Color(0xFFD9CBAA); // the panels turned away from the light
  static const double ledgeTopThickness = 5; // a ledge: a cream top edge this thick...
  static const double ledgeFaceHeight = 14; // ...over a darker front face this tall
  static const Color ledgeFace = Color(0xFFB9A57E);
  static const double arenaFadeOnWinner = 0.3;
  static const Color platformFace = Color(0xFF8FB3C9); // a lift or ferry: a blue-grey face, so it reads as moving...
  static const Color platformPath = Color(0x55F3E9D2); // ...with faint dots along its path...
  static const double platformDotGap = 24; // ...this far apart // the screen and ledges fade to this behind the winner text

  // --- Arrows at the screen edge pointing at items off screen ---
  static const int maxItemArrows = 3;
  static const double itemArrowLength = 22; // the arrow head...
  static const double itemArrowWidth = 18;
  static const double itemArrowIconScale = 0.55; // ...with a small drawing of the item beside it
  static const double itemArrowPulsesPerSecond = 1.5; // it grows and shrinks a little
  static const double itemArrowPulse = 0.15; // by this much

  // --- How the hazards look (rules in hazards.dart) ---
  static const Color tackPin = Color(0xFF9E9E9E); // the grey pins of the thumbtacks
  static const Color trayColour = Color(0xFF15253A); // the pit's tray, set into the floor
  // Wall and floor-block materials, the tree and the spike wall.
  static const Color brickLight = Color(0xFFC8664A);
  static const Color brickDark = Color(0xFFA8503A);
  static const Color brickMortar = Color(0xFFEFE2CF);
  static const Color cementLight = Color(0xFFA9ABAD);
  static const Color cementDark = Color(0xFF8C8E91);
  static const Color cementSpeck = Color(0xFF6E7073);
  static const Color barkLight = Color(0xFFB08458);
  static const Color barkDark = Color(0xFF8C6640);
  static const Color leafLight = Color(0xFF7DBE6A);
  static const Color leafDark = Color(0xFF5E9E50);
  static const Color thumbtackHead = Color(0xFFD9483B);
  static const double thumbtackSpacing = 22; // between the rows of tacks on a spike wall
  static const double tackSpacing = 15; // one tack every this many pixels
  // The desk fan is drawn as tall as its wind zone (Fan.zoneHeight, 260), so the wind clearly comes out of it:
  // (The sizes live in Fan, so the arena checks can keep ledges and walls out of the drawing.)
  static const double fanHeadY = Fan.headY; // the middle of its round blade guard, this high above the floor...
  static const double fanHeadRadius = Fan.headRadius; // ...this big: its bottom stays above the spring (Spring.height + plate)
  static const double fanHeadInset = Fan.headInset; // ...and this far in from the fan's spot, so the wall at the world's edge doesn't cut it off
  static const double fanBaseWidth = Fan.baseWidth; // a flat base by the wall, with a slanted neck up to the guard

  /// The middle of [fan]'s round blade guard, for a floor at [floorY].
  static Offset fanHeadCentre(Fan fan, double floorY) =>
      Offset(fan.x + (fan.pushesRight ? 1 : -1) * fanHeadInset, floorY - fanHeadY);

  /// Everything the fan drawing covers, base to the knob on top (it is only a drawing: nothing bumps into it).
  static Rect fanDrawingBounds(Fan fan, double floorY) => fan.body(floorY);
  static const double fanSpinSpeed = 18; // radians per second while it spins
  static const double verticalFanRadius = Fan.verticalRadius; // an up or down fan's guard (seen side on)...
  static const double verticalFanStem = Fan.verticalStem; // ...this far from where it stands or hangs
  static const int windLines = 9; // faint lines drifting through a blowing fan's zone
  static const double windLineSpeed = 520; // pixels per second
  static const double popTime = 0.6; // the "POP!" stays this long

  // --- The sea (rules in arena.dart: Sea) ---
  static const Color seaDeep = Color(0xFF1B4F80); // folded blue paper waves...
  static const Color seaLight = Color(0xFF4E9BD6); // ...a lighter row behind
  static const Color seaFold = Color(0xFF123A60); // the creases
  static const Color lavaDeep = Color(0xFFB8320F); // the Volcano's lava: red-orange...
  static const Color lavaLight = Color(0xFFFF7A1A);
  static const Color lavaFold = Color(0xFF7A1E08);
  static const Color lavaBubble = Color(0xFFFFC94A);
  static const double waveLength = 48; // one fold of a wave is this wide...
  static const double waveHeight = 9; // ...its peaks this tall...
  static const double waveBob = 4; // ...bobbing up and down this much...
  static const double waveBobSpeed = 2.2; // ...this fast (radians per second)
  static const double lavaBubbleEvery = 160; // one bubble for every this many pixels of lava
  static const double splashTime = 0.8; // the "SPLASH!" and its ripples last this long
  // --- Grenade landing zones (Task 9.0): never the exact spot ---
  static const double zoneHeight = 16; // the zone is drawn lying flat on the surface, this tall...
  static const double zoneFill = 0.16; // ...filled this see-through (more as a grenade comes down)...
  static const int zoneDashes = 28; // ...with a dashed outline of this many dashes
  static const double zoneLevelSlack = 20; // the two ends landing this close in height count as one surface
  static const double arcBandAlpha = 0.4; // the shortest, middle and longest arcs, this faint...
  static const Color arcPaper = Color(0x66EDE3CC); // ...(folded style: pale paper dots)
  static final Paint _zoneFill = Paint(), _zoneLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;

  /// A grenade's landing zone from [a] to [b] (the grenade's middle where it would come down at each end): a soft,
  /// see-through ellipse lying flat on the surface with a dashed outline, in [colour]; stronger by [strength] (0..1:
  /// it is coming down). Ends on different surfaces: one at each.
  static void drawZone(Canvas canvas, Offset a, Offset b, Color colour, {double strength = 0}) {
    const down = Offset(0, BombPickup.size / 2); // (the ground under the grenade's middle)
    final ga = a + down, gb = b + down;
    if ((ga.dy - gb.dy).abs() <= zoneLevelSlack) {
      _zoneEllipse(canvas, Rect.fromLTRB(min(ga.dx, gb.dx) - 6, (ga.dy + gb.dy) / 2 - zoneHeight / 2, max(ga.dx, gb.dx) + 6, (ga.dy + gb.dy) / 2 + zoneHeight / 2), colour, strength);
      return;
    }
    final half = max(30.0, (ga.dx - gb.dx).abs() / 2);
    for (final g in [ga, gb]) {
      _zoneEllipse(canvas, Rect.fromCenter(center: g, width: half, height: zoneHeight), colour, strength);
    }
  }

  static void _zoneEllipse(Canvas canvas, Rect r, Color colour, double strength) {
    canvas.drawOval(r, _zoneFill..color = colour.withValues(alpha: zoneFill + 0.2 * strength));
    _zoneLine.color = colour.withValues(alpha: 0.6 + 0.4 * strength);
    final c = r.center, rx = r.width / 2, ry = r.height / 2;
    for (var i = 0; i < zoneDashes; i += 2) {
      final t0 = 2 * pi * i / zoneDashes, t1 = 2 * pi * (i + 1) / zoneDashes;
      canvas.drawLine(c + Offset(cos(t0) * rx, sin(t0) * ry), c + Offset(cos(t1) * rx, sin(t1) * ry), _zoneLine);
    }
  }

  // --- The thrown grenade's area (folded look): the space between its shortest and longest arcs ---
  static const Color grenadeZoneColour = Color(0xFFC9A227); // dark yellow...
  static const double grenadeZoneAlpha = 0.35; // ...this see-through...
  static const double grenadeZoneLanding = 0.25; // ...and this much stronger in its last half second in the air
  static final Paint _areaFill = Paint();
  static final Path _area = Path();

  /// The area a thrown grenade could fly through and land in: the shortest arc [short], then the longest [long] back
  /// (both from the hand), filled [grenadeZoneColour], no outline; stronger by [strength] (0..1). With [aheadX], only
  /// the part still ahead of the grenade there (going right if [right]). One Path and Paint, reused every frame.
  static void drawGrenadeArea(Canvas canvas, List<Offset> short, List<Offset> long, {double strength = 0, double? aheadX, bool right = true}) {
    if (short.isEmpty || long.isEmpty) return;
    _area
      ..reset()
      ..moveTo(short.first.dx, short.first.dy);
    for (var i = 1; i < short.length; i++) {
      _area.lineTo(short[i].dx, short[i].dy);
    }
    for (var i = long.length - 1; i >= 0; i--) {
      _area.lineTo(long[i].dx, long[i].dy);
    }
    _area.close();
    _areaFill.color = grenadeZoneColour.withValues(alpha: grenadeZoneAlpha + grenadeZoneLanding * strength);
    if (aheadX == null) {
      canvas.drawPath(_area, _areaFill);
      return;
    }
    canvas.save();
    canvas.clipRect(right ? Rect.fromLTRB(aheadX, -1e5, 1e5, 1e5) : Rect.fromLTRB(-1e5, -1e5, aheadX, 1e5));
    canvas.drawPath(_area, _areaFill);
    canvas.restore();
  }

  /// The colour a fighter's grenade zone is drawn in: the danger yellow (folded style), or the thrower's own.
  Color zoneColour(Fighter thrower) => ArtStyle.folded ? dangerYellow : colourOf(thrower);

  /// A fighter floating in the sea, with its ripples (How to Play's sea card draws it too).
  static void drawFloater(Canvas canvas, Fighter f, double surface, double clock) => _SeaWater.drawFloater(canvas, f, surface, clock);

  static const Color lavaRippleColour = Color(0xFFFFB066); // ...(on lava, orange)
  static const int scorchFlames = 4; // on lava: this many little flames along it...
  static const double scorchFlameHeight = 22; // ...this tall at most...
  static const double smokeTime = 1.1; // ...smoke wisps rising for this long each...
  static const Color smokeGrey = Color(0xFF6E6A66);
  static const int burnFlakes = 16; // ...and as it burns away, this many flakes and embers...
  static const double flakeLife = 0.9; // ...drifting up and fading over this long
  static const Color ashDark = Color(0xFF2B2622);
  static const double floatRippleTime = 1.6; // a fighter floating in the sea: each ripple ring spreads out over this long...
  static const int floatRipples = 2; // ...this many at once...
  static const Color floatRippleColour = Color(0xFFDCEFF7); // ...pale on the water
  static const double floatBubbleEvery = 2.3; // ...and a little bubble comes up this often (seconds)
  static const double sinkSpeed = 160; // a fighter who fell in sinks out of sight at this speed (pixels per second)

  // --- Stations (rules in stations.dart, drawings in station_art.dart) ---
  static const double puffRadius = 24; // a missile popping or a drone breaking: a little puff this big
  static const double rechargeFade = 0.45; // a recharging booth is drawn this faint
  static const double rechargeRingAbove = 48; // its countdown ring is this far above the booth's top

  // --- Thrown darts ---
  static const double dartTrailLength = 34; // faint streak behind a dart while it flies level

  final Sounds sounds;

  /// The game controllers (Task 8.0), read once per frame.
  final Gamepads pads;

  /// How to Play's pages of cards and their little looping demos (Task 8.1).
  final howTo = HowToPlay();

  /// How to Play shows the controller's buttons (one is connected), not the keys; it switches live.
  bool get howToShowsPad => pads.connected > 0;
  FlowKey? _keyRepeat; // How to Play: the Left or Right key held now (it repeats like a held controller direction)
  double _keyRepeatLeft = 0;
  Set<LogicalKeyboardKey> _keysHeld = const {}; // the keys held now (from the last key event)
  bool _padsSeen = false; // a controller has shown up: until then the keys work exactly as before
  bool _padsListening = false; // the fighters took the controllers last frame
  late final List<HeldButtons> _padHeld = List.filled(inputs.length, HeldButtons.none); // what each player's controllers held last frame

  final p1Input = PlayerInput();
  final p2Input = PlayerInput();

  /// Each fighter's buttons, in player order (Task 10.0: one input per fighter; the keys and controllers write here).
  late final List<PlayerInput> inputs = [p1Input, p2Input, PlayerInput(), PlayerInput()]; // (Moss and Violet: 4 PLAYERS)
  late final Fighter p1;
  late final Fighter p2;

  // Each group of fighters drawn together has its own particle budget (see ParticleBudget): the match's fighters,
  // the JOIN cards and the winner spotlight (How to Play has its own, HowToPlay.particles). The match's is emptied
  // at every round start; the others whenever their screen isn't showing.
  final ParticleBudget matchParticles = ParticleBudget(), joinParticles = ParticleBudget(), podiumParticles = ParticleBudget();
  int _particlesRound = -1; // the round the match's budget was last emptied for

  // --- The menus with the keyboard, a controller, the mouse and touch (see menu_pointer.dart, menu_screens.dart) ---

  /// What the player used last (every key press, controller press, mouse press and touch sets it; a mouse just moving
  /// doesn't).
  InputKind lastInput = startsWithTouch ? InputKind.touch : InputKind.keys;

  /// A phone or tablet (in its browser): the title says TAP TO PLAY from the start. A key or controller press changes
  /// it as usual. (Web only: the tests run on a computer, where Flutter calls the platform Android.)
  static bool get startsWithTouch => kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  /// The menus' pointer rules, their movement, and their drawing and buttons.
  final menuPointer = MenuPointer();
  final menuMotion = MenuMotion();
  late final menuScreens = MenuScreens(this);

  /// The browser asks for reduced motion (MediaQuery.disableAnimations; main.dart sets it).
  bool reducedMotion = false;

  /// The menus hold still: SCREEN SHAKE OFF, or the browser asks for reduced motion.
  bool get menuCalm => fx.level == ShakeLevel.off || reducedMotion;

  /// The mouse arrow: a hand over a button, hidden in a fight or after [mouseHideTime] without moving (Flame's
  /// [mouseCursor], which the GameWidget follows).
  static const double mouseHideTime = 3;
  double _mouseStill = 0;
  double _menuDt = 0; // (the last frame's real time, for the menus' movements)
  bool _stageShown = false;

  /// The menu's buttons on the screen showing (none in a fight, or while the Test Lab panel or the builder is open).
  List<MenuHit> get menuHits => flow.fightersListen || builderOpen || (!isProd && lab.open) ? const [] : menuScreens.hits();

  /// Every pointer event from main.dart's Listener (down, move, hover, up, cancel): a press lets the browser play
  /// sound; the position is turned into the 1280 x 720 view (through the camera's viewport, so it is right in any
  /// window size and with black bars) and passed to the menus.
  void pointerEvent(g.PointerEvent event) {
    final phase = switch (event) {
      g.PointerDownEvent() => PointerPhase.down,
      g.PointerUpEvent() => PointerPhase.up,
      g.PointerCancelEvent() => PointerPhase.cancel,
      g.PointerMoveEvent() || g.PointerHoverEvent() => PointerPhase.move,
      _ => null,
    };
    if (phase == null) return;
    final kind = event.kind == g.PointerDeviceKind.touch || event.kind == g.PointerDeviceKind.stylus ? InputKind.touch : InputKind.mouse;
    if (phase == PointerPhase.down) {
      sounds.unlock(); // (a click or tap lets the browser play sound too, like a key)
      lastInput = kind;
      if (!builderOpen) refocus?.call(); // (a click mustn't take the keyboard away from the game; not in the builder's own fields)
    }
    if (kind == InputKind.mouse && phase == PointerPhase.move) _mouseStill = 0;
    if (kind == InputKind.touch && touchControlsShown) return _touchEvent(phase, event.pointer, event.localPosition);
    final at = viewPoint(event.localPosition);
    menuPointer.handle(phase, pointer: event.pointer, kind: kind, at: at, hits: menuHits);
    _updateCursor();
  }

  /// A window position turned into the 1280 x 720 view.
  Offset viewPoint(Offset window) {
    final v = camera.viewport.globalToLocal(Vector2(window.dx, window.dy));
    return Offset(v.x, v.y);
  }

  void _updateCursor() {
    final hidden = flow.fightersListen || _mouseStill >= mouseHideTime;
    final want = hidden ? SystemMouseCursors.none : (menuPointer.overButton ? SystemMouseCursors.click : SystemMouseCursors.basic);
    if (mouseCursor != want) mouseCursor = want;
  }

  /// The menu's choices made with the mouse or a finger (the same as Enter on them).
  void chooseFromMenu(MenuItem item) {
    if (lastInput == InputKind.touch && (item == MenuItem.twoPlayer || item == MenuItem.party) && pads.frames.isEmpty) {
      if (!flow.ignoringKeys) {
        flow.pointAt(item);
        menuMessageLeft = menuMessageTime; // "Needs a keyboard or controllers" (nothing starts)
      }
      return;
    }
    if (lastInput == InputKind.touch && item == MenuItem.survival && !flow.ignoringKeys) requestFullscreenLandscape(); // (inside the tap itself)
    flow.pointChoose(item);
  }
  void chooseFromPause(PauseItem item) => flow.pointChoose(item);
  void chooseFromResults(ResultsItem item) => flow.pointChoose(item);

  /// The main menu's stage fighters (only drawn there): Prism, Ember, Moss, Violet, and a second Ember (the first of
  /// 1 PLAYER's queue, the one that gets hit).
  late final List<Fighter> stageFighters = _budgeted(stageParticles, [
    for (final i in [0, 1, 2, 3, 1])
      Fighter(color: roster[i].colour, art: roster[i].makeArt(), input: PlayerInput(), facingRight: true, startPosition: Vector2.zero(), arena: ArenaLayout.empty),
  ]);
  final ParticleBudget stageParticles = ParticleBudget();

  // --- Playing 1 PLAYER on a phone: the touch buttons (Part C; the rules in touch_controls.dart, the drawing in
  // touch_layer.dart) ---

  /// The touch buttons' state, and where they sit on the phone screen (set by the layer from its size and safe area).
  final touch = TouchControls();
  TouchLayout? touchLayout;

  /// The touch buttons show: a 1 PLAYER match being played by a person (not the demo, not CPU vs CPU) and the last
  /// input was a finger. A key or controller press hides them; a touch brings them back; a mouse click never does.
  bool get touchControlsShown =>
      flow.screen == Screen.playing && match.mode == GameMode.survival && !match.demo && !match.cpuVsCpu && lastInput == InputKind.touch;
  HeldButtons _touchHeld = HeldButtons.none;
  bool _touchWasShown = false, _touchLetGo = false;

  /// "Needs a keyboard or controllers" (2 PLAYERS or PARTY 2-4 chosen by touch with no controller): seconds left.
  double menuMessageLeft = 0;
  static const double menuMessageTime = 2;
  static const String needsKeysMessage = 'Needs a keyboard or controllers';

  /// The point of the 1280 x 720 view [view] on the window (the touch layer puts PAUSE under the PRISM label).
  Offset windowPoint(Offset view) {
    final v = camera.viewport.localToGlobal(Vector2(view.dx, view.dy));
    return Offset(v.x, v.y);
  }

  /// A touch in a 1 PLAYER fight: to the touch buttons (window coordinates, logical pixels). Every touch keeps
  /// "Still there?" away.
  void _touchEvent(PointerPhase phase, int id, Offset at) {
    final l = touchLayout;
    if (l == null) return;
    flow.idle = 0;
    switch (phase) {
      case PointerPhase.down:
        touch.down(id, at, l);
      case PointerPhase.move:
        touch.move(id, at, l);
      case PointerPhase.up:
      case PointerPhase.cancel:
        touch.up(id);
    }
  }

  /// Every frame: the touch buttons drive player 1 in 1 PLAYER (held buttons OR the keyboard's OR a controller's;
  /// fresh presses as attackPressed, dashPressed, jumpPressed, throwAwayPressed; PAUSE as Esc). Not showing: all let go.
  void _touchToFighters() {
    final shown = touchControlsShown;
    final p1 = match.p1, input = inputs[0];
    if (!shown) {
      if (_touchWasShown) {
        touch.releaseAll();
        _touchHeld = HeldButtons.none;
        ((soloKeys.heldFrom(_keysHeld)) | Gamepads.heldOf(_padFramesOf(1))).writeTo(input); // let go: only what keys and pads still hold
      }
      _touchWasShown = false;
      return;
    }
    _touchWasShown = true;
    final presses = touch.takePresses();
    if (presses.contains(TouchTarget.pause)) {
      // PAUSE (as Esc): everything is let go first, then the pause box.
      touch.releaseAll();
      _touchHeld = HeldButtons.none;
      (soloKeys.heldFrom(_keysHeld) | Gamepads.heldOf(_padFramesOf(1))).writeTo(input);
      flow.handleKey(FlowKey.back);
      return;
    }
    final station = match.stations.stateOf(p1);
    final at = match.stations.at(p1);
    touch.action = station == null && at != null && at.ready && p1.canEnterStation
        ? TouchAction.getIn
        : (station == null && p1.canThrowAway ? TouchAction.drop : TouchAction.none);
    final held = touch.held(inStation: station != null);
    if (held != _touchHeld || _touchLetGo) {
      _touchLetGo = false;
      _touchHeld = held;
      (soloKeys.heldFrom(_keysHeld) | Gamepads.heldOf(_padFramesOf(1)) | held).writeTo(input);
    }
    if (station != null && touch.stationStick != Offset.zero) input.stick = touch.stationStick; // (steers any way inside)
    if (touch.active) flow.idle = 0; // (holding a button or the stick is playing)
    for (final t in presses) {
      switch (t) {
        case TouchTarget.attack:
          input.attackPressed = true;
        case TouchTarget.jump:
          input.jumpPressed = true;
        case TouchTarget.dash:
          input.dashPressed = true;
        case TouchTarget.action:
          if (touch.action == TouchAction.drop) input.throwAwayPressed = true;
        case TouchTarget.pause:
          flow.handleKey(FlowKey.back); // (as Esc)
        case TouchTarget.block:
        case TouchTarget.stick:
          break;
      }
    }
  }

  /// QA / dev only: the frames per second, small, next to the QA label, while the last input is a finger (to read it on
  /// a phone). Never on prod.
  TextComponent? _fpsLabel;
  int _fpsFrames = 0;
  double _fpsTime = 0;
  int fpsNow = 0;

  void _updateFps(double dt) {
    _fpsFrames++;
    _fpsTime += dt;
    if (_fpsTime >= 1) {
      fpsNow = (_fpsFrames / _fpsTime).round();
      _fpsFrames = 0;
      _fpsTime = 0;
    }
    final label = _fpsLabel;
    if (label != null) label.text = lastInput == InputKind.touch ? '$fpsNow fps' : '';
  }

  /// The phone was turned (or the layer's size changed): nothing may stay held.
  void touchReleaseAll() {
    touch.releaseAll();
    _touchHeld = HeldButtons.none;
    _touchLetGo = true; // (the next frame writes it through: the fighter lets go too)
  }

  /// The phone is held upright (taller than wide) while playing by touch: a match being played pauses (the layer
  /// covers the game and asks to turn it sideways).
  void phoneUpright() {
    touchReleaseAll();
    if (flow.screen == Screen.playing && !match.demo) flow.handleKey(FlowKey.back);
  }

  /// The main menu's little scenes on the stage (drawing only, see StageScenes).
  late final stageScenes = StageScenes(stageFighters);

  /// HOW TO PLAY's stage: the move shown now (its name, key chip, controller button and touch name), in turn.
  (String, String, String, String) get stageMove => switch (stageScenes.howToMove) {
        0 => ('PUNCH', 'F', KeyChips.label('Square', pads.style), 'Attack'),
        1 => ('BLOCK', 'G', KeyChips.label('R1', pads.style), 'Block'),
        2 => ('JUMP', 'W', KeyChips.label('Cross', pads.style), 'Jump'),
        _ => ('DASH', 'H', KeyChips.label('Circle', pads.style), 'Dash'),
      };

  // The trees' leaves (drawing only: they sway, fall and bounce; see TreeLeaves), one per tree of the arena shown.
  final Map<Tree, TreeLeaves> _treeLeaves = {};
  ArenaLayout? _treeLayout;

  /// [tree]'s leaves (made the first time; forgotten when the arena changes).
  TreeLeaves treeLeavesFor(Tree tree) => _treeLeaves.putIfAbsent(tree, TreeLeaves.new);

  /// Move every tree's leaves on: [dt] 0 when paused (they hold still); SCREEN SHAKE OFF: no sway or falling leaves.
  void _updateTrees(double dt) {
    final layout = _arena.layout;
    if (!identical(layout, _treeLayout)) {
      _treeLayout = layout;
      _treeLeaves.clear();
    }
    for (final t in layout.trees) {
      treeLeavesFor(t).update(dt, t, floorY, live: fx.level != ShakeLevel.off);
    }
  }

  /// The menus each frame ([dt] real time): their movements, the stage fighters breathing on the main menu (stopped
  /// and their particles gone once it is left), the mouse arrow (hidden after a while without moving), and no press
  /// left over once a fight starts.
  void _updateMenus(double dt) {
    _menuDt = dt;
    _updateFps(dt);
    menuMessageLeft = max(0, menuMessageLeft - dt);
    menuMotion.update(dt, flow, calm: menuCalm);
    if (flow.screen == Screen.mainMenu) {
      stageScenes.update(dt, flow.menuChoice, calm: menuCalm);
      for (final f in stageFighters) {
        f.update(dt);
      }
      _stageShown = true;
    } else if (_stageShown) {
      _stageShown = false;
      stageScenes.reset(); // the stage fighters stop...
      for (final f in stageFighters) {
        f.update(0);
      }
      stageParticles.clear(); // ...and their particles go
    }
    if (!flow.onMenus) menuMotion.reset();
    if (flow.fightersListen) menuPointer.reset();
    _mouseStill += dt;
    _updateCursor();
  }

  /// [f] just landed: on a tree's branch, that branch's leaves bounce and drop a leaf or two.
  void _landedOnTree(Fighter f) {
    final on = f.standingLedge;
    if (on == null) return;
    for (final t in _arena.layout.trees) {
      final branches = t.branches;
      for (var i = 0; i < branches.length; i++) {
        final b = branches[i];
        if ((b.centreX - on.centreX).abs() < 0.5 && (b.height - on.height).abs() < 0.5) treeLeavesFor(t).branchLanded(i, t, floorY);
      }
    }
  }

  /// The JOIN screen's four fighters standing in guard on their cards (Task 10.1: only drawn there).
  late final List<Fighter> joinFighters = _budgeted(joinParticles, [
    for (var i = 0; i < roster.length; i++)
      Fighter(
          color: roster[i].colour,
          art: roster[i].makeArt(),
          input: PlayerInput(),
          facingRight: true,
          startPosition: Vector2(_Screens.joinCardX(i), _Screens.joinFeetY),
          arena: ArenaLayout.empty),
  ]);

  /// [fighters], each art using [budget].
  static List<Fighter> _budgeted(ParticleBudget budget, List<Fighter> fighters) {
    for (final f in fighters) {
      useParticleBudget(f.art, budget);
    }
    return fighters;
  }

  /// The fighters playing, in player order (the match's: Prism and Ember, or 4 PLAYERS' joined slots).
  List<Fighter> get fighters => match.fighters;

  /// The fight is on screen (the fighters are shown: a match or the demo; not the menus or the initials).
  bool get fightersShown => _fightersShown;
  bool _fightersShown = true;

  /// A fighter out of the round (Task 10.0) is still drawn this long after it went out (its knockout), then not.
  static const double outShownTime = 1.5;
  final Map<Fighter, double> _outFor = {}; // how long each has been out
  late final MatchController match;

  /// The screens: title, menus, the match, pause, results.
  late final ScreenFlow flow;

  /// "King of the Booth", saved on this computer (localStorage in the browser).
  late final Leaderboard leaderboard;

  /// Tells the second-screen board what is happening (localStorage key rf_live).
  late final LiveReporter _live;

  /// The hidden Test Lab (QA and dev builds only; it does nothing on prod).
  late final TestLab lab;

  late final TextComponent _banner;
  late final _ArenaName _arenaLabel; // the arena's name (and flag) under the banner at the start of a round, then up by the timer
  late final TextComponent _timer;
  late final TextComponent _beaten; // "BEATEN: N" under the timer in Survival
  late final List<TextComponent> _corners;
  final List<bool> _cornerDim = [false, false, false, false]; // each fighter's name in its corner: "PRISM", "EMBER" or "EMBER (CPU)"
  late final TextComponent _pinnedNote; // QA: "Arena pinned (Test Lab)" under the demo's arena name
  late final _ArenaName _demoArena; // the title demo's arena under DEMO: its flag and name, drawn as in a fight

  /// QA and dev: under DEMO, why the demo's arena doesn't change ('' otherwise, and always in prod).
  String get demoPinnedNote => !isProd && match.demo && match.pinnedArena != null ? 'Arena pinned (Test Lab)' : '';

  /// A click or tap anywhere on the page: lets the browser play sound, like a key.
  void pointerDown() => sounds.unlock();

  // --- The winner spotlight (the results of a 2 PLAYERS or 4 PLAYERS match) ---

  static const double spotlightZoom = 0.6; // the camera zooms in this much more (60%) on where the winner stood...
  static const double spotlightZoomTime = 0.8; // ...over this long (SCREEN SHAKE OFF: no zoom)
  static const double spotlightVeil = 0.6; // the soft dark veil over the world
  static const double podiumFeetY = 470; // where the fighters stand on the spotlight screen
  static const double podiumWinnerScale = 1.4; // the winner, big in the middle...
  static const double podiumLoserScale = 1.0; // ...the others beside, slumped
  static const double loserTilt = 0.32; // radians the losers slump (leaning away from the winner)...
  static const double loserCrouch = 0.8; // ...and squashed to this much of their height (a crouch)

  /// The results of a 2 PLAYERS or 4 PLAYERS match: the winner spotlight ([_Screens] draws it). Never Survival's run
  /// over, never the demo (it shows no results).
  bool get winnerSpotlight =>
      flow.screen == Screen.results && match.mode != GameMode.survival && !match.demo && match.matchWinner > 0;

  /// The spotlight's fighters, one per player (only drawn there): the winner in guard, the others slumped.
  late final List<Fighter> podiumFighters = _budgeted(podiumParticles, [
    for (var i = 0; i < roster.length; i++)
      Fighter(color: roster[i].colour, art: roster[i].makeArt(), input: PlayerInput(), facingRight: true, startPosition: Vector2.zero(), arena: ArenaLayout.empty),
  ]);

  /// The winner spotlight's confetti, in the winner's colours.
  final confetti = WinnerConfetti();
  bool _spotlightOn = false;

  /// The controller each player pressed last in 2 PLAYERS (its browser slot), or -1 for the keyboard.
  final List<int> _lastPad = [-1, -1, -1, -1];

  /// Who plays [player], for the spotlight: "Player 1 · Controller 1", "Player 2 · Keyboard (arrows)", "Player 3 ·
  /// Keyboard (WASD)"; the computer is just "CPU". 4 PLAYERS: from the slot's join; 2 PLAYERS: what they pressed last.
  String slotLabel(int player) {
    final f = match.all[player - 1];
    if (match.isCpu(f)) return 'CPU';
    String device(int pad, SourceKind keys) => pad >= 0 ? 'Controller ${pad + 1}' : (keys == SourceKind.keysA ? 'Keyboard (WASD)' : 'Keyboard (arrows)');
    if (match.mode == GameMode.party) {
      final src = _sourceOf(player);
      return src == null ? 'Player $player' : 'Player $player · ${device(src.isPad ? src.pad : -1, src.kind)}';
    }
    return 'Player $player · ${device(_lastPad[player - 1], player == 1 ? SourceKind.keysA : SourceKind.keysB)}';
  }

  /// The players in the spotlight's score order: the winner first, then by round wins, then by player number.
  List<int> get scoreOrder {
    final players = [for (final f in fighters) match.playerOf(f)];
    int key(int p) => p == match.matchWinner ? 1 << 20 : match.wins[p - 1];
    return players..sort((a, b) => key(b) != key(a) ? key(b).compareTo(key(a)) : a.compareTo(b));
  }

  /// The final score: 2 PLAYERS "PRISM 2 - 1 EMBER" (the winner first); 4 PLAYERS "PRISM 3 · MOSS 2 · EMBER 1 · VIOLET 0".
  String get scoreLine {
    final order = scoreOrder;
    String named(int p) => '${rosterFor(p).name} ${match.wins[p - 1]}';
    if (match.mode != GameMode.party && order.length == 2) {
      return '${rosterFor(order[0]).name} ${match.wins[order[0] - 1]} - ${match.wins[order[1] - 1]} ${rosterFor(order[1]).name}';
    }
    return order.map(named).join(' · ');
  }

  // Title and main menu text (the menu's choices are drawn by _Screens).
  late final TextComponent _title;
  late final TextComponent _titleLine; // "One clean hit wins!", "King of the Booth: ..." over the demo
  late final TextComponent _demoLabel;

  // Winner screen text.
  late final TextComponent _winner;
  late final TextComponent _finalScore;
  late final TextComponent _streakLine;
  int _winnerColorFor = 0; // which player's colour _winner and _streakLine are drawn in

  /// Counts up while the game runs; drives the blinking prompt.
  double _clock = 0;

  /// Task 9.1: the camera's shake, kick, zoom punches, slow motion, flash and dark edge (see camera_fx.dart).
  final fx = CameraFx();

  /// Task 9.1: controller rumble on big moments (see rumble.dart).
  final Rumble rumble;

  ScoreStore? _store; // where SCREEN SHAKE is kept (rf_shake)
  final ScoreStore? _givenStore; // (the tests' own store; otherwise the browser's)
  MatchPhase _phaseSeen = MatchPhase.title; // (a round's deciding knockout: fighting -> roundOver)
  int _tickSeen = 0; // the last whole second of the final seconds that ticked
  bool _timerYellow = false; // (its text paint changes only when this does)

  /// The arena being played (see arenas.dart and [setArena]).
  Arena _arena;
  Arena get arena => _arena;

  /// The folded look of the arena now (Task 7.4): its sky, far shapes and surfaces.
  ArenaLook get arenaLook => lookForArena(_arena.themeId, arenaId: _arena.id);

  /// The menus and the title show their own fixed look (The Desk's sky, darker), not the last demo arena's. While the
  /// title's demo is running it shows the demo arena's own look instead (its backdrop, live effect and weather, under
  /// a dark veil: [demoVeil]).
  bool get showsMenuLook => !flow.demoRunning && (flow.onMenus || match.phase == MatchPhase.title || flow.screen == Screen.initials);

  /// The folded sky's backdrop drawn now: 'desk' for the menus' look, else the arena's own (its [Arena.backdropId]).
  String get backdropShown => showsMenuLook ? 'desk' : _arena.backdropId;

  /// How dark the veil over the title demo's backdrop is (only the backdrop: not the fighters or the ledges), so the
  /// title, the logo and the hints stay easy to read.
  static const double demoVeil = 0.3;

  /// How long the title demo's backdrop crossfades when it moves to the next arena.
  static const double demoBackdropFade = 0.4;

  /// New players' keys (see FirstMatchKeys): each human player's row of key chips, in the first round of the first
  /// match people began since the page opened, 1 PLAYER or 2 PLAYERS, not on touch; empty otherwise.
  List<KeyRow> get firstMatchKeys {
    final m = match;
    if (m.demo || m.cpuVsCpu || m.mode == GameMode.party || m.round != 1 || m.playerMatchesBegun != 1) return const [];
    if (flow.screen != Screen.playing || lastInput == InputKind.touch) return const [];
    return [
      for (final f in fighters)
        if (!m.isCpu(f))
          () {
            final player = m.playerOf(f);
            if (player > 2) return null;
            final frames = _padFramesOf(player);
            // A controller's buttons if this player has one (1 PLAYER: and pressed it last), otherwise its keys.
            final usesPad = frames.isNotEmpty && (m.mode != GameMode.survival || lastInput == InputKind.pad);
            return (
              player: player,
              groups: FirstMatchKeys.row(roster[player - 1].colour, keys: usesPad ? null : (mv) => player == 1 ? mv.p1 : mv.p2),
              pad: usesPad ? pads.styleOf(frames.first.index) : null,
              x: FirstMatchKeys.xFor(player),
            );
          }(),
    ].nonNulls.toList();
  }

  /// How much of [firstMatchKeys] shows now (1 through the countdown and the first seconds of the fight, then fading).
  double get firstMatchKeysOpacity => FirstMatchKeys.opacity(
      countdown: match.phase == MatchPhase.countdown, fighting: match.phase == MatchPhase.fighting, fightAge: match.fightAge);

  /// The big line in the middle ("ROUND 1", "FIGHT!"...), as drawn now (the tests).
  String get bannerShown => _banner.text;

  /// The arena's name line at the start of a round and its flag, as drawn now (the tests).
  (String text, String? flag, double opacity, double size, Offset at) get arenaNameShown =>
      (_arenaLabel.text, _arenaLabel.showsFlag ? _arenaLabel.flag : null, _arenaLabel.opacity, _arenaLabel.size, _arenaLabel.at);

  /// Which font each kind of text is drawn in (the tests): the big words in the graffiti font, the rest in Fredoka.
  Map<String, String?> get fontsUsed {
    String? family(TextComponent t) => (t.textRenderer as TextPaint).style.fontFamily;
    return {
      'banner': family(_banner),
      'winner': family(_winner),
      'spotlight winner': _Screens._style(84, white).style.fontFamily,
      'pop': _Pop._text.style.fontFamily,
      'whoosh': _Whoosh._text.style.fontFamily,
      'splash': _Splash._water.style.fontFamily,
      'sizzle': _Splash._lava.style.fontFamily,
      'timer': family(_timer),
      'corner name': family(_corners.first),
      'arena name': _ArenaName._style.style.fontFamily,
      'final score': family(_finalScore),
      'streak line': family(_streakLine),
      'spotlight label': _Screens._style(28, white).style.fontFamily,
    };
  }

  /// The flag in front of the title demo's arena line (null: no line, or no flag).
  String? get demoArenaFlag => demoArenaLine.isEmpty ? null : Flags.themeFor(match.arena);

  /// The title demo's arena under DEMO: just its name, "Iron Lace" (its flag in front; '' when the demo isn't running).
  String get demoArenaLine {
    final a = match.arena;
    if (!flow.demoRunning || a == null) return '';
    return a.name;
  }

  /// The title demo's arena line as drawn now: its text, flag, opacity, size and where it is in the 1280 x 720 view
  /// (the tests).
  (String text, String? flag, double opacity, double size, Rect box) get demoArenaShown =>
      (_demoArena.text, _demoArena.showsFlag ? _demoArena.flag : null, _demoArena.opacity, _demoArena.size, _demoArena.rect);

  /// The floor line in the world.
  double get floorY => _arena.floorY;

  /// The floor band under the floor line, and the arena's own background
  /// above it (resized and recoloured for a new arena; outside the world the
  /// game's background shows, so you can see where an arena ends).
  late final RectangleComponent _floor;
  late final RectangleComponent _sky;

  /// Where the camera looks and how far it zooms (see follow_camera.dart).
  late final followCamera = FollowCamera(worldWidth: _arena.width, worldHeight: _arena.height);
  int _musicMatch = -1; // the match the arena songs' places belong to (see Music.newMatch)
  late final _backdrop = _FoldedBackdrop(this); // (the folded sky and the country skies' live effects)
  int _roundsSeen = -1; // the camera snaps when a new round starts

  /// Text for the version label: just the number on prod, plus the commit on test builds.
  static String get versionLabel =>
      isProd || buildCommit.isEmpty ? 'v$appVersion' : 'v$appVersion · $buildCommit';

  @override
  Color backgroundColor() => Arena.desk.backgroundColour; // (each arena paints its own world, see [_sky])

  /// Play in [a] from the next match: only between matches (see
  /// [MatchController.canChangeArena]). The fighters, hazards and items start
  /// afresh there and the camera snaps to the new world. Returns false if refused.
  bool setArena(Arena a) {
    if (!match.setArena(a)) return false;
    _followArena();
    return true;
  }

  bool _flatShown = true;

  Screen? _soundScreen; // the screen the sounds last saw (a change stops every loop)

  /// A sound from the fight (the title's demo plays them too, at the normal SOUND level, except [demoQuiet]).
  void _play(Sfx s) {
    if (match.demo && demoQuiet.contains(s)) return;
    sounds.play(s);
  }

  /// The one-line hint over a booth for its first [Stations.hintTime] inside (Task 8.5), or null: in the words of
  /// the keys of the [player] inside (1: W A S D, 2: the arrows), or the stick if [pad] (they have a controller), with
  /// how to get out early (hold S / Down / down).
  static String? stationHint(StationState s, {required bool pad, required int player}) {
    if (s.usedFor >= Stations.hintTime) return null;
    final keys = pad ? 'the stick' : (player == 1 ? 'W A S D' : 'the arrows');
    final down = pad ? 'down' : (player == 1 ? 'S' : 'Down');
    final use = switch (s.station.kind) {
      StationKind.missile => 'Steer with $keys',
      StationKind.airStrike => 'Aim with $keys, attack to call the strike',
      StationKind.quadcopter => 'Fly with $keys, attack to shoot',
    };
    return '$use, hold $down: get out';
  }

  /// Where [attacker]'s stick meets [defender] (feet space of the attacker: forward, up negative), for the impact star:
  /// the near edge of their body along the stick, at the stick's height (Task 8.4).
  static Offset stickContact(Fighter attacker, Fighter defender) {
    final box = attacker.stickBox, body = defender.body;
    final x = (attacker.facingRight ? body.left : body.right).clamp(box.left, box.right);
    return Offset((x - attacker.position.x).abs() / fighterScale, (box.center.dy - attacker.position.y) / fighterScale);
  }

  /// Not played in the title's demo: its wins belong to nobody (real matches keep them).
  static const demoQuiet = {Sfx.win, Sfx.roundWin, Sfx.tick};

  /// The knockout sound for [f] knocked out by [cause] (Task 7.7), played over the hit's own sound.
  Sfx _koSound(Fighter f, KoCause cause) => switch (cause) {
        KoCause.bomb || KoCause.mine || KoCause.missile || KoCause.airStrike => Sfx.koBlast,
        KoCause.fire => Sfx.koBurn,
        KoCause.sea => (arena.layout.seaUnder(f.position.x)?.lava ?? false) ? Sfx.sizzle : Sfx.splash,
        KoCause.pit || KoCause.spikes => Sfx.koPin,
        KoCause.saw => Sfx.koCut,
        KoCause.punch || KoCause.stick || KoCause.dart || KoCause.drone || KoCause.booth => Sfx.koShred,
      };

  /// The music each screen wants (Task 7.8): the fight's during a match (paused too), the menus' on the menu
  /// screens, and none on the title or its demo (it fades out when the demo starts, and the menu's fades in after).
  /// ([overMatch]: SETTINGS opened from the pause box keeps the fight's music.)
  static MusicTrack? musicFor(Screen s, {bool overMatch = false}) => switch (s) {
        Screen.playing || Screen.paused || Screen.controls || Screen.stillThere => MusicTrack.fight,
        Screen.settings => overMatch ? MusicTrack.fight : MusicTrack.menu,
        Screen.mainMenu || Screen.howToPlay || Screen.leaderboard || Screen.initials || Screen.results || Screen.join => MusicTrack.menu,
        Screen.title => null,
      };

  /// The three loops (Task 7.7), asked for every frame: the chainsaw running, the jetpack thrusting, any fire
  /// burning. Only while a round is being fought on the play screen or in the title's demo, never [stopped] (paused,
  /// "Still there?", the Test Lab panel open), never on a menu: everything else stops them at once.
  void _updateLoops(bool stopped) {
    final live = !stopped && (flow.screen == Screen.playing || flow.demoRunning) && match.phase == MatchPhase.fighting;
    sounds.setLoops({
      if (live && fighters.any((f) => f.sawRunning)) Sfx.saw,
      if (live && fighters.any((f) => f.thrusting)) Sfx.jetpack,
      if (live && match.trails.any((t) => t.isBurningAnywhere)) Sfx.fire,
    });
  }

  /// Show or hide the classic flat sky and floor rectangles (only when the style changes, no Paint per frame).
  void _showFlatSkyAndFloor(bool on) {
    if (on == _flatShown) return;
    _flatShown = on;
    _sky.paint = Paint()..color = on ? _arena.backgroundColour : const Color(0x00000000);
    _floor.paint = Paint()..color = on ? _arena.floorColour : const Color(0x00000000);
  }

  /// The match moved to another arena (a new round, the demo's next match,
  /// the Test Lab): move the floor, the background and the camera's world
  /// there, and snap the camera to it.
  void _followArena() {
    final a = match.arena;
    if (a == null || a == _arena) return;
    _arena = a;
    _floor
      ..position = Vector2(0, a.floorY)
      ..size = Vector2(a.width, a.height - a.floorY)
      ..paint = (Paint()..color = _flatShown ? a.floorColour : const Color(0x00000000));
    _sky
      ..size = Vector2(a.width, a.floorY)
      ..paint = (Paint()..color = _flatShown ? a.backgroundColour : const Color(0x00000000));
    followCamera.resize(a.width, a.height);
    _roundsSeen = -1; // the camera snaps next frame
  }

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.center; // the camera's position is the middle of the screen
    unawaited(sounds.preload()); // loads in the background; the game doesn't wait

    _floor = RectangleComponent(
      position: Vector2(0, floorY),
      size: Vector2(_arena.width, _arena.height - floorY),
      paint: Paint()..color = _arena.floorColour,
    );
    world.add(_floor);
    _sky = RectangleComponent(
      size: Vector2(_arena.width, floorY),
      paint: Paint()..color = _arena.backgroundColour,
      priority: -100, // behind everything
    );
    world.add(_sky);
    world.add(_FoldedFloor(this));
    camera.backdrop.add(_backdrop); // the folded sky, behind the world (screen space, parallax)

    // The fighters, from the roster (their colour and art) at the arena's starts, player 1 facing right.
    final starts = startsFor(_arena, inputs.length);
    final made = [
      for (var i = 0; i < inputs.length; i++)
        Fighter(
          color: roster[i].colour,
          art: roster[i].makeArt(), // the folded art, or the classic one (Test Lab "Art style")
          input: inputs[i],
          facingRight: i.isEven,
          startPosition: Vector2(starts[i].x, floorY),
          arena: _arena.layout,
        ),
    ];
    p1 = made[0];
    p2 = made[1];
    _budgeted(matchParticles, made); // (the match's fighters share one budget, never How to Play's or a screen's)
    for (final f in made) {
      f.onDash = () => _play(Sfx.dash);
      f.onShove = (shoved) {
        _play(Sfx.shove); // a body bump (the dash sound already played)
        shoved.flash();
        fx.event(CameraEvent.shove);
        fx.kick(Offset(shoved.position.x - f.position.x, 0), CameraFx.punchKick);
        f.art.shoveLanded(); // (drawing only: the folded art's shoulder charge)
      };
      f.onSpring = () {
        _play(Sfx.spring);
        fx.event(CameraEvent.spring);
      };
      f.onDashIntoWall = () => fx.event(CameraEvent.dashIntoWall);
      f.onJump = () => _play(Sfx.jump);
    }
    for (final f in made) {
      f.onSwing = () => _play(Sfx.swing);
      f.onLand = () {
        _play(Sfx.land);
        if (f.lastFallDrop > CameraFx.highFall) fx.event(CameraEvent.highLanding);
        _landedOnTree(f); // (a branch's leaves bounce: drawing only)
      };
      f.onKo = (cause) {
        _play(_koSound(f, cause)); // (layered on the hit's own sound)
        // (No zoom punch: every knockout ends the round, and the slow motion's gentler zoom does it, see [_updateFx].)
        rumble.play(_padsOf(f), Rumble.ko);
        final by = f.koBy;
        if (cause == KoCause.saw && by != null) rumble.play(_padsOf(by), Rumble.sawCut); // (the cut that ends it: the holder feels it too)
      };
      f.onStickBreak = f.onFanBreak = () {
        _play(Sfx.stickBreak);
        f.art.crumpleStick(); // (a used-up fan crumples the same way)
      };
      f.onJetpackEmpty = () {
        _play(Sfx.sputter);
        world.add(_DroppedPack(f)); // it falls off and fades
      };
      f.onGasCanEmpty = () => world.add(_DroppedPack(f, draw: drawGasCan, fromHand: true)); // the empty can fades away
      f.onSawStart = () {
        _play(Sfx.sawStart);
        rumble.sawStarted(_padsOf(f)); // the kick (only the holder's pad; not in the demo; SCREEN SHAKE scales it)
      };
      f.onSawEmpty = () {
        _play(Sfx.sputter);
        world.add(_BinnedItem(f, ItemKind.saw)); // out of fuel: it sputters and is gone
      };
      f.onThrowAway = (kind) {
        _play(Sfx.throwAway); // crumpled into a ball
        world.add(_BinnedItem(f, kind)); // it drops from the hand, crumples into a ball and fades (only a drawing)
      };
    }
    world.addAll(made);
    camera.viewport.add(_TitleBand(this)); // fixed on screen, under the title text
    camera.viewport.add(_CameraFxOverlay(this)); // Task 9.1: the white flash and the dark screen edge, over the world, under the text
    match = MatchController(p1, p2, more: made.sublist(2))
      ..classicFighters = [p1, p2] // (2 PLAYERS, Survival and the demo: Prism and Ember; 4 PLAYERS: whoever joined)
      ..useFighters([p1, p2])
      ..onHit = (defender) {
        final attacker = defender.koBy ?? match.nearestEnemy(defender) ?? defender; // (who did it; with two fighters, the other)
        if (attacker.state == FighterState.attacking) {
          attacker.art.impact(landed: true, at: attacker.isStickSwing ? stickContact(attacker, defender) : null); // (drawing only: the impact star and hit-stop)
        }
        _play(defender.koCause == KoCause.stick ? Sfx.stickHit : Sfx.punch);
        defender.flash();
        fx.event(CameraEvent.hit);
        if (defender.state == FighterState.defeated) fx.event(CameraEvent.koHit);
        fx.kick(Offset(defender.position.x - attacker.position.x, 0), CameraFx.punchKick);
        rumble.play(_padsOf(defender), Rumble.hit);
        rumble.play(_padsOf(attacker), Rumble.landed);
      }
      ..onBlock = (contact) {
        for (final f in fighters) {
          if (f.state == FighterState.attacking) f.art.impact(); // (drawing only)
          if (f.isBlocking) f.art.blocked(); // (drawing only: the folded shield lights up)
        }
        _play(Sfx.block);
        world.add(_Spark(Vector2(contact.dx, contact.dy)));
        fx.event(CameraEvent.block);
        for (final f in fighters) {
          if (f.isBlocking) rumble.play(_padsOf(f), Rumble.block);
        }
      }
      ..onPickup = ((_) => _play(Sfx.pickup))
      ..onThrow = ((_) => _play(Sfx.grenadeThrow))
      ..onDartThrow = ((_) => _play(Sfx.dart))
      ..onFanHit = (blown) {
        _play(Sfx.wind); // a gust
        fx.event(CameraEvent.shove);
        final from = match.nearestEnemy(blown) ?? blown; // (the fan's swinger: with two fighters, the other)
        fx.kick(Offset(blown.position.x - from.position.x, 0), CameraFx.punchKick);
      }
      ..onFanSwing = (swinger, what) {
        if (!isProd && lab.logFanSwings) debugPrint('[fan] P${match.playerOf(swinger)} swing: $what'); // (Test Lab "Log fan swings")
      }
      ..onMineFizzle = (mine) {
        _play(Sfx.fizzle);
        world.add(_Burst(Vector2(mine.x, mine.surfaceY - 6), radius: FighterGame.puffRadius)); // a small paper puff, no blast
      }
      ..onMineBurst = (mine, caught) {
        _play(Sfx.blast);
        world.add(_Burst(Vector2(mine.x, mine.surfaceY - Mine.height), radius: Mine.blastRadius));
        for (final f in caught) {
          f.flash();
        }
        _blastFx(Offset(mine.x, mine.surfaceY - Mine.height), caught.isEmpty ? CameraEvent.blastMiss : CameraEvent.blast, caught, radius: Mine.blastRadius);
      }
      ..onBurst = (bomb, caught) {
        _play(Sfx.blast);
        world.add(_Burst(Vector2(bomb.x, bomb.y)));
        for (final f in caught) {
          f.flash();
        }
        // A strong shake if it caught someone, a smaller one if it missed.
        _blastFx(Offset(bomb.x, bomb.y), caught.isEmpty ? CameraEvent.blastMiss : CameraEvent.blast, caught, radius: Bomb.blastRadius);
      }
      ..onStrikeBlast = (b, caught) {
        // Task 10.4: an air strike missile (a grenade's blast, the big blast effects); Task 10.9: a quadcopter crashing
        // (a small one, about half the shake).
        final drone = b.cause == KoCause.drone;
        _play(Sfx.blast);
        world.add(_Burst(Vector2(b.centre.dx, b.centre.dy), radius: b.radius));
        for (final f in caught) {
          f.flash();
        }
        _blastFx(b.centre, drone ? CameraEvent.droneBlast : CameraEvent.airStrikeBlast, caught, radius: b.radius);
      }
      ..onIgnite = ((_) {
        _play(Sfx.ignite);
        fx.event(CameraEvent.fireCatches);
      })
      ..onBurn = (burned) {
        _play(Sfx.punch);
        burned.flash();
        world.add(_Whoosh(Vector2(burned.position.x, burned.position.y - 10)));
        fx.event(CameraEvent.fireCatches);
        fx.event(CameraEvent.koHit);
      }
      ..onFight = (() => _play(Sfx.fight))
      ..onCountdownStart = (() => _play(Sfx.ready))
      ..onRoundWon = ((_) {
        if (!match.matchDecided) _play(Sfx.roundWin); // (the round that takes the match: only the match-win sound, round_win.mp3 once)
      })
      ..onTimeUp = (() => _play(Sfx.timeUp))
      ..onMineSet = ((_) => _play(Sfx.mineSet))
      ..onPour = ((_) => _play(Sfx.pour))
      ..onMatchWon = () {
        // (A Survival run ends silently.)
        if (match.mode != GameMode.survival) _play(Sfx.win);
      };
    final store = _givenStore ?? createBrowserStore();
    leaderboard = Leaderboard(store);
    _live = LiveReporter(store);
    sounds.useStore(store); // the SOUND setting is remembered (rf_sound)
    _store = store;
    _readShakeSetting(); // ...and SCREEN SHAKE (rf_shake)
    _readRumbleSetting(); // ...and CONTROLLER RUMBLE (rf_rumble)
    flow = ScreenFlow(match,
        settings: LinkedSettings(get: _settingNow, set: _setSetting, defaults: _settingDefault),
        onSound: (sfx) => sounds.play(sfx, force: true), // (a click is the player's own)
        leaderboard: leaderboard);
    match.arenas = Arenas.shuffled(Random()); // a new order each time the page opens (no two of a country in a row)
    match.useArenas(); // the arenas loop: 2 PLAYERS by round, Survival by opponent, the demo by match
    lab = TestLab(match, flow: flow, componentCount: () => componentCount, setArena: setArena, store: store, openBuilder: openBuilder, sounds: sounds,
        cameraFx: _labCameraFx, trauma: () => fx.trauma);
    arenaLibrary = ArenaLibrary(store);
    camera.viewport.add(_Screens(this));

    _banner = _text(Vector2(arenaWidth / 2, bannerY), 56, anchor: Anchor.center, title: true, fullSize: true, display: true);
    camera.viewport.add(_arenaLabel = _ArenaName());
    _timer = _text(Vector2(arenaWidth / 2, 40), 44, anchor: Anchor.topCenter);
    camera.viewport.add(_ScorePips(this)..position = Vector2(arenaWidth / 2, 116));
    camera.viewport.add(_FirstMatchKeysRows(this));
    camera.viewport.add(_ItemArrows(this));
    world.add(_ArenaPieces(this));
    world.add(_HazardPieces(this));
    world.add(_Mines(this));
    world.add(_GasStrips(this));
    world.add(_Flames(this));
    world.add(_Wind(this));
    world.add(_SeaWater(this));
    void wallHit(bool broke) {
      _play(broke ? Sfx.wallBreak : (match.hazards.sawing ? Sfx.sawCut : Sfx.wallHit));
      fx.event(broke ? CameraEvent.wallBreak : CameraEvent.wallHit);
      if (match.hazards.sawing) _sawCutAt = _clock; // (a chainsaw cutting a wall: the light rumble, see [_updateFx])
    }

    match.hazards.onWallHit = (_, broke) => wallHit(broke);
    match.hazards.onBlockHit = (_, broke) => wallHit(broke);
    for (final f in fighters) {
      f.onSpikes = () {
        _play(Sfx.punch);
        f.flash();
        world.add(_Pop(Vector2(f.position.x, f.position.y - f.size.y / 2)));
        fx.event(CameraEvent.hit);
        fx.event(CameraEvent.koHit);
      };
      f.onPit = () {
        _play(Sfx.punch);
        f.flash();
        world.add(_Pop(Vector2(f.position.x, floorY - Pit.tackHeight)));
        fx.event(CameraEvent.hit);
        fx.event(CameraEvent.koHit);
      };
      f.onSea = () {
        _play(Sfx.punch);
        world.add(_Splash(Vector2(f.position.x, floorY + Sea.surfaceDrop), lava: arena.layout.seaUnder(f.position.x)?.lava ?? false));
        fx.event(CameraEvent.splash);
      };
      f.onMineRefused = () => _play(Sfx.nope);
    }
    world.add(_StationBooths(this));
    world.add(_StationFronts(this));
    world.add(_StationShots(this));
    world.add(_StrikeCrosshairs(this));
    match.stations
      ..onEnter = ((_, _) => _play(Sfx.stationEnter))
      ..onMissileLaunch = ((_) => _play(Sfx.missile))
      ..onLeave = ((_, _) => _play(Sfx.stationExit))
      ..onReady = ((_) => _play(Sfx.readyDing))
      ..onStrike = (s, broke) {
        if (broke) {
          _play(Sfx.wallBreak);
          final box = s.station.rect(floorY);
          _blastFx(box.center, CameraEvent.boothBreak, const [], radius: max(box.width, box.height) / 2); // (one inside: its own KO, see onBoothKo)
          final inside = s.user;
          if (inside != null) rumble.play(_padsOf(inside), Rumble.booth);
        } else {
          _play(Sfx.wallHit);
        }
      }
      ..onMissileBlast = (m) {
        _play(Sfx.blast);
        world.add(_Burst(Vector2(m.x, m.y), radius: Missile.blastRadius)); // a blast bigger than a grenade's
        final at = Offset(m.x, m.y);
        _blastFx(at, CameraEvent.missileBlast, [for (final f in fighters) if ((f.body.center - at).distance <= Missile.blastRadius) f], radius: Missile.blastRadius);
      }
      ..onDroneShoot = ((_) => _play(Sfx.dart))
      ..onDroneEmpty = ((_) => _play(Sfx.droneEmpty))
      ..onDroneBroken = (r) {
        _play(Sfx.wallBreak);
        world.add(_Burst(Vector2(r.x, r.y - Drone.height / 2), radius: FighterGame.puffRadius));
      }
      ..onAirStrikeCalled = ((_) => _play(Sfx.airStrike)) // (the warning starts)
      ..onStrikeFizzle = (m, {required lava}) {
        _play(Sfx.fizzle);
        world.add(_Splash(Vector2(m.x, floorY + Sea.surfaceDrop), lava: lava)); // (down in the sea or lava: no blast)
      };
    world.add(_FloorItems(this));
    world.add(_ThrownBomb(this));
    world.add(_AimArcs(this));
    world.add(_ThrownDarts(this));
    _beaten = _text(Vector2(arenaWidth / 2, 100), 26, anchor: Anchor.topCenter);
    _corners = [for (var i = 0; i < match.all.length; i++) _cornerText(roster[i])];

    // Title and main menu, top to bottom: title, (menu,) controls for the highlighted mode, bests.
    _title = _text(Vector2(arenaWidth / 2, titleY), 96, anchor: Anchor.center, title: true, fullSize: true);
    _titleLine = _text(Vector2(arenaWidth / 2, titleLineY), 30, anchor: Anchor.center);
    _demoLabel = _text(Vector2(arenaWidth - 16, 16), 18, anchor: Anchor.topRight, color: grey, priority: labelPriority);
    // The demo's arena: the same look as the name during a fight (the small one under the timer), its right end here.
    camera.viewport.add(_demoArena = _ArenaName(align: 1)
      ..at = const Offset(arenaWidth - 16, demoArenaY)
      ..size = arenaNameFightScale
      ..opacity = arenaNameFightOpacity);
    _pinnedNote = _text(Vector2(arenaWidth - 16, demoPinnedNoteY), 15, anchor: Anchor.topRight, color: grey);

    _winner = _text(Vector2(arenaWidth / 2, 230), 88, anchor: Anchor.center, title: true, display: true);
    _finalScore = _text(Vector2(arenaWidth / 2, 330), 56, anchor: Anchor.center);
    _streakLine = _text(Vector2(arenaWidth / 2, 405), 32, anchor: Anchor.center);


    if (!isProd) {
      _text(Vector2(16, arenaHeight - 3), 18, anchor: Anchor.bottomLeft, color: const Color(0xFFFFEB3B), priority: labelPriority).text =
          appEnv.toUpperCase();
      _fpsLabel = _text(Vector2(56, arenaHeight - 3), 18, anchor: Anchor.bottomLeft, color: const Color(0xFFFFEB3B), priority: labelPriority);
    }

    if (!isProd) {
      world.add(_LabHitboxes(this)); // in the world, so they follow the camera
      camera.viewport.add(_LabLabels(this)); // fixed on screen
      camera.viewport.add(_LabPanel(this));
      camera.viewport.add(HazardGallery(this));
    }

    // Version in the bottom-right corner, e.g. "v0.2.0" (prod) or "v0.2.0 · 1a2b3c4" (QA/dev).
    _text(Vector2(arenaWidth - 16, arenaHeight - 3), 18, anchor: Anchor.bottomRight, color: grey, priority: labelPriority).text =
        versionLabel;
  }

  /// Follow the fighters with the camera (the shake goes on top). A new
  /// round, the menus and the initials snap straight to the fighters instead
  /// of gliding, so a round always starts from its start view.
  void _updateCamera(double dt) {
    // Every fighter still in the round (Task 10.0): the first one, and a box round all the others (two fighters:
    // exactly player 1's and player 2's bodies, as always).
    final framed = match.inRound;
    final a = framed.first.body, b = framed.length == 1 ? a : framed.skip(1).map((f) => f.body).reduce((x, y) => x.expandToInclude(y));
    if (builderOpen) return _builderCamera();
    final extras = match.stations.cameraTargets; // a missile, a drone or an air strike's target zone: framed too
    if (!fightersShown || match.roundsStarted != _roundsSeen) {
      _roundsSeen = match.roundsStarted;
      followCamera.snap(a, b, extras);
      fx.clear(); // (and nothing left over from the last round's knockout: no slow-motion pull, zoom punch or shake)
    } else {
      followCamera.follow(dt, a, b, extras);
    }
    // Task 9.1: the effects on top of the followed view (see camera_fx.dart).
    var c = followCamera.centre, z = followCamera.zoom;
    {
      final spot = fx.slowSpot;
      if (spot != null) {
        // Towards the knockout, but not so far that the other fighter (or a shot) leaves the view: less if it would.
        var pull = CameraFx.slowPull * fx.slowWeight;
        for (var i = 0; i < 5; i++) {
          if (CameraFx.zoomKeeping(followCamera.clampedFor(Offset.lerp(c, spot, pull)!, z), [a, b, ...extras], 0) >= z - 1e-9) break;
          pull /= 2;
        }
        c = Offset.lerp(c, spot, pull)!;
      }
      final closer = fx.punchNow + CameraFx.slowZoom * fx.slowWeight + (_finalSeconds && !match.demo ? CameraFx.creepFor(match.roundTimeLeft) : 0);
      if (closer > 0 || spot != null) {
        // Closer, but never hiding a fighter or a shot: checked from where the view really ends up (kept inside the
        // world at that zoom), twice, as moving it back in can bring a fighter nearer the edge.
        final keep = [a, b, ...extras], base = z;
        for (var i = 0; i < 2; i++) {
          z = min(base * (1 + closer), CameraFx.zoomKeeping(followCamera.clampedFor(c, z), keep, base));
        }
        c = followCamera.clampedFor(c, z);
        if (CameraFx.zoomKeeping(c, keep, base) < z) z = CameraFx.zoomKeeping(c, keep, base);
      }
    }
    if (winnerSpotlight && fx.level != ShakeLevel.off) {
      // The winner spotlight: in on where the winner stood, easing in over [spotlightZoomTime] (not with SCREEN SHAKE OFF).
      final t = min(1.0, flow.screenAge / spotlightZoomTime), p = t * t * (3 - 2 * t);
      z *= 1 + spotlightZoom * p;
      c = followCamera.clampedFor(Offset.lerp(c, match.all[match.matchWinner - 1].body.center, p)!, z);
    }
    // The shake and the kick (screen pixels: world pixels at this zoom), and the tilt; never past the world's edges.
    final tiltReach = fx.level == ShakeLevel.full ? fx.shake * fx.shake * CameraFx.maxTilt : 0.0;
    final (at, zz) = followCamera.shakenView((fx.shakeOffset + fx.kickOffset) / z,
        tilt: fx.tilt, reach: (fx.shakeSize + fx.kickOffset.distance) / z, tiltReach: tiltReach, at: c, z: z);
    camera.viewfinder
      ..zoom = zz
      ..angle = fx.tilt
      ..position = Vector2(at.dx, at.dy);
  }

  /// Every component in the world and on the screen (Test Lab's "Demo stats" and the soak test).
  int get componentCount => world.descendants().length + camera.viewport.descendants().length;

  /// The pads of the controllers playing [f] (none for a keyboard player, a CPU or in the demo), for the rumble.
  List<int> _padsOf(Fighter f) {
    if (match.demo || match.isCpu(f)) return const [];
    return [for (final p in _padFramesOf(match.playerOf(f))) p.index];
  }

  /// 4 PLAYERS (Task 10.1): what joined player [player]'s slot (null: nobody, or not 4 PLAYERS).
  InputSource? _sourceOf(int player) =>
      match.mode == GameMode.party && player <= flow.party.slots.length ? flow.party.slots[player - 1].source : null;

  /// The controllers driving player [player] this frame: in 4 PLAYERS the one that joined its slot; otherwise
  /// 2 PLAYERS' and Survival's fixed wiring (see Gamepads.padsFor).
  List<PadFrame> _padFramesOf(int player) {
    if (match.mode != GameMode.party) return pads.padsFor(player, match.mode);
    final src = _sourceOf(player);
    return src != null && src.isPad ? pads.framesOf(src.pad) : const [];
  }

  /// The key set driving player [player]: in 4 PLAYERS the set that joined its slot (A or B); otherwise the fixed one.
  KeyMap? _keysOf(int player) {
    if (match.mode != GameMode.party) return keysFor(match.mode, player);
    return switch (_sourceOf(player)?.kind) { SourceKind.keysA => player1Keys, SourceKind.keysB => player2Keys, _ => null };
  }

  /// [at] is inside what the camera shows now.
  bool _onScreen(Offset at) => followCamera.visible.contains(at);

  /// A blast at [at] ([e]: what kind, [radius]: its blast circle) that caught [caught] (Task 10.3): the shockwave
  /// ring; the shake (less far from the view, at least half its full amount on screen) and a kick away from it; on
  /// screen a zoom punch, the flash and the dark edge, and a short hit stop; the rumble on the pads of every fighter on
  /// screen (full if caught, weaker further away).
  void _blastFx(Offset at, CameraEvent e, List<Fighter> caught, {required double radius}) {
    world.add(_Shockwave(Vector2(at.dx, at.dy), radius * CameraFx.ringScale));
    final view = followCamera.centre, onScreen = _onScreen(at);
    fx.event(e, at: at, viewCentre: view, onScreen: onScreen);
    fx.kick(view - at, CameraFx.blastKick * CameraFx.distanceShare(at, view, onScreen: onScreen),
        cap: CameraFx.pileCap(e) == null ? null : CameraFx.blastKick); // (an air strike's blasts don't pile up)
    if (onScreen || caught.isNotEmpty) {
      fx.punch(CameraFx.blastPunch);
      fx.flash(peak: caught.isNotEmpty ? CameraFx.flashPeak : CameraFx.blastFlash);
      final stop = fx.blastHitStop(caught: caught.isNotEmpty);
      if (stop > 0 && match.phase == MatchPhase.fighting) match.hitStopLeft = max(match.hitStopLeft, stop);
    }
    for (final f in fighters) {
      if (!caught.contains(f) && !_onScreen(f.body.center)) continue;
      rumble.blastNear(_padsOf(f), (f.body.center - at).distance, caught: caught.contains(f));
    }
  }

  double _sawCutAt = -1; // when a chainsaw last cut a wall or a block (the clock)

  /// Every frame: the camera effects move on ([dt] game time, [realDt] real), a chainsaw cutting keeps its rumble,
  /// a round's deciding knockout starts the slow motion and the flash, the final seconds tick, and the rumble is only
  /// allowed while people fight a round.
  void _updateFx(double dt, double realDt, {required bool frozen}) {
    fx
      ..demo = match.demo
      ..update(frozen ? 0 : dt, realDt: realDt);
    final fighting = match.phase == MatchPhase.fighting;
    final playing = flow.screen == Screen.playing && !frozen && !match.demo;
    for (final f in fighters) {
      if (fighting && f.sawCutting && (_clock - _sawCutAt < 0.15 || match.hazards.sawing)) fx.holdTrauma(CameraFx.sawRumble);
      if (playing && fighting && f.sawRunning) rumble.sawRunning(_padsOf(f), cutting: match.sawCuttingSomething(f));
    }
    // A round's deciding knockout (not a time-out): slow motion towards it, the flash and the dark edge.
    if (_phaseSeen == MatchPhase.fighting && match.phase == MatchPhase.roundOver) {
      final down = fighters.where((f) => f.state == FighterState.defeated).toList();
      if (down.isNotEmpty) {
        fx.slowMotion(down.map((f) => f.body.center).reduce((a, b) => (a + b) / 2));
        fx.flash(peak: CameraFx.koFlash);
      }
    }
    _phaseSeen = match.phase;
    // The final seconds: a quiet tick at each of the last [CameraFx.ticks].
    final whole = match.roundTimeLeft.ceil();
    if (fighting && whole <= CameraFx.ticks && whole >= 1 && whole != _tickSeen && match.roundTimeLeft < whole) _play(Sfx.tick);
    _tickSeen = fighting ? whole : 0;
    // Rumble: only while people fight a round; a pause, a menu, the demo or the round's end stops it (one already
    // going at the round's deciding knockout runs out, the round's end screen starts none).
    rumble
      ..allowed = playing && fighting
      ..update(realDt);
    if (!playing || !(fighting || match.phase == MatchPhase.roundOver)) rumble.stopAll();
  }

  // --- The SETTINGS screen's settings (see settings.dart) ---

  int _settingNow(SettingItem item) => switch (item) {
        SettingItem.sound => sounds.level.index,
        SettingItem.music => sounds.music.level.index,
        SettingItem.shake => fx.level.index,
        SettingItem.rumble => rumble.enabled ? 1 : 0,
      };

  void _setSetting(SettingItem item, int value) {
    switch (item) {
      case SettingItem.sound:
        sounds.level = SoundLevel.values[value];
      case SettingItem.music:
        sounds.music.level = MusicLevel.values[value];
      case SettingItem.shake:
        shakeLevel = ShakeLevel.values[value];
      case SettingItem.rumble:
        rumbleOn = value == 1;
    }
  }

  /// What a first visit has: the same values the sound, music, camera and rumble start with.
  int _settingDefault(SettingItem item) => switch (item) {
        SettingItem.sound => Sounds.defaultLevel.index,
        SettingItem.music => Music.defaultLevel.index,
        SettingItem.shake => ShakeLevel.full.index,
        SettingItem.rumble => 1,
      };

  /// The CONTROLLER RUMBLE setting (rf_rumble). Turned ON, the controller that did it gives a short buzz.
  set rumbleOn(bool on) {
    final was = rumble.enabled;
    rumble.enabled = on;
    if (!on) rumble.stopAll();
    _store?.write(Rumble.settingKey, on ? 'on' : 'off');
    final pad = pads.lastPressed;
    if (on && !was && pad != null && lastInput == InputKind.pad) rumble.playSample(pad);
  }

  void _readRumbleSetting() => rumble.enabled = _store?.read(Rumble.settingKey) != 'off';

  /// The SCREEN SHAKE setting: [level] for the camera, remembered in the browser (rf_shake). (The rumble has its own
  /// setting now: see [rumbleOn].)
  set shakeLevel(ShakeLevel level) {
    fx.level = level;
    if (level == ShakeLevel.off) {
      fx.clear(); // (nothing left shaking)
      rumble.stopAll();
    }
    _store?.write(shakeSettingKey, level.name);
  }

  ShakeLevel get shakeLevel => fx.level;

  /// Task 11.7: the country arenas' weather is drawn (folded look only, see [_FoldedBackdrop]): unless the Test Lab
  /// line "Weather layer" is OFF, or SCREEN SHAKE is OFF (motion-sensitive players).
  bool get weatherShown => lab.weatherOn && fx.level != ShakeLevel.off;

  /// Step SCREEN SHAKE: 1 the next one (OFF -> LOW -> FULL -> OFF), -1 back.
  void stepShake(int step) => shakeLevel = ShakeLevel.values[(fx.level.index + step) % ShakeLevel.values.length];

  void _readShakeSetting() {
    final saved = _store?.read(shakeSettingKey);
    fx.level = ShakeLevel.values.where((l) => l.name == saved).firstOrNull ?? ShakeLevel.full;
  }

  /// Test Lab "Camera FX": play [TestLab.cameraFxNames]' effect [which] now, between or on the fighters.
  void _labCameraFx(int which) {
    switch (TestLab.cameraFxNames[which]) {
      case 'punch':
        fx.event(CameraEvent.hit);
        fx.event(CameraEvent.koHit);
        fx.kick(Offset(p2.position.x - p1.position.x, 0), CameraFx.punchKick);
        fx.punch(CameraFx.koPunch);
      case 'block':
        fx.event(CameraEvent.block);
      case 'grenade blast':
        _blastFx(p2.body.center, CameraEvent.blast, [p2], radius: Bomb.blastRadius);
      case 'grenade miss':
        _blastFx(Offset((p1.position.x + p2.position.x) / 2, p2.body.center.dy), CameraEvent.blastMiss, const [], radius: Bomb.blastRadius);
      case 'mine blast':
        _blastFx(p2.body.center, CameraEvent.blast, [p2], radius: Mine.blastRadius);
      case 'air strike':
        _blastFx(p2.body.center, CameraEvent.airStrikeBlast, [p2], radius: Bomb.blastRadius);
      case 'missile blast':
        _blastFx(p2.body.center, CameraEvent.missileBlast, [p2], radius: Missile.blastRadius);
      case 'booth breaks':
        _blastFx(p2.body.center, CameraEvent.boothBreak, const [], radius: Bomb.blastRadius);
      case 'fire catches':
        fx.event(CameraEvent.fireCatches);
      case 'wall breaks':
        fx.event(CameraEvent.wallBreak);
      case 'KO slow-mo':
        fx.slowMotion(p2.body.center);
        fx.flash();
    }
  }

  /// The final seconds are on: the creep-in (not in the demo), the faint dark edge, the timer's pulse.
  bool get _finalSeconds => match.phase == MatchPhase.fighting && match.roundTimeLeft < CameraFx.finalTime;

  /// A fighter's name in its corner of the screen during a match (see RosterEntry.corner), in its colour.
  TextComponent _cornerText(RosterEntry r) => switch (r.corner) {
        HudCorner.topLeft => _text(Vector2(40, 40), 30, color: r.colour),
        HudCorner.topRight => _text(Vector2(arenaWidth - 40, 40), 30, anchor: Anchor.topRight, color: r.colour),
        HudCorner.bottomLeft => _text(Vector2(40, arenaHeight - 60), 30, anchor: Anchor.bottomLeft, color: r.colour),
        HudCorner.bottomRight => _text(Vector2(arenaWidth - 40, arenaHeight - 60), 30, anchor: Anchor.bottomRight, color: r.colour),
      };

  /// On-screen text at [fontSize] before [UiText.scale] ([title]: bold; [fullSize]: not made smaller).
  TextComponent _text(Vector2 pos, double fontSize,
      {Anchor anchor = Anchor.topLeft, Color color = const Color(0xFFFFFFFF), bool title = false, bool fullSize = false, bool display = false, int priority = 0}) {
    final t = TextComponent(
      text: '',
      position: pos,
      anchor: anchor,
      priority: priority,
      textRenderer: UiText.paint(fontSize, color, title: title, fullSize: fullSize, display: display),
    );
    camera.viewport.add(t); // on-screen text stays put while the camera moves
    return t;
  }

  /// The longest frame the game counts: a longer one (the browser paused the page: a hidden tab, a sleeping laptop, a
  /// modal, a slow frame) counts as this much, so the game just runs slower for that frame instead of jumping ahead.
  /// At 20 frames a second or faster nothing changes. Everything takes its time from here: the match, its timers, the
  /// CPU, the physics, the camera, the effects, the music fades and How to Play's demos.
  static const double maxFrameTime = frame.maxFrameTime;

  DateTime? _hiddenAt; // when the page was hidden (null: shown)

  /// The page was hidden ([visible] false) or shown again (document visibilitychange, see page_visibility.dart; [now]
  /// for tests). Hidden: the looping sounds stop (nothing keeps sawing in a background tab). Shown: [ScreenFlow] hears
  /// how long it was away: the idle timers count that time, and a real match is paused (the demo just goes on).
  void pageVisibilityChanged(bool visible, {DateTime? now}) {
    final t = now ?? DateTime.now();
    if (!visible) {
      _hiddenAt ??= t;
      sounds.stopLoops();
      touchReleaseAll(); // (nothing held by a finger stays held)
      return;
    }
    final at = _hiddenAt;
    _hiddenAt = null;
    if (at == null) return;
    flow.pageShownAfter(t.difference(at).inMicroseconds / Duration.microsecondsPerSecond);
  }

  @override
  void update(double dt) {
    dt = min(dt, maxFrameTime); // (see [maxFrameTime])
    // Test Lab: the game stands still while its panel is open, and runs at a quarter speed in slow motion.
    if (!isProd) lab.noteFrame(dt);
    // (Task 9.1: a round's deciding knockout runs in slow motion for a moment, see CameraFx.timeScale.)
    final gameDt = (isProd ? dt : lab.gameTime(dt)) * fx.timeScale;
    if (!isProd) lab.update(gameDt);
    _readPads(dt);
    _touchToFighters();
    _repeatHeldKeys(dt);
    if (builderOpen) return _builderUpdate(dt);
    if (_builderTest && match.phase == MatchPhase.title) endBuilderTest(); // (the test match went back to the title by itself)
    final wasDemo = flow.demoRunning;
    flow.update(gameDt); // moves the match on, unless it is paused
    if (wasDemo && !flow.demoRunning) _clearEffects();
    if (flow.screen != _soundScreen) {
      _soundScreen = flow.screen;
      sounds.stopLoops(); // a new screen: no loop carries over
      if (_soundScreen == Screen.title) {
        sounds.readSetting(); // (the board's staff reset may have put it back to HIGH)
        _readShakeSetting(); // (...and SCREEN SHAKE back to FULL)
        _readRumbleSetting(); // (...and CONTROLLER RUMBLE back to ON)
      }
    }
    if (flow.screen == Screen.join) {
      for (final f in joinFighters) {
        f.update(gameDt); // (their guard: breathing, as in a match)
      }
    } else {
      joinParticles.clear(); // (nothing of the JOIN cards counts once they're gone)
    }
    if (match.roundsStarted != _particlesRound) {
      _particlesRound = match.roundsStarted;
      matchParticles.clear(); // a new round (or match): nothing stale left in the fighters' budget
    }
    final spotlight = winnerSpotlight;
    if (spotlight && !_spotlightOn) confetti.start(rosterFor(match.matchWinner).colour); // the winner spotlight appears
    _spotlightOn = spotlight;
    if (!spotlight) podiumParticles.clear();
    if (spotlight) {
      for (final f in podiumFighters) {
        f.update(gameDt); // (the winner's guard breathes)
      }
      confetti.update(gameDt);
    }
    if (flow.screen == Screen.howToPlay) {
      flow.howToTouch = lastInput == InputKind.touch; // (with touch only: the phone's pages, two bigger cards each)
      howTo.update(gameDt, flow.howToPage, touch: flow.howToTouch); // (cosmetic only: no sounds, nothing in the world)
    } else if (howTo.running) {
      howTo.close(); // left the screen: nothing of the demos is kept
    }
    final frozen = flow.frozen; // paused or "Still there?": nothing moves, not even the animations
    _updateTrees(frozen ? 0 : gameDt);
    _updateMenus(dt);
    _updateLoops(frozen || gameDt == 0);
    if (match.matchesBegun != _musicMatch) {
      _musicMatch = match.matchesBegun;
      sounds.music.newMatch(); // (the arena songs start over in a new match; within one they carry on)
    }
    sounds.music.update(dt, // (real time: the fades go on under the Test Lab panel too)
        want: musicFor(flow.screen, overMatch: flow.settingsOverMatch),
        song: match.arena?.themeId, // Task 11.1: the arena's own song, if its theme has one
        next: match.upcomingArena?.themeId,
        dim: flow.screen == Screen.paused || flow.screen == Screen.controls || flow.screen == Screen.stillThere);
    super.update(frozen ? 0 : gameDt);
    for (final f in fighters) {
      if (f.floats) {
        f.floatT += frozen ? 0 : gameDt; // in the sea: it floats (drawn by the sea, see _SeaWater)
      } else if (f.fellInSea) {
        f.sunk = min(f.sunk + sinkSpeed * (frozen ? 0 : gameDt), f.size.y + 40); // into the lava, out of sight
      }
    }
    _clock += dt;
    _updateFx(gameDt, dt, frozen: frozen);
    _showFlatSkyAndFloor(!ArtStyle.folded); // (the folded style draws its own: _FoldedBackdrop, _FoldedFloor)

    final screen = flow.screen;
    final onTitle = screen == Screen.title;
    final onWinner = screen == Screen.results;
    final onEntry = screen == Screen.initials;
    final demo = flow.demoRunning;
    flow.reportLive(_live, DateTime.now());
    // No fighters on the menus and the initials; on the title only in the demo.
    _fightersShown = (demo || !flow.onMenus) && !onEntry;
    for (final f in match.all) {
      // (Task 10.0: a fighter out of the round goes once its knockout has been seen: [outShownTime]. Not playing: hidden.)
      _outFor[f] = f.isOut ? (_outFor[f] ?? 0) + (frozen ? 0 : gameDt) : 0;
      f.isVisible = _fightersShown && !winnerSpotlight && fighters.contains(f) && _outFor[f]! < outShownTime; // (the spotlight draws its own)
    }
    if (!fightOnScreen && world.children.any(_isEffect)) _clearEffects(); // nothing from the fight is left on these screens
    _followArena();
    _updateCamera(frozen ? 0 : gameDt);
    // The winner screen and the initials have their own big text. The title demo shows no banner ("ROUND 1", "FIGHT!",
    // "EMBER WINS THE ROUND") and no arena name in the middle: the title stays calm, its arena is in the corner.
    _banner.text = demo || flow.onMenus || onWinner || onEntry ? '' : match.banner;
    _banner.position.y = bannerY;
    // The arena's name and flag: under "ROUND n" / "FIGHT!" through the countdown, then smaller and higher (under the
    // timer, out of the fight's way) for the first seconds of the fight, fading out (see MatchController.arenaLineOpacity).
    final nameShown = !demo && !(flow.onMenus || onWinner || onEntry);
    final inFight = match.arenaLineInFight;
    final k = inFight ? (match.fightAge / arenaNameMoveTime).clamp(0.0, 1.0) : 0.0, lift = k * (2 - k); // (eased out)
    double mix(double a, double b) => a + (b - a) * lift;
    _arenaLabel
      ..text = nameShown ? match.arenaLine : ''
      ..flag = Flags.themeFor(match.arena)
      ..at = Offset(arenaWidth / 2, mix(_banner.position.y + arenaLabelGap, arenaNameFightY))
      ..size = mix(1, arenaNameFightScale)
      ..opacity = match.arenaLineOpacity * mix(1, arenaNameFightOpacity);
    // Only the match itself shows the timer and the corner labels.
    final inPlay = !flow.onMenus && !onWinner && !onEntry;
    _timer.text = inPlay ? match.roundTimeLeft.ceil().toString() : '';
    // The final seconds (Task 9.1): the timer grows at each second and is danger yellow for the first half of it.
    final finalSecs = inPlay && _finalSeconds;
    _timer.scale.setAll(finalSecs ? CameraFx.timerScaleFor(match.roundTimeLeft) : 1);
    final yellow = finalSecs && CameraFx.timerYellowFor(match.roundTimeLeft);
    if (yellow != _timerYellow) {
      _timerYellow = yellow;
      _timer.textRenderer = UiText.paint(44, yellow ? dangerYellow : const Color(0xFFFFFFFF));
    }
    final survival = match.mode == GameMode.survival;
    _beaten.text = inPlay && survival ? 'BEATEN: ${match.run.beaten}' : '';

    // During play: a short name in each corner.
    for (var i = 0; i < _corners.length; i++) {
      // (Player 2 says when the CPU plays it, as always; player 1's label never did. Only the fighters playing.)
      final f = match.all[i];
      _corners[i].text = !inPlay || !fighters.contains(f) ? '' : (i > 0 && match.isCpu(f) ? '${roster[i].name} (CPU)' : roster[i].name);
      // (4 PLAYERS: out of the round, the name dims; see _ScorePips for its X.)
      final dim = f.isOut && match.mode == GameMode.party;
      if (dim != _cornerDim[i]) {
        _cornerDim[i] = dim;
        _corners[i].textRenderer = UiText.paint(30, dim ? roster[i].colour.withValues(alpha: 0.4) : roster[i].colour);
      }
    }
    _title.text = ''; // (the logo is drawn by the menu art now, folding open: see MenuArt.logo)
    _titleLine.text = onTitle ? flow.titleLine : '';
    _demoLabel.text = demo ? 'DEMO' : (inPlay && sounds.muted ? 'Sound off' : ''); // (so booth staff can see why it's quiet)
    _demoArena
      ..text = demoArenaLine
      ..flag = demoArenaFlag;
    _pinnedNote.text = demoPinnedNote;

    // Winner screen ("PRISM WINS!", score, streak) or Survival's run-over screen
    // ("RUN OVER", opponents beaten, best run).
    final spot = winnerSpotlight; // (2 PLAYERS and 4 PLAYERS: the spotlight draws its own text, see _Screens)
    _winner.text = onWinner && !spot ? match.banner : '';
    _finalScore.text = !onWinner || spot
        ? ''
        : survival
            ? match.runOverText
            : match.score;
    _streakLine.text = !onWinner || spot
        ? ''
        : survival
            ? [if (flow.lastRank != null && flow.lastRank! > 0) 'RANK #${flow.lastRank}', match.run.bestLine]
                .where((s) => s.isNotEmpty)
                .join('     ')
            : match.streak.message;
    final colourSide = survival ? 1 : match.matchWinner; // GAME OVER is in Prism blue
    if (onWinner && _winnerColorFor != colourSide) {
      // Draw the big line and the streak line in the winner's colour.
      _winnerColorFor = colourSide;
      final colour = rosterFor(max(1, _winnerColorFor)).colour;
      _winner.textRenderer = UiText.paint(88, colour, title: true, display: true);
      _streakLine.textRenderer = UiText.paint(32, colour);
    }

  }

  /// The demo stopped (someone pressed a key): sparks, bursts and the shake
  /// go at once, so nothing from the demo shows on the menu.
  void _clearEffects() {
    world.removeAll(world.children.where(_isEffect).toList());
    fx.clear();
    rumble.stopAll();
  }

  // --- The arena builder (Test Lab, QA and dev only; see arena_builder.dart and arena_builder_ui.dart) ---

  /// The name of the builder's screen (a Flutter overlay over the game).
  static const String builderOverlay = 'arenaBuilder';

  /// The arena being built (kept while a test match runs, undo history and all).
  late final ArenaBuilder builder = ArenaBuilder();

  /// Saved arenas (the browser's storage, key rf_arenas).
  late final ArenaLibrary arenaLibrary;

  /// The builder is showing: the match stands still and the world shows the arena being built.
  bool builderOpen = false;

  /// A test match from the builder is running (Esc goes back to the builder).
  bool get inBuilderTest => _builderTest;
  bool _builderTest = false;

  /// The builder's view: the world point shown at the middle of [builderView], how many
  /// screen pixels a world pixel is, and the canvas area on the screen (in the game widget's pixels).
  Offset builderFocus = const Offset(1200, 675);
  double builderScale = 0.4;
  Rect builderView = Rect.zero;

  /// Gives the keyboard back to the game after the builder's screen (main.dart sets it).
  void Function()? refocus;

  /// "Arena builder" (Test Lab): stop whatever is going on and show the builder.
  void openBuilder() {
    if (isProd) return;
    lab.open = false;
    match.labGoToTitle(); // (the screens stand still while building: the title's demo doesn't start underneath)
    builderOpen = true;
    showBuilderArena();
    if (overlays.registeredOverlays.contains(builderOverlay)) overlays.add(builderOverlay); // (tests have no screen for it)
  }

  /// Show the arena being built in the world (after every change).
  void showBuilderArena() {
    if (!builderOpen) return;
    setArena(builder.toArena());
  }

  /// Leave the builder: back to the title, the arenas looping as normal.
  void closeBuilder() {
    builderOpen = false;
    overlays.remove(builderOverlay);
    lab.pickArena(null);
    refocus?.call();
  }

  /// Start a test match in the arena being built.
  void startBuilderTest(BuilderTest test) {
    builderOpen = false;
    overlays.remove(builderOverlay);
    _builderTest = true;
    lab.startBuilderTest(builder.toArena(), test);
    refocus?.call();
  }

  /// The test match is over (Esc): back to the builder with the layout as it was.
  void endBuilderTest() {
    _builderTest = false;
    lab.endBuilderTest();
    _clearEffects();
    openBuilder();
  }

  /// The builder is showing: nothing moves but the drawing; the HUD and the fighters are hidden.
  void _builderUpdate(double dt) {
    _arenaLabel.text = '';
    _demoArena.text = '';
    for (final t in [_banner, _timer, _beaten, ..._corners, _title, _titleLine, _demoLabel, _pinnedNote, _winner, _finalScore, _streakLine]) {
      t.text = '';
    }
    _fightersShown = false;
    for (final f in match.all) {
      f.isVisible = false;
    }
    _followArena();
    _builderCamera();
    super.update(dt);
  }

  /// The camera shows what the builder's view says (see [builderFocus]):
  /// [builderScale] screen pixels for each world pixel, and [builderFocus] at
  /// the middle of [builderView]. Worked out with the camera's own
  /// conversions, so it matches the builder's drawing whatever the window's size.
  void _builderCamera() {
    final v = camera.viewfinder;
    Offset toScreen(Offset w) {
      final g = camera.localToGlobal(Vector2(w.dx, w.dy));
      return Offset(g.x, g.y);
    }

    v.position = Vector2(builderFocus.dx, builderFocus.dy);
    final perZoom = (toScreen(builderFocus + const Offset(100, 0)) - toScreen(builderFocus)).dx / 100 / v.zoom; // screen px per world px at zoom 1
    v.zoom = builderScale / perZoom;
    final landed = toScreen(builderFocus);
    final shift = (landed - builderView.center) / builderScale;
    v.position = Vector2(builderFocus.dx + shift.dx, builderFocus.dy + shift.dy);
  }

  /// Is the fight on screen? During a match (playing, paused, the Tab
  /// controls box or "Still there?") and in the title screen's demo. On the
  /// menus, How to Play, the leaderboard, the initials and the results
  /// screen, nothing from the fight is drawn (see [FightOnly]).
  bool get fightOnScreen =>
      flow.demoRunning || flow.settingsOverMatch || const {Screen.playing, Screen.paused, Screen.controls, Screen.stillThere}.contains(flow.screen);

  /// The short-lived effects (sparks, bursts, splashes...) in the world now (tests).
  int get effectCount => world.children.where(_isEffect).length;

  static bool _isEffect(Component c) =>
      c is _Spark || c is _Burst || c is _Pop || c is _DroppedPack || c is _BinnedItem || c is _Splash || c is _Whoosh;

  /// Send the keys to the fighters (not while the CPU plays both of them), with what their controllers hold.
  void _applyHeldKeys(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (!match.cpuVsCpu) {
      if (match.mode == GameMode.party) {
        // 4 PLAYERS: each slot's own key set (if a key set joined it), with its own controller's buttons.
        for (var i = 0; i < inputs.length; i++) {
          if (!fighters.contains(match.all[i])) continue;
          final keys = _keysOf(i + 1), held = Gamepads.heldOf(_padFramesOf(i + 1));
          keys != null ? keys.apply(event, keysPressed, inputs[i], also: held) : held.writeTo(inputs[i]);
        }
      } else {
        if (event is KeyDownEvent) {
          for (var i = 0; i < 2; i++) {
            final k = keysFor(match.mode, i + 1);
            if (k != null && [k.left, k.right, k.attack, k.block, k.dash, k.jump, k.throwAway].any((keys) => keys.contains(event.logicalKey))) {
              _lastPad[i] = -1; // (the spotlight names the keyboard: this player pressed one of their keys last)
            }
          }
        }
        applyKeysTo(match.mode, event, keysPressed, inputs,
            pads: [for (var i = 0; i < inputs.length; i++) Gamepads.heldOf(pads.padsFor(i + 1, match.mode)) | (i == 0 ? _touchHeld : HeldButtons.none)]);
      }
    }
  }

  // --- Game controllers (Task 8.0; the rules are in gamepad.dart) ---

  /// The screens where a held direction repeats (never in a fight).
  static const _repeatScreens = {
    Screen.mainMenu, Screen.howToPlay, Screen.leaderboard, Screen.initials, Screen.paused, Screen.results, //
  };

  /// Once per frame: read the controllers, send their screen keys the way the keyboard's go, and their
  /// buttons to the fighters. Ignored completely while the Test Lab panel or the arena builder is open.
  void _readPads(double dt) {
    pads.update(dt,
        ignore: builderOpen || (!isProd && lab.open),
        repeat: _repeatScreens.contains(flow.screen),
        hintShowing: flow.screen == Screen.mainMenu);
    KeyChips.style = pads.style; // the controller chips show the labels of the pad that pressed last
    if (pads.frames.isNotEmpty) _padsSeen = true;
    if (!_padsSeen) return;
    if (pads.anyPress) {
      sounds.unlock(); // (the browser may not count a controller as a "user gesture": harmless)
      lastInput = InputKind.pad;
      if (flow.screen == Screen.title) flow.handleKey(FlowKey.choose); // any controller button opens the menu
    }
    if (flow.screen == Screen.join) {
      // JOIN (Task 10.1): attack or jump joins, block leaves, Options / Menu / + is START (never pause here), Circle / B
      // leaves (or with nobody in, goes back to the menu).
      for (final f in pads.frames) {
        final src = InputSource.pad(f.index), p = f.pressed;
        if (p.contains(PadAction.attack) || p.contains(PadAction.jump)) flow.joinPress(src);
        if (p.contains(PadAction.block)) flow.joinLeave(src);
        if (p.contains(PadAction.pause)) {
          flow.joinStart(src); // (Options also means "back" elsewhere: not here)
        } else if (p.contains(PadAction.back)) {
          flow.joinLeave(src, back: true);
        }
      }
      return;
    }
    var used = false;
    final screen = flow.screen;
    for (final key in pads.flowKeys(inFight: flow.fightersListen)) {
      if (flow.handleKey(key)) used = true; // the same path as the keys: the guards, the idle timers, "Still there?"
      if (flow.screen != screen) break; // one screen change a frame (Circle and Square together: resume, not resume-and-pause)
    }
    _padsToFighters(pressesCount: !used);
  }

  /// How to Play: a held Left or Right key flips on through the pages, with the menus' repeat timing.
  void _repeatHeldKeys(double dt) {
    FlowKey? key;
    if (flow.screen == Screen.howToPlay && !(!isProd && lab.open)) {
      final left = _keysHeld.contains(LogicalKeyboardKey.keyA) || _keysHeld.contains(LogicalKeyboardKey.arrowLeft);
      final right = _keysHeld.contains(LogicalKeyboardKey.keyD) || _keysHeld.contains(LogicalKeyboardKey.arrowRight);
      if (left != right) key = left ? FlowKey.left : FlowKey.right;
    }
    if (key != _keyRepeat) {
      _keyRepeat = key; // (just pressed: the key's own press flipped once already)
      _keyRepeatLeft = Gamepads.repeatDelay;
      return;
    }
    if (key == null) return;
    _keyRepeatLeft -= dt;
    if (_keyRepeatLeft > 0) return;
    _keyRepeatLeft += Gamepads.repeatEvery;
    flow.handleKey(key);
  }

  /// The controllers' buttons to the fighters: held buttons are the keyboard's OR the controller's,
  /// written whenever the controller's change (so neither cancels the other out). [pressesCount] false:
  /// a press this frame was for the screens (pause, resume...), not for the fighters.
  void _padsToFighters({required bool pressesCount}) {
    if (!flow.fightersListen) {
      _padsListening = false;
      return;
    }
    final starting = !_padsListening; // just started or resumed: catch up with what is held now
    _padsListening = true;
    for (var player = 1; player <= inputs.length; player++) {
      final f = match.all[player - 1];
      if (!fighters.contains(f) || match.isCpu(f)) continue; // (not playing; the CPU presses its own buttons, both in CPU vs CPU)
      final input = inputs[player - 1];
      final mine = _padFramesOf(player);
      final held = Gamepads.heldOf(mine);
      input.stick = Gamepads.stickOf(mine); // (the missile station points the missile anywhere with it)
      if (starting || held != _padHeld[player - 1]) {
        ((_keysOf(player)?.heldFrom(_keysHeld) ?? HeldButtons.none) | held | (player == 1 ? _touchHeld : HeldButtons.none)).writeTo(input);
      }
      _padHeld[player - 1] = held;
      for (final fr in mine) {
        if (fr.pressed.isNotEmpty) _lastPad[player - 1] = fr.index; // (the spotlight names the controller pressed last)
      }
      if (!pressesCount) continue;
      final pressed = Gamepads.pressedOf(mine);
      if (pressed.contains(PadAction.attack)) input.attackPressed = true;
      if (pressed.contains(PadAction.dash)) input.dashPressed = true;
      if (pressed.contains(PadAction.jump)) input.jumpPressed = true;
      if (pressed.contains(PadAction.down)) input.throwAwayPressed = true;
    }
  }

  /// On the title, any key opens the menu: but M (sound), Tab, and modifier keys on their own. (The Test Lab's keys
  /// are taken before this.)
  static bool opensMenuFromTitle(LogicalKeyboardKey k) => !{
        LogicalKeyboardKey.keyM, LogicalKeyboardKey.tab, //
        LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.shiftRight, LogicalKeyboardKey.shift,
        LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.controlRight, LogicalKeyboardKey.control,
        LogicalKeyboardKey.altLeft, LogicalKeyboardKey.altRight, LogicalKeyboardKey.alt,
        LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.metaRight, LogicalKeyboardKey.meta,
        LogicalKeyboardKey.capsLock, LogicalKeyboardKey.fn,
      }.contains(k);

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keysHeld = Set.of(keysPressed);
    if (_builderTest && event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape && !lab.open) {
      endBuilderTest(); // a test match from the arena builder: Esc goes back to the builder
      return KeyEventResult.handled;
    }
    if (builderOpen) return KeyEventResult.ignored; // (the builder's own screen has the keys)
    if (event is KeyDownEvent) {
      sounds.unlock(); // any key press lets the browser play sound (the Test Lab's too)
      lastInput = InputKind.keys;
    }
    if (!isProd && lab.enabled) {
      // Test Lab keys first; while its panel is open, no key reaches the game.
      final used = event is KeyDownEvent && lab.handleKey(event.logicalKey);
      if (used && !lab.open && flow.fightersListen) _applyHeldKeys(event, keysPressed); // catch up with keys let go meanwhile
      if (used || lab.open) return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && flow.screen == Screen.join) {
      // JOIN (Task 10.1): set A's attack (F) or set B's (, or 1) joins; their block (G, . or 2) leaves; Enter is START
      // (if a key set has joined).
      final k = event.logicalKey;
      if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
        if (!flow.joinStart(const InputSource.keysA())) flow.joinStart(const InputSource.keysB());
      }
      if (player1Keys.attack.contains(k)) flow.joinPress(const InputSource.keysA());
      if (player2Keys.attack.contains(k)) flow.joinPress(const InputSource.keysB());
      if (player1Keys.block.contains(k)) flow.joinLeave(const InputSource.keysA());
      if (player2Keys.block.contains(k)) flow.joinLeave(const InputSource.keysB());
      if (k == LogicalKeyboardKey.keyM) sounds.toggleMute();
      if (k == LogicalKeyboardKey.escape) flow.handleKey(FlowKey.back);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.keyM) sounds.toggleMute(); // M works anywhere
      if (flow.screen == Screen.title && opensMenuFromTitle(event.logicalKey)) {
        flow.handleKey(FlowKey.choose); // any key opens the menu (but M, Tab and modifier keys alone)
        return KeyEventResult.handled;
      }
      if (flow.handleKey(ScreenFlow.keyFor(event.logicalKey))) {
        // A key for the screens (pause, a menu choice...). If it just resumed the match, the
        // fighters catch up with the keys held now, but it doesn't count as a press for them.
        if (flow.fightersListen) {
          _applyHeldKeys(event, keysPressed);
          for (final input in inputs) {
            input.attackPressed = input.dashPressed = input.jumpPressed = false;
          }
        }
        return KeyEventResult.handled;
      }
    }
    if (flow.fightersListen) _applyHeldKeys(event, keysPressed);
    return KeyEventResult.handled;
  }
}

/// The screens drawn over (or instead of) the arena: the main menu's
/// choices, How to Play, the leaderboard, the pause and "Still there?"
/// boxes, and the results screen's choices.
class _Screens extends PositionComponent {
  _Screens(this.game) : super(priority: 150); // over the fighters, under the Test Lab panel
  final FighterGame game;

  static const Color dim = Color(0x99000000); // laid over the frozen match
  static const Color boxColour = Color(0xF00E1A2B);

  static const double titleSize = 56; // a screen's own title ("PRISM WINS!"...) is this big or bigger, in the graffiti font
  static const double controlsBoxPadWidth = 760; // the Tab / Share box with its controller column


  static TextPaint _style(double size, Color colour) => UiText.paint(size, colour, title: size >= titleSize, display: size >= titleSize);

  void _write(Canvas canvas, String text, double x, double y, double size,
      {Color colour = FighterGame.white, Anchor anchor = Anchor.center}) {
    _style(size, colour).render(canvas, text, Vector2(x, y), anchor: anchor);
  }

  /// A box in the middle of the screen, over a dimmed match.
  void _box(Canvas canvas, double width, double height) {
    canvas.drawRect(const Rect.fromLTWH(0, 0, FighterGame.arenaWidth, FighterGame.arenaHeight), Paint()..color = dim);
    final box = Rect.fromCenter(
        center: const Offset(FighterGame.arenaWidth / 2, FighterGame.arenaHeight / 2), width: width, height: height);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(14)), Paint()..color = boxColour);
    canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(14)),
        Paint()
          ..color = FighterGame.grey
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  void render(Canvas canvas) {
    final flow = game.flow, menus = game.menuScreens;
    switch (flow.screen) {
      case Screen.howToPlay:
        menus.backdrop(canvas);
        game.howTo.render(canvas, flow.howToPage, pad: game.howToShowsPad, touch: flow.howToTouch); // (Task 8.1: pages of cards)
      case Screen.leaderboard:
      case Screen.title:
      case Screen.mainMenu:
      case Screen.settings:
      case Screen.join:
      case Screen.paused:
      case Screen.stillThere:
      case Screen.initials:
      case Screen.playing:
        break;
      case Screen.controls:
        _controlsBox(canvas);
      case Screen.results:
        if (game.winnerSpotlight) _spotlight(canvas);
    }
    menus.render(canvas, game._menuDt); // (the new-look screens, and the paper sweep between them on top)
    if (flow.screen == Screen.leaderboard && !isProd) {
      // (QA and dev only: the booth setup is in the README.)
      _write(canvas, 'Second screen: open this page with ?board at the end of the address', FighterGame.arenaWidth / 2, 700, 16, colour: FighterGame.grey);
    }
  }

  // --- The winner spotlight (2 PLAYERS and 4 PLAYERS results) ---

  static final Paint _veil = Paint()..color = const Color.fromRGBO(0, 0, 0, FighterGame.spotlightVeil);
  static final Paint _slump = Paint()..color = const Color.fromRGBO(0, 0, 0, 0.8); // (the losers a little faded: alpha only)
  static final Map<Color, Paint> _glows = {};
  static const _screen = Rect.fromLTWH(0, 0, FighterGame.arenaWidth, FighterGame.arenaHeight);

  /// Where the losers stand, beside the winner in the middle (by how many there are).
  static const losersAt = {1: [290.0], 2: [-290.0, 290.0], 3: [-300.0, 300.0, -470.0]};

  /// The dim veil, the winner big in the middle in guard with a glow in their colour and confetti, the others slumped
  /// beside; "PRISM WINS!" and who that is; the final score (4 PLAYERS: every fighter's round wins, winner first, with
  /// each one's slot), the streak (2 PLAYERS).
  void _spotlight(Canvas canvas) {
    final g = game, m = g.match, winner = m.matchWinner, colour = rosterFor(winner).colour;
    const cx = FighterGame.arenaWidth / 2, feet = FighterGame.podiumFeetY;
    canvas.drawRect(_screen, _veil);
    final glow = _glows.putIfAbsent(
        colour,
        () => Paint()
          ..shader = ui.Gradient.radial(const Offset(cx, feet - 80), 190, [colour.withValues(alpha: 0.55), colour.withValues(alpha: 0.18), colour.withValues(alpha: 0)], const [0, 0.55, 1]));
    canvas.drawCircle(const Offset(cx, feet - 80), 190, glow);
    final losers = [for (final p in g.scoreOrder) if (p != winner) p];
    final spots = losersAt[losers.length] ?? const <double>[];
    for (var i = 0; i < losers.length && i < spots.length; i++) {
      final f = g.podiumFighters[losers[i] - 1], x = cx + spots[i];
      f.facingRight = x < cx; // (looking at the winner)
      canvas.saveLayer(null, _slump);
      canvas.translate(x, feet);
      canvas.rotate(x < cx ? -FighterGame.loserTilt : FighterGame.loserTilt); // (slumped, leaning away)
      canvas.scale(FighterGame.podiumLoserScale, FighterGame.podiumLoserScale * FighterGame.loserCrouch);
      canvas.translate(-f.size.x / 2, -f.size.y);
      f.render(canvas);
      canvas.restore();
    }
    final w = g.podiumFighters[winner - 1];
    w.facingRight = true;
    canvas.save();
    canvas.translate(cx, feet);
    canvas.scale(FighterGame.podiumWinnerScale);
    canvas.translate(-w.size.x / 2, -w.size.y);
    w.render(canvas);
    canvas.restore();
    g.confetti.render(canvas);
    _write(canvas, m.banner, cx, 92, 84, colour: colour);
    _write(canvas, g.slotLabel(winner), cx, 152, 28, colour: FighterGame.white);
    final order = g.scoreOrder;
    if (m.mode == GameMode.party) {
      // Every fighter's round wins, winner first, each with its slot.
      for (var i = 0; i < order.length; i++) {
        final p = order[i], x = cx + (i - (order.length - 1) / 2) * 290;
        _write(canvas, '${rosterFor(p).name} ${m.wins[p - 1]}', x, 522, 34, colour: rosterFor(p).colour);
        _write(canvas, g.slotLabel(p), x, 556, 18, colour: FighterGame.grey);
      }
    } else if (order.length == 2) {
      final a = order[0], b = order[1];
      KeyChips.draw(canvas, [
        ([KeyPart.text('${rosterFor(a).name} ${m.wins[a - 1]}')], rosterFor(a).colour),
        ([const KeyPart.text('-')], FighterGame.white),
        ([KeyPart.text('${m.wins[b - 1]} ${rosterFor(b).name}')], rosterFor(b).colour),
      ], cx, 528, 44);
      final streak = m.streak.message;
      if (streak.isNotEmpty) _write(canvas, streak, cx, 582, 28, colour: colour);
    }
  }

  // --- 4 PLAYERS' JOIN screen (Task 10.1) ---
  static const double joinCardWidth = 270, joinCardGap = 30, joinFeetY = 470;

  /// The middle of slot [i]'s card.
  static double joinCardX(int i) =>
      (FighterGame.arenaWidth - (4 * joinCardWidth + 3 * joinCardGap)) / 2 + joinCardWidth / 2 + i * (joinCardWidth + joinCardGap);


  /// The moves table: [left] is the move names' column, rows [gap] apart from [topY] (headers above it).
  /// In Survival one player uses either set of keys, so the headers say so.
  void _movesTable(Canvas canvas, double left, double topY, double gap, {required bool survival, bool pad = false}) {
    final p1X = left + 205, p2X = left + 335, padX = left + 465; // (room for "Throw item away")
    _write(canvas, 'MOVES', left, topY - 55, 28, colour: FighterGame.grey, anchor: Anchor.centerLeft);
    _write(canvas, survival ? 'KEYS' : 'P1', p1X, topY - 55, 26, colour: FighterGame.blue, anchor: Anchor.centerLeft);
    _write(canvas, survival ? 'OR' : 'P2', p2X, topY - 55, 26,
        colour: survival ? FighterGame.blue : FighterGame.orange, anchor: Anchor.centerLeft);
    if (pad) _write(canvas, 'PAD', padX, topY - 55, 26, anchor: Anchor.centerLeft);
    for (var i = 0; i < Move.values.length; i++) {
      final Move(label: move, :p1, :p2) = Move.values[i];
      final y = topY + i * gap;
      _write(canvas, move, left, y, 26, anchor: Anchor.centerLeft);
      KeyChips.draw(canvas, [(KeyChips.chips(p1), FighterGame.blue)], p1X, y, 22, centred: false); // (the same chips as How to Play)
      KeyChips.draw(canvas, [(KeyChips.chips(p2), survival ? FighterGame.blue : FighterGame.orange)], p2X, y, 22, centred: false);
      if (pad) KeyChips.draw(canvas, [(KeyChips.chips(Move.values[i].padButtons), FighterGame.white)], padX, y, 22, centred: false);
    }
  }

  /// Tab during a match: the keys in a box over the frozen fight.
  void _controlsBox(Canvas canvas) {
    const cx = FighterGame.arenaWidth / 2;
    if (game.match.mode == GameMode.party) return _partyControlsBox(canvas);
    final pad = game.howToShowsPad; // a controller connected: its column of button chips too
    _box(canvas, pad ? controlsBoxPadWidth : 700, 600);
    _write(canvas, 'CONTROLS', cx, 120, 44, colour: FighterGame.white);
    _movesTable(canvas, cx - (pad ? 275 : 210), 225, 42, survival: game.match.mode == GameMode.survival, pad: pad);
    if (pad) {
      KeyChips.draw(canvas, [([const KeyPart.text('Tab or Esc,  or'), KeyPart(Move.controls.pad), const KeyPart.text('back to the fight')], FighterGame.grey)], cx, 624, 20);
    } else {
      _write(canvas, 'Tab or Esc  back to the fight', cx, 624, 20, colour: FighterGame.grey);
    }
  }

  /// 4 PLAYERS (Task 10.1): each slot playing and what drives it (a key set or a controller, with its own labels).
  void _partyControlsBox(Canvas canvas) {
    const cx = FighterGame.arenaWidth / 2;
    _box(canvas, 1080, 560);
    _write(canvas, 'CONTROLS', cx, 140, 44);
    var y = 230.0;
    for (final f in game.match.fighters) {
      final i = game.match.playerOf(f) - 1, src = game.flow.party.slots[i].source;
      final r = roster[i];
      _write(canvas, r.name, 160, y, 30, colour: r.colour, anchor: Anchor.centerLeft);
      final style = src != null && src.isPad ? game.pads.styleOf(src.pad) : null;
      String b(String button) => KeyChips.label(button, style);
      final what = switch (src?.kind) {
        SourceKind.keysA => 'Left keys:  A D move   W jump   F attack   G block   H dash   S drop item',
        SourceKind.keysB => 'Right keys:  Arrows move   Up jump   , attack   . block   / dash   Down drop item',
        SourceKind.pad => 'Controller:  stick move   ${b('Cross')} jump   ${b('Square')} attack   ${b('R1')} block   ${b('Circle')} dash   Down drop item',
        null => '(nobody: it stands still)',
      };
      _write(canvas, what, 330, y, 22, anchor: Anchor.centerLeft);
      y += 70;
    }
    _write(canvas, 'Everyone vs everyone, last one standing wins the round. First to ${MatchController.partyRoundsToWin}.', cx, 560, 22,
        colour: FighterGame.grey);
    _write(canvas, 'Tab or Esc  back to the fight', cx, 610, 20, colour: FighterGame.grey);
  }


}

/// Test Lab: the small yellow labels for the switches that are on (fixed on screen).
class _LabLabels extends PositionComponent {
  _LabLabels(this.game) : super(priority: 155); // over the HUD and the menus, under the panel
  final FighterGame game;

  static const Color labelColour = Color(0xFFFFEB3B);

  @override
  void render(Canvas canvas) {
    final labels = game.lab.statusLabels;
    if (labels.isEmpty) return;
    UiText.paint(16, labelColour)
        .render(canvas, labels.join('    '), Vector2(16, 10));
  }
}

/// Test Lab: the thin outlines of every box the rules use, when hitboxes are
/// on. Drawn in the world, so they follow the camera with everything else.
class _LabHitboxes extends PositionComponent {
  _LabHitboxes(this.game) : super(priority: 50); // over the fighters
  final FighterGame game;

  static const Color bodyColour = Color(0xFF66FF99);
  static const Color attackColour = Color(0xFFFF5252);
  static const Color itemColour = Color(0xFF4DD0E1);
  static const Color arenaColour = Color(0xFFFFFFFF);
  static const double lineWidth = 1.5;

  @override
  void render(Canvas canvas) {
    final lab = game.lab;
    if (!lab.showHitboxes) return;

    Paint outline(Color c, {double alpha = 1}) => Paint()
      ..color = c.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = lineWidth;
    final floor = game.floorY;
    final match = game.match;
    for (final b in game.arena.layout.barriers) {
      canvas.drawRect(b.rect(floor), outline(arenaColour));
    }
    for (final l in [...game.arena.layout.ledges, ...match.hazards.platformLedges]) {
      canvas.drawRect(Rect.fromLTWH(l.left, l.top(floor), l.width, FighterGame.ledgeTopThickness + FighterGame.ledgeFaceHeight),
          outline(arenaColour));
    }
    for (final item in match.items) {
      if (item.onFloor) canvas.drawRect(item.rect(floor), outline(itemColour));
    }
    for (final f in match.fighters) {
      canvas.drawRect(f.body, outline(bodyColour));
      // The attack box: faint while winding up or recovering, solid while it can hit.
      if (f.state == FighterState.attacking) canvas.drawRect(f.attackBox, outline(attackColour, alpha: f.isAttackActive ? 1 : 0.35));
      // The chainsaw's cutting zone (the drawn blade): solid while it cuts.
      if (f.holdsSaw) canvas.drawRect(f.sawBox, outline(attackColour, alpha: f.sawCutting ? 1 : 0.35));
    }
    for (final d in match.darts) {
      canvas.drawRect(d.box, outline(d.dangerous ? attackColour : itemColour));
    }
    for (final m in match.mines) {
      canvas.drawCircle(m.centre, Mine.blastRadius, outline(attackColour, alpha: m.armed ? 1 : 0.35)); // its trigger area and blast
    }
    for (final t in match.trails) {
      for (final s in t.segments) {
        // Gasoline: faint while waiting, solid red where it burns (the feet must stay out of it).
        canvas.drawRect(t.isBurning(s) ? t.fireRect(s) : t.rect(s), outline(attackColour, alpha: t.isBurning(s) ? 1 : 0.35));
      }
    }
    for (final bomb in match.bombs) {
      canvas.drawCircle(bomb.centre, Bomb.blastRadius, outline(attackColour));
      canvas.drawRect(Rect.fromCenter(center: bomb.centre, width: BombPickup.size, height: BombPickup.size), outline(itemColour));
    }
  }
}

/// Test Lab: the panel, a dark box over the game listing its lines.
class _LabPanel extends PositionComponent {
  _LabPanel(this.game) : super(priority: 200); // over everything
  final FighterGame game;

  static const double panelWidth = 820;
  static const double lineHeight = 34;
  static const double padding = 28;
  static const Color panelColour = Color(0xEE081018);

  @override
  void render(Canvas canvas) {
    final lab = game.lab;
    if (!lab.open) return;
    final height = padding * 2 + 50 + lab.visibleLines.length * lineHeight + 40; // (only the lines on screen: the list scrolls)
    final box = Rect.fromCenter(
        center: const Offset(FighterGame.arenaWidth / 2, FighterGame.arenaHeight / 2), width: panelWidth, height: height);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), Paint()..color = panelColour);
    canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(12)),
        Paint()
          ..color = const Color(0xFFFFEB3B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    TextPaint style(double size, Color c) => UiText.paint(size, c);
    final left = box.left + padding;
    var y = box.top + padding;
    style(28, const Color(0xFFFFEB3B)).render(canvas, lab.showSoundBoard ? 'SOUND BOARD' : 'TEST LAB', Vector2(left, y));
    // Arrows on the right say more lines are hidden above or below.
    final right = box.right - padding;
    final more = style(18, const Color(0xFFFFEB3B));
    if (lab.moreAbove) more.render(canvas, '\u25B2 more', Vector2(right, y + 30), anchor: Anchor.bottomRight);
    y += 50;
    for (final (i, line) in lab.visibleLines) {
      final chosen = i == lab.highlighted;
      final text = '${chosen ? '>  ' : '    '}${line.text}', paint = style(22, chosen ? FighterGame.white : FighterGame.grey);
      paint.render(canvas, text, Vector2(left, y));
      final flag = line.flag; // (the arena list: the arena's country flag after it)
      if (flag != null) Flags.draw(canvas, flag, Offset(left + paint.getLineMetrics(text).width + 10, y + 3), 18);
      y += lineHeight;
    }
    if (lab.moreBelow) more.render(canvas, '\u25BC more', Vector2(right, y - 6), anchor: Anchor.bottomRight);
    style(17, FighterGame.grey).render(
        canvas,
        lab.showSoundBoard ? 'Up/Down choose    Enter play (a loop 2 s, music 5 s)    Esc back' : 'Up/Down choose    Left/Right change    Enter run    ` or Esc close',
        Vector2(left, y + 12));
  }
}

/// A quick white burst where a blocked fist meets the shield.
class _Spark extends PositionComponent {
  _Spark(Vector2 position) : super(position: position, priority: 10);

  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= FighterGame.sparkTime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / FighterGame.sparkTime).clamp(0.0, 1.0); // 0 at start, 1 at the end
    final paint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 1 - t)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    // Eight short lines shooting outwards.
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      final dir = Offset(cos(a), sin(a));
      canvas.drawLine(dir * (6 + 18 * t), dir * (16 + 26 * t), paint);
    }
  }
}

/// The stick and the bomb lying on the floor: they bob and rock a little so
/// players notice them, and blink just before they disappear.
class _FloorItems extends PositionComponent with FightOnly {
  _FloorItems(this.game) : super(priority: -1); // behind the fighters
  @override
  final FighterGame game;
  double _clock = 0;

  static final Paint _shadow = Paint()
    ..color = const Color(0x44000000)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  static final Paint _layer = Paint();
  static final Path _glintPath = Path();
  static final Paint _glint = Paint()
    ..color = const Color(0xCCFFFFFF)
    ..blendMode = BlendMode.srcATop;

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    if (game.match.phase == MatchPhase.title || game.flow.screen == Screen.initials) return; // hidden behind the initials
    _drawItem(canvas, game.match.stick, StickPickup.stickHeight, drawPaperStick);
    _drawItem(canvas, game.match.bombPickup, BombPickup.size, drawPaperBomb);
    _drawItem(canvas, game.match.dartPickup, DartPickup.bundleHeight, drawDartBundle);
    _drawItem(canvas, game.match.fanPickup, FanPickup.fanHeight, drawPaperFan);
    _drawItem(canvas, game.match.jetpackPickup, JetpackPickup.packHeight, drawJetpack);
    _drawItem(canvas, game.match.minePickup, MinePickup.pickupHeight, drawMinePack); // a stack of 3 (easy to see until set down)
    _drawItem(canvas, game.match.gasCanPickup, GasCanPickup.canHeight, drawGasCan);
    _drawItem(canvas, game.match.sawPickup, SawPickup.sawHeight, drawPaperSaw);
  }

  void _drawItem(Canvas canvas, FloorPickup item, double height, void Function(Canvas) draw) {
    if (!item.onFloor) return;
    if (item.isBlinking && (_clock * FighterGame.stickBlinksPerSecond).floor().isOdd) return;
    if (ArtStyle.folded) return _drawFoldedItem(canvas, item, height, draw);
    final bob = FighterGame.stickBobHeight * (0.5 + 0.5 * sin(2 * pi * FighterGame.stickBobsPerSecond * _clock));
    canvas.save();
    canvas.translate(item.x!, game.floorY - item.level - height / 2 - bob); // on the floor or its ledge
    canvas.rotate(FighterGame.stickWobble * sin(2 * pi * 1.2 * _clock));
    canvas.scale(fighterScale); // drawn at the first version's size, like the fighters
    draw(canvas);
    canvas.restore();
  }
}

extension on _FloorItems {
  /// A pickup in the folded style: a small soft shadow on the ground, a 4 px bob, and a white glint sweeping
  /// across it every 2 s.
  void _drawFoldedItem(Canvas canvas, FloorPickup item, double height, void Function(Canvas) draw) {
    final ground = game.floorY - item.level;
    final bob = 4 * (0.5 + 0.5 * sin(2 * pi * FighterGame.stickBobsPerSecond * _clock));
    canvas.drawOval(Rect.fromCenter(center: Offset(item.x!, ground - 1), width: item.width * (0.9 - bob * 0.04), height: 7), _FloorItems._shadow);
    canvas.save();
    canvas.translate(item.x!, ground - height / 2 - bob);
    canvas.rotate(FighterGame.stickWobble * 0.5 * sin(2 * pi * 1.2 * _clock));
    canvas.scale(fighterScale);
    final glint = (_clock % 2) / 0.45; // 0 -> 1 over the first 0.45 s of every 2 s
    if (glint < 1) {
      // Only where the item is: drawn in a layer, the glint on top (srcATop).
      final box = Rect.fromCenter(center: Offset.zero, width: item.width / fighterScale + 20, height: height / fighterScale + 20);
      canvas.saveLayer(box, _FloorItems._layer);
      draw(canvas);
      final x = box.left + (box.width + 40) * glint - 20;
      _FloorItems._glintPath
        ..reset()
        ..addPolygon([Offset(x - 6, box.top), Offset(x + 6, box.top), Offset(x - 6, box.bottom), Offset(x - 18, box.bottom)], true);
      canvas.drawPath(_FloorItems._glintPath, _FloorItems._glint);
      canvas.restore();
    } else {
      draw(canvas);
    }
    canvas.restore();
  }
}

/// The barrier (a folded paper screen) and the ledges (folded card strips),
/// behind the items and the fighters. Hidden on the title screen and while
/// initials are typed, where the high ledges would run through the text, and
/// faded on the winner screen so its text stays easy to read.
class _ArenaPieces extends PositionComponent {
  _ArenaPieces(this.game) : super(priority: -2);
  final FighterGame game;

  static final Paint _fade = Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: FighterGame.arenaFadeOnWinner);

  @override
  void render(Canvas canvas) {
    if (!game.builderOpen && (game.match.phase == MatchPhase.title || game.flow.screen == Screen.initials)) return; // the letters need the room
    final faded = game.match.phase == MatchPhase.matchOver;
    if (ArtStyle.folded) return _renderFolded(canvas, faded);
    if (faded) canvas.saveLayer(null, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: FighterGame.arenaFadeOnWinner));
    final floor = game.floorY;
    final fold = Paint()
      ..color = stickLines
      ..strokeWidth = 1.5;
    final crease = Paint()
      ..color = stickLines.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    final layout = game.arena.layout;
    for (final tree in layout.trees) {
      ArtStyle.folded ? foldedTree(canvas, tree, floor) : _tree(canvas, tree, floor);
    }
    final treeLedges = layout.treeLedges;
    for (final l in layout.ledges) {
      if (l is SolidLedge || treeLedges.contains(l)) continue; // (floor blocks: with the walls; trees: above)
      final top = l.top(floor);
      const t = FighterGame.ledgeTopThickness, face = FighterGame.ledgeFaceHeight;
      canvas.drawRect(Rect.fromLTWH(l.left, top + t, l.width, face), Paint()..color = FighterGame.ledgeFace);
      canvas.drawRect(Rect.fromLTWH(l.left, top, l.width, t), Paint()..color = stickPaper);
      canvas.drawLine(Offset(l.left, top + t), Offset(l.right, top + t), fold); // the fold between top and face
      canvas.drawLine(Offset(l.left + 3, top + t + face * 0.6), Offset(l.right - 3, top + t + face * 0.6), crease);
    }
    ArtStyle.folded ? _foldedPlatforms(canvas, floor) : _platforms(canvas, floor, fold);
    for (final b in game.arena.layout.barriers) {
      final r = b.rect(floor);
      const n = FighterGame.screenPanels, zig = FighterGame.screenZigZag;
      final w = r.width / n;
      for (var i = 0; i < n; i++) {
        // Each panel: its top corners alternate high and low, so the screen looks folded.
        final x0 = r.left + i * w, x1 = x0 + w;
        final y0 = r.top + (i.isEven ? 0 : zig), y1 = r.top + (i.isEven ? zig : 0);
        final panel = Path()
          ..moveTo(x0, y0)
          ..lineTo(x1, y1)
          ..lineTo(x1, r.bottom)
          ..lineTo(x0, r.bottom)
          ..close();
        canvas.drawPath(panel, Paint()..color = i.isEven ? stickPaper : FighterGame.paperShade);
        if (i > 0) canvas.drawLine(Offset(x0, y0), Offset(x0, r.bottom), fold); // the fold
      }
    }
    final h = game.match.hazards;
    for (final w in layout.spikeWalls) {
      if (h.isSpikeWallStanding(w)) {
        ArtStyle.folded ? foldedSpikeWall(canvas, w.rect(floor)) : _spikeWall(canvas, w.rect(floor));
      } else {
        final age = h.crumbleAge(w); // (it stood on a floor block that broke)
        if (age != null) _crumbleSpikes(canvas, w, floor, age);
      }
    }
    if (faded) canvas.restore();
  }
}

extension on _ArenaPieces {
  /// The folded style (Task 7.4): the ledges and folding screens from the arena's cached picture (light tops, mid
  /// fronts, dark undersides in its surface colours), then the trees, moving platforms and spike walls.
  void _renderFolded(Canvas canvas, bool faded) {
    if (faded) canvas.saveLayer(null, _ArenaPieces._fade);
    final floor = game.floorY, layout = game.arena.layout;
    FoldedPlay.drawPieces(canvas, layout, game.arenaLook, floor, topThickness: FighterGame.ledgeTopThickness, faceHeight: FighterGame.ledgeFaceHeight);
    final tint = pusherAccent(game.arena.themeId);
    for (final tree in layout.trees) {
      foldedTree(canvas, tree, floor, leaves: game.treeLeavesFor(tree), tint: tint);
    }
    _foldedPlatforms(canvas, floor);
    final h = game.match.hazards;
    for (final w in layout.spikeWalls) {
      if (h.isSpikeWallStanding(w)) {
        foldedSpikeWall(canvas, w.rect(floor));
      } else {
        final age = h.crumbleAge(w);
        if (age != null) _crumbleSpikes(canvas, w, floor, age);
      }
    }
    if (faded) canvas.restore();
  }

  /// A folded-paper tree: a brown trunk with a centre fold, three branches
  /// (flat paper ledges, so they read as places to stand) and paper leaves at
  /// each branch's tip and on top.
  void _tree(Canvas canvas, Tree tree, double floor) {
    final trunk = tree.trunk.rect(floor);
    canvas.drawRect(Rect.fromLTRB(trunk.left, trunk.top, trunk.center.dx, trunk.bottom), Paint()..color = FighterGame.barkLight);
    canvas.drawRect(Rect.fromLTRB(trunk.center.dx, trunk.top, trunk.right, trunk.bottom), Paint()..color = FighterGame.barkDark);
    final line = Paint()
      ..color = stickLines
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(trunk, line);
    for (final b in tree.branches) {
      final top = b.top(floor);
      const t = FighterGame.ledgeTopThickness, face = FighterGame.ledgeFaceHeight;
      final branch = Rect.fromLTWH(b.left, top, b.width, t + face);
      canvas.drawRect(Rect.fromLTWH(b.left, top + t, b.width, face), Paint()..color = FighterGame.barkDark);
      canvas.drawRect(Rect.fromLTWH(b.left, top, b.width, t), Paint()..color = FighterGame.barkLight);
      canvas.drawRect(branch, line);
      final tipX = b.centreX < tree.x ? b.left + 14 : b.right - 14;
      _leaves(canvas, Offset(tipX, top - 4), 0.8);
    }
    _leaves(canvas, Offset(tree.x, trunk.top - 6), 1.4);
  }

  /// A clump of folded-paper leaves (green diamonds) round [at], above it.
  void _leaves(Canvas canvas, Offset at, double scale) {
    const spots = [(-18.0, -6.0), (0.0, -16.0), (18.0, -6.0), (-9.0, -28.0), (9.0, -28.0)];
    final vein = Paint()
      ..color = stickLines.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (var i = 0; i < spots.length; i++) {
      final c = at + Offset(spots[i].$1, spots[i].$2) * scale;
      final r = 13.0 * scale;
      final leaf = Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r * 0.7, c.dy)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - r * 0.7, c.dy)
        ..close();
      canvas.drawPath(leaf, Paint()..color = i.isEven ? FighterGame.leafLight : FighterGame.leafDark);
      canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), vein);
    }
  }

  /// A spike wall whose floor block broke: it drops and fades over Hazards.crumbleTime.
  void _crumbleSpikes(Canvas canvas, Barrier w, double floor, double age) {
    final t = age / Hazards.crumbleTime;
    canvas.saveLayer(null, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 1 - t));
    if (ArtStyle.folded) {
      canvas.translate(0, age * 300); // (the cached spike wall, falling)
      foldedSpikeWall(canvas, w.rect(floor));
    } else {
      _spikeWall(canvas, w.rect(floor).translate(0, age * 300));
    }
    canvas.restore();
  }

  /// A paper wall studded with thumbtacks: cream paper with rows of round red
  /// heads, and grey pins sticking out of both sides.
  void _spikeWall(Canvas canvas, Rect r) {
    canvas.drawRect(Rect.fromLTRB(r.left, r.top, r.center.dx, r.bottom), Paint()..color = stickPaper);
    canvas.drawRect(Rect.fromLTRB(r.center.dx, r.top, r.right, r.bottom), Paint()..color = FighterGame.paperShade);
    canvas.drawRect(r, Paint()
      ..color = stickLines
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);
    final pin = Paint()
      ..color = FighterGame.tackPin
      ..strokeWidth = 2;
    final head = Paint()..color = FighterGame.thumbtackHead;
    for (var y = r.top + 12; y < r.bottom - 4; y += FighterGame.thumbtackSpacing) {
      canvas.drawLine(Offset(r.left, y), Offset(r.left - 9, y), pin); // pins pointing out each side
      canvas.drawLine(Offset(r.right, y), Offset(r.right + 9, y), pin);
      canvas.drawCircle(Offset(r.center.dx, y), 5, head); // the tack's head on the paper
    }
  }

  /// Lifts and ferries, folded: a dotted line of paper dots along each one's path, the card in the block style.
  void _foldedPlatforms(Canvas canvas, double floor) {
    for (final l in game.match.hazards.platformLedges) {
      final p = l.platform;
      final a = Offset(p.fromX, floor - p.fromHeight + FighterGame.ledgeTopThickness), b = Offset(p.toX, floor - p.toHeight + FighterGame.ledgeTopThickness);
      final n = max(1, ((b - a).distance / FighterGame.platformDotGap).floor());
      for (var i = 0; i <= n; i++) {
        foldedDot(canvas, Offset.lerp(a, b, i / n)!, 2.5);
      }
      foldedPlatform(canvas, Rect.fromLTWH(l.left, l.top(floor), l.width, FighterGame.ledgeTopThickness + FighterGame.ledgeFaceHeight), lift: p.isLift, look: game.arenaLook);
    }
  }

  /// Lifts and ferries: a faint dotted line along each one's path, then the
  /// card itself (where it is now) with a blue-grey face and little arrows
  /// showing which way it goes.
  void _platforms(Canvas canvas, double floor, Paint fold) {
    final dots = Paint()..color = FighterGame.platformPath;
    for (final l in game.match.hazards.platformLedges) {
      final p = l.platform;
      final a = Offset(p.fromX, floor - p.fromHeight + FighterGame.ledgeTopThickness), b = Offset(p.toX, floor - p.toHeight + FighterGame.ledgeTopThickness);
      final n = max(1, ((b - a).distance / FighterGame.platformDotGap).floor());
      for (var i = 0; i <= n; i++) {
        canvas.drawCircle(Offset.lerp(a, b, i / n)!, 2.5, dots);
      }
      final top = l.top(floor);
      const t = FighterGame.ledgeTopThickness, face = FighterGame.ledgeFaceHeight;
      canvas.drawRect(Rect.fromLTWH(l.left, top + t, l.width, face), Paint()..color = FighterGame.platformFace);
      canvas.drawRect(Rect.fromLTWH(l.left, top, l.width, t), Paint()..color = stickPaper);
      canvas.drawLine(Offset(l.left, top + t), Offset(l.right, top + t), fold);
      // Arrows on the face: up and down for a lift, left and right for a ferry.
      final arrow = Paint()
        ..color = stickLines
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      final cy = top + t + face / 2;
      for (final dir in [-1.0, 1.0]) {
        final cx = l.centreX + dir * l.width * 0.25;
        final path = p.isLift
            ? (Path()
              ..moveTo(cx - 5, cy + dir * 3)
              ..lineTo(cx, cy - dir * 3)
              ..lineTo(cx + 5, cy + dir * 3))
            : (Path()
              ..moveTo(cx - dir * 3, cy - 5)
              ..lineTo(cx + dir * 3, cy)
              ..lineTo(cx - dir * 3, cy + 5));
        canvas.drawPath(path, arrow);
      }
    }
  }
}

/// The thrown grenade: the pin is gone and it spins slowly while flying;
/// in its last half second in the air the blast circle shows where it will
/// come down. One that came down in the sea floats, sinks and fades.
class _ThrownBomb extends PositionComponent with FightOnly {
  _ThrownBomb(this.game) : super(priority: 5); // in front of the fighters
  @override
  final FighterGame game;

  @override
  void render(Canvas canvas) {
    for (final bomb in game.match.bombs) {
      _draw(canvas, bomb);
    }
  }

  void _draw(Canvas canvas, Bomb bomb) {
    // Leaving the hand: slide from the hand onto the real arc during the throw.
    var at = bomb.centre;
    final leaving = (bomb.age / Fighter.throwTime).clamp(0.0, 1.0);
    if (leaving < 1) at = Offset.lerp(FighterArt.heldBombPosition(bomb.thrower), at, leaving)!;
    if (bomb.inSea) {
      // Fizzled: it floats on the waves, then sinks and fades (no blast).
      canvas.save();
      canvas.translate(at.dx, at.dy + Sea.surfaceDrop + bomb.sunk * 20);
      canvas.scale(fighterScale);
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, 1 - bomb.sunk));
      drawPaperBomb(canvas, pin: false);
      canvas.restore();
      canvas.restore();
      return;
    }
    // Its landing zone stays up until it lands (Task 9.0: never where it will really come down), stronger in its last
    // half second in the air.
    final near = bomb.zoneNear, far = bomb.zoneFar, short = bomb.zoneShortPath, long = bomb.zoneLongPath;
    final k = (1 - bomb.timeToLand / FighterGame.dangerCircleTime).clamp(0.0, 1.0);
    if (ArtStyle.folded && short != null && long != null) {
      // (Folded look: the area between its shortest and longest arcs, only the part still ahead of it.)
      FighterGame.drawGrenadeArea(canvas, short, long, strength: k, aheadX: at.dx, right: bomb.goingRight);
    } else if (near != null && far != null) {
      FighterGame.drawZone(canvas, near, far, game.zoneColour(bomb.thrower), strength: k);
    }
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(FighterGame.bombSpin * bomb.age * (bomb.goingRight ? 1 : -1));
    canvas.scale(fighterScale);
    drawPaperBomb(canvas, pin: false);
    canvas.restore();
  }
}

/// A fighter winding a grenade throw up: a dotted arc in front of them,
/// ending in a cross where it will first touch the ground if they let go now
/// (the real flight, see Bomb.preview). Both players see it.
class _AimArcs extends PositionComponent with FightOnly {
  _AimArcs(this.game) : super(priority: 6); // over the fighters and the flying grenade
  @override
  final FighterGame game;

  static final Paint _dot = Paint();

  @override
  void render(Canvas canvas) {
    if (!game.fightersShown) return;
    for (final f in game.fighters) {
      if (!f.isWindingUp) continue;
      // Task 9.0: the shortest, middle and longest arcs it could fly, faint, and the zone it could land in; never one spot.
      final aim = Bomb.preview(f, f.throwHold);
      if (ArtStyle.folded) {
        FighterGame.drawGrenadeArea(canvas, aim.shortPath, aim.longPath); // (folded look: one filled area, the only marker)
        continue;
      }
      final colour = game.colourOf(f).withValues(alpha: 0.85 * FighterGame.arcBandAlpha);
      for (final path in [aim.shortPath, aim.path, aim.longPath]) {
        for (var i = FighterGame.aimDotGap.toInt(); i < path.length - 1; i += FighterGame.aimDotGap.toInt()) {
          canvas.drawCircle(path[i], FighterGame.aimDotSize * 0.8, _dot..color = ArtStyle.folded ? FighterGame.arcPaper : colour);
        }
      }
      FighterGame.drawZone(canvas, aim.shortLanding, aim.longLanding, game.zoneColour(f));
    }
  }
}

/// Thrown darts: nose along the flight path, a faint streak behind while
/// flying level, and fading out once they have lain on the floor a moment.
class _ThrownDarts extends PositionComponent with FightOnly {
  _ThrownDarts(this.game) : super(priority: 5); // in front of the fighters
  @override
  final FighterGame game;

  static final Paint _trail = Paint()
    ..color = const Color(0x40FBF4E4)
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    for (final dart in game.match.darts) {
      final fade = dart.inSea
          ? 1 - dart.sunk // floating on the waves, then sinking
          : dart.landedAge <= Dart.landedTime
              ? 1.0
              : 1 - (dart.landedAge - Dart.landedTime) / Dart.fadeTime;
      final alpha = fade.clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(dart.x, dart.y + (dart.inSea ? Sea.surfaceDrop + dart.sunk * 16 : 0));
      canvas.rotate(dart.angle);
      canvas.scale(fighterScale); // the dart and its trail, drawn at the first version's size
      if (ArtStyle.folded) {
        // A shuriken: it spins as it flies (with the distance gone, so it stops once it lands).
        if (dart.flyingStraight) canvas.drawLine(const Offset(-dartLength / 2, 0), const Offset(-dartLength / 2 - FighterGame.dartTrailLength, 0), _trail);
        canvas.rotate(dart.x * 0.08);
        drawPaperDart(canvas, alpha: alpha);
        canvas.restore();
        continue;
      }
      if (dart.flyingStraight) {
        canvas.drawLine(
            const Offset(-dartLength / 2, 0),
            const Offset(-dartLength / 2 - FighterGame.dartTrailLength, 0),
            Paint()
              ..color = dartPaper.withValues(alpha: 0.25)
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round);
      }
      drawPaperDart(canvas, alpha: alpha);
      canvas.restore();
    }
  }
}

/// The walls, springs, fans and pits (rules in hazards.dart), in the same
/// folded-paper style as the screen and the ledges. Hidden where the arena is.
class _HazardPieces extends PositionComponent {
  _HazardPieces(this.game) : super(priority: -2); // behind the items and the fighters
  final FighterGame game;
  final _spin = <Fan, double>{};
  double _clock = 0;

  @override
  void update(double dt) {
    _clock += dt;
    final h = game.match.hazards;
    for (final fan in game.arena.layout.fans) {
      if (h.isSpinning(fan)) _spin[fan] = (_spin[fan] ?? 0) + FighterGame.fanSpinSpeed * dt * (h.isWarning(fan) ? 0.5 : 1);
    }
  }

  @override
  void render(Canvas canvas) {
    if (!game.builderOpen && (game.match.phase == MatchPhase.title || game.flow.screen == Screen.initials)) return;
    final h = game.match.hazards;
    final floor = game.floorY;
    if (h.pitsOn) {
      for (final pit in game.arena.layout.pits) {
        ArtStyle.folded ? foldedPit(canvas, pit, floor) : _pit(canvas, pit, floor);
      }
    }
    if (h.fansOn) {
      for (final fan in game.arena.layout.fans) {
        // First, so the spring and everything else is in front. (A sideways fan may stand on a ledge.)
        if (ArtStyle.folded) {
          _foldedFan(canvas, fan, floor, h);
        } else {
          fan.isVertical ? _verticalFan(canvas, fan, floor, h) : _fan(canvas, fan, floor - fan.height, h);
        }
      }
    }
    if (h.springsOn) {
      for (final s in game.arena.layout.springs) {
        if (!h.isSpringThere(s)) continue; // (gone with a broken floor block under it)
        ArtStyle.folded
            ? foldedSpring(canvas, s, floor - s.baseHeight, h.squash(s), pusherAccent(game.arena.themeId))
            : _spring(canvas, s, floor - s.baseHeight, h.squash(s));
      }
    }
    for (final w in game.arena.layout.walls) {
      if (h.isStanding(w)) {
        ArtStyle.folded ? foldedWall(canvas, w.rect(floor), w.material, h.hitsOf(w)) : _wall(canvas, w.rect(floor), w.material, h.hitsOf(w));
      } else {
        final age = h.crumbleAge(w);
        if (age != null) _anyCrumble(canvas, w.centreX, floor - w.baseHeight + (w.raised ? age * 300 : 0), w.material, age); // (a raised one's scraps fall)
      }
    }
    final broken = h.brokenBlocks;
    for (final b in game.arena.layout.blocks) {
      final r = b.rect(floor);
      if (!broken.contains(b)) {
        ArtStyle.folded ? foldedBlock(canvas, r, b.material, h.hitsOf(b), game.arenaLook) : _wall(canvas, r, b.material, h.hitsOf(b));
      } else {
        final age = h.crumbleAge(b);
        if (age != null) _anyCrumble(canvas, b.centreX, r.bottom + age * 300, b.material, age, wide: true); // (the scraps fall)
      }
    }
  }

  void _anyCrumble(Canvas canvas, double centreX, double baseY, WallMaterial m, double age, {bool wide = false}) => ArtStyle.folded
      ? foldedCrumble(canvas, centreX, baseY, m, age, Hazards.crumbleTime, wide: wide)
      : _crumble(canvas, centreX, baseY, m, age, wide: wide);

  /// A fan in the folded style: folded triangle blades in the arena's accent, motion lines while it blows.
  void _foldedFan(Canvas canvas, Fan fan, double floor, Hazards h) {
    final accent = pusherAccent(game.arena.themeId), spin = _spin[fan] ?? 0, blowing = h.isSpinning(fan);
    if (fan.isVertical) {
      final mountY = floor - fan.height, dir = fan.isUp ? -1.0 : 1.0;
      foldedVerticalFan(canvas,
          mount: Offset(fan.x, mountY + dir * -4),
          head: Offset(fan.x, mountY + dir * FighterGame.verticalFanStem),
          radius: FighterGame.verticalFanRadius,
          spin: spin,
          blowing: blowing,
          dir: dir,
          clock: _clock,
          accent: accent);
    } else {
      final base = floor - fan.height;
      foldedFan(canvas,
          base: Offset(fan.x, base - 5),
          head: FighterGame.fanHeadCentre(fan, base),
          radius: FighterGame.fanHeadRadius,
          spin: spin,
          blowing: blowing,
          dir: fan.pushesRight ? 1 : -1,
          clock: _clock,
          accent: accent);
    }
  }

  /// A dark tray set into the floor with a row of cream paper tacks, grey pins up.
  void _pit(Canvas canvas, Pit pit, double floor) {
    canvas.drawRect(Rect.fromLTWH(pit.left, floor - 3, pit.width, 12), Paint()..color = FighterGame.trayColour);
    final n = (pit.width / FighterGame.tackSpacing).floor();
    final step = pit.width / n;
    for (var i = 0; i < n; i++) {
      final cx = pit.left + step * (i + 0.5);
      final tack = Path()
        ..moveTo(cx - step * 0.4, floor)
        ..lineTo(cx, floor - Pit.tackHeight)
        ..lineTo(cx + step * 0.4, floor)
        ..close();
      canvas.drawPath(tack, Paint()..color = stickPaper);
      canvas.drawLine(Offset(cx, floor - 2), Offset(cx, floor - Pit.tackHeight - 4),
          Paint()
            ..color = FighterGame.tackPin
            ..strokeWidth = 2);
    }
  }

  /// A zigzag of folded paper with a flat top, squashed for a moment when it fires.
  void _spring(Canvas canvas, Spring s, double floor, double squash) {
    final h = Spring.height * (1 - 0.6 * squash);
    const folds = 4;
    final zig = Path()..moveTo(s.left + 8, floor);
    for (var i = 1; i <= folds; i++) {
      zig.lineTo(i.isOdd ? s.right - 8 : s.left + 8, floor - h * i / folds);
    }
    canvas.drawPath(
        zig,
        Paint()
          ..color = stickPaper
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round);
    canvas.drawRect(Rect.fromLTWH(s.left, floor - h - 4, s.width, 5), Paint()..color = stickPaper); // the plate you land on
    canvas.drawRect(Rect.fromLTWH(s.left, floor - h - 4, s.width, 5),
        Paint()
          ..color = stickLines
          ..style = PaintingStyle.stroke);
  }

  /// A big desk fan, as tall as its wind: a flat base by the wall, a
  /// slanted neck, and a round wire guard (centred [FighterGame.fanHeadY] up)
  /// whose four blades spin up a second before it blows; paper scraps
  /// flutter out of it into the wind.
  void _fan(Canvas canvas, Fan fan, double floor, Hazards h) {
    final dir = fan.pushesRight ? 1.0 : -1.0;
    final head = FighterGame.fanHeadCentre(fan, floor);
    const r = FighterGame.fanHeadRadius;
    final dark = Paint()..color = FighterGame.ledgeFace;
    // Base and neck.
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(fan.x, floor - 5), width: FighterGame.fanBaseWidth, height: 10),
            const Radius.circular(4)),
        dark);
    canvas.drawLine(Offset(fan.x, floor - 8), head, Paint()
      ..color = FighterGame.ledgeFace
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round);
    // The guard's back, the blades, then the wire front.
    canvas.drawCircle(head, r, Paint()..color = FighterGame.paperShade.withValues(alpha: 0.55));
    final spin = _spin[fan] ?? 0;
    for (var i = 0; i < 4; i++) {
      final a = spin + i * pi / 2;
      final tip = head + Offset(cos(a), sin(a)) * (r - 12);
      final side = Offset(-sin(a), cos(a)) * 18; // a wide paper blade, not a stick
      final blade = Path()
        ..moveTo(head.dx, head.dy)
        ..quadraticBezierTo(head.dx + (tip.dx - head.dx) * 0.5 + side.dx, head.dy + (tip.dy - head.dy) * 0.5 + side.dy,
            tip.dx, tip.dy)
        ..quadraticBezierTo(head.dx + (tip.dx - head.dx) * 0.6 - side.dx * 0.4,
            head.dy + (tip.dy - head.dy) * 0.6 - side.dy * 0.4, head.dx, head.dy)
        ..close();
      canvas.drawPath(blade, Paint()..color = stickPaper);
      canvas.drawPath(blade, Paint()
        ..color = stickLines
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5);
    }
    canvas.drawCircle(head, 14, dark); // the hub
    final wire = Paint()
      ..color = stickLines
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(head, r * 0.55, wire);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      canvas.drawLine(head + Offset(cos(a), sin(a)) * 16, head + Offset(cos(a), sin(a)) * r, wire);
    }
    canvas.drawCircle(head, r, Paint()
      ..color = FighterGame.ledgeFace
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6);
    canvas.drawCircle(head - Offset(0, r + 7), 7, dark); // the knob on top
    if (h.isSpinning(fan)) {
      for (var i = 0; i < 6; i++) {
        final t = (_clock * 1.5 + i / 6) % 1; // each scrap drifts out of the guard and starts again
        final x = head.dx + dir * (r * 0.6 + t * 160);
        final y = head.dy + sin(_clock * 8 + i * 2) * 18 + (i - 2.5) * 30;
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(_clock * 6 + i);
        canvas.drawRect(const Rect.fromLTWH(-5, -3, 10, 6), Paint()..color = bombPaper.withValues(alpha: 1 - t));
        canvas.restore();
      }
    }
  }

  /// An up fan standing on the floor or a ledge, its guard facing up (an
  /// updraft), or a down fan hanging from a ledge's underside (or a cord),
  /// its guard facing down. Smaller than a sideways desk fan, the same paper
  /// style; scraps drift up or down out of it while it blows.
  void _verticalFan(Canvas canvas, Fan fan, double floor, Hazards h) {
    final mountY = floor - fan.height;
    final up = fan.isUp;
    final dir = up ? -1.0 : 1.0;
    const r = FighterGame.verticalFanRadius;
    final head = Offset(fan.x, mountY + dir * FighterGame.verticalFanStem);
    final dark = Paint()..color = FighterGame.ledgeFace;
    // A flat base on what it stands on (or a bracket under the ledge it hangs from), and a stem.
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fan.x, mountY + dir * -4), width: Fan.verticalBaseWidth, height: 8),
            const Radius.circular(3)),
        dark);
    canvas.drawLine(Offset(fan.x, mountY), head, Paint()
      ..color = FighterGame.ledgeFace
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round);
    // The guard seen side on: a flattened disc with the blades as stripes across it.
    final guard = Rect.fromCenter(center: head, width: r * 2, height: r * 0.7);
    canvas.drawOval(guard, Paint()..color = FighterGame.paperShade.withValues(alpha: 0.6));
    final spin = _spin[fan] ?? 0;
    for (var i = 0; i < 4; i++) {
      final across = cos(spin + i * pi / 2) * r * 0.85; // the blades sweep across as they spin
      canvas.drawLine(head + Offset(across, -r * 0.25), head + Offset(across, r * 0.25), Paint()
        ..color = stickPaper
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round);
    }
    canvas.drawOval(guard, Paint()
      ..color = FighterGame.ledgeFace
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4);
    if (h.isSpinning(fan)) {
      for (var i = 0; i < 5; i++) {
        final t = (_clock * 1.5 + i / 5) % 1; // each scrap drifts out of the guard and starts again
        final x = head.dx + sin(_clock * 7 + i * 2) * 20 + (i - 2) * 22;
        final y = head.dy + dir * (r * 0.4 + t * 150);
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(_clock * 6 + i);
        canvas.drawRect(const Rect.fromLTWH(-5, -3, 10, 6), Paint()..color = bombPaper.withValues(alpha: 1 - t));
        canvas.restore();
      }
    }
  }

  /// A wall or floor block in its material's look: paper (cream, two-tone
  /// like the screen), brick (red paper printed with bricks), cement (grey
  /// card with specks). One jagged crack per hit taken.
  void _wall(Canvas canvas, Rect r, WallMaterial m, int hits) {
    final (light, dark) = switch (m) {
      WallMaterial.paper => (stickPaper, FighterGame.paperShade),
      WallMaterial.brick => (FighterGame.brickLight, FighterGame.brickDark),
      WallMaterial.cement => (FighterGame.cementLight, FighterGame.cementDark),
    };
    final tall = r.height >= r.width;
    if (tall) {
      canvas.drawRect(Rect.fromLTRB(r.left, r.top, r.center.dx, r.bottom), Paint()..color = light);
      canvas.drawRect(Rect.fromLTRB(r.center.dx, r.top, r.right, r.bottom), Paint()..color = dark);
    } else {
      canvas.drawRect(Rect.fromLTRB(r.left, r.top, r.right, r.center.dy), Paint()..color = light);
      canvas.drawRect(Rect.fromLTRB(r.left, r.center.dy, r.right, r.bottom), Paint()..color = dark);
    }
    if (m == WallMaterial.brick) {
      final mortar = Paint()
        ..color = FighterGame.brickMortar
        ..strokeWidth = 1.5;
      const rowH = 15.0, brickW = 30.0;
      var row = 0;
      for (var y = r.top; y < r.bottom - 1; y += rowH, row++) {
        if (y > r.top) canvas.drawLine(Offset(r.left, y), Offset(r.right, y), mortar);
        for (var x = r.left + (row.isOdd ? brickW / 2 : brickW); x < r.right - 1; x += brickW) {
          canvas.drawLine(Offset(x, y), Offset(x, min(r.bottom, y + rowH)), mortar);
        }
      }
    } else if (m == WallMaterial.cement) {
      final speck = Paint()..color = FighterGame.cementSpeck;
      for (var i = 0; i < (r.width * r.height / 300).round(); i++) {
        final x = r.left + 3 + ((i * 37) % max(1, (r.width - 6).round()));
        final y = r.top + 3 + ((i * 53) % max(1, (r.height - 6).round()));
        canvas.drawCircle(Offset(x, y), 1.4, speck);
      }
    }
    canvas.drawRect(r, Paint()
      ..color = stickLines
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);
    final tear = Paint()
      ..color = const Color(0xFF3A3328)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < hits; i++) {
      final crack = Path();
      if (tall) {
        final y = r.top + r.height * (0.25 + 0.25 * i); // one jagged crack per hit, lower down each time
        crack.moveTo(r.left, y);
        for (var k = 1; k <= 4; k++) {
          crack.lineTo(r.left + r.width * k / 4, y + (k.isOdd ? -9 : 7) * (i.isEven ? 1 : -1));
        }
      } else {
        final x = r.left + r.width * (0.25 + 0.25 * i); // left to right along a floor block
        crack.moveTo(x, r.top);
        for (var k = 1; k <= 4; k++) {
          crack.lineTo(x + (k.isOdd ? -9 : 7) * (i.isEven ? 1 : -1), r.top + r.height * k / 4);
        }
      }
      canvas.drawPath(crack, tear);
    }
  }

  /// Something broken: a short pile of scraps (in its material's colour) that slump and fade out.
  void _crumble(Canvas canvas, double centreX, double baseY, WallMaterial m, double age, {bool wide = false}) {
    final t = age / Hazards.crumbleTime;
    final colour = switch (m) {
      WallMaterial.paper => stickPaper,
      WallMaterial.brick => FighterGame.brickLight,
      WallMaterial.cement => FighterGame.cementLight,
    };
    final paint = Paint()..color = colour.withValues(alpha: (1 - t).clamp(0.0, 1.0));
    for (var i = 0; i < 9; i++) {
      final spread = (i - 4) * (wide ? 26.0 : 9.0) * (0.4 + t);
      final x = centreX + spread;
      final y = baseY - 6 - (i % 3) * 7 * (1 - t);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(i * 0.7 + t * 2);
      canvas.drawRect(const Rect.fromLTWH(-7, -4, 14, 8), paint);
      canvas.restore();
    }
  }
}

/// Faint lines drifting through the zone of the fan that is blowing.
class _Wind extends PositionComponent with FightOnly {
  _Wind(this.game) : super(priority: 6); // in front of the fighters, very faint
  @override
  final FighterGame game;
  double _clock = 0;

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    if (game.match.phase == MatchPhase.title || game.flow.screen == Screen.initials) return;
    final paint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.18)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final fan in game.match.hazards.blowingFans) {
      final zone = fan.zone(game.floorY);
      for (var i = 0; i < FighterGame.windLines; i++) {
        final len = 30 + (i % 3) * 14;
        if (fan.isVertical) {
          // Up or down along the zone, spread across its width.
          final along = (_clock * FighterGame.windLineSpeed + i * zone.height / FighterGame.windLines) % zone.height;
          final x = zone.left + 15 + ((i * 37) % (zone.width - 30));
          final y = fan.isUp ? zone.bottom - along : zone.top + along;
          canvas.drawLine(Offset(x, y), Offset(x, y + (fan.isUp ? len : -len)), paint);
        } else {
          final along = (_clock * FighterGame.windLineSpeed + i * Fan.reach / FighterGame.windLines) % Fan.reach;
          final x = fan.pushesRight ? zone.left + along : zone.right - along;
          final y = zone.bottom - 20 - ((i * 53) % (zone.height - 30)); // spread over the zone's height
          canvas.drawLine(Offset(x, y), Offset(x - (fan.pushesRight ? len : -len), y), paint);
        }
      }
    }
  }
}

/// "POP!" where a fighter landed on the tacks: a little star of lines and the word, fading.
class _Pop extends PositionComponent {
  _Pop(Vector2 position) : super(position: position, priority: 10);
  double _age = 0;

  static final _text = UiText.paint(34, const Color(0xFFFFEB3B), title: true, display: true);

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= FighterGame.popTime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / FighterGame.popTime).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = const Color(0xFFFFEB3B).withValues(alpha: 1 - t)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5;
      final d = Offset(cos(a), sin(a));
      canvas.drawLine(d * (10 + 30 * t), d * (24 + 40 * t), paint);
    }
    canvas.save();
    canvas.scale(1 + 0.3 * t);
    _text.render(canvas, 'POP!', Vector2(0, -40 - 30 * t), anchor: Anchor.center);
    canvas.restore();
  }
}

/// A bomb bursting: a splash ring grows to the blast radius and fades, and
/// paper scraps fly out and fall.
/// Task 10.3: a blast's shockwave: a thin, crisp paper-white ring that races out from the blast to [reach] in
/// CameraFx.ringTime, fading as it goes. (One Paint for them all; nothing made each frame.)
class _Shockwave extends PositionComponent {
  _Shockwave(Vector2 position, this.reach) : super(position: position, priority: 11);

  static final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = true;
  final double reach;
  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= CameraFx.ringTime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / CameraFx.ringTime).clamp(0.0, 1.0);
    if (k >= 1) return;
    final grow = 1 - (1 - k) * (1 - k) * (1 - k); // very fast, then slowing
    _paint
      ..color = bombPaper.withValues(alpha: 0.8 * (1 - k))
      ..strokeWidth = 5 * (1 - k) + 1.5;
    canvas.drawCircle(Offset.zero, reach * grow, _paint);
  }
}

class _Burst extends PositionComponent {
  _Burst(Vector2 position, {this.radius = Bomb.blastRadius}) : super(position: position, priority: 10) {
    final r = Random();
    for (var i = 0; i < FighterGame.scrapCount; i++) {
      final a = -pi * r.nextDouble(); // upwards, any angle from left to right
      final speed = 250 + 300 * r.nextDouble();
      _scraps.add(_Scrap(Offset(cos(a), sin(a)) * speed, r.nextDouble() * pi, (r.nextDouble() - 0.5) * 20));
    }
  }

  static const double scrapGravity = 1500;
  final double radius; // the splash ring grows to this (a mine's burst is smaller than a bomb's)
  final _scraps = <_Scrap>[];
  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= FighterGame.scrapTime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final ring = (_age / FighterGame.ringTime).clamp(0.0, 1.0);
    if (ring < 1) {
      final grow = 1 - (1 - ring) * (1 - ring); // fast, then slowing
      canvas.drawCircle(
          Offset.zero,
          radius * grow,
          Paint()
            ..color = FighterGame.splashBlue.withValues(alpha: 1 - ring)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8 * (1 - ring) + 2);
    }
    final fade = 1 - _age / FighterGame.scrapTime;
    final paint = Paint()..color = bombPaper.withValues(alpha: fade.clamp(0.0, 1.0));
    for (final s in _scraps) {
      final p = s.velocity * _age + Offset(0, scrapGravity * _age * _age / 2);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(s.angle + s.spin * _age);
      canvas.drawRect(const Rect.fromLTWH(-5, -3, 10, 6), paint);
      canvas.restore();
    }
  }
}

class _Scrap {
  _Scrap(this.velocity, this.angle, this.spin);
  final Offset velocity; // pixels per second
  final double angle; // radians
  final double spin; // radians per second
}

/// Small arrows at the screen edge pointing at items that lie off screen
/// (on the floor or a ledge), in the item's colour, pulsing gently, with a
/// tiny drawing of the item. An arrow goes as soon as its item comes into
/// view or is picked up. (The maths is in follow_camera.dart.)
class _ItemArrows extends PositionComponent with FightOnly {
  _ItemArrows(this.game) : super(priority: 5); // over the world, under the text and menus
  @override
  final FighterGame game;
  double _clock = 0;

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    final match = game.match;
    if (!game.fightersShown) return; // only while the fight is on screen (the match or the demo)
    final kinds = <(FloorPickup, Color, Color, void Function(Canvas))>[
      (match.stick, stickPaper, stickLines, drawPaperStick),
      (match.bombPickup, bombPaper, bombFolds, drawPaperBomb),
      (match.dartPickup, dartPaper, dartFold, drawDartBundle),
      (match.fanPickup, fanPaper, fanEdge, drawPaperFan),
      (match.jetpackPickup, jetPaper, stickLines, drawJetpack),
      (match.minePickup, minePaper, stickLines, drawMinePack),
      (match.gasCanPickup, canPaper, canFolds, drawGasCan),
      (match.sawPickup, sawPaper, sawFolds, drawPaperSaw),
    ];
    var drawn = 0;
    final pulse = 1 + FighterGame.itemArrowPulse * sin(2 * pi * FighterGame.itemArrowPulsesPerSecond * _clock);
    for (final (item, fill, edge, draw) in kinds) {
      if (!item.onFloor || drawn >= FighterGame.maxItemArrows) continue;
      final at = Offset(item.x!, game.floorY - item.level - item.height / 2);
      final arrow = game.followCamera.arrowTo(at, size: item.width);
      if (arrow == null) continue;
      drawn++;
      canvas.save();
      canvas.translate(arrow.position.dx, arrow.position.dy);
      canvas.save();
      canvas.rotate(arrow.angle);
      canvas.scale(pulse);
      const l = FighterGame.itemArrowLength, w = FighterGame.itemArrowWidth;
      if (ArtStyle.folded) {
        drawFoldedArrow(canvas, l, w); // a small folded paper arrow
        canvas.restore();
        canvas.translate(-cos(arrow.angle) * (l + 14), -sin(arrow.angle) * (l + 14));
        canvas.scale(FighterGame.itemArrowIconScale);
        draw(canvas);
        canvas.restore();
        continue;
      }
      final head = Path()
        ..moveTo(l / 2, 0)
        ..lineTo(-l / 2, -w / 2)
        ..lineTo(-l / 4, 0)
        ..lineTo(-l / 2, w / 2)
        ..close();
      canvas.drawPath(head, Paint()..color = fill);
      canvas.drawPath(
          head,
          Paint()
            ..color = edge
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      canvas.restore();
      // The item itself, just behind the arrow (towards the middle of the screen).
      canvas.translate(-cos(arrow.angle) * (l + 14), -sin(arrow.angle) * (l + 14));
      canvas.scale(FighterGame.itemArrowIconScale);
      draw(canvas);
      canvas.restore();
    }
  }
}

/// Mines set down: flat and faint on purpose (hard to see, not invisible),
/// flashing red for a moment as they arm.
class _Mines extends PositionComponent with FightOnly {
  _Mines(this.game) : super(priority: -1); // on the floor, behind the fighters
  @override
  final FighterGame game;

  static const double alpha = 0.35; // faint
  static const double armFlashTime = 0.3; // the blink when it arms

  @override
  void render(Canvas canvas) {
    for (final m in game.match.mines) {
      final sinceArmed = m.age - Mine.armTime;
      final blink = sinceArmed >= 0 && sinceArmed < armFlashTime ? (sin(sinceArmed * 40) > 0 ? 1.0 : 0.0) : 0.0;
      canvas.save();
      canvas.translate(m.x, m.surfaceY - Mine.height / 2);
      canvas.scale(fighterScale, fighterScale * 0.7); // lying flat
      drawPaperMine(canvas, alpha: blink > 0 ? 0.9 : (m.armed ? alpha : alpha + 0.2), blink: blink, armed: m.armed, clock: m.age);
      canvas.restore();
    }
  }
}

/// An empty jetpack falling off a fighter's back (or, [fromHand], an
/// empty gas can dropping from the front hand) and fading out.
class _DroppedPack extends PositionComponent {
  _DroppedPack(Fighter f, {this.draw = drawJetpack, bool fromHand = false})
      : _dir = (f.facingRight ? -1 : 1) * (fromHand ? -1 : 1),
        super(
            position: Vector2(
                f.position.x + (f.facingRight ? -1 : 1) * (fromHand ? -1 : 1) * f.size.x / 2, f.position.y - f.size.y * 0.55),
            priority: 4);
  final double _dir;
  final void Function(Canvas canvas, {double alpha}) draw;
  double _age = 0;

  static const double life = 0.6;

  @override
  void update(double dt) {
    _age += dt;
    position.y += (200 + 900 * _age) * dt; // drops away
    position.x += _dir * 60 * dt;
    if (_age >= life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.rotate(_dir * _age * 3);
    canvas.scale(fighterScale);
    draw(canvas, alpha: (1 - _age / life).clamp(0.0, 1.0));
    canvas.restore();
  }
}

/// A thrown-away item (S / Down): it falls from the hand, crumples into a
/// little paper ball and fades out over [life]. Only a drawing: nothing is
/// left behind to pick up.
class _BinnedItem extends PositionComponent {
  _BinnedItem(Fighter f, this.kind)
      : _floorY = f.position.y,
        _startY = f.position.y - f.size.y * 0.6,
        super(position: Vector2(_landingX(f), f.position.y - f.size.y * 0.6), priority: 4);

  /// In front of the hand, but kept on the ledge stood on (near its end, or with the feet past it: not over nothing).
  static double _landingX(Fighter f) {
    final x = f.position.x + (f.facingRight ? 1 : -1) * (f.size.x / 2 + 12);
    final ledge = f.standingLedge;
    if (ledge == null || ledge.right - ledge.left < 2 * ballRadius) return x;
    return x.clamp(ledge.left + ballRadius, ledge.right - ballRadius).toDouble();
  }
  final ItemKind kind;
  final double _floorY; // the feet: the ball lands here...
  final double _startY; // ...falling from the hand
  double _age = 0;

  static const double life = 0.4; // seconds from the hand to gone
  static const double crumpleShare = 0.5; // the first half it squashes into a ball, the rest the ball fades
  static const double ballRadius = 7 * fighterScale;

  @override
  void update(double dt) {
    _age += dt;
    final t = (_age / life).clamp(0.0, 1.0);
    position.y = _startY + (_floorY - ballRadius - _startY) * t * t; // falls faster and faster
    if (_age >= life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / life).clamp(0.0, 1.0);
    final squash = (t / crumpleShare).clamp(0.0, 1.0); // 0: the item, 1: a ball
    final fade = 1 - ((t - crumpleShare) / (1 - crumpleShare)).clamp(0.0, 1.0);
    if (squash < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, 1 - squash));
      canvas.scale(fighterScale * (1 - 0.7 * squash));
      canvas.rotate(squash * 1.5);
      itemDrawing[kind]!(canvas);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, ballRadius * squash, Paint()..color = itemPaper[kind]!.withValues(alpha: fade));
  }
}

/// A soft dark band behind the title text, so it reads well over the demo's fight.
class _TitleBand extends PositionComponent {
  _TitleBand(this.game);
  final FighterGame game;

  @override
  void render(Canvas canvas) {
    if (!game.flow.demoRunning) return;
    const top = FighterGame.titleBandTop, bottom = FighterGame.titleBandBottom;
    const clear = Color(0x00000000), dark = FighterGame.titleBandColour;
    final paint = Paint()
      ..shader = ui.Gradient.linear(
          const Offset(0, top), const Offset(0, bottom), [clear, dark, dark, clear], [0, 0.2, 0.8, 1]); // soft edges
    canvas.drawRect(const Rect.fromLTRB(0, top, FighterGame.arenaWidth, bottom), paint);
  }
}

/// Round-win markers under the timer: filled circle = round won.
/// New players' keys in the floor band (see FirstMatchKeys), fixed on screen.
class _FirstMatchKeysRows extends PositionComponent {
  _FirstMatchKeysRows(this.game);
  final FighterGame game;

  @override
  void render(Canvas canvas) {
    final rows = game.firstMatchKeys;
    if (rows.isNotEmpty) FirstMatchKeys.draw(canvas, rows, game.firstMatchKeysOpacity);
  }
}

class _ScorePips extends PositionComponent {
  _ScorePips(this.game);
  final FighterGame game;

  @override
  void render(Canvas canvas) {
    // Only shown during 2 PLAYERS play (not on the title or winner screen, not in Survival).
    final phase = game.match.phase;
    if (phase == MatchPhase.title || phase == MatchPhase.matchOver || game.match.mode == GameMode.survival) return;
    if (game.match.demo) return; // the demo keeps the title screen clean
    if (game.match.mode == GameMode.party) return _partyPips(canvas);

    void pip(double x, bool won, Color c) {
      final paint = Paint()
        ..color = c
        ..style = won ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawCircle(Offset(x, 0), 10, paint);
    }

    for (var i = 0; i < MatchController.roundsToWin; i++) {
      pip(-40 - i * 30, game.match.p1Wins > i, FighterGame.blue);
      pip(40 + i * 30, game.match.p2Wins > i, FighterGame.orange);
    }
  }

  static final Paint _dot = Paint()..strokeWidth = 2.5, _cross = Paint()
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;

  /// 4 PLAYERS (Task 10.1): beside each fighter's name in its corner, a row of round-win dots (first to 3); a fighter
  /// out of the round gets a small X (its name is dimmed, see FighterGame.update).
  void _partyPips(Canvas canvas) {
    final m = game.match;
    canvas.save();
    canvas.translate(-position.x, -position.y); // (the corners are in screen coordinates)
    for (final f in m.fighters) {
      final i = m.playerOf(f) - 1, label = game._corners[i], r = roster[i];
      final left = r.corner == HudCorner.topLeft || r.corner == HudCorner.bottomLeft;
      final top = r.corner == HudCorner.topLeft || r.corner == HudCorner.topRight;
      final y = top ? label.position.y + label.size.y / 2 : label.position.y - label.size.y / 2;
      final dir = left ? 1.0 : -1.0;
      var x = label.position.x + dir * (label.size.x + 20);
      for (var w = 0; w < m.winsNeeded; w++) {
        final won = m.wins[i] > w;
        canvas.drawCircle(Offset(x, y), 8, _dot
          ..color = f.isOut ? r.colour.withValues(alpha: 0.4) : r.colour
          ..style = won ? PaintingStyle.fill : PaintingStyle.stroke);
        x += dir * 24;
      }
      if (f.isOut) {
        _cross.color = const Color(0xFFE0E0E0);
        final c = Offset(x + dir * 6, y);
        canvas.drawLine(c + const Offset(-8, -8), c + const Offset(8, 8), _cross);
        canvas.drawLine(c + const Offset(-8, 8), c + const Offset(8, -8), _cross);
      }
    }
    canvas.restore();
  }
}

/// Spilled gasoline: a dark, shiny strip on the floor or ledge, flickering
/// in the warning before it lights. (Its fire is drawn by [_Flames].)
class _GasStrips extends PositionComponent with FightOnly {
  _GasStrips(this.game) : super(priority: -1); // on the floor, behind the fighters
  @override
  final FighterGame game;
  double _clock = 0;

  static const Color shineDim = Color(0xFF5C5078); // the shiny streak, opaque so overlapping stretches look even
  static const Color warnShine = Color(0xFFFFB074); // ...flashing warm just before it lights

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    final dark = Paint()..color = gasDark;
    for (final t in game.match.trails) {
      final flash = t.isWarning && (_clock * FighterGame.gasWarnFlashes).floor().isEven;
      final shine = Paint()
        ..color = flash ? warnShine : shineDim
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (final s in t.segments) {
        if (t.sinceOut(s) != null) continue; // burned away: only ash is left
        final r = t.rect(s);
        if (ArtStyle.folded) {
          foldedGasStrip(canvas, r, warning: flash); // a dark wet stripe
          continue;
        }
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(GasTrail.stripHeight / 2)), dark);
        canvas.drawLine(Offset(r.left + 7, r.top + 3.5), Offset(r.right - 7, r.top + 3.5), shine);
      }
    }
  }
}

/// Fire on burning gasoline: cartoony paper flames that shoot up as the fuse
/// reaches each stretch, flicker, and die down; then a few ash scraps fade.
class _Flames extends PositionComponent with FightOnly {
  _Flames(this.game) : super(priority: 3); // in front of the feet
  @override
  final FighterGame game;
  double _clock = 0;

  static const double tongueGap = 18; // one flame tongue every this many pixels

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    final outer = Paint()..color = flameOrange;
    final inner = Paint()..color = flameYellow;
    final folded = ArtStyle.folded;
    if (folded) beginFlames();
    for (final t in game.match.trails) {
      for (final s in t.segments) {
        final lit = t.litAt(s);
        if (lit == null || t.age < lit) continue;
        final y = t.surfaceY(s);
        final out = t.sinceOut(s);
        if (out != null) {
          _ash(canvas, s, y, out);
          continue;
        }
        final burning = t.age - lit;
        final grow = (burning / FighterGame.flameGrowTime).clamp(0.0, 1.0);
        final shrink = ((GasTrail.burnTime - burning) / FighterGame.flameShrinkTime).clamp(0.0, 1.0);
        final count = max(1, ((s.right - s.left) / tongueGap).floor());
        for (var i = 0; i < count; i++) {
          final x = s.left + (i + 0.5) * (s.right - s.left) / count;
          final flicker = 0.7 + 0.3 * sin(_clock * FighterGame.flameFlickerSpeed + x * 0.37);
          final h = GasTrail.flameHeight * grow * shrink * flicker;
          if (h < 1) continue;
          if (folded) {
            addFlame(x, y, h); // layered triangle flames, drawn together below
            continue;
          }
          canvas.drawPath(_tongue(x, y, 10, h), outer);
          canvas.drawPath(_tongue(x, y, 5, h * 0.55), inner);
        }
      }
    }
    if (folded) flushFlames(canvas);
  }

  /// A paper flame: a pointed tongue [h] tall and [half] * 2 wide, standing on [y] at [x].
  static Path _tongue(double x, double y, double half, double h) => Path()
    ..moveTo(x - half, y)
    ..quadraticBezierTo(x - half, y - h * 0.5, x, y - h)
    ..quadraticBezierTo(x + half, y - h * 0.5, x + half, y)
    ..close();

  /// A few grey scraps drifting up and fading where a stretch burned out.
  void _ash(Canvas canvas, GasSegment s, double y, double since) {
    final t = (since / GasTrail.ashTime).clamp(0.0, 1.0);
    final paint = Paint()..color = ashGrey.withValues(alpha: 1 - t);
    for (var i = 0; i < 3; i++) {
      final x = s.left + (i + 0.5) * (s.right - s.left) / 3;
      canvas.save();
      canvas.translate(x + 6 * sin(i * 2.1 + since * 5), y - 4 - 18 * t - 4 * i);
      canvas.rotate(i * 0.9 + since * 3);
      canvas.drawRect(const Rect.fromLTWH(-3, -2, 6, 4), paint);
      canvas.restore();
    }
  }
}

/// "WHOOSH!" where a fighter's feet touched fire: a burst of flame-coloured lines and the word, fading.
class _Whoosh extends PositionComponent {
  _Whoosh(Vector2 position) : super(position: position, priority: 10);
  double _age = 0;

  static final _text = UiText.paint(34, flameYellow, title: true, display: true);

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= FighterGame.whooshTime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / FighterGame.whooshTime).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = flameOrange.withValues(alpha: 1 - t)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final a = -pi * (i + 0.5) / 9; // a fan of lines shooting upwards
      final d = Offset(cos(a), sin(a));
      canvas.drawLine(d * (14 + 40 * t), d * (34 + 60 * t), paint);
    }
    canvas.save();
    canvas.scale(1 + 0.3 * t);
    _text.render(canvas, 'WHOOSH!', Vector2(0, -120 - 30 * t), anchor: Anchor.center);
    canvas.restore();
  }
}

/// The sea (or the Volcano's lava) over its stretches of floor: folded paper
/// waves that bob gently, their surface [Sea.surfaceDrop] below the floor
/// line; lava is red-orange with bubbles rising and popping. In front of the
/// fighters, so one who falls in sinks out of sight. (Rules in arena.dart.)
class _SeaWater extends PositionComponent {
  _SeaWater(this.game) : super(priority: 4); // in front of the fighters, under the thrown things
  final FighterGame game;
  static final Paint _back = Paint();
  double _clock = 0;

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    final layout = game.arena.layout;
    if (layout.sea.isEmpty || (!game.builderOpen && (game.match.phase == MatchPhase.title || game.flow.screen == Screen.initials))) return;
    final floor = game.floorY, bottom = game.arena.height, surface = floor + Sea.surfaceDrop;
    // The water in two layers (Task 8.10): the back row of waves, then anyone floating in the sea, then the front rows
    // in front of them, so they lie in the water.
    for (final front in [false, true]) {
      if (front) {
        for (final f in game.fighters) {
          if (f.floats) drawFloater(canvas, f, surface, _clock);
        }
      }
      for (final w in layout.sea) {
        final lava = w.lava; // (each stretch is water or lava)
        final deep = lava ? FighterGame.lavaDeep : FighterGame.seaDeep;
        final light = lava ? FighterGame.lavaLight : FighterGame.seaLight;
        final fold = lava ? FighterGame.lavaFold : FighterGame.seaFold;
        // No floor band here: the arena's background down to the water.
        if (!front) {
          canvas.drawRect(Rect.fromLTRB(w.left, floor, w.right, bottom), ArtStyle.folded ? (_SeaWater._back..color = game.arenaLook.sky) : (Paint()..color = game.arena.backgroundColour));
        }
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(w.left, floor - 40, w.right, bottom));
        if (ArtStyle.folded) {
          foldedSea(canvas, w, surface, bottom, _clock, back: !front, front: front); // flat folded wave facets, slowly moving
        } else if (!front) {
          _waves(canvas, w, surface - 7, bottom, light, phase: 1.3); // a lighter row behind...
        } else {
          _waves(canvas, w, surface, bottom, deep, phase: 0, fold: fold); // ...and the main one in front, creased
          if (lava) _bubbles(canvas, w, surface);
        }
        canvas.restore();
      }
    }
  }

  /// A fighter floating in the sea after a knockout (Task 8.10): ripple rings spreading round it on the water, the
  /// fighter itself (soaked: the art's darker tint) lying on its back, a soft wet sheen along it, and now and then a
  /// little bubble. Between the sea's back and front waves.
  static void drawFloater(Canvas canvas, Fighter f, double surface, double clock) {
    final (centre, angle) = f.floatPlacement;
    final flat = f.floatingFlat ? 1.0 : ((f.floatT - Fighter.floatSinkTime) / Fighter.floatRiseTime).clamp(0.0, 1.0);
    if (flat > 0) {
      // Ripples: rings growing out over the surface and fading, one after another.
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (var i = 0; i < FighterGame.floatRipples; i++) {
        final k = ((clock / FighterGame.floatRippleTime) + i / FighterGame.floatRipples) % 1;
        final r = f.size.y * (0.45 + 0.5 * k);
        canvas.drawOval(Rect.fromCenter(center: Offset(centre.dx, surface + 2), width: 2 * r, height: r * 0.18),
            ring..color = (f.inLava ? FighterGame.lavaRippleColour : FighterGame.floatRippleColour).withValues(alpha: 0.55 * (1 - k) * flat));
      }
    }
    f.renderFloating(canvas);
    if (f.inLava) return _drawScorch(canvas, f, centre, clock);
    if (flat <= 0) return;
    // A soft wet sheen along its top side, and a little bubble now and then.
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(angle);
    final side = f.size.x / 2 - 8; // (its front, turned up)
    canvas.drawLine(Offset(f.facingRight ? side : -side, -f.size.y * 0.3), Offset(f.facingRight ? side : -side, f.size.y * 0.25),
        Paint()
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.18 * flat)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round);
    canvas.restore();
    final b = (clock / FighterGame.floatBubbleEvery) % 1; // 0 -> 1: up and gone
    if (b < 0.35) {
      final k = b / 0.35;
      canvas.drawCircle(Offset(centre.dx + f.size.y * 0.25, surface - 4 - 14 * k), 2.5 + 2 * k,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = FighterGame.floatRippleColour.withValues(alpha: (1 - k) * flat));
    }
  }

  /// On lava (Task 8.11): small flames and smoke wisps rising off the scorching paper, then, as it burns away, dark
  /// flakes and orange embers drifting up and fading.
  static void _drawScorch(Canvas canvas, Fighter f, Offset centre, double clock) {
    final k = f.scorch, b = f.burned, len = f.size.y;
    if (!f.burnedAway && k > 0.15) {
      // Flames along it (its length lies flat), growing as it scorches, dying down as it burns away.
      final folded = ArtStyle.folded;
      if (folded) beginFlames();
      final flamePaint = Paint()..color = flameOrange;
      for (var i = 0; i < FighterGame.scorchFlames; i++) {
        final x = centre.dx + (i / (FighterGame.scorchFlames - 1) - 0.5) * len * 0.8;
        final flicker = 0.7 + 0.3 * sin(clock * FighterGame.flameFlickerSpeed + i * 1.7);
        final h = FighterGame.scorchFlameHeight * ((k - 0.15) / 0.85) * (1 - b) * flicker;
        if (h < 1) continue;
        final y = centre.dy - 14;
        if (folded) {
          addFlame(x, y, h);
        } else {
          canvas.drawPath(_Flames._tongue(x, y, 6, h), flamePaint);
        }
      }
      if (folded) flushFlames(canvas);
      // Smoke: grey wisps rising and fading, one after another.
      for (var i = 0; i < 3; i++) {
        final t = (clock / FighterGame.smokeTime + i / 3) % 1;
        canvas.drawCircle(Offset(centre.dx + (i - 1) * len * 0.25 + 8 * sin(clock * 2 + i), centre.dy - 20 - 50 * t), 5 + 8 * t,
            Paint()..color = FighterGame.smokeGrey.withValues(alpha: 0.35 * (1 - t) * k * (1 - b)));
      }
    }
    final since = f.burnT;
    if (since < 0 || since > FighterGame.flakeLife) return;
    // Burning away: flakes of ash and embers from all along it, drifting up and fading.
    final t = since / FighterGame.flakeLife;
    for (var i = 0; i < FighterGame.burnFlakes; i++) {
      final x0 = centre.dx + (i / (FighterGame.burnFlakes - 1) - 0.5) * len * 0.9;
      final rise = (30 + 25 * ((i * 7) % 5) / 4) * since, drift = 10 * sin(since * 3 + i * 1.3);
      final p = Offset(x0 + drift, centre.dy - 6 - rise);
      final fade = (1 - t).clamp(0.0, 1.0);
      if (i % 3 == 0) {
        canvas.drawCircle(p, 2, Paint()..color = flameOrange.withValues(alpha: fade)); // an ember
        continue;
      }
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(i * 0.8 + since * 4);
      canvas.drawRect(const Rect.fromLTWH(-3, -2, 6, 4), Paint()..color = FighterGame.ashDark.withValues(alpha: fade)); // a flake of ash
      canvas.restore();
    }
  }

  /// A row of folded waves from [top] down to [bottom]: a zig-zag top edge whose peaks bob up and down.
  void _waves(Canvas canvas, Sea w, double top, double bottom, Color colour, {required double phase, Color? fold}) {
    const len = FighterGame.waveLength;
    final path = Path()..moveTo(w.left - len, bottom);
    final peaks = <Offset>[];
    for (var x = w.left - len - (w.left % len); x <= w.right + len; x += len / 2) {
      final i = (x / (len / 2)).round();
      final bob = sin(_clock * FighterGame.waveBobSpeed + i * 0.9 + phase) * FighterGame.waveBob;
      final p = Offset(x, top + bob - (i.isEven ? FighterGame.waveHeight : 0));
      if (i.isEven) peaks.add(p);
      path.lineTo(p.dx, p.dy);
    }
    path
      ..lineTo(w.right + len, bottom)
      ..close();
    canvas.drawPath(path, Paint()..color = colour);
    if (fold == null) return;
    final crease = Paint()
      ..color = fold
      ..strokeWidth = 2;
    for (final p in peaks) {
      canvas.drawLine(p, p + const Offset(0, FighterGame.waveHeight + 10), crease); // a fold down from each peak
    }
  }

  /// Lava: bubbles that rise a little out of the surface and pop, each on its own clock.
  void _bubbles(Canvas canvas, Sea w, double surface) {
    final n = max(1, (w.width / FighterGame.lavaBubbleEvery).floor());
    final paint = Paint()..color = FighterGame.lavaBubble;
    for (var i = 0; i < n; i++) {
      final x = w.left + w.width * (i + 0.5) / n + sin(i * 7.3) * 30;
      final t = (_clock * 0.8 + i * 0.37) % 1; // 0 -> 1: grows, then pops
      if (t > 0.85) continue;
      canvas.drawCircle(Offset(x, surface + 6 - t * 10), 3 + 7 * t, paint..color = FighterGame.lavaBubble.withValues(alpha: 1 - t));
    }
  }
}

/// A fighter falling into the sea: "SPLASH!" (or "SIZZLE!" in lava), drops
/// flying up, and paper ripples spreading out over the surface.
class _Splash extends PositionComponent {
  _Splash(Vector2 position, {required this.lava}) : super(position: position, priority: 10);
  final bool lava;
  double _age = 0;

  static final _water = UiText.paint(34, FighterGame.splashBlue, title: true, display: true);
  static final _lava = UiText.paint(34, FighterGame.lavaBubble, title: true, display: true);

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= FighterGame.splashTime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / FighterGame.splashTime).clamp(0.0, 1.0);
    final colour = (lava ? FighterGame.lavaBubble : FighterGame.splashBlue).withValues(alpha: 1 - t);
    // Ripples: flat rings of paper spreading over the surface.
    for (var k = 0; k < 3; k++) {
      final r = (t * 1.4 - k * 0.2).clamp(0.0, 1.0);
      if (r <= 0) continue;
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 40 + 180 * r, height: 10 + 26 * r),
          Paint()
            ..color = colour
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3);
    }
    // Drops flying up and falling back.
    final drop = Paint()..color = colour;
    for (var i = 0; i < 8; i++) {
      final a = -pi / 2 + (i - 3.5) * 0.28;
      final v = Offset(cos(a), sin(a)) * (260 + 40 * (i % 3));
      final p = v * _age + Offset(0, 900 * _age * _age);
      canvas.drawCircle(p, 4, drop);
    }
    canvas.save();
    canvas.scale(1 + 0.3 * t);
    (lava ? _lava : _water).render(canvas, lava ? 'SIZZLE!' : 'SPLASH!', Vector2(0, -70 - 30 * t), anchor: Anchor.center);
    canvas.restore();
  }
}

/// Something from the fight: items, a grenade, darts, mines, gasoline,
/// fire, wind, item arrows, the aiming arc. It is only drawn while the
/// fight is on screen ([FighterGame.fightOnScreen]), never on the menus, How
/// to Play, the leaderboard, the initials or the results screen.
mixin FightOnly on PositionComponent {
  FighterGame get game;

  /// Drawn right now?
  bool get isDrawn => game.fightOnScreen;

  @override
  void renderTree(Canvas canvas) {
    if (isDrawn) super.renderTree(canvas);
  }
}

/// The stations' booths (rules in stations.dart), behind the fighters: a
/// charge bar over one in use, a faded booth with a countdown ring while it
/// recharges, cracks as strikes add up, a crumpled heap once broken. (A
/// booth with someone inside gets its front drawn over them: [_StationFronts].)
class _StationBooths extends PositionComponent {
  _StationBooths(this.game) : super(priority: -1);
  final FighterGame game;

  static final _number = UiText.paint(15, FighterGame.white, title: true);
  static final _ready = UiText.paint(13, chargeGreen, title: true);
  static final _hint = UiText.paint(14, FighterGame.white);

  @override
  void render(Canvas canvas) {
    if (!game.builderOpen && (game.match.phase == MatchPhase.title || game.flow.screen == Screen.initials)) return;
    final floor = game.floorY;
    final trim = boothTrim(game.arena.floorColour);
    final stations = game.match.stations;
    for (final s in stations.all) {
      final r = s.station.rect(floor);
      if (s.broken) {
        drawBrokenBooth(canvas, r, trim, s.brokenAge!);
        continue;
      }
      final recharging = s.rechargeLeft > 0;
      if (recharging) canvas.saveLayer(r.inflate(12), Paint()..color = FighterGame.white.withValues(alpha: FighterGame.rechargeFade));
      drawBoothBack(canvas, r, s.station.kind, trim, counter: !s.inUse, strikes: s.strikes, facingRight: s.station.kind != StationKind.missile || s.facingRight);
      if (recharging) {
        canvas.restore();
        final c = Offset(r.center.dx, r.top - FighterGame.rechargeRingAbove); // (above the head of someone standing in front)
        drawRechargeRing(canvas, c, s.rechargeLeft / Stations.rechargeTime);
        _number.render(canvas, '${s.rechargeLeft.ceil()}', Vector2(c.dx, c.dy), anchor: Anchor.center);
      }
      if (s.inUse) {
        // The time left; while they hold S / Down to get out early, that bar filling up instead.
        drawChargeBar(canvas, r, s.exitHeld > 0 ? s.exitHeld / Stations.exitHoldTime : s.useLeft / Stations.useTime);
      }
      if (s.missileReady) {
        // A missile can be launched (attack): "ready" over the head of whoever is inside.
        _ready.render(canvas, 'READY', Vector2(r.center.dx, r.top - FighterGame.rechargeRingAbove), anchor: Anchor.center);
      } else if (s.drone case final d? when game.match.phase == MatchPhase.fighting) {
        drawDroneAmmo(canvas, Offset(r.center.dx, r.top - FighterGame.rechargeRingAbove), d); // (and over the booth)
      }
      final u = s.user, player = u == null ? 0 : game.match.playerOf(u);
      final human = u != null && !game.match.isCpu(u); // (no hint over the CPU's booth)
      final hint = human ? FighterGame.stationHint(s, pad: game._padFramesOf(player).isNotEmpty, player: player) : null;
      if (hint != null) _hint.render(canvas, hint, Vector2(r.center.dx, r.top - FighterGame.rechargeRingAbove - 24), anchor: Anchor.center);
    }
    // Holding S / Down in front of one: its bar fills up.
    for (final f in game.fighters) {
      final held = stations.enterHeldBy(f);
      final s = held > 0 ? stations.at(f) : null;
      if (s != null) drawChargeBar(canvas, s.station.rect(floor), held / Stations.enterHoldTime);
    }
  }
}

/// The front of a booth with someone inside, over them (so they stand in it).
class _StationFronts extends PositionComponent with FightOnly {
  _StationFronts(this.game) : super(priority: 1);
  @override
  final FighterGame game;

  @override
  void render(Canvas canvas) {
    for (final s in game.match.stations.all) {
      if (s.inUse && !s.broken) {
        drawBoothFront(canvas, s.station.rect(game.floorY), s.station.kind, strikes: s.strikes, facingRight: s.station.kind != StationKind.missile || s.facingRight);
      }
    }
  }
}

/// What the stations send out: missiles, drones, and air strikes (Task 10.4): the bullseye being aimed, a called
/// strike's warning (its area and its pulsing bullseye) and its falling missiles. Everyone sees them all.
class _StationShots extends PositionComponent with FightOnly {
  _StationShots(this.game) : super(priority: 5); // in front of the fighters
  @override
  final FighterGame game;

  Color _colour(Fighter f) => game.colourOf(f);

  @override
  void render(Canvas canvas) {
    final stations = game.match.stations;
    for (final s in stations.all) {
      final m = s.missile;
      if (m != null) {
        drawMissileAim(canvas, m.centre, m.angle, _colour(m.sender));
        canvas.save();
        canvas.translate(m.x, m.y);
        drawMissile(canvas, m.angle, flame: 0.5 + 0.5 * sin(m.age * 40));
        canvas.restore();
      }
      final r = s.drone;
      if (r != null) {
        // A soft shadow on whatever is under it, fainter the higher it flies.
        final ground = stations.surfaceUnder(r.x, r.y, game.floorY).dy, up = ground - r.y;
        final k = (1 - up / FighterGame.droneShadowFade).clamp(0.0, 1.0);
        if (k > 0) {
          canvas.drawOval(Rect.fromCenter(center: Offset(r.x, ground), width: Drone.width * (0.6 + 0.4 * k), height: 6),
              Paint()..color = const Color(0xFF000000).withValues(alpha: 0.22 * k));
        }
        canvas.save();
        canvas.translate(r.x, r.y - r.danceLift);
        drawDrone(canvas, facingRight: r.facingRight, tilt: r.tilt + r.danceRock, spin: r.age * FighterGame.droneRotorSpin, trim: boothTrim(game.arena.floorColour));
        canvas.restore();
        if (game.match.phase == MatchPhase.fighting) drawDroneAmmo(canvas, Offset(r.x, r.y - Drone.height - 10), r); // (darts left, over it)
      }
    }
    // Called air strikes (Task 10.4), seen by everyone: the slanted band their missiles fly along, down to the first thing
    // each would hit (so you can see which side a ledge covers you from), stronger as they come, full until the last
    // missile lands, then fading out. (The crosshair: see [_StrikeCrosshairs], on top of everything.)
    for (final a in stations.airStrikes) {
      _strikeBand(canvas, stations, a, strength: a.bandStrength);
    }
    for (final m in stations.strikeMissiles) {
      if (!stations.airStrikes.contains(m.strike)) _strikeBand(canvas, stations, m.strike, strength: 1);
    }
    // The missiles: folded paper rockets flying in nose first along their lines, a short white speed streak behind each.
    for (final m in stations.strikeMissiles) {
      drawStrikeMissile(canvas, m.nose, m.strike.direction, m.age);
    }
  }

  /// The band an air strike's missiles fly along (see [Stations.strikeBand]): see-through danger yellow in the folded
  /// look (as a grenade's area), the caller's colour in the classic one; stronger by [strength].
  void _strikeBand(Canvas canvas, Stations stations, AirStrike a, {required double strength}) =>
      drawStrikeBand(canvas, stations.strikeBand(a), _colour(a.caller), strength: strength);
}

/// A station's missile's faint dotted line ahead of it ([centre], nose at [angle]), the way it flies (Task 8.5: you can
/// see where it's heading), in its sender's [colour]. (How to Play draws it too.)
void drawMissileAim(Canvas canvas, Offset centre, double angle, Color colour) {
  final aim = Paint()..color = colour.withValues(alpha: 0.4);
  for (var d = Missile.length / 2 + FighterGame.missileAimGap; d <= FighterGame.missileAimLine; d += FighterGame.missileAimGap) {
    canvas.drawCircle(centre + Offset(cos(angle), sin(angle)) * d, FighterGame.aimDotSize, aim);
  }
}

/// An air strike's warning [band] (see [Stations.strikeBand]): see-through danger yellow in the folded look (as a
/// grenade's area), the caller's [colour] in the classic one; stronger by [strength]. (How to Play draws it too.)
void drawStrikeBand(Canvas canvas, List<Offset> band, Color colour, {required double strength}) {
  _strikeArea
    ..reset()
    ..moveTo(band.first.dx, band.first.dy);
  for (final p in band.skip(1)) {
    _strikeArea.lineTo(p.dx, p.dy);
  }
  _strikeArea.close();
  final c = ArtStyle.folded ? FighterGame.grenadeZoneColour : colour;
  canvas.drawPath(_strikeArea, _strikeFill..color = c.withValues(alpha: FighterGame.strikeAreaAlpha + 0.15 * strength));
}

/// One air strike missile, its [nose] there, flying along [direction] (length 1), [age] seconds old: a folded paper
/// rocket nose first, a short white speed streak behind it. (How to Play draws it too.)
void drawStrikeMissile(Canvas canvas, Offset nose, Offset direction, double age) {
  final back = -direction;
  final tail = nose + back * StrikeMissile.length;
  _strikeStreak.color = const Color(0xFFFFFFFF).withValues(alpha: 0.55);
  canvas.drawLine(tail, tail + back * FighterGame.strikeStreak, _strikeStreak);
  canvas.save();
  final mid = nose + back * (StrikeMissile.length / 2);
  canvas.translate(mid.dx, mid.dy);
  drawMissile(canvas, atan2(direction.dy, direction.dx), flame: 0.5 + 0.5 * sin(age * 40));
  canvas.restore();
}

final Paint _strikeFill = Paint();
final Paint _strikeStreak = Paint()
  ..strokeWidth = 3
  ..strokeCap = StrokeCap.round;
final Path _strikeArea = Path();

/// Task 10.7: a quadcopter's darts left, centred on [c]: four segments of [Stations.quadBurst], each emptying as its
/// darts go, and under them a thin line filling up through a reload. (Its paints are made once.)
void drawDroneAmmo(Canvas canvas, Offset c, Drone r) {
  const segments = Stations.quadDarts ~/ Stations.quadBurst, w = 11.0, gap = 2.0, h = 4.0;
  final left = c.dx - (segments * w + (segments - 1) * gap) / 2;
  for (var i = 0; i < segments; i++) {
    final full = ((r.dartsLeft - i * Stations.quadBurst) / Stations.quadBurst).clamp(0.0, 1.0);
    final box = Rect.fromLTWH(left + i * (w + gap), c.dy - h / 2, w, h);
    canvas.drawRect(box, _ammoBack);
    if (full > 0) canvas.drawRect(Rect.fromLTWH(box.left, box.top, w * full, h), _ammoFill);
  }
  if (r.reloadLeft > 0) {
    final total = segments * w + (segments - 1) * gap;
    canvas.drawRect(Rect.fromLTWH(left, c.dy + h / 2 + 2, total, 2), _ammoBack);
    canvas.drawRect(Rect.fromLTWH(left, c.dy + h / 2 + 2, total * (1 - r.reloadLeft / Stations.quadReload), 2), _ammoReload);
  }
}

final Paint _ammoBack = Paint()..color = const Color(0x99000000);
final Paint _ammoFill = Paint()..color = const Color(0xFFF5EFE0); // (paper cream, like the darts)
final Paint _ammoReload = Paint()..color = const Color(0xFFFFD23F); // (danger yellow: not yet)

/// Task 10.4: the air strike crosshair, on top of everything (Sina's reference): red rings, four short lines crossing
/// them with a gap in the middle, and a dot, the same size on screen at any zoom. While someone aims it pulses gently;
/// once called it locks there, pulses faster, and a ring shrinks round it over the 2.5 s to the first hit.
class _StrikeCrosshairs extends PositionComponent with FightOnly {
  _StrikeCrosshairs(this.game) : super(priority: 60); // over the fighters, the effects and the shots
  @override
  final FighterGame game;
  double _clock = 0;

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    final stations = game.match.stations;
    final z = game.camera.viewfinder.zoom;
    for (final s in stations.all) {
      if (s.user == null || s.station.kind != StationKind.airStrike) continue;
      drawStrikeCrosshair(canvas, Offset(s.targetX, s.targetY), 1 / z, pulse: 1 + FighterGame.crosshairAimPulse * sin(_clock * FighterGame.crosshairAimSpeed));
    }
    for (final a in stations.airStrikes) {
      if (a.landed) continue; // (over: only its band fades out)
      drawStrikeCrosshair(canvas, a.target, 1 / z,
          pulse: 1 + FighterGame.crosshairLockPulse * sin(a.age * FighterGame.crosshairLockSpeed),
          countdown: a.warningLeft / Stations.airStrikeImpact);
    }
  }
}

/// One air strike crosshair at [c], [k] world pixels per screen pixel, [pulse] times its size; [countdown] (1 at the
/// call, 0 at the first hit): the shrinking ring round it. (How to Play draws it too.)
void drawStrikeCrosshair(Canvas canvas, Offset c, double k, {double pulse = 1, double? countdown}) {
  final r = FighterGame.crosshairSize / 2 * k * pulse;
  _crossLine
    ..color = FighterGame.crosshairRed
    ..strokeWidth = 3 * k;
  _crossDot.color = FighterGame.crosshairRed;
  canvas.drawCircle(c, r, _crossLine);
  canvas.drawCircle(c, r * 0.55, _crossLine);
  for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
    canvas.drawLine(c + d * (r * 0.3), c + d * (r * 1.3), _crossLine); // (across both rings, a gap in the middle)
  }
  canvas.drawCircle(c, r * 0.12, _crossDot);
  if (countdown != null && countdown > 0) {
    _crossLine.strokeWidth = 2.5 * k;
    canvas.drawCircle(c, r * (1.45 + FighterGame.crosshairRingGrow * countdown), _crossLine);
  }
}

final Paint _crossLine = Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round;
final Paint _crossDot = Paint();

/// Test Lab "Hazard gallery" (Task 7.3): a still screen with every item, hazard, wall (at every damage stage) and
/// station side by side, in the current art style, for checking.
class HazardGallery extends PositionComponent {
  HazardGallery(this.game) : super(priority: 150); // over the game, under the Test Lab panel
  final FighterGame game;
  double _clock = 0;

  static final _title = UiText.paint(22, FighterGame.white, title: true);
  static final _label = UiText.paint(12, const Color(0xFFB8C4D0));
  static final Paint _back = Paint()..color = const Color(0xFF0E1A2B);
  static final Paint _cell = Paint()..color = const Color(0xFF162840);

  static const double cellW = 124, cellH = 128, left = 20, top = 56;
  static const int columns = 10; // (40-odd cells: 5 rows fit on the 1280 x 720 screen)

  @override
  void update(double dt) => _clock += dt;

  @override
  void render(Canvas canvas) {
    if (!game.lab.showHazardGallery) return;
    paint(canvas, _clock, game.arena.themeId);
  }

  /// Draw the gallery (the tests draw it too, in both art styles).
  static void paint(Canvas canvas, double clock, String themeId) {
    canvas.drawRect(const Rect.fromLTWH(0, 0, FighterGame.arenaWidth, FighterGame.arenaHeight), _back);
    _title.render(canvas, 'HAZARD GALLERY  (art style: ${ArtStyle.folded ? 'folded' : 'classic'})', Vector2(FighterGame.arenaWidth / 2, 30), anchor: Anchor.center);
    final accent = pusherAccent(themeId);
    final cells = <(String, void Function(Canvas))>[
      ('stick', (c) => _item(c, drawPaperStick, 0.75)),
      ('grenade', (c) => _item(c, drawPaperBomb, 1.4)),
      ('darts', (c) => _item(c, drawDartBundle, 1.4)),
      ('dart flying', (c) {
        c.rotate(clock * 8);
        _item(c, (k) => drawPaperDart(k), 2);
      }),
      ('mine pack', (c) => _item(c, drawMinePack, 1.3)),
      ('mine armed', (c) => _item(c, (k) => drawPaperMine(k, armed: true, blink: 1, clock: clock), 1.6)),
      ('gas can', (c) => _item(c, drawGasCan, 1.5)),
      ('jetpack', (c) => _item(c, (k) => drawJetpack(k, fuel: 0.6, flame: 0.6 + 0.4 * sin(clock * 40)), 1.6)),
      ('chainsaw', (c) => _item(c, (k) => drawPaperSaw(k, spin: clock), 0.95)),
      ('stick crumpled', (c) {
        if (ArtStyle.folded) foldedPaperBall(c, Offset.zero, 10);
      }),
      ('item arrow', (c) {
        if (ArtStyle.folded) {
          c.scale(1.6);
          drawFoldedArrow(c, FighterGame.itemArrowLength, FighterGame.itemArrowWidth);
        }
      }),
      for (final (name, m, hits) in [
        ('paper wall', WallMaterial.paper, 0),
        ('paper wall: torn', WallMaterial.paper, 1),
        ('brick wall', WallMaterial.brick, 0),
        ('brick: 1 hit', WallMaterial.brick, 1),
        ('brick: 2 hits', WallMaterial.brick, 2),
        ('cement wall', WallMaterial.cement, 0),
      ])
        (name, (c) => foldedWall(c, const Rect.fromLTWH(-18, -55, 36, 110), m, hits)),
      ('paper torn apart', (c) => foldedCrumble(c, 0, 50, WallMaterial.paper, (clock % 1.2) * 0.4, 0.5)),
      ('brick crumbling', (c) => foldedCrumble(c, 0, 50, WallMaterial.brick, (clock % 1.2) * 0.4, 0.5)),
      ('spike wall', (c) => foldedSpikeWall(c, const Rect.fromLTWH(-12, -55, 24, 110))),
      ('thumbtack pit', (c) => foldedPit(c, const Pit(centreX: 0, width: 110), 30)),
      ('sea', (c) {
        c.clipRect(const Rect.fromLTWH(-60, -40, 120, 90));
        foldedSea(c, const Sea(fromX: -60, toX: 60), 0, 50, clock);
      }),
      ('lava', (c) {
        c.clipRect(const Rect.fromLTWH(-60, -40, 120, 90));
        foldedSea(c, const Sea(fromX: -60, toX: 60, lava: true), 0, 50, clock);
      }),
      ('spring', (c) => foldedSpring(c, const Spring(centreX: 0), 40, 0, accent)),
      ('spring firing', (c) => foldedSpring(c, const Spring(centreX: 0), 40, 0.5 + 0.5 * sin(clock * 6), accent)),
      ('desk fan', (c) {
        c.scale(0.42);
        foldedFan(c, base: const Offset(-60, 150), head: const Offset(0, -20), radius: Fan.headRadius, spin: clock * 18, blowing: true, dir: 1, clock: clock, accent: accent);
      }),
      ('up fan', (c) {
        c.scale(0.7);
        foldedVerticalFan(c, mount: const Offset(0, 70), head: const Offset(0, 25), radius: Fan.verticalRadius, spin: clock * 18, blowing: true, dir: -1, clock: clock, accent: accent);
      }),
      ('tree', (c) {
        c.scale(0.24);
        foldedTree(c, const Tree(x: 0), 260);
      }),
      ('lift', (c) => foldedPlatform(c, const Rect.fromLTWH(-50, -10, 100, 19), lift: true)),
      ('ferry', (c) => foldedPlatform(c, const Rect.fromLTWH(-50, -10, 100, 19), lift: false)),
      ('gasoline', (c) => foldedGasStrip(c, const Rect.fromLTWH(-55, 30, 110, 7), warning: (clock * 4).floor().isEven)),
      ('gasoline burning', (c) {
        beginFlames();
        for (var x = -45.0; x <= 45; x += 18) {
          addFlame(x, 40, 50 * (0.7 + 0.3 * sin(clock * 12 + x * 0.37)));
        }
        flushFlames(c);
      }),
      ('grenade marks', (c) {
        foldedBlastCircle(c, const Offset(0, 10), 45, 0.5 + 0.5 * sin(clock * 4));
        for (var i = 0; i < 5; i++) {
          foldedDot(c, Offset(-50.0 + i * 12, -40.0 + i * i * 2.5), 3);
        }
        foldedLandingCross(c, const Offset(0, 10), FighterGame.aimCrossSize);
      }),
      for (final kind in StationKind.values)
        ('${kind.name} booth', (c) => drawBoothBack(c, const Rect.fromLTWH(-40, -60, 80, 120), kind, boothTrim(const Color(0xFF1F3A5F)), counter: true)),
      ('missile', (c) => drawMissile(c, 0, flame: 0.5 + 0.5 * sin(clock * 40))),
      ('drone', (c) {
        c.translate(0, 40);
        drawDrone(c, facingRight: true, spin: clock * FighterGame.droneRotorSpin);
      }),
    ];
    for (var i = 0; i < cells.length; i++) {
      final x = left + (i % columns) * cellW, y = top + (i ~/ columns) * cellH;
      final box = Rect.fromLTWH(x + 3, y + 3, cellW - 6, cellH - 6);
      canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), _cell);
      canvas.save();
      canvas.clipRect(box);
      canvas.translate(box.center.dx, box.center.dy - 8);
      canvas.scale(0.85);
      cells[i].$2(canvas);
      canvas.restore();
      _label.render(canvas, cells[i].$1, Vector2(box.center.dx, box.bottom - 12), anchor: Anchor.center);
    }
  }

  static void _item(Canvas canvas, void Function(Canvas) draw, double k) {
    canvas.scale(fighterScale * k);
    draw(canvas);
  }
}

/// The game seconds the country skies' live effects are at (Task 11.0; the tests: it stands still while paused).
extension BackdropClock on FighterGame {
  double get backdropClock => _backdrop._clock;

  /// The title demo's backdrop crossfade: the backdrop fading out ('' for none) and how far it has gone (0 to 1).
  (String, double) get backdropFade => (_backdrop._fadingFrom?.backdropId ?? '', _backdrop._fade);
}

/// The folded sky (Task 7.4), behind the world in screen space: the arena's darkest colour and its huge folded
/// shapes, from a cached picture, sliding at [parallax] x the camera. The menus and title show their own look.
class _FoldedBackdrop extends Component {
  _FoldedBackdrop(this.game);
  final FighterGame game;

  /// Game seconds for the country skies' live effects (Task 11.0): they stand still while the game is paused.
  double _clock = 0;

  /// The title demo's crossfade: the arena whose backdrop is fading out (null: none, or the menus' look), the shift it
  /// was last drawn at, and how far the fade has gone (0 to 1; 1 when none).
  Arena? _fadingFrom;
  Offset _fadingShift = Offset.zero;
  double _fade = 1;
  bool _fadingFromMenu = false;

  /// What the last frame showed: null for the menus' look, else the arena (and the shift it was drawn at).
  Arena? _shown;
  bool _shownMenu = true;
  Offset _shownShift = Offset.zero;

  static const _screenRect = Rect.fromLTWH(0, 0, FighterGame.arenaWidth, FighterGame.arenaHeight);
  static final Paint _veil = Paint()..color = const Color.fromRGBO(0, 0, 0, FighterGame.demoVeil);
  static final Paint _fadeLayer = Paint();

  @override
  void update(double dt) {
    if (!game.flow.frozen) _clock += dt;
    final menu = game.showsMenuLook, a = game.arena;
    if (menu != _shownMenu || (!menu && a != _shown)) {
      // The demo moved to another arena (or started, from the menus' look): the old backdrop fades out over the new.
      if (game.flow.demoRunning && !menu) {
        _fadingFrom = _shownMenu ? null : _shown;
        _fadingFromMenu = _shownMenu;
        _fadingShift = _shownShift;
        _fade = 0;
      } else {
        _fadingFrom = null;
        _fadingFromMenu = false;
        _fade = 1;
      }
      _shownMenu = menu;
      _shown = menu ? null : a;
    } else if (_fade < 1) {
      _fade = min(1, _fade + dt / FighterGame.demoBackdropFade);
      if (_fade >= 1) {
        _fadingFrom = null;
        _fadingFromMenu = false;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    if (!ArtStyle.folded) return;
    const screen = Size(FighterGame.arenaWidth, FighterGame.arenaHeight);
    if (game.showsMenuLook) return FoldedSky.draw(canvas, menuLook, 'desk', screen, Offset.zero);
    final a = game.arena, cam = game.camera.viewfinder.position, zoom = game.camera.viewfinder.zoom;
    final shift = Offset(-(cam.x - a.width / 2) * parallax * zoom, -(cam.y - a.height / 2) * parallax * zoom);
    _shownShift = shift;
    FoldedSky.draw(canvas, game.arenaLook, a.backdropId, screen, shift); // (Task 12.0: the arena's own landmark)
    FoldedSky.drawLife(canvas, game.arenaLook, a.backdropId, screen, shift, _clock); // (behind the play layer: the backdrop)
    if (game.weatherShown) {
      // Task 11.7: the weather, between the backdrop and the play layer (its own parallax, halfway between theirs).
      final drift = Offset(-(cam.x - a.width / 2) * weatherParallax * zoom, -(cam.y - a.height / 2) * weatherParallax * zoom);
      Weather.draw(canvas, game.arenaLook, a.themeId, screen, drift, _clock, backdropId: a.backdropId);
    }
    if (_fade < 1 && (_fadingFrom != null || _fadingFromMenu)) {
      // The title demo's old backdrop, fading out over the new one.
      canvas.saveLayer(_screenRect, _fadeLayer..color = Color.fromRGBO(0, 0, 0, 1 - _fade));
      final old = _fadingFrom;
      if (old == null) {
        FoldedSky.draw(canvas, menuLook, 'desk', screen, Offset.zero);
      } else {
        final look = lookForArena(old.themeId, arenaId: old.id);
        FoldedSky.draw(canvas, look, old.backdropId, screen, _fadingShift);
        FoldedSky.drawLife(canvas, look, old.backdropId, screen, _fadingShift, _clock);
      }
      canvas.restore();
    }
    // The title demo: a soft dark veil over the backdrop only (the fighters and the ledges are drawn after it).
    if (game.flow.demoRunning) canvas.drawRect(_screenRect, _veil);
  }
}

/// The folded floor (Task 7.4): a light top strip, a mid front and a dark underside, from the arena's cached
/// picture, behind everything else in the world. Not while the fighters are hidden (the menus show only their sky).
class _FoldedFloor extends PositionComponent {
  _FoldedFloor(this.game) : super(priority: -3);
  final FighterGame game;

  @override
  void render(Canvas canvas) {
    if (!ArtStyle.folded || (!game.fightersShown && !game.builderOpen)) return; // (no fighters on screen: the menus' own look only)
    final a = game.arena;
    FoldedPlay.drawFloor(canvas, a.layout, game.arenaLook, a.width, a.floorY, a.height);
  }
}


/// Task 9.1: the white flash and the dark screen edge (a big blast near a fighter, a round's deciding knockout; a faint
/// edge through a round's final seconds). One Paint each, the edge's gradient made once: nothing new each frame.
class _CameraFxOverlay extends PositionComponent {
  _CameraFxOverlay(this.game) : super(priority: -1); // (over the world, under the on-screen text)
  final FighterGame game;

  static const _screen = Rect.fromLTWH(0, 0, FighterGame.arenaWidth, FighterGame.arenaHeight);
  static final Paint _flash = Paint();
  static final Paint _edge = Paint()
    ..shader = ui.Gradient.radial(_screen.center, _screen.longestSide * 0.6, const [Color(0x00000000), Color(0x00000000), Color(0xFF000000)], const [0, 0.55, 1]);

  @override
  void render(Canvas canvas) {
    if (!game.fightOnScreen) return;
    final edge = max(game.fx.vignetteNow, game._finalSeconds ? CameraFx.finalVignette : 0.0);
    if (edge > 0) canvas.drawRect(_screen, _edge..color = Color.fromRGBO(0, 0, 0, edge.clamp(0.0, 1.0)));
    final white = game.fx.flashAlpha;
    if (white > 0) canvas.drawRect(_screen, _flash..color = Color.fromRGBO(255, 255, 255, white));
  }
}

/// The winner spotlight's confetti: [count] paper bits in the winner's colours falling over the whole screen, swaying
/// and spinning, each starting again at the top when it falls off the bottom. One Paint for all of them.
class WinnerConfetti {
  static const int count = 70;
  static final Paint _paint = Paint();
  final _rng = Random();
  final List<ConfettiBit> bits = [];
  List<Color> colours = const [];
  double _t = 0;

  /// Start over (the spotlight just appeared) in [colour]'s shades and white.
  void start(Color colour) {
    colours = [colour, Color.lerp(colour, const Color(0xFFFFFFFF), 0.45)!, Color.lerp(colour, const Color(0xFF000000), 0.3)!, const Color(0xFFFFFFFF)];
    bits.clear();
    for (var i = 0; i < count; i++) {
      bits.add(ConfettiBit()..colour = colours[i % colours.length]);
      _drop(bits.last, y: -_rng.nextDouble() * FighterGame.arenaHeight);
    }
  }

  void _drop(ConfettiBit b, {required double y}) {
    b
      ..x = _rng.nextDouble() * FighterGame.arenaWidth
      ..y = y
      ..fall = 90 + _rng.nextDouble() * 130
      ..phase = _rng.nextDouble() * 2 * pi
      ..turn = _rng.nextDouble() * 2 * pi
      ..spin = (_rng.nextDouble() - 0.5) * 8
      ..w = 8 + _rng.nextDouble() * 7
      ..h = 4 + _rng.nextDouble() * 4;
  }

  void update(double dt) {
    _t += dt;
    for (final b in bits) {
      b
        ..y += b.fall * dt
        ..x += sin(_t * 2 + b.phase) * 40 * dt
        ..turn += b.spin * dt;
      if (b.y > FighterGame.arenaHeight + 20) _drop(b, y: -20);
    }
  }

  void render(Canvas canvas) {
    for (final b in bits) {
      canvas.save();
      canvas.translate(b.x, b.y);
      canvas.rotate(b.turn);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: b.w, height: b.h * (0.35 + 0.65 * cos(b.turn * 1.7).abs())), _paint..color = b.colour);
      canvas.restore();
    }
  }
}

/// One bit of [WinnerConfetti].
class ConfettiBit {
  double x = 0, y = 0, fall = 0, phase = 0, turn = 0, spin = 0, w = 0, h = 0;
  Color colour = const Color(0xFFFFFFFF);
}


/// The arena's name with its country's flag (if it has one) in front of it, placed on [at] by [align]: [size] times
/// its normal size, [opacity] 0 to 1. Used at the start of a round (centred) and on the title under DEMO (in the
/// fight's small look), so the two look the same. (Its text is laid out only when it changes; one fade Paint.)
class _ArenaName extends Component {
  _ArenaName({this.align = 0.5}) : super(priority: 5);

  static const double fontSize = 30, flagHeight = 24, flagGap = 10;
  static final TextPaint _style = UiText.paint(fontSize, FighterGame.grey);

  /// Where [at] is along the line: 0.5 its middle (the fight's name), 1 its right end (the title's, under DEMO).
  final double align;
  String text = '';
  String? flag;
  Offset at = Offset.zero;
  double size = 1, opacity = 1;
  final Paint _fade = Paint();
  String _laidOut = '';
  double _width = 0, _height = 0;

  /// A flag is drawn with the name now.
  bool get showsFlag => text.isNotEmpty && opacity > 0 && flag != null;

  void _layOut() {
    if (_laidOut == text) return;
    _laidOut = text;
    final m = _style.getLineMetrics(text);
    _width = m.width;
    _height = m.height;
  }

  double get _flagW => flag == null ? 0.0 : Flags.widthFor(flagHeight) + flagGap;

  /// Where the flag and the name are drawn, on screen (empty when nothing is).
  Rect get rect {
    if (text.isEmpty) return Rect.zero;
    _layOut();
    final w = _flagW + _width, h = max(_height, flag == null ? 0.0 : flagHeight);
    return Rect.fromLTWH(at.dx - w * align * size, at.dy - h / 2 * size, w * size, h * size);
  }

  @override
  void render(Canvas canvas) {
    if (text.isEmpty || opacity <= 0) return;
    _layOut();
    final f = flag, flagW = _flagW, left = -(flagW + _width) * align;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(size);
    if (opacity < 1) canvas.saveLayer(null, _fade..color = Color.fromRGBO(0, 0, 0, opacity));
    if (f != null) Flags.draw(canvas, f, Offset(left, -flagHeight / 2), flagHeight);
    _style.render(canvas, text, Vector2(left + flagW, 0), anchor: Anchor.centerLeft);
    if (opacity < 1) canvas.restore();
    canvas.restore();
  }
}
