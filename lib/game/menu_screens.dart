import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart' show Vector2;

import 'fighter.dart';
import 'fighter_game.dart';
import 'key_chips.dart';
import 'leaderboard.dart';
import 'menu.dart';
import 'menu_art.dart';
import 'menu_pointer.dart';
import 'origami_backdrop.dart';
import 'party.dart';
import 'roster.dart';
import 'screens.dart';
import 'settings.dart';

// The menu screens in the new folded-paper look: the title's PRESS ANY KEY, the main menu with its stage, SETTINGS,
// HIGH SCORES, PARTY 2-4, the pause card, the results' choices, the initials, Still there?, and the BACK button and
// page arrows on How to Play. Each screen's buttons ([hits]) come from the same MenuLayout numbers as its drawing.
// The movements (unfolding strips, the chosen strip sliding, the glint, the logo, the stage sliding in) only change
// the drawing: the buttons and the keys work the same from the first frame.

/// The movement state of the menus (drawing only): when each strip got chosen, how far each has slid, and the paper
/// sweep between screens.
class MenuMotion {
  /// Seconds since the menus started (the backdrop's scene, the gear, the prompt's float).
  double time = 0;

  /// Seconds since the highlight last moved (the glint, the stage's slide-in).
  double sinceChoice = 99;
  Object? _lastChoice;

  /// How far each strip has slid towards its chosen place (0..1), by button id.
  final Map<Object, double> _slide = {};

  /// The sweep between screens: seconds into it (null: none showing).
  double? sweepAt;
  Screen? _lastScreen;

  /// A level bar's pop (0..1) per settings row and bar.
  final List<List<double>> bars = [for (final item in SettingItem.values) List.filled(item.choices.length - 1, 1.0)];

  /// Seconds since SCREEN SHAKE last changed (its strip shakes a little at the new level).
  double sinceShake = 99;
  int? _lastShake;

  /// Each Party slot's unfold (0 silhouette .. 1 coloured fighter), and the paper scraps when someone joins.
  final List<double> joined = List.filled(4, 0);
  final List<bool> _wasJoined = List.filled(4, false);
  final scraps = PaperScraps();

  static const _sweepScreens = {Screen.title, Screen.mainMenu, Screen.settings, Screen.leaderboard, Screen.howToPlay, Screen.join, Screen.results};

  /// Move on [dt]; [calm]: nothing slides or sweeps (everything at its end at once).
  void update(double dt, ScreenFlow flow, {required bool calm}) {
    time += dt;
    sinceChoice += dt;
    sinceShake += dt;
    final shake = flow.settings.valueOf(SettingItem.shake);
    if (_lastShake != null && shake != _lastShake) sinceShake = 0;
    _lastShake = shake;
    final choice = switch (flow.screen) {
      Screen.mainMenu => flow.menuChoice,
      Screen.paused => flow.pauseChoice,
      Screen.results => flow.resultsChoice,
      Screen.settings => flow.settingsChoice,
      _ => null,
    };
    if (choice != _lastChoice) {
      _lastChoice = choice;
      sinceChoice = 0;
    }
    final screen = flow.screen;
    if (screen != _lastScreen) {
      final from = _lastScreen;
      _lastScreen = screen;
      final over = flow.settingsOverMatch || screen == Screen.paused;
      if (!calm && from != null && _sweepScreens.contains(from) && _sweepScreens.contains(screen) && !over) sweepAt = 0;
      _slide.clear();
    }
    final s = sweepAt;
    if (s != null) sweepAt = s + dt >= MenuTiming.sweep ? null : s + dt;
    if (calm) sweepAt = null;
    // The settings' bars pop up or down one at a time.
    for (final item in SettingItem.values) {
      final value = flow.settings.valueOf(item), row = bars[item.index];
      for (var q = 0; q < row.length; q++) {
        final want = q < value ? 1.0 : 0.0;
        row[q] = calm ? want : (row[q] + (want - row[q]).sign * min((want - row[q]).abs(), dt / MenuTiming.bar));
      }
    }
    scraps.update(dt);
    for (var i = 0; i < joined.length; i++) {
      final now = flow.party.slots[i].joined;
      if (now && !_wasJoined[i] && !calm && flow.screen == Screen.join) {
        scraps.burst(MenuLayout.partyCard(i).center + const Offset(0, 40), roster[i].colour);
      }
      _wasJoined[i] = now;
      final want = now ? 1.0 : 0.0;
      joined[i] = calm ? want : (joined[i] + (want - joined[i]).sign * min((want - joined[i]).abs(), dt / MenuTiming.joinUnfold));
    }
  }

  /// How far strip [id] has slid towards being chosen ([chosen]), eased over about [MenuTiming.slide].
  double slide(Object id, bool chosen, double dt, {required bool calm}) {
    final now = _slide[id] ?? (chosen ? 1.0 : 0.0), want = chosen ? 1.0 : 0.0;
    final next = calm ? want : now + (want - now) * min(1.0, dt / MenuTiming.slide * 2.2);
    _slide[id] = next;
    return next;
  }

  /// Forget the screens' movements (the menu was left).
  void reset() {
    _slide.clear();
    sweepAt = null;
    scraps.clear();
  }
}

/// The menus' drawing and buttons.
class MenuScreens {
  MenuScreens(this.game);
  final FighterGame game;

