import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import 'arena.dart';
import 'bomb.dart';
import 'controls.dart';
import 'dart.dart';
import 'fighter.dart';
import 'fighter_art.dart';
import 'fighter_game.dart' show FighterGame, drawDroneAmmo, drawMissileAim, drawStrikeBand, drawStrikeCrosshair, drawStrikeMissile;
import 'folded/folded_arena_art.dart' show block, menuLook;
import 'folded/folded_hazards_art.dart';
import 'folded/folded_prism_art.dart' show FoldedSwitchArt, ParticleBudget, useParticleBudget;
import 'gas.dart';
import 'hazards.dart';
import 'key_chips.dart';
import 'items.dart';
import 'pickup.dart' show StickPickup;
import 'scale.dart';
import 'stations.dart' show Drone, Missile, Stations, StrikeMissile;
import 'station_art.dart';
import 'ui_text.dart';

// Task 8.1: How to Play as pages of cards (Task 8.9: pages of at most 4, two each of MOVES, ITEMS, ARENA and STATIONS,
// in a 2 x 2 grid: 6-7 demos running at once stuttered in the browser). Each card has a small looping
// demo at the top, drawn with the real game drawings: real Fighter objects (in the current art style) pressing
// scripted buttons, with the real items and hazards (grenades, darts, mines, gasoline, springs, fans, walls...).
// The demos are cosmetic only: they live here, outside the match and the world, play no sounds and touch
// nothing else; flipping the page or leaving the screen throws them away.

/// The sizes of a card's text (see HowToPlay.cardText and HowToPlay.phoneText).
typedef CardText = ({double name, double button, double line, double lineGap, double buttonRow, double nameY, double nameStep, double besideGap});

/// What one card shows: its demo, its name, its short line(s) and, on the moves page, its buttons.
class HowToCard {
  const HowToCard(this.name, this.lines, this.demo, {this.buttons = const [], this.buttonsBeside = false});
  final String name;
  final List<String> lines;
  final CardDemo Function() demo;

  /// The moves whose keys (or controller buttons) show under the name...
  final List<Move> buttons;

  /// ...or beside it, on the name's row (page 8: its demos are drawn closer and need the height).
  final bool buttonsBeside;
}

/// The eight pages and everything on them.
class HowToPlay {
  static const pageNames = ['MOVES', 'MOVES', 'ITEMS', 'ITEMS', 'ARENA', 'ARENA', 'STATIONS', 'STATIONS'];
  static const int maxCards = 4; // never more cards on a page (Task 8.9: more demos at once stuttered in the browser)
  static const int movesHintPage = 1, hintLinePage = 5, partyLinePage = 4; // the pages with the pause / controls line, the rules line, and 4 PLAYERS' line

  // --- Layout (the 1280 x 720 screen) ---
  static const double titleY = 44; // "HOW TO PLAY"...
  static const double titleSize = 46;
  static const double pageTitleY = 88; // ..."MOVES  1/8" under it
  static const double gridTop = 112, gridBottom = 614; // the cards fill this band (2 x 2)...
  static const double gridLeft = 84, gridRight = FighterGame.arenaWidth - 84; // ...between the page arrows
  static const double gap = 18; // between cards
  static const double bottomLineY = 638; // the page's own line under the grid
  static const double dotsY = 672; // the page dots
  static const double demoStep = 1 / 120; // the demos move in steps this long (a slow frame never makes a fighter skip a move)...
  static const double demoCatchUp = 0.25; // ...catching up at most this much in one frame (a longer stall: they just play on later)
  static const double arrowInset = 34; // the "<" ">" this far in from the screen's edges
  static const double startStagger = 0.27; // each card's demo starts this much later than the one before

  static const String hintLine = 'One clean hit wins the round.   2 Players: best of 3.   1 Player (Survival): beat as many as you can.';
  static const String partyLine = 'Party: everyone vs everyone, last one standing wins.'; // (Task 10.1)

  /// Every card, page by page (the same cards and order as before, at most [maxCards] a page).
  static final List<List<HowToCard>> pages = [
    [
      HowToCard('Punch', ['One clean hit wins.'], PunchDemo.new, buttons: [Move.attack]),
      HowToCard('Block', ['Stops punches and darts.'], BlockDemo.new, buttons: [Move.block]),
      HowToCard('Jump', ['Jump up through ledges.'], JumpDemo.new, buttons: [Move.jump]),
      HowToCard('Dash: shove!', ['Works through a shield.'], DashDemo.new, buttons: [Move.dash]),
    ],
    [
      HowToCard('Grab / throw away', ['Walk over items to grab.'], GrabDemo.new, buttons: [Move.throwAway]),
      HowToCard('In the air too', ['Attack, block, grab in the air.'], AirDemo.new, buttons: [Move.jump, Move.attack]),
    ],
    [
      HowToCard('Stick', ['Longer reach, ${Fighter.stickUsesPerPickup} swings.'], StickDemo.new),
      HowToCard('Grenade', ["${Fighter.grenadesPerPickup} throws. Hold to aim. Can't be blocked."], GrenadeDemo.new),
      HowToCard('Darts', ['${Fighter.dartsPerBundle} throws, blockable.'], DartsDemo.new),
      HowToCard('Jetpack', ['Hold attack to fly.'], JetpackDemo.new),
    ],
    [
      HowToCard('Mines', ['Drop them. They walk in: boom.'], MinesDemo.new),
      HowToCard('Gas can', ['Pour a trail. It catches fire.'], GasDemo.new),
      HowToCard('Chainsaw', ["Can't be blocked: run!"], SawDemo.new),
    ],
    [
      HowToCard('Spring', ['Bounce up high.'], SpringDemo.new),
      HowToCard('Fan', ['Wind pushes you.'], FanDemo.new),
      HowToCard('Spikes', ['Touch = KO.'], SpikesDemo.new),
      HowToCard('Sea / lava', ['Fall in = KO.'], SeaDemo.new),
    ],
    [
      HowToCard('Walls', ['Paper 1 hit, brick 3, cement never.'], WallsDemo.new),
      HowToCard('Lifts and ferries', ['Ride them across.'], LiftsDemo.new),
    ],
    // How every station works (each number from Stations)...
    [
      HowToCard('Get in', ['Hold it in front of the booth.'], GetInDemo.new, buttons: [Move.getIn]),
      HowToCard('Pushed out', ['After ${Stations.useTime.round()} s, or when your missile or drone blows up.', 'To leave early, hold the same button again.'], PushedOutDemo.new),
      HowToCard('Recharging', ['Then nobody can get in for ${Stations.rechargeTime.round()} s.'], RechargeDemo.new),
      HowToCard('Break it!', ['${Stations.strikesToBreak} hits break a booth. A blast counts as ${Stations.blastStrikes}.', 'Whoever is inside is knocked out.'], BreakBoothDemo.new),
    ],
    // ...and the three kinds (drawn closer: the missile and the drone are small).
    [
      HowToCard('Missile', ['Launch one, then steer it. It never stops.', 'When it blows up, you are pushed out.'], MissileDemo.new, buttons: [Move.attack], buttonsBeside: true),
      HowToCard('Quadcopter', ['Fly it. ${Stations.quadDarts} darts, ${Stations.quadBurst} at a time.', 'Touch anything and it explodes: you are pushed out.'], QuadcopterDemo.new, buttons: [Move.attack], buttonsBeside: true),
      HowToCard('Air strike', ['Aim the crosshair, then call ${Stations.airStrikeMissiles} missiles.', 'You are pushed out at once. Hide under a ledge!'], AirStrikeDemo.new, buttons: [Move.attack], buttonsBeside: true),
    ],
  ];

  /// With touch only (a phone, where the small text is too small to read): two bigger cards a page, side by side,
  /// their text about twice as big. The same cards in the same order: each page above split in twos ([page]: the page
  /// it comes from, for its name; [last]: its last part, which shows that page's own line).
  static final List<({int page, List<HowToCard> cards, bool last})> phonePages = [
    for (var p = 0; p < pages.length; p++)
      for (var i = 0; i < pages[p].length; i += phoneCards)
        (page: p, cards: pages[p].sublist(i, min(i + phoneCards, pages[p].length)), last: i + phoneCards >= pages[p].length),
  ];
  static const int phoneCards = 2;

