/// Money rounding, one rule for the whole app: half-up (away from zero), once.
///
/// The same rule as the backend (`Money`, BigDecimal HALF_UP) and the web
/// (`src/utils/money.ts` `roundMoney`), so the app saves the same sen the web
/// would. `toStringAsFixed(2)` and `(v * 100).round() / 100` round the binary
/// value and lose the half sen: 1.005 → 1.00, and 6% SST on 12.25 (= 0.735)
/// → 0.73. Here the value is first cleaned to 15 significant digits, then
/// shifted in decimal text ("1.005e2" = 100.5 exactly) and rounded.
double roundHalfUp(num? value, [int decimals = 2]) {
  if (value == null || !value.isFinite || value == 0) return 0;
  final abs = double.parse(value.abs().toStringAsPrecision(15));
  final text = abs.toString();
  final double r;
  if (text.contains('e')) {
    // very small or very large: no decimal text to shift
    final scale = _pow10(decimals);
    r = (abs * scale).round() / scale;
  } else {
    final shifted = double.parse('${text}e$decimals').round();
    r = double.parse('${shifted}e-$decimals');
  }
  if (r == 0) return 0;
  return value < 0 ? -r : r;
}

/// An amount to the sen (2 decimals), half-up.
double roundMoney(num? value) => roundHalfUp(value, 2);

double _pow10(int n) {
  var p = 1.0;
  for (var i = 0; i < n; i++) {
    p *= 10;
  }
  return p;
}