  ScreenFlow get flow => game.flow;
  MenuMotion get motion => game.menuMotion;
  bool get calm => game.menuCalm;
  double _dt = 0;

  // --- The buttons on the screen showing (the same rectangles as the drawing) ---

  List<MenuHit> hits() {
    final f = flow, out = <MenuHit>[];
    void back() => out.add(MenuHit('back', MenuLayout.touch(MenuLayout.back, right: 10), choose: () => f.handleKey(FlowKey.back)));
    switch (f.screen) {
      case Screen.title:
        out.add(MenuHit('title', const Rect.fromLTWH(0, 0, 1280, 720), choose: () => f.handleKey(FlowKey.choose)));
      case Screen.mainMenu:
        for (final item in MenuItem.values) {
          out.add(MenuHit(item, MenuLayout.touch(MenuLayout.menuStrip(item.index)), choose: () => game.chooseFromMenu(item), highlight: () => f.pointAt(item)));
        }
      case Screen.settings:
        for (final item in SettingItem.values) {
          final r = MenuLayout.settingsRow(item.index), line = SettingsLine.values[item.index];
          out.add(MenuHit(line, MenuLayout.touch(r, right: 0), choose: () => f.pointSetting(item, 1, wrap: true), highlight: () => f.pointAt(line)));
          for (final (x, step) in [(MenuLayout.settingsLeftArrowX, -1), (MenuLayout.settingsRightArrowX, 1)]) {
            out.add(MenuHit(('arrow', item, step), Rect.fromLTWH(x - MenuLayout.arrowHitWidth / 2, r.top - 6, MenuLayout.arrowHitWidth, 82),
                choose: () => f.pointSetting(item, step), highlight: () => f.pointAt(line)));
          }
        }
        out.add(MenuHit(SettingsLine.reset, MenuLayout.touch(MenuLayout.settingsReset, right: 10), choose: () => f.pointChoose(SettingsLine.reset), highlight: () => f.pointAt(SettingsLine.reset)));
        out.add(MenuHit(SettingsLine.back, MenuLayout.touch(MenuLayout.settingsBack, right: 0), choose: () => f.pointChoose(SettingsLine.back), highlight: () => f.pointAt(SettingsLine.back)));
      case Screen.leaderboard:
        back();
      case Screen.howToPlay:
        out.add(MenuHit('page-left', MenuLayout.howToLeft, choose: () => f.handleKey(FlowKey.left)));
        out.add(MenuHit('page-right', MenuLayout.howToRight, choose: () => f.handleKey(FlowKey.right)));
        back();
      case Screen.join:
        if (f.party.canStart) out.add(MenuHit('start', MenuLayout.touch(MenuLayout.partyStart, right: 10), choose: f.pointPartyStart));
        back();
      case Screen.paused:
        for (final item in PauseItem.values) {
          out.add(MenuHit(item, MenuLayout.touch(MenuLayout.pauseStrip(item.index), right: 10), choose: () => game.chooseFromPause(item), highlight: () => f.pointAt(item)));
        }
      case Screen.results:
        if (game.match.mode == GameMode.party) {
          out.add(MenuHit('next', MenuLayout.touch(MenuLayout.resultsStrip(0), right: 10), choose: () => f.handleKey(FlowKey.choose)));
          out.add(MenuHit('menu', MenuLayout.touch(MenuLayout.resultsStrip(1), right: 10), choose: () => f.handleKey(FlowKey.back)));
        } else {
          for (final item in ResultsItem.values) {
            out.add(MenuHit(item, MenuLayout.touch(MenuLayout.resultsStrip(item.index), right: 10), choose: () => game.chooseFromResults(item), highlight: () => f.pointAt(item)));
          }
        }
      case Screen.initials:
        for (var i = 0; i < InitialsEntry.length; i++) {
          final x = MenuLayout.initialX(i);
          out.add(MenuHit(('up', i), Rect.fromLTWH(x - 60, MenuLayout.initialUpY - 44, 120, 88), choose: () => f.pointInitial(i, 1)));
          out.add(MenuHit(('letter', i), MenuLayout.initialCard(i), choose: () => f.pointInitial(i, 0)));
          out.add(MenuHit(('down', i), Rect.fromLTWH(x - 60, MenuLayout.initialDownY - 44, 120, 88), choose: () => f.pointInitial(i, -1)));
        }
        out.add(MenuHit('ok', MenuLayout.touch(MenuLayout.initialsOk, right: 10), choose: f.pointInitialsOk));
        back();
      case Screen.stillThere:
        out.add(MenuHit('still', const Rect.fromLTWH(0, 0, 1280, 720), choose: () => f.handleKey(FlowKey.choose)));
      case Screen.playing:
      case Screen.controls:
        break; // (in a fight the menu pointer does nothing)
    }
    return out;
  }

  // --- Drawing ---

  bool _pressed(Object id) => game.menuPointer.isPressed(id);

  /// A strip that is button [id], [chosen] now, [i]th on its screen (for the unfolding), with [label].
  void _strip(Canvas canvas, Object id, Rect r, int i, bool chosen, String label, {double size = 34, bool center = false, double delay = 0.05}) {
    final open = calm ? 1.0 : MenuArt.overshoot((flow.screenAge - delay - i * MenuTiming.unfoldStagger) / MenuTiming.unfold);
    final s = motion.slide(id, chosen, _dt, calm: calm);
    final down = _pressed(id) ? MenuTiming.pressDown : 0.0;
    final glint = chosen && !calm && motion.sinceChoice < MenuTiming.glint && flow.screenAge > 0.3 ? motion.sinceChoice / MenuTiming.glint : -1.0;
    MenuArt.strip(canvas, r.shift(Offset(s * MenuTiming.slideBy, down)), chosen: chosen, open: open, label: label, labelSize: size, glint: glint, center: center);
  }