  /// How many pages there are, with touch ([phonePages]) or keys and controllers ([pages]).
  static int pageCount({required bool touch}) => touch ? phonePages.length : pages.length;

  /// The cards on [page].
  static List<HowToCard> cardsOn(int page, {required bool touch}) => touch ? phonePages[page].cards : pages[page];

  (int, bool)? _page; // the page whose demos are running, and whether it is a phone page (null: none)
  List<CardDemo> demos = const [];

  /// The demos running now (tests).
  bool get running => demos.isNotEmpty;

  double _owed = 0; // frame time not yet stepped through (less than one [demoStep])

  /// Every frame while How to Play shows [page]: a new page starts its demos afresh (staggered; the old page's are
  /// thrown away). The demos then move on in fixed [demoStep] steps (Task 8.9): a slow frame is several small
  /// steps, never one big one that would carry a fighter through a move.
  void update(double dt, int page, {bool touch = false}) {
    if ((page, touch) != _page) {
      _page = (page, touch);
      _owed = 0;
      particles.clear(); // (the old page's demos are thrown away: so are their particles)
      final cards = cardsOn(page, touch: touch);
      demos = [
        for (var i = 0; i < cards.length; i++) cards[i].demo()..start(delay: i * startStagger),
      ];
    }
    _owed += min(dt, demoCatchUp);
    while (_owed >= demoStep - 1e-9) {
      _owed -= demoStep;
      for (final d in demos) {
        d.update(demoStep);
      }
    }
  }

  /// The screen is gone: drop the demos (nothing of them is left anywhere).
  void close() {
    _page = null;
    _owed = 0;
    demos = const [];
    particles.clear();
  }

  /// The demos' own particle budget: never the match's (a card's knockout or blast mustn't leave the match's
  /// fighters short of pieces), emptied when a page's demos are thrown away and when the screen closes.
  static final ParticleBudget particles = ParticleBudget();

  /// Where each of [count] cards (at most [maxCards]) goes: a 2 x 2 grid, always the same card size; 3 as 2 over 1
  /// (centred), 2 side by side in the middle of the band.
  static List<Rect> cardRects(int count) {
    const perRow = 2;
    final rows = (count / perRow).ceil();
    const w = (gridRight - gridLeft - gap) / perRow;
    const h = (gridBottom - gridTop - gap) / 2;
    final top = (gridTop + gridBottom) / 2 - (rows * h + (rows - 1) * gap) / 2; // (one row: in the middle)
    return [
      for (var i = 0; i < count; i++)
        () {
          final row = i ~/ perRow, inRow = min(perRow, count - row * perRow), col = i % perRow;
          final left = (gridLeft + gridRight) / 2 - (inRow * w + (inRow - 1) * gap) / 2 + col * (w + gap);
          return Rect.fromLTWH(left, top + row * (h + gap), w, h);
        }(),
    ];
  }

  /// The phone's cards ([phonePages]): [count] (1 or 2) side by side, as tall as the whole band.
  static List<Rect> phoneCardRects(int count) {
    const w = (gridRight - gridLeft - gap) / 2;
    final left = (gridLeft + gridRight) / 2 - (count * w + (count - 1) * gap) / 2;
    return [for (var i = 0; i < count; i++) Rect.fromLTWH(left + i * (w + gap), gridTop, w, gridBottom - gridTop)];
  }

  // --- Drawing ---
  static final Paint _panel = Paint()..color = const Color(0xF50A1422); // (almost solid: the menus' scene barely shows through)
  static final Paint _panelEdge = Paint()
    ..color = const Color(0x55B0BEC5)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  static final Paint _demoBack = Paint()..color = const Color(0x66050B14);

  /// The text under each card's demo: name, buttons (moves page), line(s).
  static const double nameSize = 22, buttonSize = 16, lineSize = 16, lineGap = 20, buttonRow = 30;
  static const double besideGap = 14; // buttons beside the name: this far after it

  /// The sizes of a card's text: [nameY] the name's middle under the demo, [nameStep] from it to the next row.
  static const CardText cardText = (name: nameSize, button: buttonSize, line: lineSize, lineGap: lineGap, buttonRow: buttonRow, nameY: 18, nameStep: 24, besideGap: besideGap);

  /// ...and on a phone ([phonePages]): about twice as big.
  static const CardText phoneText = (name: 40, button: 28, line: 30, lineGap: 37, buttonRow: 52, nameY: 32, nameStep: 44, besideGap: 22);

  /// A phone card's lines are wrapped to its width less this much each side.
  static const double phoneTextInset = 18;

  /// A card's name and, beside it, its buttons: how wide the two are together (the tests: it must fit).
  static double nameRowWidth(HowToCard card, {required bool pad, bool touch = false, CardText text = cardText}) =>
      UiText.paint(text.name, FighterGame.white, title: true).getLineMetrics(card.name).width +
      text.besideGap +
      KeyChips.width(buttonLabels(card.buttons, pad: pad, touch: touch), text.button);

  /// The demo's part of a card (the rest is its text; [buttonsBeside]: its buttons share the name's row).
  static Rect demoRect(Rect card, {required bool withButtons, int lines = 1, bool buttonsBeside = false, CardText text = cardText}) {
    final under = text.nameY + text.nameStep - 8 + (withButtons && !buttonsBeside ? text.buttonRow : 0) + lines * text.lineGap;
    return Rect.fromLTRB(card.left + 8, card.top + 8, card.right - 8, card.bottom - under);
  }

  /// A card's lines as drawn: as they are, or on a phone ([text] is [phoneText]) wrapped to fit [card]'s width.
  static List<String> linesOf(HowToCard card, Rect r, {CardText text = cardText}) {
    if (text == cardText) return card.lines;
    final width = r.width - 2 * phoneTextInset;
    return [for (final line in card.lines) ...wrap(line, text.line, width)];
  }

  static final Map<(String, double, double), List<String>> _wrapped = {};

  /// [line] at text [size] broken between words into lines no wider than [width] (worked out once, then kept).
  static List<String> wrap(String line, double size, double width) => _wrapped.putIfAbsent((line, size, width), () {
        final paint = UiText.paint(size, FighterGame.grey);
        final out = <String>[];
        var now = '';
        for (final word in line.split(' ')) {
          final next = now.isEmpty ? word : '$now $word';
          if (now.isNotEmpty && paint.getLineMetrics(next).width > width) {
            out.add(now);
            now = word;
          } else {
            now = next;
          }
        }
        return [...out, if (now.isNotEmpty) now];
      });

  /// The chips for [moves]: each player's keys, or the controller's buttons when [pad] (one is connected).
  /// Two moves together ("In the air too": jump + attack) show just the first key of each: W + F, Up + ,.
  /// [touch] (the last input was a finger): the phone's touch controls instead ("Stick", "Attack"...).
  static List<KeyGroup> buttonLabels(List<Move> moves, {required bool pad, bool touch = false}) {
    List<KeyPart> parts(List<String> Function(Move) keys) => [
          for (var i = 0; i < moves.length; i++) ...[
            if (i > 0) const KeyPart.text('+'),
            ...KeyChips.chips(moves.length > 1 ? [keys(moves[i]).first] : keys(moves[i])),
          ],
        ];
    if (touch) return [(parts((m) => [if (m.touch.isNotEmpty) m.touch else m.label]), FighterGame.white)];
    return pad
        ? [(parts((m) => [m.pad]), FighterGame.white)]
        : [(parts((m) => m.p1), FighterGame.blue), (parts((m) => m.p2), FighterGame.orange)];
  }

  /// The line under the moves grid: pause and controls, with their key or button chips.
  static List<KeyGroup> movesHint({required bool pad, bool touch = false}) => [
        for (final m in [Move.pause, if (!touch) Move.controls])
          ([KeyPart.text(m.label), KeyPart(touch ? m.touch : (pad ? m.pad : m.p1.first))], FighterGame.grey),
      ];

  /// [page]'s name and number at the top ("MOVES  1/8"; on a phone, "MOVES  1/14").
  static String pageTitle(int page, {required bool touch}) =>
      '${pageNames[touch ? phonePages[page].page : page]}  ${page + 1}/${pageCount(touch: touch)}';

