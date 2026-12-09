import 'package:flutter/material.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/core/ui/premium.dart';

import 'customer_edit_form.dart';
import 'customer_master_models.dart';

typedef _Option = ({int id, String name});

/// Edit a customer from the app (change `app-customer-edit`): the whole record is read, the form changes only its
/// own fields, and the whole record is saved back through the web's `PUT /api/customers/{id}`.
/// Pops with `true` after a save.
class CustomerEditPage extends StatefulWidget {
  const CustomerEditPage({super.key, required this.customerId, required this.api, this.suggestedRating});

  final int customerId;
  final CustomerApi api;

  /// GOOD / AVG / BAD suggested from Days to Pay (only offered, never saved by itself).
  final String? suggestedRating;

  @override
  State<CustomerEditPage> createState() => _CustomerEditPageState();
}

class _CustomerEditPageState extends State<CustomerEditPage> {
  Map<String, dynamic>? _record;
  CustomerEditForm? _form;
  List<_Option> _currencies = const [];
  List<_Option> _terms = const [];
  final Map<String, TextEditingController> _text = {};
  Map<String, String> _errors = const {};
  String? _loadError;
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final record = await widget.api.get(widget.customerId);
      // the lists only fill the dropdowns: a failed list keeps the stored value and the form still works
      final lists = await Future.wait([
        widget.api.currencies().catchError((Object _) => <_Option>[]),
        widget.api.paymentTerms().catchError((Object _) => <_Option>[]),
      ]);
      final form = CustomerEditForm.fromRecord(record);
      for (final k in CustomerEditForm.textKeys) {
        _text[k] = TextEditingController(text: form.text(k));
      }
      if (!mounted) return;
      setState(() {
        _record = record;
        _form = form;
        _currencies = lists[0];
        _terms = lists[1];
      });
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Customer edit load');
      if (mounted) setState(() => _loadError = '$e');
    }
  }

  Future<void> _save() async {
    final form = _form!;
    for (final e in _text.entries) {
      form.setText(e.key, e.value.text);
    }
    final errors = form.validate();
    setState(() {
      _errors = errors;
      _saveError = null;
    });
    if (errors.isNotEmpty) return;
    setState(() => _saving = true);
    try {
      await widget.api.update(widget.customerId, form.applyTo(_record!));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer saved')));
      Navigator.pop(context, true);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Customer edit save');
      if (mounted) setState(() => _saveError = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Px.page,
        appBar: AppBar(
          title: const Text('Edit customer'),
          backgroundColor: Px.brand,
          foregroundColor: Colors.white,
        ),
        body: _body(),
        bottomNavigationBar: _form == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.save_rounded),
                    label: Text(_saving ? 'Saving…' : 'Save'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: Px.brand),
                  ),
                ),
              ),
      );

  Widget _body() {
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Customer could not be loaded', style: Px.title),
            const SizedBox(height: 6),
            Text(_loadError!, textAlign: TextAlign.center, style: Px.small),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Retry')),
          ]),
        ),
      );
    }
    final form = _form;
    if (form == null) return const Center(child: CircularProgressIndicator());
    final suggested = widget.suggestedRating?.toUpperCase();
    final showSuggestion = suggested != null && ratingLabel(suggested).isNotEmpty && form.paymentRating != suggested;
    return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 24), children: [
      if (_saveError != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: PCard(
            color: Px.redSoft,
            child: Text('Not saved: $_saveError', style: Px.t(13, weight: FontWeight.w600, color: Px.red)),
          ),
        ),
      const PSection('Customer'),
      PCard(
        child: Column(children: [
          _field('customerName', 'Customer name *', caps: true),
          _field('displayName', 'Display name (short name)'),
          _dropdown<String>(
            label: 'Customer type',
            value: form.customerType,
            items: _withCurrent([for (final o in customerTypeOptions) (o.$1, o.$2)], form.customerType),
            onChanged: (v) => setState(() => form.customerType = v),
          ),
          _dropdown<int>(
            label: 'Currency',
            value: form.currencyId,
            items: _withCurrent([for (final o in _currencies) (o.id, o.name)], form.currencyId),
            onChanged: (v) => setState(() => form.currencyId = v),
          ),
          _dropdown<int>(
            label: 'Payment terms',
            value: form.paymentTermsId,
            items: _withCurrent([for (final o in _terms) (o.id, o.name)], form.paymentTermsId),
            onChanged: (v) => setState(() => form.paymentTermsId = v),
          ),
          _dropdown<String>(
            label: 'Payment rating',
            value: form.paymentRating,
            items: _withCurrent([for (final o in paymentRatingOptions) (o.$1, o.$2)], form.paymentRating),
            onChanged: (v) => setState(() => form.paymentRating = v),
          ),
          if (showSuggestion)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
              decoration: BoxDecoration(color: Px.blueSoft, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(
                  child: Text('Suggested from days to pay: ${ratingLabel(suggested)}',
                      style: Px.t(13, weight: FontWeight.w600, color: Px.blue)),
                ),
                TextButton(
                  onPressed: () => setState(() => form.paymentRating = suggested),
                  child: const Text('Use it'),
                ),
              ]),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Active', style: Px.body),
            value: form.active,
            onChanged: (v) => setState(() => form.active = v),
          ),
        ]),
      ),
      const PSection('Black list'),
      PCard(
        color: form.blacklisted ? Px.redSoft : null,
        child: Column(children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('On the black list', style: Px.t(14, weight: FontWeight.w700, color: form.blacklisted ? Px.red : Px.ink)),
            subtitle: Text('The customer list shows the row in red', style: Px.small),
            activeThumbColor: Px.red,
            value: form.blacklisted,
            onChanged: (v) => setState(() => form.blacklisted = v),
          ),
          if (form.blacklisted) _field('blacklistReason', 'Reason', lines: 3, maxLength: CustomerEditForm.blacklistReasonMax),
        ]),
      ),
      const PSection('Contacts'),
      PCard(
        child: Column(children: [
          _field('mobileNo', 'Mobile no', phone: true),
          _field('email', 'E-mail', email: true),
          _field('oName', 'Owner name'),
          _field('oPhone', 'Owner phone', phone: true),
          _field('oEmail', 'Owner e-mail', email: true),
          _field('aName', 'Other contact name'),
          _field('aPhone', 'Other contact phone', phone: true),
          _field('aEmail', 'Other contact e-mail', email: true),
        ]),
      ),
      const PSection('Address', subtitle: 'State and country are changed on the web'),
      PCard(
        child: Column(children: [
          _field('address1', 'Address 1', caps: true),
          _field('address2', 'Address 2', caps: true),
          _field('address3', 'Address 3', caps: true),
          _field('city', 'City', caps: true),
          _field('zipcode', 'Zipcode'),
        ]),
      ),
      const PSection('Company details', subtitle: 'QNE, bank and e-invoice fields stay as they are'),
      PCard(
        child: Column(children: [
          _field('customerTin', 'Customer TIN', caps: true),
          _field('sstNo', 'SST no', caps: true),
          _field('registrationNo', 'Registration no', caps: true),
          _field('msicCode', 'MSIC code'),
        ]),
      ),
    ]);
  }

  /// The dropdown items, plus the stored value when the list does not have it (so it is never lost).
  List<(T, String)> _withCurrent<T>(List<(T, String)> items, T? current) =>
      current == null || items.any((i) => i.$1 == current) ? items : [...items, (current, 'Saved value ($current)')];

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required List<(T, String)> items,
    required ValueChanged<T?> onChanged,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<T?>(
          // keyed by the value so "Use it" (a change from outside the field) shows at once
          key: ValueKey('$label|$value'),
          initialValue: value,
          isExpanded: true,
          decoration: _decoration(label),
          items: [
            DropdownMenuItem<T?>(value: null, child: Text('Not set', style: Px.t(14, color: Px.sub))),
            for (final i in items) DropdownMenuItem<T?>(value: i.$1, child: Text(i.$2, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: onChanged,
        ),
      );

  Widget _field(String key, String label,
          {bool caps = false, bool phone = false, bool email = false, int lines = 1, int? maxLength}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _text[key],
          maxLines: lines,
          maxLength: maxLength,
          textCapitalization: caps ? TextCapitalization.characters : TextCapitalization.none,
          keyboardType: phone
              ? TextInputType.phone
              : email
                  ? TextInputType.emailAddress
                  : (lines > 1 ? TextInputType.multiline : TextInputType.text),
          decoration: _decoration(label).copyWith(errorText: _errors[key]),
        ),
      );

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        filled: true,
        fillColor: Px.soft,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
      );
}