  /// The BACK button with its chip: [Esc] after the keyboard, the controller's back button after a controller, none
  /// after a touch.
  void _back(Canvas canvas) {
    final down = _pressed('back') ? MenuTiming.pressDown : 0.0, r = MenuLayout.back.shift(Offset(0, down));
    MenuArt.strip(canvas, r, chosen: false);
    MenuText.draw(canvas, 'BACK', Offset(r.left + 22, r.center.dy + 1), 24, MenuColours.cream);
    final chip = switch (game.lastInput) {
      InputKind.touch => null,
      InputKind.pad => KeyChips.label('Circle', game.pads.style),
      _ => 'Esc',
    };
    if (chip != null) MenuArt.chip(canvas, chip, Offset(r.left + 92, r.center.dy + 1), size: 16);
  }

  void render(Canvas canvas, double dt) {
    _dt = dt;
    final f = flow;
    switch (f.screen) {
      case Screen.title:
        _title(canvas);
      case Screen.mainMenu:
        _mainMenu(canvas);
      case Screen.settings:
        _settings(canvas);
      case Screen.leaderboard:
        _scores(canvas);
      case Screen.join:
        _party(canvas);
      case Screen.paused:
        _pause(canvas);
      case Screen.stillThere:
        _stillThere(canvas);
      case Screen.initials:
        _initials(canvas);
      case Screen.howToPlay:
        _howToChrome(canvas);
      case Screen.results:
        _resultsChoices(canvas);
      case Screen.playing:
      case Screen.controls:
        break;
    }
    final sweep = motion.sweepAt;
    if (sweep != null) MenuArt.sweep(canvas, sweep / MenuTiming.sweep);
  }

  /// The menus' background: a moving night scene of classic origami (still when [calm]: SCREEN SHAKE OFF). [bank]: its
  /// near bank with the flowers and animals too (the main menu puts those on its stage instead).
  void backdrop(Canvas canvas, {bool bank = true}) => OrigamiBackdrop.draw(canvas, motion.time, calm: calm, bank: bank);

  void _title(Canvas canvas) {
    MenuArt.logo(canvas, MenuLayout.titleLogo, MenuLayout.titleLogoSize, centred: true, open: calm ? 99 : flow.screenAge);
    final float = calm ? 0.0 : sin(motion.time * 3) * MenuTiming.promptFloat;
    final r = MenuLayout.titlePrompt.shift(Offset(0, float));
    MenuArt.strip(canvas, r, chosen: true, open: calm ? 1 : MenuArt.overshoot((flow.screenAge - 0.4) / 0.25));
    if (calm || flow.screenAge > 0.6) {
      MenuText.draw(canvas, game.lastInput == InputKind.touch ? 'TAP TO PLAY' : 'PRESS ANY KEY', r.center + const Offset(0, 1), 20, MenuColours.ink, align: 0.5);
    }
  }

  void _mainMenu(Canvas canvas) {
    backdrop(canvas, bank: false);
    MenuArt.stageFloor(canvas);
    OrigamiBackdrop.stageLife(canvas, motion.time, MenuLayout.stageLeft, MenuLayout.stageFloorY, calm: calm); // (behind the fighters)
    _stage(canvas, flow.menuChoice);
    MenuArt.logo(canvas, MenuLayout.menuLogo, MenuLayout.menuLogoSize, open: calm ? 99 : flow.screenAge);
    for (final item in MenuItem.values) {
      _strip(canvas, item, MenuLayout.menuStrip(item.index), item.index, item == flow.menuChoice, item.label);
    }
    MenuText.draw(canvas, flow.menuChoice.help, MenuLayout.menuHelp, 25, MenuColours.white, align: 0.5);
    if (game.menuMessageLeft > 0) {
      // 2 PLAYERS or PARTY 2-4 chosen by touch with no controller: they need a keyboard or controllers.
      MenuArt.strip(canvas, const Rect.fromLTWH(720, 18, 440, 52), chosen: true);
      MenuText.draw(canvas, FighterGame.needsKeysMessage, const Offset(940, 45), 23, MenuColours.ink, align: 0.5);
    }
    final padHint = game.pads.hint; // "Controller 1 connected", for a few seconds
    if (padHint.isNotEmpty) MenuText.draw(canvas, padHint, const Offset(920, 680), 18, MenuColours.grey, align: 0.5);
  }

  // --- The main menu's stage ---

  static final Map<int, Paint> _silhouettes = {};

  /// A dark fighter's layer box, in the fighter's own coordinates (its body from (0, 0) to [size]): the body with room
  /// around it for a punch, a swing, a jump's pose or a shove, so nothing is cut off, but far smaller than the screen.
  static Rect layerBox(Vector2 size) => Rect.fromLTRB(-Fighter.stickReach, -size.y / 2, size.x + Fighter.stickReach, size.y + 30);