  /// [touch]: with touch only, the phone's pages ([phonePages]: two bigger cards each).
  void render(Canvas canvas, int page, {required bool pad, bool touch = false}) {
    const cx = FighterGame.arenaWidth / 2;
    _text(canvas, 'HOW TO PLAY', cx, titleY, titleSize, FighterGame.white);
    _text(canvas, pageTitle(page, touch: touch), cx, pageTitleY, 26, FighterGame.grey);
    final cards = cardsOn(page, touch: touch);
    final rects = touch ? phoneCardRects(cards.length) : cardRects(cards.length);
    final st = touch ? phoneText : cardText;
    for (var i = 0; i < cards.length; i++) {
      final card = cards[i], r = rects[i];
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(14));
      canvas.drawRRect(rr, _panel);
      canvas.drawRRect(rr, _panelEdge);
      final withButtons = card.buttons.isNotEmpty, beside = withButtons && card.buttonsBeside;
      final lines = linesOf(card, r, text: st);
      final demo = demoRect(r, withButtons: withButtons, lines: lines.length, buttonsBeside: card.buttonsBeside, text: st);
      canvas.drawRRect(RRect.fromRectAndRadius(demo, const Radius.circular(9)), _demoBack);
      if (i < demos.length) demos[i].render(canvas, demo);
      var y = demo.bottom + st.nameY;
      if (beside) {
        // The name and its buttons on one row, centred together.
        final labels = buttonLabels(card.buttons, pad: pad, touch: touch);
        final nameW = UiText.paint(st.name, FighterGame.white, title: true).getLineMetrics(card.name).width;
        final left = r.center.dx - nameRowWidth(card, pad: pad, touch: touch, text: st) / 2;
        _text(canvas, card.name, left + nameW / 2, y, st.name, FighterGame.white, bold: true);
        KeyChips.draw(canvas, labels, left + nameW + st.besideGap, y + 1, st.button, centred: false);
      } else {
        _text(canvas, card.name, r.center.dx, y, st.name, FighterGame.white, bold: true);
      }
      y += st.nameStep;
      if (withButtons && !beside) {
        y += 3;
        KeyChips.draw(canvas, buttonLabels(card.buttons, pad: pad, touch: touch), r.center.dx, y, st.button);
        y += st.buttonRow - 3;
      }
      for (final line in lines) {
        _text(canvas, line, r.center.dx, y, st.line, FighterGame.grey);
        y += st.lineGap;
      }
    }
    // The page's own line (on a phone, under the last of its parts).
    final from = touch ? phonePages[page].page : page, lineHere = !touch || phonePages[page].last;
    if (lineHere && from == movesHintPage) KeyChips.draw(canvas, movesHint(pad: pad, touch: touch), cx, bottomLineY, 17);
    if (lineHere && from == hintLinePage) _text(canvas, hintLine, cx, bottomLineY, 18, FighterGame.grey);
    if (lineHere && from == partyLinePage) _text(canvas, partyLine, cx, bottomLineY, 18, FighterGame.grey);
    // The page dots.
    final count = pageCount(touch: touch);
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(dotAt(i, count), 6, i == page ? (Paint()..color = FighterGame.white) : _dotOff);
    }
    // (The page arrows are the menus' paper ones, which can be clicked: see MenuScreens.)
  }

  /// Where page dot [i] of [count] sits.
  static Offset dotAt(int i, int count) => Offset(FighterGame.arenaWidth / 2 + (i - (count - 1) / 2) * 26, dotsY);

  static final Paint _dotOff = Paint()
    ..color = FighterGame.grey
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  static void _text(Canvas canvas, String text, double x, double y, double size, Color colour, {bool bold = false}) =>
      textPaint(size, colour, bold: bold).render(canvas, text, Vector2(x, y), anchor: Anchor.center);

  /// How its text at [size] is drawn: "HOW TO PLAY" ([titleSize]) in the graffiti font, the rest in Fredoka.
  static TextPaint textPaint(double size, Color colour, {bool bold = false}) =>
      UiText.paint(size, colour, title: bold || size >= titleSize, display: size >= titleSize);
}

// =====================================================================================================
// The demos
// =====================================================================================================

/// One card's looping demo: a little scene with real fighters pressing scripted buttons for [length]
/// seconds, then a short [pause], then everything starts again exactly as it was.
abstract class CardDemo {
  CardDemo() {
    setUp();
  }

  static const double floor = 600; // the floor line in every demo's world
  static const double pause = 0.7; // still, between two loops
  static const double fadeTime = 0.18; // the scene fades out at the end of the pause and back in

  /// The part of the demo's world that must show (widened, or made taller upwards, to the card's shape).
  Rect get view => const Rect.fromLTRB(420, 390, 860, 640);

  /// What is actually shown in the card (see [view]), as last drawn.
  Rect shown = Rect.zero;

  /// [view] stretched to [area]'s shape: wider about its middle, or taller upwards (the floor stays put).
  Rect fitted(Rect area) {
    final v = view, aspect = area.width / area.height;
    if (v.width / v.height < aspect) return Rect.fromCenter(center: v.center, width: v.height * aspect, height: v.height);
    return Rect.fromLTRB(v.left, v.bottom - v.width / aspect, v.right, v.bottom);
  }

  /// Seconds of action in one loop (the [pause] comes after).
  double get length;

  double get loop => length + pause;

  /// Seconds into the loop now.
  double t = 0;
  double _before = 0; // [t] last frame (for [at])
  double _wait = 0; // the stagger before the first loop

  /// Loops finished (tests).
  int loops = 0;

  /// The fighters, and the arena pieces they feel (if any).
  final List<Fighter> fighters = [];
  Hazards? hazards;
  double clock = 0;

  /// Far away, never drawn: the one a lone fighter faces.
  late final Fighter _nobody = Fighter(color: FighterGame.grey, input: PlayerInput(), facingRight: false, startPosition: Vector2(100000, floor));

  /// Make the fighters and pieces (once).
  void setUp();

  /// The start of every loop: whatever each fighter holds at the start, and the props back as they were.
  void begin() {}

  /// Every frame of the action: press buttons (see [at]) and run the props.
  void script(double dt);

  /// The script runs in the [pause] too (to hold a fighter against the wind).
  bool get scriptsInPause => false;

  /// Draw what is behind the fighters (the floor first) and in front of them.
  void drawBehind(Canvas canvas) => drawFloor(canvas);
  void drawInFront(Canvas canvas) {}

  Fighter prism(double x, {bool facingRight = true, ArenaLayout arena = ArenaLayout.empty, double startHeight = 0}) =>
      _fighter(FighterGame.blue, FoldedSwitchArt(), x, facingRight, arena, startHeight);

  Fighter ember(double x, {bool facingRight = false, ArenaLayout arena = ArenaLayout.empty, double startHeight = 0}) =>
      _fighter(FighterGame.orange, FoldedSwitchArt.ember(), x, facingRight, arena, startHeight);

  Fighter _fighter(Color colour, FighterArt art, double x, bool right, ArenaLayout arena, double startHeight) {
    final f = Fighter(color: colour, art: art, input: PlayerInput(), facingRight: right, startPosition: Vector2(x, floor), arena: arena);
    useParticleBudget(art, HowToPlay.particles);
    if (startHeight > 0) f.moveToArena(arena, Vector2(x, floor), startHeight: startHeight);
    fighters.add(f);
    return f;
  }

  /// Give the fighters these arena pieces (springs, walls...).
  Hazards useHazards(ArenaLayout layout) {
    final h = Hazards(layout);
    for (final f in fighters) {
      f.hazards = h;
    }
    return hazards = h;
  }

  /// Start, [delay] seconds from now (the cards start one after another).
  void start({double delay = 0}) {
    _wait = delay;
    _restart();
  }

  void _restart() {
    t = _before = 0;
    hazards?.startRound();
    for (final f in fighters) {
      f.reset();
    }
    begin();
  }

  /// True on the frame the loop passes [time] (to press a button once).
  bool at(double time) => _before < time && t >= time;

  /// True while the loop is between [from] and [to] (to hold a button).
  bool during(double from, double to) => t >= from && t < to;

