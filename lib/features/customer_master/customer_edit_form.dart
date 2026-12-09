import 'package:maleva/core/utils/json_read.dart';

/// The app's customer edit (change `app-customer-edit`).
///
/// The Java update (`CustomerWriter.update`) sets every column from what it is sent: a field left out is saved
/// empty. So the form keeps the whole record read from `GET /api/customers/{id}` and [applyTo] changes only the
/// form's fields; everything else (QNE codes, bank, e-invoice, state, country, login, opening balance) goes back
/// exactly as it was read.
class CustomerEditForm {
  CustomerEditForm._(this.values);

  /// Text fields of the form by their Java name (`CustomerDto`).
  static const textKeys = [
    'customerName',
    'displayName',
    'mobileNo',
    'email',
    'oName',
    'oPhone',
    'oEmail',
    'aName',
    'aPhone',
    'aEmail',
    'address1',
    'address2',
    'address3',
    'city',
    'zipcode',
    'customerTin',
    'sstNo',
    'registrationNo',
    'msicCode',
    'blacklistReason',
  ];

  /// Same limits as the web form and the server (Customer.DisplayName nvarchar(500), BlacklistReason nvarchar(300)).
  static const displayNameMax = 500;
  static const blacklistReasonMax = 300;

  factory CustomerEditForm.fromRecord(Map<String, dynamic> record) {
    String text(String key) => JsonRead.string(JsonRead.field(record, key)).trim();
    final form = CustomerEditForm._({for (final k in textKeys) k: text(k)});
    form.customerType = _code(text('customerType'));
    final rating = _code(text('paymentRating'));
    form.paymentRating = rating == 'AVERAGE' ? 'AVG' : rating;
    form.currencyId = _id(JsonRead.field(record, 'symbolRefid'));
    form.paymentTermsId = _id(JsonRead.field(record, 'paymentTermsRefid'));
    form.blacklisted = JsonRead.boolean(JsonRead.field(record, 'blacklisted'));
    final active = JsonRead.field(record, 'active');
    form.active = active == null || JsonRead.integer(active) == 1;
    return form;
  }

  final Map<String, String> values;

  /// MY / TR / MYTR, or null when not set.
  String? customerType;

  /// GOOD / AVG / BAD, or null when not set.
  String? paymentRating;
  int? currencyId;
  int? paymentTermsId;
  bool blacklisted = false;
  bool active = true;

  String text(String key) => values[key] ?? '';
  void setText(String key, String value) => values[key] = value;

  /// Problems by field (the same rules as the web form); empty when the form can be saved.
  Map<String, String> validate() {
    final errors = <String, String>{};
    if (text('customerName').trim().isEmpty) errors['customerName'] = 'Enter customer name';
    if (text('displayName').trim().length > displayNameMax) {
      errors['displayName'] = 'Display name can be at most $displayNameMax characters';
    }
    if (blacklisted && text('blacklistReason').trim().length > blacklistReasonMax) {
      errors['blacklistReason'] = 'Reason can be at most $blacklistReasonMax characters';
    }
    for (final key in ['email', 'oEmail', 'aEmail']) {
      final v = text(key).trim();
      if (v.isNotEmpty && !v.contains('@')) errors[key] = 'Not an e-mail address';
    }
    return errors;
  }

  /// A copy of [record] with the form's fields written in; every other key is kept as read. A key already in the
  /// record is replaced under its own spelling (Java may send `oemail` for `oEmail`).
  Map<String, dynamic> applyTo(Map<String, dynamic> record) {
    final out = Map<String, dynamic>.from(record);
    void put(String key, dynamic value) {
      final lower = key.toLowerCase();
      final existing = out.keys.where((k) => k.toLowerCase() == lower).toList();
      for (final k in existing) {
        out.remove(k);
      }
      out[existing.isEmpty ? key : existing.first] = value;
    }

    for (final k in textKeys) {
      if (k == 'blacklistReason') continue;
      put(k, text(k).trim());
    }
    put('customerType', customerType ?? '');
    put('paymentRating', paymentRating ?? '');
    put('symbolRefid', currencyId ?? 0);
    put('paymentTermsRefid', paymentTermsId ?? 0);
    put('blacklisted', blacklisted);
    put('blacklistReason', blacklisted ? text('blacklistReason').trim() : null);
    put('active', active ? 1 : 0);
    return out;
  }

  static String? _code(String v) => v.trim().isEmpty ? null : v.trim().toUpperCase();
  static int? _id(dynamic v) {
    final id = JsonRead.intOrNull(v);
    return id == null || id <= 0 ? null : id;
  }
}

/// Customer types the server accepts (CustomerTypes), with the web's labels.
const customerTypeOptions = [
  ('MY', 'MY · Ship spare'),
  ('TR', 'TR · Transport'),
  ('MYTR', 'MY + TR · Both'),
];

/// Payment ratings the server accepts (CustomerPaymentRatings), with the web's labels.
const paymentRatingOptions = [
  ('GOOD', 'Good (pays quickly)'),
  ('AVG', 'Average'),
  ('BAD', 'Bad (pays late)'),
];