  /// Fighter [f] standing with its feet at [feet], [scale] times its size, facing right or not; drawn as a flat
  /// silhouette in [dark] if given.
  void _fighter(Canvas canvas, Fighter f, Offset feet, double scale, {bool right = true, Color? dark}) {
    f.facingRight = right;
    final i = game.stageFighters.indexOf(f);
    if (i >= 0) feet -= Offset(0, game.stageScenes.lift[i] * scale); // (a jump on the stage)
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.scale(scale);
    canvas.translate(-f.size.x / 2, -f.size.y);
    if (dark != null) {
      // (A layer only as big as the fighter's box, not the whole screen: three of these every frame.)
      canvas.saveLayer(layerBox(f.size), _silhouettes.putIfAbsent(dark.toARGB32(), () => Paint()..colorFilter = ColorFilter.mode(dark, BlendMode.srcIn)));
    }
    f.render(canvas);
    if (dark != null) canvas.restore();
    canvas.restore();
  }

  /// The picture for the chosen item (its scene comes from the stage fighters' own moves, see FighterGame).
  void _stage(Canvas canvas, MenuItem item) {
    final a = calm ? 1.0 : MenuArt.ease(motion.sinceChoice / MenuTiming.stageIn);
    canvas.save();
    canvas.translate((1 - a) * MenuTiming.stageSlide, 0);
    MenuArt.faded(canvas, a, () {
      const y = MenuLayout.stageFloorY, size = MenuLayout.stageFighterSize; // (1 PLAYER, 2 PLAYERS and PARTY 2-4: one size)
      final fs = game.stageFighters;
      switch (item) {
        case MenuItem.survival:
          for (var i = 3; i >= 1; i--) {
            _fighter(canvas, fs[1], Offset(906 + i * 76.0, y), size - i * .12, right: false, dark: const [Color(0x00000000), Color(0xFF3A2530), Color(0xFF2A2230), Color(0xFF1D2433)][i]);
          }
          _fighter(canvas, fs[4], const Offset(906, y), size, right: false); // (the first Ember: its own fighter, it gets hit)
          _fighter(canvas, fs[0], const Offset(707, y), size);
        case MenuItem.twoPlayer:
          _fighter(canvas, fs[1], const Offset(1012, y), size, right: false);
          _fighter(canvas, fs[0], const Offset(828, y), size);
        case MenuItem.party:
          const order = [0, 2, 3, 1]; // Prism, Moss, Violet, Ember
          for (var i = 0; i < order.length; i++) {
            _fighter(canvas, fs[order[i]], Offset(665 + i * 165.0, y), size, right: i < 2);
          }
        case MenuItem.howToPlay:
          _fighter(canvas, fs[0], const Offset(880, y), 2.05);
          final (name, keys, pad, touch) = game.stageMove;
          final w = MenuText.draw(canvas, name, const Offset(1040, 330), 38, MenuColours.white);
          final chip = switch (game.lastInput) {
            InputKind.touch => touch,
            InputKind.pad => pad,
            _ => keys,
          };
          if (chip.isNotEmpty && game.lastInput != InputKind.touch) MenuArt.chip(canvas, chip, Offset(1056 + w, 330), colour: const Color(0xFF6EC1EE));
        case MenuItem.leaderboard:
          _podium(canvas, y);
        case MenuItem.settings:
          MenuArt.gear(canvas, const Offset(920, 400), calm ? 0 : motion.time * 0.35);
      }
    });
    canvas.restore();
  }

  /// HIGH SCORES' picture: a three-step paper podium with the real top 3, the crown over first place; the steps rise
  /// one after the other, then the crown drops on. No scores yet: an empty podium and "Be the first!".
  void _podium(Canvas canvas, double y) {
    final top = game.leaderboard.entries;
    final t = calm ? 9.0 : motion.sinceChoice;
    for (final (order, rank, x, h, col) in const [(0, 1, 820.0, 150.0, Color(0xFFCDBB92)), (1, 0, 920.0, 220.0, Color(0xFFF3E9D2)), (2, 2, 1020.0, 110.0, Color(0xFFA8966C))]) {
      final grow = MenuArt.overshoot((t - order * 0.2) / 0.2), hh = h * grow;
      if (hh <= 0) continue;
      final r = Rect.fromLTRB(x - 48, y - hh, x + 48, y);
      MenuArt.card(canvas, r, col, col, foldSize: 0, shadow: false);
      canvas.drawRect(Rect.fromLTRB(x + 18, y - hh, x + 48, y), _shade);
      if (grow >= 1 && rank < top.length) {
        MenuText.draw(canvas, top[rank].initials, Offset(x, y - h + 34), 30, MenuColours.ink, align: 0.5);
        MenuText.draw(canvas, '${top[rank].beaten}', Offset(x, y - h + 72), 30, MenuColours.ink, align: 0.5);
      }
    }
    final drop = MenuArt.overshoot((t - 0.6) / 0.3);
    if (drop > 0) MenuArt.crown(canvas, Offset(920, y - 262 - (1 - drop) * 60), 34);
    if (top.isEmpty) MenuText.draw(canvas, 'Be the first!', Offset(920, y - 320), 30, MenuColours.white, align: 0.5);
  }

  static final Paint _shade = Paint()..color = const Color(0x22000000);

  // --- SETTINGS ---

