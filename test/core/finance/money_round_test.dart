import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/finance/money_round.dart';

void main() {
  test('half sen goes up, like the backend and the web', () {
    expect(roundMoney(12.25 * 0.06), 0.74); // 6% SST on 12.25 = 0.735
    expect(roundMoney(10.5625 * 0.08), 0.85);
    expect(roundMoney(1.005), 1.01);
    expect(roundMoney(3 * 33.335), 100.01);
    expect(roundMoney(12.35 * 4.5), 55.58);
  });

  test('negatives round away from zero, never -0', () {
    expect(roundMoney(-0.735), -0.74);
    expect(roundMoney(-0.004), 0);
    expect(roundMoney(-0.004).isNegative, false);
  });

  test('large amounts stay exact to the sen', () {
    expect(roundMoney(250000.37), 250000.37);
    expect(roundMoney(100000.005), 100000.01);
    expect(roundMoney(1234.56 * 4.4512), 5495.27);
  });

  test('blanks and other sizes', () {
    expect(roundMoney(null), 0);
    expect(roundMoney(double.nan), 0);
    expect(roundHalfUp(4.4512345, 4), 4.4512);
    expect(roundHalfUp(0.00000015, 7), 0.0000002);
  });
}
