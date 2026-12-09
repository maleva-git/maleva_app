/// The driver fuel form's Liter and Amount checks, shared by the form and the bloc.
///
/// There is no price or litre limit: a price rule (RM per litre range) was tried on 2026-11-19 and removed on
/// 2026-11-23 because it stopped real receipts (owner). The form reads the amount back instead ([rate]).
abstract final class FuelEntryValidation {
  /// The value as a number; a comma decimal (`12,5`) reads as a point.
  static double? parse(String value) => double.tryParse(value.trim().replaceAll(',', '.'));

  /// Null when [value] is a number over 0, else the message to show for [label].
  static String? check(String label, String value) {
    if (value.trim().isEmpty) return 'Enter $label';
    final n = parse(value);
    if (n == null || !n.isFinite) return '$label must be a number';
    if (n <= 0) return '$label must be more than 0';
    return null;
  }

  /// The price per litre of what is typed, or null while either box is empty or not a number over 0.
  static double? rate({required String liter, required String amount}) {
    final l = parse(liter), a = parse(amount);
    if (l == null || a == null || !l.isFinite || !a.isFinite || l <= 0 || a <= 0) return null;
    return a / l;
  }

  /// The first problem with the form's Liter and Amount, or null when both are valid.
  static String? form({required String liter, required String amount}) =>
      check('Liter', liter) ?? check('Amount', amount);
}