  void update(double dt) {
    clock += dt;
    if (_wait > 0) {
      _wait -= dt;
      return;
    }
    _before = t;
    t += dt;
    if (t >= loop) {
      loops++;
      _restart();
      return;
    }
    for (final f in fighters) {
      final input = f.input;
      input.left = input.right = input.block = input.attack = input.down = input.up = false; // (held only while the script holds them)
    }
    if (t < length || scriptsInPause) script(dt);
    hazards?.update(dt);
    for (final f in fighters) {
      f.step(dt, _opponent(f));
      f.update(dt); // (the hit flash and the art's own timers)
      if (f.floats) {
        f.floatT += dt; // (in the sea: it floats, see SeaDemo)
      } else if (f.fellInSea) {
        f.sunk = min(f.sunk + FighterGame.sinkSpeed * dt, f.size.y + 40);
      }
    }
  }

  Fighter _opponent(Fighter f) => fighters.length > 1 ? fighters.firstWhere((o) => o != f) : _nobody;

  /// Draw the scene fitted into [area] (clipped to it).
  void render(Canvas canvas, Rect area) {
    final v = shown = fitted(area);
    final k = area.width / v.width;
    final fade = _wait > 0
        ? 1.0
        : min(1.0, min(t / fadeTime, (loop - t) / fadeTime)).clamp(0.0, 1.0);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(area, const Radius.circular(9)));
    if (fade < 1) canvas.saveLayer(area, Paint()..color = Color.fromRGBO(255, 255, 255, fade));
    canvas.translate(area.center.dx, area.center.dy);
    canvas.scale(k);
    canvas.translate(-v.center.dx, -v.center.dy);
    drawBehind(canvas);
    for (final f in fighters) {
      if (f.isVisible) drawFighter(canvas, f);
    }
    drawInFront(canvas);
    if (fade < 1) canvas.restore();
    canvas.restore();
  }

  /// [f] where it stands, as the game draws it.
  static void drawFighter(Canvas canvas, Fighter f) {
    canvas.save();
    canvas.translate(f.position.x - f.size.x / 2, f.position.y - f.size.y);
    f.render(canvas);
    canvas.restore();
  }

  /// The floor across the view (the menus' paper look), leaving out [gaps] (the sea).
  void drawFloor(Canvas canvas, {List<(double, double)> gaps = const []}) {
    final v = shown;
    var x = v.left - 20;
    for (final g in [...gaps, (v.right + 20, v.right + 20)]) {
      if (g.$1 > x) block(canvas, Rect.fromLTRB(x, floor, g.$1, v.bottom + 20), menuLook);
      x = g.$2;
    }
  }

  /// A ledge, as the arenas draw them.
  static void drawLedge(Canvas canvas, Ledge l) =>
      block(canvas, Rect.fromLTWH(l.left, l.top(floor), l.width, FighterGame.ledgeTopThickness + FighterGame.ledgeFaceHeight), menuLook);

  /// The flash and impact star of a landed (or blocked) hit, and a little slide back: no knockout.
  static void flinch(Fighter hitter, Fighter hit) {
    hit.flash();
    hit.pushedBackBy(hitter);
    hitter.art.impact();
  }
}

// --- Page 1: moves ---

class PunchDemo extends CardDemo {
  late Fighter p, e;
  @override
  double get length => 1.5;
  @override
  void setUp() {
    p = prism(560);
    e = ember(665);
  }

  @override
  void script(double dt) {
    if (at(0.35)) p.input.attackPressed = true;
    if (p.isAttackActive && !p.attackResolved) {
      p.attackResolved = true;
      CardDemo.flinch(p, e); // (a dummy: it flinches, no knockout)
    }
  }
}

class BlockDemo extends CardDemo {
  late Fighter p, e;
  @override
  double get length => 1.5;
  @override
  void setUp() {
    p = prism(560);
    e = ember(665);
  }

  @override
  void script(double dt) {
    if (during(0.1, 1.3)) p.input.block = true;
    if (at(0.4)) e.input.attackPressed = true;
    if (e.isAttackActive && !e.attackResolved) {
      e.attackResolved = true;
      e.getBlocked(); // the punch bounces off the shield
      p.art.blocked();
    }
  }
}

class JumpDemo extends CardDemo {
  late Fighter p;
  static const ledge = Ledge(centreX: 760, width: 170, height: 110);
  @override
  Rect get view => const Rect.fromLTRB(440, 290, 880, 640);
  @override
  double get length => 1.5;
  @override
  void setUp() => p = prism(520, arena: const ArenaLayout(ledges: [ledge]));

  @override
  void script(double dt) {
    if (at(0.2)) p.input.jumpPressed = true;
    if (during(0.2, 1.0) && p.position.x < ledge.centreX) p.input.right = true;
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    CardDemo.drawLedge(canvas, ledge);
  }
}

class DashDemo extends CardDemo {
  late Fighter p, e;
  @override
  Rect get view => const Rect.fromLTRB(400, 390, 920, 640);
  @override
  double get length => 1.4;
  @override
  void setUp() {
    p = prism(430);
    e = ember(650);
    p.onShove = (shoved) {
      shoved.flash();
      p.art.shoveLanded();
    };
  }

  @override
  void script(double dt) {
    if (during(0.0, 1.2)) e.input.block = true; // (a shove gets through a shield)
    if (at(0.3)) p.input.dashPressed = true;
  }
}

class GrabDemo extends CardDemo {
  late Fighter p;
  bool _onFloor = true;
  static const stickX = 640.0;
  @override
  double get length => 1.9;
  @override
  void setUp() {
    p = prism(470);
    p.onThrowAway = (_) => p.art.crumpleStick();
  }

  @override
  void begin() => _onFloor = true;

  @override
  void script(double dt) {
    if (during(0.15, 0.8)) p.input.right = true;
    if (_onFloor && (p.position.x - stickX).abs() < 20) {
      _onFloor = false;
      p.pickUpStick(); // walking over it picks it up
    }
    if (at(1.3)) p.input.throwAwayPressed = true;
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    if (_onFloor) drawStickOnFloor(canvas, stickX);
  }
}

/// A stick lying on the floor at [x], like the pickups.
void drawStickOnFloor(Canvas canvas, double x) {
  canvas.save();
  canvas.translate(x, CardDemo.floor - StickPickup.stickHeight / 2); // as a pickup lies (drawn level)
  canvas.scale(fighterScale);
  drawPaperStick(canvas);
  canvas.restore();
}

class AirDemo extends CardDemo {
  late Fighter p;
  @override
  Rect get view => const Rect.fromLTRB(440, 280, 840, 640);
  @override
  double get length => 1.5;
  @override
  void setUp() => p = prism(500);

  @override
  void script(double dt) {
    if (at(0.2)) p.input.jumpPressed = true;
    if (during(0.2, 0.9)) p.input.right = true;
    if (at(0.42)) p.input.attackPressed = true;
  }
}

// --- Page 2: items ---

class StickDemo extends CardDemo {
  late Fighter p, e;
  @override
  double get length => 1.5;
  @override
  void begin() => p.pickUpStick();
  @override
  void setUp() {
    p = prism(520);
    e = ember(520 + Fighter.bodyWidth + Fighter.stickReach - 10); // in the stick's reach (out of a punch's)
  }

  @override
  void script(double dt) {
    if (at(0.35)) p.input.attackPressed = true;
    if (p.isAttackActive && !p.attackResolved) {
      p.attackResolved = true;
      CardDemo.flinch(p, e);
    }
  }
}

class GrenadeDemo extends CardDemo {
  late Fighter p, e;
  Bomb? bomb;
  double? _burstAge;
  Offset _burstAt = Offset.zero;
  static final double hold = Bomb.holdFor(360); // held just long enough to land on Ember
  @override
  Rect get view => const Rect.fromLTRB(400, 330, 880, 640);
  @override
  double get length => 2.3;
  @override
  void setUp() {
    p = prism(430);
    e = ember(800);
  }

  @override
  void begin() {
    p.pickUpBomb();
    bomb = null;
    _burstAge = null;
  }