  void _settings(Canvas canvas) {
    if (flow.settingsOverMatch) {
      MenuArt.fillView(canvas, MenuColours.veil); // (the frozen fight behind, under a dark veil)
    } else {
      backdrop(canvas);
    }
    MenuText.draw(canvas, 'SETTINGS', const Offset(640, 74), 56, MenuColours.white, align: 0.5, bold: true, display: true);
    for (final item in SettingItem.values) {
      final line = SettingsLine.values[item.index], on = flow.settingsChoice == line, r0 = MenuLayout.settingsRow(item.index);
      // SCREEN SHAKE just changed: its strip shakes a little at the new level.
      var r = r0;
      if (item == SettingItem.shake && !calm && motion.sinceShake < 0.4) {
        final k = (1 - motion.sinceShake / 0.4) * game.fx.level.factor * 5;
        r = r0.shift(Offset(sin(motion.time * 70) * k, cos(motion.time * 55) * k * 0.6));
      }
      _strip(canvas, line, r, item.index, on, item.label, size: 30);
      final open = calm ? 1.0 : MenuArt.overshoot((flow.screenAge - 0.05 - item.index * MenuTiming.unfoldStagger) / MenuTiming.unfold);
      if (open < 0.9) continue;
      final colour = on ? MenuColours.ink : MenuColours.cream, value = flow.settings.valueOf(item), n = item.choices.length;
      final dx = motion.slide(line, on, 0, calm: calm) * MenuTiming.slideBy, y = r.center.dy;
      MenuArt.arrow(canvas, Offset(MenuLayout.settingsLeftArrowX + dx, y), -1, colour, enabled: value > 0);
      MenuArt.arrow(canvas, Offset(MenuLayout.settingsRightArrowX + dx, y), 1, colour, enabled: value < n - 1);
      MenuArt.bars(canvas, Offset(MenuLayout.settingsBarsX + dx, r.top + 52), value, n, on, shown: motion.bars[item.index]);
      MenuText.draw(canvas, item.choices[value], Offset(MenuLayout.settingsValueX + dx, y + 1), 26, colour, align: 0.5);
    }
    _strip(canvas, SettingsLine.reset, MenuLayout.settingsReset, 4, flow.settingsChoice == SettingsLine.reset, 'RESET SETTINGS', size: 28);
    _strip(canvas, SettingsLine.back, MenuLayout.settingsBack, 5, flow.settingsChoice == SettingsLine.back, 'BACK', size: 28);
    MenuText.draw(canvas, ScreenFlow.settingsHelp(flow.settingsChoice, touch: game.lastInput == InputKind.touch), MenuLayout.settingsHelp, 25, MenuColours.white, align: 0.5);
  }

  // --- HIGH SCORES ---

  void _scores(Canvas canvas) {
    backdrop(canvas);
    MenuText.draw(canvas, 'HIGH SCORES', const Offset(640, 66), 56, MenuColours.white, align: 0.5, bold: true, display: true);
    MenuText.draw(canvas, 'Survival: fighters beaten in one run', const Offset(640, 112), 24, MenuColours.grey, align: 0.5);
    final rows = game.leaderboard.entries;
    for (var i = 0; i < rows.length && i < 10; i++) {
      final r = MenuLayout.scoreRow(i), first = i == 0;
      final open = calm ? 1.0 : MenuArt.overshoot((flow.screenAge - 0.05 - i * MenuTiming.rowStagger) / 0.2);
      MenuArt.strip(canvas, r, chosen: first, open: open);
      if (open < 0.9) continue;
      final z = first ? 38.0 : 26.0, y = r.center.dy + 1;
      MenuText.draw(canvas, '${i + 1}', Offset(first ? 440 : 430, y), z, first ? MenuColours.ink : MenuColours.grey, align: 0.5);
      MenuText.draw(canvas, rows[i].initials, Offset(first ? 490 : 480, y), z, first ? MenuColours.ink : MenuColours.white);
      MenuText.draw(canvas, '${rows[i].beaten}', Offset(first ? 880 : 850, y), z, first ? MenuColours.ink : MenuColours.white, align: 1);
      if (first) MenuArt.crown(canvas, Offset(392, y), 18);
    }
    if (rows.isEmpty) MenuText.draw(canvas, 'No runs yet: play 1 PLAYER and be the first!', const Offset(640, 300), 28, MenuColours.white, align: 0.5);
    final streak = game.match.streak.bestText;
    if (streak.isNotEmpty) MenuText.draw(canvas, streak, const Offset(640, 668), 22, MenuColours.grey, align: 0.5);
    _back(canvas);
  }

  // --- PARTY 2-4 ---

