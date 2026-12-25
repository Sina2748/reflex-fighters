import 'package:reflex_fighters/game/screens.dart';

/// On the main menu, move the highlight to [item] with Up / Down (as a person would: each press is a real key) and,
/// unless [choose] is false, choose it. The menu's guard after it appears must be over (the tests wait for it).
void pickMenu(ScreenFlow flow, MenuItem item, {bool choose = true}) {
  if (flow.screen != Screen.mainMenu) throw StateError('pickMenu: not on the main menu but on ${flow.screen}');
  if (flow.ignoringKeys) throw StateError('pickMenu: the main menu still ignores keys (wait out its guard first)');
  final n = MenuItem.values.length;
  final down = (item.index - flow.menuChoice.index) % n, up = (flow.menuChoice.index - item.index) % n;
  for (var i = 0; i < (down <= up ? down : up); i++) {
    flow.handleKey(down <= up ? FlowKey.down : FlowKey.up);
  }
  if (flow.menuChoice != item) throw StateError('pickMenu: could not reach $item');
  if (choose) flow.handleKey(FlowKey.choose);
}
