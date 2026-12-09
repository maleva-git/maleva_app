import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/purchase_request/purchase_request_api.dart';
import 'package:maleva/core/ui/premium.dart';

import '../purchase_request_text.dart';
import 'purchase_file_picker.dart';
import 'purchase_supplier_picker.dart';

/// The procurement request form on the phone: A request information, B items, C purpose, D supporting documents.
/// Answers `true` when the request was sent. The PRF number is given by the server.
class PurchaseRequestFormPage extends StatefulWidget {
  const PurchaseRequestFormPage({required this.me, super.key});

  final PurchaseRequestMe? me;

  @override
  State<PurchaseRequestFormPage> createState() => _PurchaseRequestFormPageState();
}

class _PurchaseRequestFormPageState extends State<PurchaseRequestFormPage> {
  final _draft = PurchaseRequestDraft();
  bool _sending = false;
  String? _problem;

  List<String> get _categories => widget.me?.categories ?? const ['OTHER'];

  List<String> get _departments => widget.me?.departments ?? const [];

  /// The Supplier Master names for the items' vendor; empty until loaded (the field is optional).
  List<String> _suppliers = const [];

  @override
  void initState() {
    super.initState();
    final mine = widget.me?.myDepartment ?? '';
    if (_departments.contains(mine)) _draft.department = mine;
    sl<PurchaseRequestApi>().suppliers().then((names) {
      if (mounted) setState(() => _suppliers = names);
    });
  }