  @override
  void script(double dt) {
    if (at(0.2)) p.input.attackPressed = true;
    if (during(0.2, 0.2 + hold)) p.input.attack = true; // hold to aim...
    if (p.threwBomb) {
      p.threwBomb = false; // ...let go: it flies
      final arc = Bomb.preview(p, p.lastThrowHold);
      bomb = Bomb.thrownBy(p, hold: p.lastThrowHold)
        ..zoneShortPath = arc.shortPath
        ..zoneLongPath = arc.longPath;
    }
    final b = bomb;
    if (b != null && b.update(dt)) {
      bomb = null;
      _burstAge = 0;
      _burstAt = b.centre;
      if (Bomb.blastAt(b.centre, e.body)) e.takeHit(cause: KoCause.bomb);
    }
    if (_burstAge != null) _burstAge = _burstAge! + dt;
  }

  @override
  void drawInFront(Canvas canvas) {
    if (p.isWindingUp) {
      // As in the game (folded look): the area between the shortest and longest arcs it could fly.
      final arc = Bomb.preview(p, p.throwHold);
      FighterGame.drawGrenadeArea(canvas, arc.shortPath, arc.longPath);
    }
    final b = bomb;
    if (b != null) {
      var at = b.centre;
      final leaving = (b.age / Fighter.throwTime).clamp(0.0, 1.0);
      if (leaving < 1) at = Offset.lerp(FighterArt.heldBombPosition(b.thrower), at, leaving)!;
      final short = b.zoneShortPath, long = b.zoneLongPath;
      if (short != null && long != null) {
        FighterGame.drawGrenadeArea(canvas, short, long,
            strength: (1 - b.timeToLand / FighterGame.dangerCircleTime).clamp(0.0, 1.0), aheadX: at.dx, right: b.goingRight);
      }
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(FighterGame.bombSpin * b.age * (b.goingRight ? 1 : -1));
      canvas.scale(fighterScale);
      drawPaperBomb(canvas, pin: false);
      canvas.restore();
    }
    final age = _burstAge;
    if (age != null && age < 0.45) foldedBlastCircle(canvas, _burstAt, Bomb.blastRadius * (0.5 + age / 0.9), 1 - age / 0.45);
  }
}

class DartsDemo extends CardDemo {
  late Fighter p, e;
  final List<Dart> darts = [];
  @override
  double get length => 1.9;
  @override
  void setUp() {
    p = prism(450);
    e = ember(800);
  }

  @override
  void begin() {
    p.pickUpDarts();
    darts.clear();
  }

  @override
  void script(double dt) {
    e.input.block = true; // (blocking: the darts bounce off)
    if (at(0.25) || at(0.85)) p.input.attackPressed = true;
    if (p.threwDart) {
      p.threwDart = false;
      darts.add(Dart.thrownBy(p));
    }
    for (final d in darts) {
      d.update(dt);
      if (d.dangerous && d.box.overlaps(e.body)) {
        d.bounce();
        e.art.blocked();
      }
    }
    darts.removeWhere((d) => d.done);
  }

  @override
  void drawInFront(Canvas canvas) {
    for (final d in darts) {
      canvas.save();
      canvas.translate(d.x, d.y);
      canvas.rotate(d.angle);
      canvas.scale(fighterScale);
      canvas.rotate(d.x * 0.08); // a shuriken spins as it flies
      drawPaperDart(canvas, alpha: d.landed ? (1 - d.landedAge / (Dart.landedTime + Dart.fadeTime)).clamp(0.0, 1.0) : 1);
      canvas.restore();
    }
  }
}

class JetpackDemo extends CardDemo {
  late Fighter p;
  @override
  Rect get view => const Rect.fromLTRB(480, 260, 880, 640);
  @override
  double get length => 2.1;
  @override
  void setUp() => p = prism(560);
  @override
  void begin() => p.pickUpJetpack();

  @override
  void script(double dt) {
    if (during(0.2, 0.5)) p.input.attack = true; // flying while held
    if (during(0.3, 0.9)) p.input.right = true;
  }
}

class MinesDemo extends CardDemo {
  late Fighter p, e;
  Mine? mine;
  double? _burstAge;
  Offset _burstAt = Offset.zero;
  @override
  Rect get view => const Rect.fromLTRB(400, 390, 1000, 640);
  @override
  double get length => 2.4;
  @override
  void setUp() {
    p = prism(620);
    e = ember(960);
  }

  @override
  void begin() {
    p.pickUpMine();
    mine = null;
    _burstAge = null;
  }

  @override
  void script(double dt) {
    if (at(0.2)) p.input.attackPressed = true; // drop one at the feet
    if (p.placedMine) {
      p.placedMine = false;
      mine = Mine.placedBy(p);
    }
    if (during(0.5, 0.9)) p.input.left = true; // walk away from it
    if (during(1.0, 2.0) && e.state != FighterState.defeated) e.input.left = true; // Ember walks in...
    final m = mine;
    if (m != null) {
      m.update(dt);
      if (m.setOffBy(e)) {
        mine = null; // ...boom
        _burstAge = 0;
        _burstAt = m.centre;
        e.takeHit(cause: KoCause.mine);
      }
    }
    if (_burstAge != null) _burstAge = _burstAge! + dt;
  }

  @override
  void drawInFront(Canvas canvas) {
    final m = mine;
    if (m != null) {
      canvas.save();
      canvas.translate(m.centre.dx, m.centre.dy);
      canvas.scale(fighterScale);
      drawPaperMine(canvas, armed: m.armed, blink: m.armed ? 1 : 0, clock: m.age);
      canvas.restore();
    }
    final age = _burstAge;
    if (age != null && age < 0.45) foldedBlastCircle(canvas, _burstAt, Mine.blastRadius * (0.5 + age / 0.9), 1 - age / 0.45);
  }
}

class GasDemo extends CardDemo {
  late Fighter p;
  GasTrail? trail;
  static const double burn = 1.0; // (a demo's flames die down sooner than the real 6 s)
  @override
  Rect get view => const Rect.fromLTRB(390, 390, 890, 640);
  @override
  double get length => 2.6;
  @override
  void setUp() => p = prism(420);

  @override
  void begin() {
    p.pickUpGasCan();
    trail = null;
  }

  @override
  void script(double dt) {
    if (at(0.15)) p.input.attackPressed = true; // start pouring...
    if (p.startedPour) {
      p.startedPour = false;
      trail = GasTrail.pouredBy(p);
    }
    if (during(0.15, 1.15)) p.input.right = true; // ...walking on
    if (at(0.85) && p.isPouring) p.emptyGasCan(); // (a short pour)
    final tr = trail;
    if (tr == null) return;
    if (tr.pouring) p.isPouring ? tr.pourAt(p) : tr.endPour();
    if (at(1.3)) tr.light(); // it catches fire
    tr.update(dt);
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    final tr = trail;
    if (tr == null) return;
    for (final s in tr.segments) {
      final lit = tr.litAt(s);
      if (lit != null && tr.age > lit + burn) continue; // burned away
      foldedGasStrip(canvas, tr.rect(s), warning: false);
    }
  }

  @override
  void drawInFront(Canvas canvas) {
    final tr = trail;
    if (tr == null) return;
    beginFlames();
    for (final s in tr.segments) {
      final lit = tr.litAt(s);
      if (lit == null || tr.age < lit) continue;
      final burning = tr.age - lit;
      final grow = (burning / FighterGame.flameGrowTime).clamp(0.0, 1.0);
      final shrink = ((burn - burning) / FighterGame.flameShrinkTime).clamp(0.0, 1.0);
      final count = max(1, ((s.right - s.left) / 18).floor());
      for (var i = 0; i < count; i++) {
        final x = s.left + (i + 0.5) * (s.right - s.left) / count;
        final h = GasTrail.flameHeight * grow * shrink * (0.7 + 0.3 * sin(clock * FighterGame.flameFlickerSpeed + x * 0.37));
        if (h >= 1) addFlame(x, tr.surfaceY(s), h);
      }
    }
    flushFlames(canvas);
  }
}

class SawDemo extends CardDemo {
  late Fighter p, e;
  @override
  double get length => 1.9;
  @override
  void setUp() {
    p = prism(470);
    e = ember(760);
  }

  @override
  void begin() => p.pickUpSaw();

  @override
  void script(double dt) {
    if (during(0.15, 1.5)) p.input.attack = true; // the blade runs while held...
    if (during(0.45, 1.3)) p.input.right = true; // ...walk into them
    if (e.state == FighterState.defeated) return;
    e.input.block = during(0.3, 1.5); // a shield doesn't help
    if (p.sawCutting && p.sawBox.overlaps(e.body)) e.takeHit(cause: KoCause.saw);
  }
}

