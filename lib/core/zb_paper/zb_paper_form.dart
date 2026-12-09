import 'zb_paper_api.dart';

/// The ZB paper fields as the sheet holds them (text, as typed), and the rules of the web window
/// (`features/zb-paper/model/zbPaperForm.ts`), so both screens behave the same.
const String kZbDefaultDescription = 'SHIP SPARES IN TRANSIT';

class ZbPaperForm {
  const ZbPaperForm({
    this.consignorName = '',
    this.consignorAddress = '',
    this.declaredValue = '',
    this.declaredCurrency = 'RM',
    this.declaredRate = '',
    this.description = kZbDefaultDescription,
    this.packages = '',
    this.weightKg = '',
  });

  /// The typed fields from a check answer.
  factory ZbPaperForm.of(ZbPaperFields f) => ZbPaperForm(
        consignorName: f.consignorName,
        consignorAddress: f.consignorAddress,
        declaredValue: declaredValueOf(f),
        declaredCurrency: f.currency.trim().isEmpty ? 'RM' : f.currency.trim(),
        declaredRate: _text(f.rate),
        description: f.description.trim().isEmpty ? kZbDefaultDescription : f.description,
        packages: f.packages,
        weightKg: _text(f.weightKg),
      );

  final String consignorName;
  final String consignorAddress;
  final String declaredValue;
  final String declaredCurrency;
  final String declaredRate;
  final String description;
  final String packages;
  final String weightKg;

  List<String> get _all =>
      [consignorName, consignorAddress, declaredValue, declaredCurrency, declaredRate, description, packages, weightKg];

  /// True when the typed fields differ from what the job has saved.
  bool differsFrom(ZbPaperForm saved) {
    final mine = _all, theirs = saved._all;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i].trim() != theirs[i].trim()) return true;
    }
    return false;
  }
}

bool _isRinggit(String currency) {
  final c = currency.trim().toUpperCase();
  return c.isEmpty || c == 'RM' || c == 'MYR';
}

/// 7.5 → "7.5", 100.0 → "100"; null → "".
String _text(double? value) {
  if (value == null || value.isNaN) return '';
  return value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();
}

double? _numberOrNull(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  final parsed = double.tryParse(trimmed.replaceAll(',', ''));
  return parsed == null || !parsed.isFinite ? null : parsed;
}

/// The value as typed from the CIPL. The check sends it when it can; otherwise it is worked back from the RM value
/// (RM as is, a foreign currency divided by its rate).
String declaredValueOf(ZbPaperFields f) {
  if (f.declaredValue != null) return _text(f.declaredValue);
  if (f.valueRm == null) return '';
  if (_isRinggit(f.currency) || f.rate == null || f.rate == 0) return _text(f.valueRm);
  return _text(((f.valueRm! / f.rate!) * 100).round() / 100);
}

/// What is wrong with the typed fields, or null. A foreign currency needs its rate.
String? validateZbPaperForm(ZbPaperForm form) {
  if (form.declaredValue.trim().isNotEmpty && _numberOrNull(form.declaredValue) == null) {
    return 'Declared value must be a number';
  }
  if (form.declaredRate.trim().isNotEmpty && _numberOrNull(form.declaredRate) == null) return 'Rate must be a number';
  if (form.weightKg.trim().isNotEmpty) {
    final weight = _numberOrNull(form.weightKg);
    if (weight == null || weight <= 0) return 'Weight must be a number more than 0';
  }
  final rate = _numberOrNull(form.declaredRate);
  if (!_isRinggit(form.declaredCurrency) && form.declaredValue.trim().isNotEmpty && (rate == null || rate == 0)) {
    return 'Enter the ${form.declaredCurrency.trim().toUpperCase()} to RM rate';
  }
  return null;
}

/// The PUT body. Packages and weight go only when the server can store them.
Map<String, dynamic> toZbPaperBody(ZbPaperForm form, {bool withQuantity = false}) => {
      if (withQuantity) 'packages': form.packages.trim(),
      if (withQuantity) 'weightKg': _numberOrNull(form.weightKg),
      'consignorName': form.consignorName.trim(),
      'consignorAddress': form.consignorAddress.trim(),
      'declaredValue': _numberOrNull(form.declaredValue),
      'declaredCurrency': form.declaredCurrency.trim().toUpperCase(),
      'declaredRate': _isRinggit(form.declaredCurrency) ? null : _numberOrNull(form.declaredRate),
      'description': form.description.trim(),
    };

/// Why Print is off, or null when it may print: nothing missing, and the typed changes saved first (the PDF is made
/// from the job's saved data).
String? zbPrintBlockReason(ZbPaperCheck check, {required bool dirty}) {
  if (check.missing.isNotEmpty || !check.ready) return 'Fill in what is missing first';
  if (dirty) return 'Save the changes first';
  return null;
}