  /// Camera, gallery or a PDF from the phone, kept under the document type [part].
  Future<void> _addDocument(String part) async {
    final left = purchaseFilesLeft(_draft.files.length);
    if (left == 0) return;
    try {
      final picked = await askAndPickPurchaseFiles(context);
      if (picked.isNotEmpty && mounted) {
        setState(() => _draft.files.addAll([for (final file in picked.take(left)) MapEntry(part, file)]));
      }
    } catch (e) {
      if (mounted) setState(() => _problem = '$e');
    }
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    final problem = purchaseFormProblem(_draft);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send this request?'),
        content: Text('${_draft.lines.length} item(s), ${rm(purchaseGrandTotal(_draft.lines))}.\nProcurement will approve or reject it. Do not buy before it is approved.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _sending = true;
      _problem = null;
    });
    try {
      final saved = await sl<PurchaseRequestApi>().create(_draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Request ${saved.header.number} sent to procurement')));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Px.page,
      appBar: AppBar(
        title: const Text('New purchase request'),
        flexibleSpace: Container(decoration: const BoxDecoration(gradient: Px.gradient)),
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Px.line))),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('GRAND TOTAL', style: Px.caps),
                Text(rm(purchaseGrandTotal(_draft.lines)), style: Px.t(19, weight: FontWeight.w800)),
              ]),
            ),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Px.brand, padding: const EdgeInsets.symmetric(horizontal: 22)),
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded),
                label: Text(_sending ? 'Sending…' : 'Send request', style: Px.t(15, weight: FontWeight.w800, color: Colors.white)),
              ),
            ),
          ]),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          if (_problem != null) _problemBox(_problem!),
          _section('A', 'Request information', [
            _readOnly('Requested by', (widget.me?.employeeName ?? '').isEmpty ? 'Me' : widget.me!.employeeName),
            DropdownButtonFormField<String>(
              initialValue: _departments.contains(_draft.department) ? _draft.department : null,
              decoration: _decoration('Department'),
              hint: const Text('Choose'),
              items: [for (final d in _departments) DropdownMenuItem(value: d, child: Text(d))],
              onChanged: (v) => setState(() => _draft.department = v ?? ''),
            ),
            _text('Request for (person / dept.)', 'Who will use it', (v) => _draft.requestFor = v),
            _text('Job order / project no.', 'If any', (v) => _draft.jobOrderNo = v),
            DropdownButtonFormField<String>(
              initialValue: _categories.contains(_draft.category) ? _draft.category : _categories.first,
              decoration: _decoration('Category'),
              items: [for (final c in _categories) DropdownMenuItem(value: c, child: Text(purchaseCategoryLabel(c)))],
              onChanged: (v) => setState(() => _draft.category = v ?? 'OTHER'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _draft.urgent,
              activeThumbColor: Px.red,
              title: Text('Urgent', style: Px.t(14, weight: FontWeight.w600)),
              onChanged: (v) => setState(() => _draft.urgent = v),
            ),
          ]),
          _section('B', 'Items to buy', [
            for (var i = 0; i < _draft.lines.length; i++) _lineCard(i),
            OutlinedButton.icon(
              onPressed: _draft.lines.length >= maxPurchaseLines ? null : () => setState(() => _draft.lines.add(PurchaseLineDraft())),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add another item'),
            ),
          ]),
          _section('C', 'Why is it needed?', [
            TextField(
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              decoration: _decoration('Purpose / justification', hint: 'e.g. the old safety net is torn'),
              onChanged: (v) => _draft.reason = v,
            ),
          ]),
          _section('D', 'Supporting documents (optional)', [
            Text('Photo or PDF, $maxPurchaseFiles files at most.', style: Px.small),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final part in purchaseDocParts.entries)
                ActionChip(
                  avatar: const Icon(Icons.attach_file_rounded, size: 16),
                  label: Text(part.value),
                  onPressed: _draft.files.length >= maxPurchaseFiles ? null : () => _addDocument(part.key),
                ),
            ]),
            if (_draft.files.isNotEmpty)
              SizedBox(
                height: 92,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [for (var i = 0; i < _draft.files.length; i++) _thumb(i)],
                ),
              ),
          ]),
        ],
      ),
    );
  }

  Widget _problemBox(String text) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Px.redSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: Px.red.withValues(alpha: 0.3))),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded, color: Px.red, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Px.t(13, color: Px.red, weight: FontWeight.w600))),
        ]),
      );

  Widget _section(String letter, String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: Px.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            CircleAvatar(radius: 12, backgroundColor: Px.brand, child: Text(letter, style: Px.t(12, weight: FontWeight.w800, color: Colors.white))),
            const SizedBox(width: 8),
            Text(title, style: Px.t(15, weight: FontWeight.w700)),
          ]),
          const SizedBox(height: 12),
          for (final child in children) Padding(padding: const EdgeInsets.only(bottom: 10), child: child),
        ]),
      );

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: Px.soft,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
      );

  Widget _text(String label, String hint, ValueChanged<String> onChanged, {TextInputType? keyboard, String? initial}) => TextFormField(
        initialValue: initial,
        keyboardType: keyboard,
        decoration: _decoration(label, hint: hint),
        onChanged: (v) => setState(() => onChanged(v)),
      );

  Widget _readOnly(String label, String value) => InputDecorator(
        decoration: _decoration(label),
        child: Text(value, style: Px.t(14, weight: FontWeight.w600)),
      );

  /// The item's vendor: a pick from the Supplier Master (search), optional.
  Widget _vendorField(PurchaseLineDraft line) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          FocusScope.of(context).unfocus();
          final choice = await pickPurchaseSupplier(context, suppliers: _suppliers, selected: line.vendor);
          if (choice != null && mounted) setState(() => line.vendor = choice.name);
        },
        child: InputDecorator(
          decoration: _decoration('Vendor / supplier (optional)').copyWith(suffixIcon: const Icon(Icons.arrow_drop_down_rounded)),
          isEmpty: line.vendor.isEmpty,
          child: line.vendor.isEmpty ? null : Text(line.vendor, maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.t(14, weight: FontWeight.w600)),
        ),
      );

  Widget _lineCard(int index) {
    final line = _draft.lines[index];
    const money = TextInputType.numberWithOptions(decimal: true);
    return Container(
      key: ObjectKey(line),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Px.brandSoft.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(14), border: Border.all(color: Px.line)),
      child: Column(children: [
        Row(children: [
          Text('Item ${index + 1}', style: Px.t(13, weight: FontWeight.w800, color: Px.brand)),
          const Spacer(),
          Text(rm(purchaseLineTotal(line)), style: Px.t(13, weight: FontWeight.w800)),
          if (_draft.lines.length > 1)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Remove this item',
              icon: const Icon(Icons.delete_outline_rounded, color: Px.red, size: 20),
              onPressed: () => setState(() => _draft.lines.removeAt(index)),
            ),
        ]),
        const SizedBox(height: 6),
        _text('What to buy', 'e.g. Safety net 3m x 3m', (v) => line.description = v, initial: line.description),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _text('Qty', '1', (v) => line.quantity = v, keyboard: money, initial: line.quantity)),
          const SizedBox(width: 8),
          Expanded(child: _text('Unit', 'pcs', (v) => line.unit = v, initial: line.unit)),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: _text('Est. unit price (RM)', '0.00', (v) => line.unitPrice = v, keyboard: money, initial: line.unitPrice)),
        ]),
        const SizedBox(height: 8),
        _vendorField(line),
      ]),
    );
  }

  Widget _thumb(int index) {
    final entry = _draft.files[index];
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Stack(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: PurchaseFilePreview(file: entry.value),
        ),
        Positioned(
          left: 0, right: 0, bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: const BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.vertical(bottom: Radius.circular(12))),
            child: Text(purchaseDocParts[entry.key] ?? 'Other', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Px.t(9, color: Colors.white)),
          ),
        ),
        Positioned(
          right: 2, top: 2,
          child: GestureDetector(
            onTap: () => setState(() => _draft.files.removeAt(index)),
            child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close_rounded, size: 14, color: Colors.white)),
          ),
        ),
      ]),
    );
  }
}
