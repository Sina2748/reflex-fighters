import 'package:flutter_test/flutter_test.dart';
import 'package:reflex_fighters/game/streak.dart';

void main() {
  test('starts with no streak and no best', () {
    final s = WinStreak();
    expect(s.count, 0);
    expect(s.message, '');
    expect(s.bestText, '');
  });

  test('the streak grows while the same side keeps winning', () {
    final s = WinStreak()..recordWin(1);
    expect(s.message, 'PRISM STAYS ON! Next challenger, step up!');
    s
      ..recordWin(1)
      ..recordWin(1);
    expect(s.side, 1);
    expect(s.count, 3);
    expect(s.message, 'PRISM: 3 WINS IN A ROW!');
  });

  test('when the other side wins, their streak starts at 1', () {
    final s = WinStreak()
      ..recordWin(1)
      ..recordWin(1)
      ..recordWin(2);
    expect(s.side, 2);
    expect(s.count, 1);
    expect(s.message, 'EMBER STAYS ON! Next challenger, step up!');
  });

  test('ending the streak (players left) keeps the best', () {
    final s = WinStreak()
      ..recordWin(2)
      ..recordWin(2)
      ..end();
    expect(s.side, 0);
    expect(s.count, 0);
    expect(s.message, '');
    expect(s.bestText, 'Best streak: EMBER 2');

    // A new streak after the break starts again from 1.
    s.recordWin(2);
    expect(s.count, 1);
  });

  test('the best is only replaced by a longer streak', () {
    final s = WinStreak()
      ..recordWin(2)
      ..recordWin(2) // EMBER 2
      ..recordWin(1)
      ..recordWin(1); // PRISM ties at 2
    expect(s.bestText, 'Best streak: EMBER 2');
    s.recordWin(1); // PRISM 3
    expect(s.bestText, 'Best streak: PRISM 3');
    s.recordWin(2); // PRISM's streak ends
    expect(s.bestText, 'Best streak: PRISM 3');
  });
}