// --- Page 3: the arena ---

class SpringDemo extends CardDemo {
  late Fighter p;
  static const spring = Spring(centreX: 640);
  @override
  Rect get view => const Rect.fromLTRB(450, 380, 830, 640);
  @override
  double get length => 2.2;
  @override
  void setUp() {
    p = prism(490, arena: const ArenaLayout(springs: [spring]));
    useHazards(p.arena);
  }

  @override
  void script(double dt) {
    if (during(0.15, 0.75)) p.input.right = true; // onto it: thrown up out of sight, and back down past it
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    foldedSpring(canvas, spring, CardDemo.floor, hazards!.squash(spring), pusherAccent('desk'));
  }
}

class FanDemo extends CardDemo {
  late Fighter p;
  static const fan = Fan(x: 400, alwaysOn: true);
  @override
  Rect get view => const Rect.fromLTRB(330, 340, 900, 640);
  @override
  double get length => 2.4;
  @override
  void setUp() {
    p = prism(600, arena: const ArenaLayout(fans: [fan]));
    useHazards(p.arena);
  }

  @override
  bool get scriptsInPause => true;

  @override
  void script(double dt) {
    if (t >= 1.0 && p.position.x > 600) p.input.left = true; // pushed along, then walks back against it (and stays)
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    foldedFan(canvas,
        base: Offset(fan.x, CardDemo.floor - 5),
        head: FighterGame.fanHeadCentre(fan, CardDemo.floor),
        radius: FighterGame.fanHeadRadius,
        spin: clock * FighterGame.fanSpinSpeed,
        blowing: true,
        dir: 1,
        clock: clock,
        accent: pusherAccent('desk'));
  }
}

class SpikesDemo extends CardDemo {
  late Fighter p, e;
  static const wall = Barrier(centreX: 880, width: 24, height: 110);
  static const pit = Pit(centreX: 430, width: 130);
  static const layout = ArenaLayout(spikeWalls: [wall], pits: [pit]);
  @override
  Rect get view => const Rect.fromLTRB(360, 390, 900, 640);
  @override
  double get length => 1.6;
  @override
  void setUp() {
    p = prism(700, arena: layout);
    e = ember(580, arena: layout, facingRight: true);
    useHazards(layout);
  }

  @override
  void script(double dt) {
    if (during(0.2, 1.0)) {
      p.input.right = true; // into the spike wall...
      e.input.left = true; // ...and into the tacks
    }
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    foldedPit(canvas, pit, CardDemo.floor);
    foldedSpikeWall(canvas, wall.rect(CardDemo.floor));
  }
}

class SeaDemo extends CardDemo {
  late Fighter p, e;
  static const sea = Sea(fromX: 280, toX: 520);
  static const lava = Sea(fromX: 760, toX: 1000, lava: true);
  static const layout = ArenaLayout(sea: [sea, lava]);
  @override
  Rect get view => const Rect.fromLTRB(380, 390, 900, 640);
  @override
  double get length => 3.9; // (long enough to see Prism float on its back in the sea, and Ember burn away on the lava: Tasks 8.10-8.11)
  @override
  void setUp() {
    p = prism(600, arena: layout);
    e = ember(680, arena: layout);
    useHazards(layout);
  }

  @override
  void script(double dt) {
    if (during(0.2, 1.0)) {
      p.input.left = true; // into the sea...
      e.input.right = true; // ...and into the lava
    }
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas, gaps: [(sea.left, sea.right), (lava.left, lava.right)]);
  }

  @override
  void drawInFront(Canvas canvas) {
    // As in the game: the back row of waves, anyone floating, then the front rows.
    for (final front in [false, true]) {
      if (front) {
        for (final f in fighters) {
          if (f.floats) FighterGame.drawFloater(canvas, f, CardDemo.floor + Sea.surfaceDrop, clock);
        }
      }
      for (final w in [sea, lava]) {
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(w.left, CardDemo.floor - 40, w.right, shown.bottom + 20));
        foldedSea(canvas, w, CardDemo.floor + Sea.surfaceDrop, shown.bottom + 20, clock, back: !front, front: front);
        canvas.restore();
      }
    }
  }
}

class WallsDemo extends CardDemo {
  late Fighter p;
  static const paper = Barrier(centreX: 560, width: 36, height: 120, material: WallMaterial.paper);
  static const brick = Barrier(centreX: 690, width: 36, height: 120, material: WallMaterial.brick);
  static const cement = Barrier(centreX: 820, width: 36, height: 120, material: WallMaterial.cement);
  static const layout = ArenaLayout(walls: [paper, brick, cement]);
  @override
  Rect get view => const Rect.fromLTRB(420, 430, 860, 640);
  @override
  double get length => 3.8;
  @override
  void setUp() {
    p = prism(450, arena: layout);
    useHazards(layout);
  }

  @override
  void script(double dt) {
    p.input.right = true; // walking along the walls: punching each one in reach until it breaks
    final wall = hazards!.wallTouching(p.attackBox, CardDemo.floor, fromX: p.position.x);
    if (wall != null && p.canAct) p.input.attackPressed = true;
    if (p.isAttackActive && !p.attackResolved) {
      if (wall != null) {
        p.attackResolved = true;
        hazards!.hit(wall);
      }
    }
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    final h = hazards!;
    for (final w in layout.walls) {
      if (h.isStanding(w)) {
        foldedWall(canvas, w.rect(CardDemo.floor), w.material, h.hitsOf(w));
      } else {
        final age = h.crumbleAge(w);
        if (age != null) foldedCrumble(canvas, w.centreX, CardDemo.floor, w.material, age, Hazards.crumbleTime);
      }
    }
  }
}

class LiftsDemo extends CardDemo {
  late Fighter p, e;
  static const ferry = MovingPlatform(fromX: 560, fromHeight: 60, toX: 830, toHeight: 60, width: 180, speed: 200);
  static const lift = MovingPlatform(fromX: 400, fromHeight: 30, toX: 400, toHeight: 150, width: 150, speed: 120);
  static const layout = ArenaLayout(platforms: [ferry, lift]);
  @override
  Rect get view => const Rect.fromLTRB(300, 330, 940, 640);
  @override
  double get length => MovingPlatform.pauseTime + ferry.travelTime + 0.2; // one way across
  @override
  void setUp() {
    p = prism(560, arena: layout, startHeight: 60);
    e = ember(400, arena: layout, startHeight: 30, facingRight: true);
    useHazards(layout);
  }

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    for (final l in hazards!.platformLedges) {
      foldedPlatform(canvas, Rect.fromLTWH(l.left, l.top(CardDemo.floor), l.width, FighterGame.ledgeTopThickness + FighterGame.ledgeFaceHeight),
          lift: l.platform.isLift, look: menuLook);
    }
  }

  @override
  void script(double dt) {}
}

// --- Pages 7 and 8: stations ---

/// A station card's scene: one booth on the floor, drawn with the game's own pictures as in a fight (the faded booth
/// and its countdown ring while it recharges, the charge bar while someone is inside or holds Down in front of it,
/// cracks, the crumpled heap), with the booth's state played by the script. Popping out is the fighter's own
/// [Fighter.leaveStation], as in a fight.
abstract class BoothDemo extends CardDemo {
  StationKind get kind;
  double get boothX => 640;
  late final Station station = Station(kind: kind, x: boothX);
  Rect get booth => station.rect(CardDemo.floor);

  /// The seconds the use bar and the recharge ring stand for (the real ones), and how long they take here (a demo is
  /// short: the ring runs down sooner, but its number counts the real seconds).
  double useShown = Stations.useTime, useTakes = Stations.useTime;
  double rechargeTakes = 1.5;

  // The booth now.
  Fighter? inside;
  double usedFor = 0, rechargeLeft = 0, enterHeld = 0;
  int strikes = 0;
  double? brokenAge;

  /// Draw the clock over the booth while someone is inside (the "Pushed out" card).
  bool get showsClock => false;

  @override
  Rect get view => Rect.fromLTRB(boothX - 240, CardDemo.floor - 180, boothX + 240, CardDemo.floor + 28);

