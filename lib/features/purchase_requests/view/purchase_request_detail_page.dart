import 'package:flutter/material.dart';
import 'package:maleva/core/config/app_config.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/purchase_request/purchase_request_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:url_launcher/url_launcher.dart';

import '../purchase_request_text.dart';
import 'purchase_request_sheets.dart';

/// One purchase request: where it stands, what to do next (only the buttons this person may use), then the whole form,
/// its documents and its history. The server decides the buttons (`canReview`, `canAddBill`, `canClose`, `canCancel`).
class PurchaseRequestDetailPage extends StatefulWidget {
  const PurchaseRequestDetailPage({required this.id, required this.number, super.key});

  final int id;
  final String number;

  @override
  State<PurchaseRequestDetailPage> createState() => _PurchaseRequestDetailPageState();
}

class _PurchaseRequestDetailPageState extends State<PurchaseRequestDetailPage> {
  final _api = sl<PurchaseRequestApi>();
  PurchaseRequestDetail? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await _api.detail(widget.id);
      if (mounted) setState(() => _detail = detail);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Opens one of the action sheets; the list reloads when it answers `true`.
  Future<void> _act(Widget sheet) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => sheet,
    );
    if (done == true) _load();
  }

  Future<void> _cancel(PurchaseRequest h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this request?'),
        content: Text('${h.number} will be cancelled. You can raise a new one any time.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Px.red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Cancel request')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.cancel(h.id);
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _openFile(PurchaseRequestFile f) async {
    final ok = await launchUrl(Uri.parse('${AppConfig.javaBaseUrl}${f.filePath}'), mode: LaunchMode.externalApplication);
    if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The file could not be opened.')));
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    return Scaffold(
      backgroundColor: Px.page,
      appBar: AppBar(
        title: Text(widget.number),
        flexibleSpace: Container(decoration: const BoxDecoration(gradient: Px.gradient)),
        foregroundColor: Colors.white,
      ),
      body: _loading && d == null
          ? const Center(child: CircularProgressIndicator())
          : d == null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error ?? 'Not found', style: Px.t(13, color: Px.red))))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
                    children: [
                      _statusCard(d),
                      _box('A. Request information', [
                        _row('Requested by', d.header.requesterName),
                        _row('Request date', purchaseWhen(d.header.requestedAt)),
                        _row('Department', d.header.department),
                        _row('Request for', d.header.requestFor),
                        _row('Job order / project no.', d.header.jobOrderNo),
                        _row('Category', purchaseCategoryLabel(d.header.category)),
                      ]),
                      _box('B. Items', [
                        for (final l in d.lines) _line(l),
                        const Divider(height: 18),
                        Row(children: [
                          Expanded(child: Text('Grand total', style: Px.t(14, weight: FontWeight.w700))),
                          Text(rm(d.header.estimatedAmount), style: Px.t(15, weight: FontWeight.w800)),
                        ]),
                      ]),
                      _box('C. Purpose', [Text(d.header.reason, style: Px.body)]),
                      _box('D. Documents and bill', [
                        if (d.files.isEmpty) Text('No documents.', style: Px.small),
                        if (d.files.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: [for (final f in d.files) _file(f)]),
                      ]),
                      // nothing to show before procurement has answered
                      if (d.header.reviewedBy != null || d.header.approvedAmount != null || d.header.actualAmount != null)
                        _box('E. Approval and bill', [
                        _row('Approved amount', d.header.approvedAmount == null ? null : rm(d.header.approvedAmount)),
                        _row(d.header.status == 'REJECTED' ? 'Rejected by' : 'Approved by',
                            d.header.reviewedBy == null ? null : '${d.header.reviewedBy} · ${purchaseWhen(d.header.reviewedAt)}'),
                        _row('Procurement note', d.header.reviewNote),
                        _row('Bill amount', d.header.actualAmount == null ? null : '${rm(d.header.actualAmount)}${d.header.over ? '  (more than approved)' : ''}',
                            color: d.header.over ? Px.red : null),
                        _row('Bought from', d.header.supplierName),
                        _row('Bill / receipt no.', d.header.billNo),
                        _row('Requester note', d.header.boughtNote),
                      ]),
                      if (d.header.status == 'CLOSED')
                        _box('F. Procurement use only', [
                          _row('Selected supplier', d.header.selectedSupplier),
                          _row('Final amount', d.header.finalAmount == null ? null : rm(d.header.finalAmount)),
                          _row('PO no.', d.header.poNo),
                          _row('Closed by', d.header.closedBy == null ? null : '${d.header.closedBy} · ${purchaseWhen(d.header.closedAt)}'),
                          _row('Closing note', d.header.closeNote),
                        ]),
                      _box('History', [for (final log in d.history) _log(log)]),
                    ],
                  ),
                ),
    );
  }

  Widget _statusCard(PurchaseRequestDetail d) {
    final h = d.header;
    final (color, soft) = purchaseStatusColors(h.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: Px.line), boxShadow: Px.shadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(999)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(purchaseStatusIcon(h.status), size: 15, color: color),
              const SizedBox(width: 5),
              Text(purchaseStatusLabel(h.status), style: Px.t(12, weight: FontWeight.w800, color: color)),
            ]),
          ),
          const Spacer(),
          if (h.urgent) Text('URGENT', style: Px.t(11, weight: FontWeight.w800, color: Px.red)),
        ]),
        const SizedBox(height: 8),
        Text(purchaseItemsLabel(h), style: Px.title),
        const SizedBox(height: 12),
        _steps(h.status),
        const SizedBox(height: 12),
        Text(purchaseNextStep(d), style: Px.t(13, weight: FontWeight.w600, color: Px.sub)),
        if (d.canReview) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _button('Reject', Icons.close_rounded, Px.red, () => _act(PurchaseNoteSheet(header: h, reject: true)))),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: _button('Approve', Icons.check_rounded, Px.green, () => _act(PurchaseApproveSheet(header: h)))),
          ]),
        ],
        if (d.canAddBill) ...[
          const SizedBox(height: 12),
          _button('I bought it - add the bill', Icons.receipt_long_rounded, Px.brand, () => _act(PurchaseBoughtSheet(header: h))),
        ],
        if (d.canClose) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _button('Send back', Icons.undo_rounded, Px.amber, () => _act(PurchaseNoteSheet(header: h, reject: false)))),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: _button('Close request', Icons.lock_outline_rounded, Px.green, () => _act(PurchaseCloseSheet(header: h)))),
          ]),
        ],
        if (d.canCancel) ...[
          const SizedBox(height: 8),
          TextButton(onPressed: () => _cancel(h), child: Text('Cancel my request', style: Px.t(13, weight: FontWeight.w700, color: Px.red))),
        ],
      ]),
    );
  }

  Widget _button(String label, IconData icon, Color color, VoidCallback onTap) => SizedBox(
        height: 48,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: color, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          label: FittedBox(child: Text(label, style: Px.t(14, weight: FontWeight.w800, color: Colors.white))),
        ),
      );

  Widget _steps(String status) {
    final at = purchaseStep(status);
    if (at < 0) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Px.redSoft, borderRadius: BorderRadius.circular(12)),
        child: Text(status == 'REJECTED' ? 'Rejected - this request stopped here' : 'Cancelled - this request stopped here',
            style: Px.t(12.5, weight: FontWeight.w700, color: Px.red)),
      );
    }
    const labels = ['Requested', 'Approved', 'Bought', 'Closed'];
    return Row(children: [
      for (var i = 0; i < labels.length; i++) ...[
        if (i > 0) Expanded(child: Container(height: 3, margin: const EdgeInsets.only(bottom: 16), color: i <= at ? Px.brand : Px.line)),
        Column(children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: i <= at ? Px.brand : Px.line,
            child: i < at || at == 3
                ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                : Text('${i + 1}', style: Px.t(11, weight: FontWeight.w800, color: i <= at ? Colors.white : Px.sub)),
          ),
          const SizedBox(height: 3),
          Text(labels[i], style: Px.t(10.5, weight: FontWeight.w700, color: i <= at ? Px.brand : Px.muted)),
        ]),
      ],
    ]);
  }

  Widget _box(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Px.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: Px.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title.toUpperCase(), style: Px.caps),
          const SizedBox(height: 10),
          ...children,
        ]),
      );

  /// One label and value; nothing at all when there is no value.
  Widget _row(String label, String? value, {Color? color}) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 130, child: Text(label, style: Px.label)),
        Expanded(child: Text(value, style: Px.t(14, weight: FontWeight.w600, color: color ?? Px.ink))),
      ]),
    );
  }

  Widget _line(PurchaseRequestLine l) {
    final qty = l.quantity == l.quantity.roundToDouble() ? l.quantity.toStringAsFixed(0) : '${l.quantity}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${l.rowNo}. ${l.description}', style: Px.t(14, weight: FontWeight.w700)),
            Text('$qty ${l.unit ?? ''} × ${rm(l.unitPrice)}${(l.vendor ?? '').isEmpty ? '' : ' · ${l.vendor}'}', style: Px.small),
          ]),
        ),
        const SizedBox(width: 8),
        Text(rm(l.total), style: Px.t(14, weight: FontWeight.w800)),
      ]),
    );
  }

  Widget _file(PurchaseRequestFile f) {
    final bill = f.kind == 'BILL';
    return InkWell(
      onTap: () => _openFile(f),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 104,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: bill ? const Color(0xFF6941C6) : Px.line, width: bill ? 1.5 : 1)),
        child: Column(children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
            child: purchaseFileIsImage(f.filePath)
                ? Image.network('${AppConfig.javaBaseUrl}${f.filePath}', width: 104, height: 78, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(height: 78, child: Icon(Icons.broken_image_outlined, color: Px.muted)))
                : const SizedBox(height: 78, child: Center(child: Icon(Icons.picture_as_pdf_outlined, size: 32, color: Px.red))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            child: Text(purchaseDocLabel(f.kind), maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.t(11, weight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }

  Widget _log(PurchaseRequestLog log) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(margin: const EdgeInsets.only(top: 5), width: 8, height: 8, decoration: const BoxDecoration(color: Px.brand, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(purchaseActionLabel(log.action), style: Px.t(13.5, weight: FontWeight.w700)),
              Text('${log.byName ?? 'Someone'} · ${purchaseWhen(log.at)}', style: Px.small),
              if ((log.note ?? '').isNotEmpty) Text(log.note!, style: Px.t(12.5, color: Px.sub)),
            ]),
          ),
        ]),
      );
}