  void _party(Canvas canvas) {
    backdrop(canvas);
    final party = flow.party;
    MenuText.draw(canvas, 'PARTY 2-4', const Offset(640, 62), 56, MenuColours.white, align: 0.5, bold: true, display: true);
    _joinHint(canvas, party);
    for (var i = 0; i < party.slots.length; i++) {
      final slot = party.slots[i], r = roster[i], card = MenuLayout.partyCard(i), k = motion.joined[i];
      final dark = Color.lerp(const Color(0xFF132031), Color.lerp(r.palette.dark, MenuColours.background, 0.62), k)!;
      MenuArt.card(canvas, card, dark, Color.lerp(MenuColours.paper, r.palette.dark, k)!, foldSize: 30);
      // The name in one of two colours (empty, joined), switching half way through the unfold: every colour's text is
      // laid out once and kept, so a colour changing every frame would keep adding more.
      MenuText.draw(canvas, r.name, Offset(card.center.dx, card.top + 42), 34, k >= 0.5 ? r.colour : Color.lerp(r.colour, MenuColours.background, 0.45)!, align: 0.5);
      final f = game.joinFighters[i], feet = Offset(card.center.dx, card.top + 330);
      if (k < 1) _fighter(canvas, f, feet, 1.4, right: i < 2, dark: const Color(0xFF1C2D42));
      if (k > 0) {
        canvas.save();
        canvas.translate(feet.dx, feet.dy);
        canvas.scale(1, max(0.02, k)); // (unfolding up from its feet)
        canvas.translate(-feet.dx, -feet.dy);
        _fighter(canvas, f, feet, 1.4, right: i < 2);
        canvas.restore();
      }
      final src = slot.source;
      if (src != null) {
        final what = src.isPad ? 'Controller ${src.pad + 1}' : (src.kind == SourceKind.keysA ? 'Left keys' : 'Right keys');
        MenuText.draw(canvas, what, Offset(card.center.dx, card.top + 368), 24, MenuColours.cream, align: 0.5);
        MenuText.draw(canvas, src.isPad ? '${KeyChips.label('R1', game.pads.styleOf(src.pad))} to leave' : 'Block to leave', Offset(card.center.dx, card.top + 416), 20, MenuColours.grey, align: 0.5);
      } else {
        MenuText.draw(canvas, 'Empty', Offset(card.center.dx, card.top + 368), 24, MenuColours.grey, align: 0.5);
      }
    }
    motion.scraps.draw(canvas);
    final countdown = party.countdownText;
    if (countdown.isNotEmpty) {
      MenuText.draw(canvas, countdown, const Offset(640, 616), 44, const Color(0xFFFFD23F), align: 0.5, bold: true);
    } else if (party.joinedCount == 1) {
      MenuText.draw(canvas, 'Waiting for one more player', const Offset(640, 664), 26, MenuColours.cream, align: 0.5);
    }
    if (party.canStart && countdown.isEmpty) {
      final down = _pressed('start') ? MenuTiming.pressDown : 0.0;
      MenuArt.strip(canvas, MenuLayout.partyStart.shift(Offset(0, down)), chosen: true, label: 'START', labelSize: 28, center: true);
    }
    _back(canvas);
  }

  /// Under PARTY 2-4: how to join, with the real buttons as chips ("Press [F] or [,] to join", and a connected
  /// controller's attack button); once two are in, how to start.
  void _joinHint(Canvas canvas, PartyJoin party) {
    if (party.canStart) {
      MenuText.draw(canvas, 'Press Enter or a controller\'s ${KeyChips.label('Options', game.pads.style)} to fight, or START below', const Offset(640, 110), 25, MenuColours.grey, align: 0.5);
      return;
    }
    final parts = <String>['Press', '[F]', 'or', '[,]', if (game.pads.frames.isNotEmpty) ...['or', '[${KeyChips.label('Square', game.pads.style)}]'], 'to join'];
    var total = 0.0;
    for (final p in parts) {
      total += (p.startsWith('[') ? max(28.0, MenuText.width(p.substring(1, p.length - 1), 18) + 14) : MenuText.width(p, 25)) + 8;
    }
    var x = 640 - total / 2;
    for (final p in parts) {
      if (p.startsWith('[')) {
        x += MenuArt.chip(canvas, p.substring(1, p.length - 1), Offset(x, 110), colour: MenuColours.cream) + 8;
      } else {
        x += MenuText.draw(canvas, p, Offset(x, 110), 25, MenuColours.grey) + 8;
      }
    }
  }

  // --- Pause, Still there?, results, initials, How to Play ---

  void _pause(Canvas canvas) {
    MenuArt.fillView(canvas, const Color(0x99050A10));
    final u = calm ? 1.0 : MenuArt.overshoot(flow.screenAge / MenuTiming.pauseOpen);
    final c = MenuLayout.pauseCard, h = c.height * max(0.02, u);
    MenuArt.card(canvas, Rect.fromCenter(center: c.center, width: c.width, height: h), const Color(0xFF132235), MenuColours.paperLight);
    if (u < 0.9) return;
    MenuText.draw(canvas, 'PAUSED', const Offset(640, 166), 54, MenuColours.white, align: 0.5, bold: true, display: true);
    for (final item in PauseItem.values) {
      _strip(canvas, item, MenuLayout.pauseStrip(item.index), item.index, item == flow.pauseChoice, ScreenFlow.pauseLabels[item]!, size: 31, delay: 0);
    }
  }

  void _stillThere(Canvas canvas) {
    MenuArt.fillView(canvas, const Color(0x99050A10));
    MenuArt.card(canvas, Rect.fromCenter(center: const Offset(640, 360), width: 620, height: 340), const Color(0xFF132235), MenuColours.paperLight);
    MenuText.draw(canvas, 'STILL THERE?', const Offset(640, 245), 54, MenuColours.white, align: 0.5, bold: true, display: true);
    MenuText.draw(canvas, game.lastInput == InputKind.touch ? 'Tap to keep playing' : 'Press any key to keep playing', const Offset(640, 322), 28, MenuColours.cream, align: 0.5);
    MenuText.draw(canvas, '${flow.stillThereLeft.ceil()}', const Offset(640, 430), 64, const Color(0xFFFFEB3B), align: 0.5, bold: true);
  }