  @override
  void begin() {
    inside = null;
    usedFor = rechargeLeft = enterHeld = 0;
    strikes = 0;
    brokenAge = null;
  }

  @override
  void script(double dt) {
    if (brokenAge != null) brokenAge = brokenAge! + dt;
    if (rechargeLeft > 0) rechargeLeft = max(0, rechargeLeft - dt / rechargeTakes);
    if (inside != null) usedFor += dt;
    act(dt);
  }

  /// The scene's own script, every frame of the action.
  void act(double dt);

  /// [f] holds the get-in button in front of the booth: its bar fills over [Stations.enterHoldTime], then it is in;
  /// while the booth recharges (or is broken, or taken) nothing happens.
  void holdToGetIn(Fighter f, double dt) {
    f.input.down = true;
    if (inside != null || brokenAge != null || rechargeLeft > 0) {
      enterHeld = 0;
      return;
    }
    enterHeld += dt;
    if (enterHeld >= Stations.enterHoldTime) getIn(f);
  }

  void getIn(Fighter f) {
    f.enterStation(station);
    inside = f;
    usedFor = enterHeld = 0;
  }

  /// Whoever is inside pops out, as in a fight; [recharge]: the booth recharges then.
  void popOut({bool recharge = true}) {
    inside?.leaveStation();
    inside = null;
    if (recharge) rechargeLeft = 1;
  }

  /// [n] strikes on the booth: at [Stations.strikesToBreak] it breaks and whoever is inside is knocked out.
  void strike(int n) {
    strikes += n;
    if (strikes < Stations.strikesToBreak) return;
    brokenAge = 0;
    final f = inside;
    inside = null;
    f?.leaveStation();
    f?.takeHit(cause: KoCause.booth);
  }

  static final _number = UiText.paint(15, FighterGame.white, title: true);
  static final Paint _clockFace = Paint()
    ..color = FighterGame.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round;

  @override
  void drawBehind(Canvas canvas) {
    drawFloor(canvas);
    drawScenery(canvas);
    final r = booth, trim = boothTrim(menuLook.mid);
    if (brokenAge != null) {
      drawBrokenBooth(canvas, r, trim, brokenAge!);
      return;
    }
    final c = Offset(r.center.dx, r.top - FighterGame.rechargeRingAbove); // (as in a fight: over the head of someone in front)
    final recharging = rechargeLeft > 0;
    if (recharging) canvas.saveLayer(r.inflate(12), Paint()..color = FighterGame.white.withValues(alpha: FighterGame.rechargeFade));
    drawBoothBack(canvas, r, kind, trim, counter: inside == null, strikes: strikes);
    if (recharging) {
      canvas.restore();
      drawRechargeRing(canvas, c, rechargeLeft);
      _number.render(canvas, '${(rechargeLeft * Stations.rechargeTime).ceil()}', Vector2(c.dx, c.dy), anchor: Anchor.center);
    }
    if (inside != null) {
      final left = max(0.0, 1 - usedFor / useTakes);
      drawChargeBar(canvas, r, left);
      if (showsClock) {
        // The time left: the ring running down round a little clock face.
        drawRechargeRing(canvas, c, left);
        canvas.drawCircle(c, 7, _clockFace);
        final hand = -pi / 2 + 2 * pi * (1 - left);
        canvas.drawLine(c, c + Offset(cos(hand), sin(hand)) * 5.5, _clockFace);
        canvas.drawLine(c, c + const Offset(0, -4), _clockFace);
      }
    }
    if (enterHeld > 0) drawChargeBar(canvas, r, enterHeld / Stations.enterHoldTime);
  }

  /// Anything else behind the fighters (a wall).
  void drawScenery(Canvas canvas) {}

  @override
  void drawInFront(Canvas canvas) {
    if (inside != null && brokenAge == null) drawBoothFront(canvas, booth, kind, strikes: strikes); // (they stand in it)
    drawShots(canvas);
  }

  /// What the station sends out, over everything.
  void drawShots(Canvas canvas) {}
}

class GetInDemo extends BoothDemo {
  late Fighter p;
  @override
  StationKind get kind => StationKind.missile;
  @override
  double get length => 2.2;
  @override
  void setUp() => p = prism(470);

  @override
  void act(double dt) {
    if (inside != null) return;
    if (p.position.x < boothX - 6) {
      p.input.right = true; // walk up to it...
    } else if (t > 0.3) {
      holdToGetIn(p, dt); // ...hold the button: the bar fills, in
    }
  }
}

class PushedOutDemo extends BoothDemo {
  late Fighter p;
  @override
  StationKind get kind => StationKind.missile;
  @override
  bool get showsClock => true;
  @override
  double get length => 3.2;
  @override
  void setUp() {
    p = prism(640);
    useTakes = 2; // (the 20 s run down in about 2)
  }

  @override
  void begin() {
    super.begin();
    getIn(p);
  }

  @override
  void act(double dt) {
    if (inside != null && usedFor >= useTakes) popOut(); // time up: out it pops, and the booth recharges
  }
}

class RechargeDemo extends BoothDemo {
  late Fighter e;
  @override
  StationKind get kind => StationKind.quadcopter;
  @override
  double get length => 2.6;
  @override
  void setUp() {
    e = ember(800);
    rechargeTakes = 1.6;
  }

  @override
  void begin() {
    super.begin();
    rechargeLeft = 1; // (just left: it recharges)
  }

  @override
  void act(double dt) {
    if (inside != null) return;
    if (e.position.x > boothX + 6) {
      e.input.left = true; // Ember walks up...
    } else {
      holdToGetIn(e, dt); // ...and holds the button: nothing, until the ring is done
    }
  }
}

class BreakBoothDemo extends BoothDemo {
  late Fighter p, e;
  @override
  StationKind get kind => StationKind.missile;
  @override
  double get length => 2.7;
  @override
  void setUp() {
    p = prism(640);
    e = ember(700);
  }

  @override
  void begin() {
    super.begin();
    getIn(p);
    strikes = Stations.strikesToBreak - 2; // (already cracked: two punches are enough)
  }

  @override
  void act(double dt) {
    if (at(0.35) || at(0.95)) e.input.attackPressed = true;
    if (e.isAttackActive && !e.attackResolved && brokenAge == null && e.attackBox.overlaps(booth)) {
      e.attackResolved = true;
      e.art.impact();
      strike(1);
    }
  }
}

/// Page 8: the three kinds, drawn closer (about 1.5 times the other cards: the missile and the drone are small), the
/// booth and its sign at the left at the start; the scene slides along if what it sends out flies too far right.
abstract class StationKindDemo extends BoothDemo {
  late Fighter p;
  @override
  double get boothX => 560;
  static const double viewWidth = 560, viewTop = 158, viewBelow = 6; // (the world shown: 164 high: a fighter popping out stays in it)

  /// How far the scene has slid along (eased).
  double slide = 0;

  /// Where what it sends out is now (null: nothing out): the scene slides to keep it in view.
  double? get shotX;

  @override
  Rect get view {
    final left = boothX - 90 + slide;
    return Rect.fromLTRB(left, CardDemo.floor - viewTop, left + viewWidth, CardDemo.floor + viewBelow);
  }

  @override
  void setUp() => p = prism(boothX);

  @override
  void begin() {
    super.begin();
    slide = 0;
    getIn(p);
  }

  @override
  void script(double dt) {
    super.script(dt);
    final x = shotX, want = x == null ? 0.0 : max(0.0, x - (boothX - 90 + viewWidth - 110));
    slide += (want - slide) * min(1.0, dt * 6);
  }

  /// A blast's folded circle, as the grenade card draws it ([age] seconds after, [radius] at full size).
  static void drawBlast(Canvas canvas, Offset at, double radius, double age) {
    if (age < 0.45) foldedBlastCircle(canvas, at, radius * (0.5 + age / 0.9), 1 - age / 0.45);
  }
}

class MissileDemo extends StationKindDemo {
  Missile? missile;
  double? _blastAge;
  Offset _blastAt = Offset.zero;
  @override
  StationKind get kind => StationKind.missile;
  @override
  double get length => 2.7;
  @override
  double? get shotX => missile?.x;

