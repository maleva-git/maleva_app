import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/ui/premium.dart';

import 'cs_board_api.dart';
import 'cs_board_logic.dart';
import 'cs_board_models.dart';
import 'cs_board_sheets.dart';

/// The customer's mail, typed the moment it arrives (`POST /api/cs-board/enquiries`): customer and job type
/// required, the rest filled later on the board. Answers the new row, or null.
Future<CsRow?> csNewEnquiry(BuildContext context, {required CsBoardApi api, required CsBoardLookups lookups}) =>
    showModalBottomSheet<CsRow>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EnquirySheet(api: api, lookups: lookups),
    );

class _EnquirySheet extends StatefulWidget {
  const _EnquirySheet({required this.api, required this.lookups});
  final CsBoardApi api;
  final CsBoardLookups lookups;

  @override
  State<_EnquirySheet> createState() => _EnquirySheetState();
}

class _EnquirySheetState extends State<_EnquirySheet> {
  CsOption? _customer;
  CsOption? _jobType;
  DateTime? _pickup;
  DateTime? _eta;
  final _vessel = TextEditingController();
  final _port = TextEditingController();
  final _quantity = TextEditingController();
  final _remarks = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_vessel, _port, _quantity, _remarks]) {
      c.dispose();
    }
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  static String? _date(DateTime? d) => d == null ? null : DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(d);

  Future<void> _save() async {
    if (_customer == null || _jobType == null) {
      setState(() => _error = 'Choose the customer and the job type.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final row = await widget.api.createEnquiry({
        'customerRefId': _customer!.id,
        'jobTypeId': _jobType!.id,
        'vessel': _text(_vessel),
        'port': _text(_port),
        'eta': _date(_eta),
        'pickupDate': _date(_pickup),
        'quantity': _text(_quantity),
        'remarks': _text(_remarks),
      });
      if (mounted) Navigator.pop(context, row);
    } catch (e) {
      if (mounted) setState(() => _error = csErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _pick(String label, String? value, VoidCallback onTap, String key) => ListTile(
        key: ValueKey(key),
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label, style: const TextStyle(color: Px.sub, fontSize: 12)),
        subtitle: Text(value ?? 'Choose', style: TextStyle(color: value == null ? Px.muted : Px.ink, fontSize: 14)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );

  Widget _field(TextEditingController c, String label, {int maxLength = 200}) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextField(
          controller: c,
          maxLength: maxLength,
          textCapitalization: TextCapitalization.characters,
          decoration:
              InputDecoration(labelText: label, isDense: true, counterText: '', border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('New enquiry', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const Text('Before a job number exists. Fill the rest later.',
                style: TextStyle(color: Px.sub, fontSize: 12)),
            _pick('Customer *', _customer?.name, () async {
              final o = await csPickOption(context,
                  title: 'Customer', load: widget.lookups.customers, current: _customer?.id);
              if (o != null && o.id > 0) setState(() => _customer = o);
            }, 'cs-enquiry-customer'),
            _pick('Job type *', _jobType?.name, () async {
              final o =
                  await csPickOption(context, title: 'Job type', load: widget.lookups.jobTypes, current: _jobType?.id);
              if (o != null && o.id > 0) setState(() => _jobType = o);
            }, 'cs-enquiry-jobtype'),
            _field(_vessel, 'Vessel'),
            _field(_port, 'Port'),
            _pick('ETA', csShortDateTime(_eta), () async {
              final p = await csPickDateTime(context, initial: _eta, title: 'ETA');
              if (p != null) setState(() => _eta = p.value);
            }, 'cs-enquiry-eta'),
            _pick('Collection', csShortDateTime(_pickup), () async {
              final p = await csPickDateTime(context, initial: _pickup, title: 'Collection');
              if (p != null) setState(() => _pickup = p.value);
            }, 'cs-enquiry-pickup'),
            _field(_quantity, 'Cargo', maxLength: 100),
            _field(_remarks, 'Remarks', maxLength: 300),
            if (_error != null)
              Padding(
                  padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Px.red))),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('cs-enquiry-save'),
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving...' : 'Add enquiry'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