  void _resultsChoices(Canvas canvas) {
    if (game.match.mode == GameMode.party) {
      _strip(canvas, 'next', MenuLayout.resultsStrip(0), 0, true, 'NEXT MATCH', size: 30, delay: 0.3);
      _strip(canvas, 'menu', MenuLayout.resultsStrip(1), 1, false, 'MAIN MENU', size: 30, delay: 0.3);
      return;
    }
    for (final item in ResultsItem.values) {
      _strip(canvas, item, MenuLayout.resultsStrip(item.index), item.index, item == flow.resultsChoice, ScreenFlow.resultsLabels[item]!, size: 30, delay: 0.3);
    }
  }

  void _initials(Canvas canvas) {
    backdrop(canvas);
    final e = flow.entry!;
    MenuText.draw(canvas, 'NEW HIGH SCORE!', const Offset(640, 82), 62, const Color(0xFF6EC1EE), align: 0.5, bold: true, display: true);
    final n = game.match.run.beaten;
    MenuText.draw(canvas, 'You beat $n ${n == 1 ? 'fighter' : 'fighters'}', const Offset(640, 142), 32, MenuColours.white, align: 0.5);
    for (var i = 0; i < InitialsEntry.length; i++) {
      final on = i == e.position && !e.done, r = MenuLayout.initialCard(i), x = MenuLayout.initialX(i);
      MenuArt.card(canvas, r, on ? MenuColours.cream : MenuColours.paper, on ? MenuColours.creamFold : MenuColours.paperLight, foldSize: 18, shadow: false);
      MenuText.draw(canvas, e.letter(i), Offset(x, r.center.dy + 4), 110, on ? MenuColours.ink : MenuColours.cream, align: 0.5, bold: true);
      final arrows = on ? MenuColours.cream : const Color(0xFF4B6480);
      MenuArt.upDown(canvas, Offset(x, MenuLayout.initialUpY), -1, arrows);
      MenuArt.upDown(canvas, Offset(x, MenuLayout.initialDownY), 1, arrows);
    }
    final down = _pressed('ok') ? MenuTiming.pressDown : 0.0;
    MenuArt.strip(canvas, MenuLayout.initialsOk.shift(Offset(0, down)), chosen: true, label: 'OK', labelSize: 34, center: true);
    _back(canvas);
  }

  /// How to Play keeps its pages and cards: only the BACK button and clickable page arrows are new.
  void _howToChrome(Canvas canvas) {
    for (final (r, dir) in [(MenuLayout.howToLeft, -1), (MenuLayout.howToRight, 1)]) {
      final down = _pressed(dir < 0 ? 'page-left' : 'page-right') ? MenuTiming.pressDown : 0.0;
      MenuArt.arrow(canvas, r.center + Offset(0, down), dir, MenuColours.cream, size: 1.3);
    }
    _back(canvas);
  }
}

/// What a stage fighter is acting out.
enum StageAct { idle, punch, block, hurt, jump, dash }

/// The main menu's little scenes (drawing only: no match, no hit rules, no sounds, no knockouts): the stage fighters'
/// poses set over time, from the fighters' own poses and springs.
class StageScenes {
  StageScenes(this.fighters, {Random? random}) : _random = random ?? Random();

  final List<Fighter> fighters;
  final Random _random;

  // --- Tuning numbers ---
  static const double punchWindup = 0.12, punchActive = 0.1, punchRecovery = 0.25;
  static const double blockTime = 0.5, hurtTime = 0.45, jumpTime = 0.6, jumpHeight = 70, dashTime = 0.3;
  static const double onePlayerEvery = 1.3, twoPlayersEvery = 1.5, partyEvery = 0.7, howToEvery = 1.5;
  static const double hitDelay = 0.11; // the hit lands this long after the punch starts

  final List<StageAct> _act = List.filled(5, StageAct.idle);
  final List<double> _t = List.filled(5, 0);

  /// How high each fighter is lifted off the floor now (a jump), in stage pixels at scale 1.
  final List<double> lift = List.filled(5, 0);

  MenuItem? _item;
  double _next = 0.6, _pendingHit = -1;
  int _pendingVictim = -1;

  /// HOW TO PLAY's move now (0 PUNCH, 1 BLOCK, 2 JUMP, 3 DASH).
  int howToMove = 0;

  /// Move the scene for [item] on by [dt]; [calm]: everyone stands in guard.
  void update(double dt, MenuItem item, {required bool calm}) {
    if (item != _item || calm) {
      _item = item;
      _next = 0.6;
      howToMove = 0;
      for (var i = 0; i < _act.length; i++) {
        _set(i, StageAct.idle);
      }
      if (calm) return;
    }
    for (var i = 0; i < _act.length; i++) {
      _t[i] += dt;
      _step(i);
    }
    if (_pendingHit >= 0) {
      _pendingHit -= dt;
      if (_pendingHit < 0) _set(_pendingVictim, StageAct.hurt);
    }
    _next -= dt;
    if (_next > 0) return;
    switch (item) {
      case MenuItem.survival:
        _next = onePlayerEvery;
        _set(0, StageAct.punch);
        _hitLater(4); // the first Ember whips back, and recovers
      case MenuItem.twoPlayer:
        _next = twoPlayersEvery;
        final a = _random.nextBool() ? 0 : 1, b = 1 - a;
        _set(a, StageAct.punch);
        if (_random.nextDouble() < 0.6) {
          _set(b, StageAct.block);
        } else {
          _hitLater(b);
        }
      case MenuItem.party:
        _next = partyEvery;
        final who = const [0, 2, 3, 1][_random.nextInt(4)];
        _set(who, _random.nextDouble() < 0.4 ? StageAct.jump : StageAct.punch);
      case MenuItem.howToPlay:
        _next = howToEvery;
        howToMove = (howToMove + 1) % 4;
        _set(0, const [StageAct.punch, StageAct.block, StageAct.jump, StageAct.dash][howToMove]);
      case MenuItem.leaderboard:
      case MenuItem.settings:
        _next = 0.5;
    }
  }