  @override
  void begin() {
    super.begin();
    missile = null;
    _blastAge = null;
  }

  @override
  void act(double dt) {
    if (at(0.35)) missile = Missile(p, boothX, booth.top - Stations.missileStartAbove, 0); // launch...
    final m = missile;
    if (m != null) {
      // ...straight on, then steered down onto the floor ahead (it never stops).
      final steer = m.age < 0.7 ? null : 0.75;
      m.fly(dt, towards: steer);
      if (m.y >= CardDemo.floor - Missile.radius) {
        missile = null; // it blows up: Prism is pushed out
        _blastAge = 0;
        _blastAt = m.centre;
        popOut(recharge: false);
      }
    }
    if (_blastAge != null) _blastAge = _blastAge! + dt;
  }

  @override
  void drawShots(Canvas canvas) {
    final m = missile;
    if (m != null) {
      drawMissileAim(canvas, m.centre, m.angle, FighterGame.blue);
      canvas.save();
      canvas.translate(m.x, m.y);
      drawMissile(canvas, m.angle, flame: 0.5 + 0.5 * sin(m.age * 40));
      canvas.restore();
    }
    if (_blastAge != null) StationKindDemo.drawBlast(canvas, _blastAt, Missile.blastRadius, _blastAge!);
  }
}

class QuadcopterDemo extends StationKindDemo {
  Drone? drone;
  final List<Dart> darts = [];
  double? _blastAge;
  Offset _blastAt = Offset.zero;
  static const wall = Barrier(centreX: 975, width: 30, height: 130, material: WallMaterial.cement);
  @override
  StationKind get kind => StationKind.quadcopter;
  @override
  double get length => 2.4;
  @override
  double? get shotX => drone?.x;

  @override
  void begin() {
    super.begin();
    drone = Drone(p, boothX + Stations.droneLaunchSide, booth.top, facingRight: true); // (takes off beside the booth)
    darts.clear();
    _blastAge = null;
  }

  @override
  void act(double dt) {
    final r = drone, w = wall.rect(CardDemo.floor);
    if (r != null) {
      r.age += dt;
      if (t > 0.3) r.vx = min(Drone.flySpeed, r.vx + Drone.accel * dt); // it flies off...
      r.x += r.vx * dt;
      if (t > 0.45 && r.burstFired < Stations.quadBurst && r.shootCooldown <= 0) {
        // ...firing a burst...
        darts.add(Dart.shotBy(p, r, r.x + Drone.width / 2 + Dart.width / 2, r.y - Drone.height / 2, right: true));
        r
          ..shootCooldown = Drone.shootEvery
          ..dartsLeft -= 1
          ..burstFired += 1;
        if (r.burstFired == Stations.quadBurst) r.reloadLeft = Stations.quadReload;
      }
      r.shootCooldown -= dt;
      if (r.reloadLeft > 0) r.reloadLeft = max(0, r.reloadLeft - dt);
      if (r.body.overlaps(w)) {
        drone = null; // ...and bumps into the wall: it explodes, Prism is pushed out
        _blastAge = 0;
        _blastAt = r.body.center;
        popOut(recharge: false);
      }
    }
    for (final d in darts) {
      d.update(dt);
      if (d.dangerous && d.box.overlaps(w)) d.bounce();
    }
    darts.removeWhere((d) => d.done);
    if (_blastAge != null) _blastAge = _blastAge! + dt;
  }

  @override
  void drawScenery(Canvas canvas) => foldedWall(canvas, wall.rect(CardDemo.floor), wall.material, 0);

  @override
  void drawShots(Canvas canvas) {
    final r = drone;
    if (r != null) {
      canvas.save();
      canvas.translate(r.x, r.y);
      drawDrone(canvas, facingRight: r.facingRight, tilt: r.tilt, spin: r.age * FighterGame.droneRotorSpin, trim: boothTrim(menuLook.mid));
      canvas.restore();
      drawDroneAmmo(canvas, Offset(r.x, r.y - Drone.height - 10), r);
    }
    for (final d in darts) {
      canvas.save();
      canvas.translate(d.x, d.y);
      canvas.rotate(d.angle);
      canvas.scale(fighterScale);
      canvas.rotate(d.x * 0.08);
      drawPaperDart(canvas, alpha: d.landed ? (1 - d.landedAge / (Dart.landedTime + Dart.fadeTime)).clamp(0.0, 1.0) : 1);
      canvas.restore();
    }
    if (_blastAge != null) StationKindDemo.drawBlast(canvas, _blastAt, Stations.quadBlastRadius, _blastAge!);
  }
}

class AirStrikeDemo extends StationKindDemo {
  @override
  StationKind get kind => StationKind.airStrike;
  @override
  double get length => 3.4;
  @override
  double? get shotX => null;

  static const double callAt = 0.9, warning = 1.0, stagger = 0.12; // (shorter than a fight's 2.5 s and 0.28 s)
  static const double spread = 80; // (narrower than a fight's: the whole strike fits in the card)
  static const bool fromLeft = false; // (from the right, away from the booth)
  static const Offset aimFrom = Offset(650, CardDemo.floor - 45), aimTo = Offset(870, CardDemo.floor - 45);
  static final List<double> offsets = [for (final k in const [0.1, -0.7, 0.55, -0.2, 0.9, -0.95, 0.35, -0.45]) k * spread];

  Offset aim = aimFrom;

  /// Seconds since the strike was called (null: not yet).
  double? called;

  @override
  void begin() {
    super.begin();
    aim = aimFrom;
    called = null;
  }

  @override
  void act(double dt) {
    if (called == null) {
      // The crosshair glides over to where it should land (eased), then the call: Prism pops out at once.
      final k = ((t - 0.15) / 0.6).clamp(0.0, 1.0), e = k * k * (3 - 2 * k);
      aim = Offset.lerp(aimFrom, aimTo, e)!;
      if (at(callAt)) {
        called = 0;
        popOut(recharge: false);
      }
    } else {
      called = called! + dt;
    }
  }

  static Offset get direction => Stations.strikeDirection(fromLeft);

  /// Missile [i]'s line: where it hits the floor, and when (seconds after the call).
  Offset hitOf(int i) {
    final through = aimTo + Stations.strikeAcross(fromLeft) * offsets[i];
    return through + direction * ((CardDemo.floor - through.dy) / direction.dy);
  }

  double landsAt(int i) => warning + i * stagger;

  @override
  void drawShots(Canvas canvas) {
    final c = called;
    if (c != null) {
      // The warning band (stronger as they come, full until the last lands, then fading), as in a fight.
      final last = landsAt(offsets.length - 1);
      final strength = c < warning ? c / warning : (c < last ? 1.0 : max(0.0, 1 - (c - last) / Stations.strikeBandFade));
      final across = Stations.strikeAcross(fromLeft), top = CardDemo.floor - 600;
      Offset start(Offset through) => through - direction * ((through.dy - top) / direction.dy);
      Offset hit(Offset through) => through + direction * ((CardDemo.floor - through.dy) / direction.dy);
      drawStrikeBand(canvas, [start(aimTo - across * spread), start(aimTo + across * spread), hit(aimTo + across * spread), hit(aimTo - across * spread)], FighterGame.blue,
          strength: strength);
      // The missiles flying in along their lines, and their blasts.
      for (var i = 0; i < offsets.length; i++) {
        final left = landsAt(i) - c;
        if (left > 0 && left < 0.6) drawStrikeMissile(canvas, hitOf(i) - direction * (StrikeMissile.speed * left), direction, c);
        if (left <= 0) StationKindDemo.drawBlast(canvas, hitOf(i), Bomb.blastRadius, -left);
      }
    }
    // The crosshair on top: pulsing gently while aimed; once called, locked, faster, its ring shrinking to the first hit.
    if (c == null) {
      drawStrikeCrosshair(canvas, aim, 1, pulse: 1 + FighterGame.crosshairAimPulse * sin(clock * FighterGame.crosshairAimSpeed));
    } else if (c < landsAt(offsets.length - 1)) {
      drawStrikeCrosshair(canvas, aimTo, 1, pulse: 1 + FighterGame.crosshairLockPulse * sin(c * FighterGame.crosshairLockSpeed), countdown: max(0, 1 - c / warning));
    }
  }
}