  void _hitLater(int victim) {
    _pendingHit = hitDelay;
    _pendingVictim = victim;
  }

  void _set(int i, StageAct a) {
    _act[i] = a;
    _t[i] = 0;
    _step(i);
  }

  /// Fighter [i]'s pose for its act, [_t] seconds in.
  void _step(int i) {
    final f = fighters[i], t = _t[i];
    switch (_act[i]) {
      case StageAct.idle:
        f
          ..state = FighterState.idle
          ..attackPhase = null
          ..sinceShoved = double.infinity
          ..stageAir(false);
        lift[i] = 0;
      case StageAct.punch:
        if (t < punchWindup) {
          f
            ..state = FighterState.attacking
            ..attackPhase = AttackPhase.windup;
        } else if (t < punchWindup + punchActive) {
          f.attackPhase = AttackPhase.active;
        } else if (t < punchWindup + punchActive + punchRecovery) {
          f.attackPhase = AttackPhase.recovery;
        } else {
          _set(i, StageAct.idle);
        }
      case StageAct.block:
        if (t < blockTime) {
          f.state = FighterState.blocking;
        } else {
          _set(i, StageAct.idle);
        }
      case StageAct.hurt:
        if (t < hurtTime) {
          f
            ..state = FighterState.stunned
            ..sinceShoved = t; // (the whip back of a shove)
        } else {
          _set(i, StageAct.idle);
        }
      case StageAct.jump:
        if (t < jumpTime) {
          final u = t / jumpTime;
          lift[i] = jumpHeight * 4 * u * (1 - u);
          f
            ..state = FighterState.jumping
            ..stageAir(true, verticalSpeed: Fighter.jumpSpeed * (2 * u - 1));
        } else {
          _set(i, StageAct.idle);
        }
      case StageAct.dash:
        if (t < dashTime) {
          f.state = FighterState.dashing;
        } else {
          _set(i, StageAct.idle);
        }
    }
  }

  /// Everyone back in guard (the menu was left).
  void reset() {
    _item = null;
    _pendingHit = -1;
    for (var i = 0; i < _act.length; i++) {
      _set(i, StageAct.idle);
    }
  }
}

/// A few paper scraps in a fighter's colour (PARTY 2-4: someone joined). A fixed pool: nothing grows.
class PaperScraps {
  static const int count = 32;
  final List<double> _x = List.filled(count, 0), _y = List.filled(count, 0), _vx = List.filled(count, 0), _vy = List.filled(count, 0);
  final List<double> _age = List.filled(count, 99), _spin = List.filled(count, 0);
  final List<int> _colour = List.filled(count, 0);
  final Random _random = Random(5);
  int _nextSlot = 0;
  static const double life = 0.7;

  /// Scraps burst from [at] in [colour].
  void burst(Offset at, Color colour, {int n = 8}) {
    for (var k = 0; k < n; k++) {
      final i = _nextSlot;
      _nextSlot = (_nextSlot + 1) % count;
      final a = _random.nextDouble() * 2 * pi, v = 120 + _random.nextDouble() * 160;
      _x[i] = at.dx;
      _y[i] = at.dy;
      _vx[i] = cos(a) * v;
      _vy[i] = sin(a) * v - 120;
      _age[i] = 0;
      _spin[i] = _random.nextDouble() * 6;
      _colour[i] = colour.toARGB32();
    }
  }

  void update(double dt) {
    for (var i = 0; i < count; i++) {
      if (_age[i] >= life) continue;
      _age[i] += dt;
      _x[i] += _vx[i] * dt;
      _y[i] += _vy[i] * dt;
      _vy[i] += 600 * dt;
    }
  }

  static final Paint _paint = Paint();
  static final Path _path = Path();

  void draw(Canvas canvas) {
    for (var i = 0; i < count; i++) {
      final a = _age[i];
      if (a >= life) continue;
      canvas.save();
      canvas.translate(_x[i], _y[i]);
      canvas.rotate(_spin[i] + a * 9);
      _path
        ..reset()
        ..addPolygon(const [Offset(-6, -5), Offset(7, 0), Offset(-4, 6)], true);
      canvas.drawPath(_path, _paint..color = Color(_colour[i]).withValues(alpha: 1 - a / life));
      canvas.restore();
    }
  }

  /// Scraps flying now (the tests).
  int get flying => [for (final a in _age) if (a < life) a].length;

  void clear() {
    for (var i = 0; i < count; i++) {
      _age[i] = life;
    }
  }
}
