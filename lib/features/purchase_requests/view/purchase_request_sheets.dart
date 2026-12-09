import 'dart:io';

import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/purchase_request/purchase_request_api.dart';
import 'package:maleva/core/ui/premium.dart';

import '../purchase_request_text.dart';
import 'purchase_file_picker.dart';

/// The bottom sheets of a purchase request: approve, reject / send back, add the bill, close. Each answers `true`
/// when the server saved it; a refusal is shown in the sheet in the server's own words.

const _money = TextInputType.numberWithOptions(decimal: true);

InputDecoration _field(String label, {String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: Px.soft,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
    );

/// The frame every sheet shares: title, fields, the problem (if any) and one big button.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.subtitle,
    required this.children,
    required this.button,
    required this.color,
    required this.busy,
    required this.problem,
    required this.onSubmit,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final String button;
  final Color color;
  final bool busy;
  final String? problem;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: Px.title),
          const SizedBox(height: 2),
          Text(subtitle, style: Px.small),
          const SizedBox(height: 14),
          for (final child in children) Padding(padding: const EdgeInsets.only(bottom: 12), child: child),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(problem!, style: Px.t(13, color: Px.red, weight: FontWeight.w600)),
            ),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: busy ? null : onSubmit,
              child: busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(button, style: Px.t(15, weight: FontWeight.w800, color: Colors.white)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Shared busy / problem handling: runs [call], pops `true` when saved, else shows the server's words.
mixin _Saving<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? problem;

  Future<void> save(Future<void> Function() call) async {
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      await call();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          problem = '$e';
        });
      }
    }
  }
}

/// Procurement: approve, with the most the requester may spend (the estimate unless changed).
class PurchaseApproveSheet extends StatefulWidget {
  const PurchaseApproveSheet({required this.header, super.key});

  final PurchaseRequest header;

  @override
  State<PurchaseApproveSheet> createState() => _PurchaseApproveSheetState();
}

class _PurchaseApproveSheetState extends State<PurchaseApproveSheet> with _Saving {
  late final _amount = TextEditingController(text: widget.header.estimatedAmount.toStringAsFixed(2));
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = purchaseNumber(_amount.text);
    if (amount <= 0) {
      setState(() => problem = 'Approved amount must be more than 0.');
      return;
    }
    save(() => sl<PurchaseRequestApi>().approve(widget.header.id, approvedAmount: amount, note: _note.text));
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(
        title: 'Approve ${widget.header.number}',
        subtitle: '${widget.header.requesterName} · estimate ${rm(widget.header.estimatedAmount)}',
        button: 'Approve',
        color: Px.green,
        busy: busy,
        problem: problem,
        onSubmit: _submit,
        children: [
          TextField(controller: _amount, keyboardType: _money, decoration: _field('Approved amount (RM)', hint: 'The most they may spend')),
          TextField(controller: _note, maxLength: 500, minLines: 2, maxLines: 4, decoration: _field('Note to the requester (optional)')),
        ],
      );
}

/// Procurement: reject a request, or send a bought one back to fix. The reason is required for both.
class PurchaseNoteSheet extends StatefulWidget {
  const PurchaseNoteSheet({required this.header, required this.reject, super.key});

  final PurchaseRequest header;
  final bool reject;

  @override
  State<PurchaseNoteSheet> createState() => _PurchaseNoteSheetState();
}

class _PurchaseNoteSheetState extends State<PurchaseNoteSheet> with _Saving {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    if (_note.text.trim().isEmpty) {
      setState(() => problem = widget.reject ? 'Please write why the request is rejected.' : 'Please write what must be fixed.');
      return;
    }
    final api = sl<PurchaseRequestApi>();
    save(() => widget.reject ? api.reject(widget.header.id, _note.text) : api.sendBack(widget.header.id, _note.text));
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(
        title: widget.reject ? 'Reject ${widget.header.number}' : 'Send ${widget.header.number} back',
        subtitle: widget.reject ? 'The requester is told why.' : 'The requester adds the bill and the real amount again.',
        button: widget.reject ? 'Reject' : 'Send back',
        color: widget.reject ? Px.red : Px.amber,
        busy: busy,
        problem: problem,
        onSubmit: _submit,
        children: [
          TextField(
            controller: _note, autofocus: true, maxLength: 500, minLines: 3, maxLines: 5,
            decoration: _field(widget.reject ? 'Why is it rejected?' : 'What must be fixed?'),
          ),
        ],
      );
}

/// The requester, after buying: the real amount, where it was bought and the bill as a photo or PDF (at least one).
class PurchaseBoughtSheet extends StatefulWidget {
  const PurchaseBoughtSheet({required this.header, super.key});

  final PurchaseRequest header;

  @override
  State<PurchaseBoughtSheet> createState() => _PurchaseBoughtSheetState();
}

class _PurchaseBoughtSheetState extends State<PurchaseBoughtSheet> with _Saving {
  final _amount = TextEditingController();
  final _supplier = TextEditingController();
  final _billNo = TextEditingController();
  final _note = TextEditingController();
  final List<File> _bills = [];

  @override
  void dispose() {
    _amount.dispose();
    _supplier.dispose();
    _billNo.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _add(PurchaseFileSource source) async {
    final left = purchaseFilesLeft(_bills.length);
    if (left == 0) return;
    try {
      final picked = await pickPurchaseFiles(source);
      if (picked.isNotEmpty && mounted) setState(() => _bills.addAll(picked.take(left)));
    } catch (e) {
      if (mounted) setState(() => problem = '$e');
    }
  }

  void _submit() {
    final amount = purchaseNumber(_amount.text);
    if (amount <= 0) {
      setState(() => problem = 'Real amount must be more than 0.');
      return;
    }
    if (_bills.isEmpty) {
      setState(() => problem = 'Please add the bill or receipt (photo or PDF).');
      return;
    }
    save(() => sl<PurchaseRequestApi>().bought(widget.header.id,
        actualAmount: amount, supplierName: _supplier.text, billNo: _billNo.text, note: _note.text, bills: _bills));
  }

  @override
  Widget build(BuildContext context) {
    final approved = widget.header.approvedAmount;
    final over = approved != null && purchaseNumber(_amount.text) > approved;
    return _SheetFrame(
      title: 'I bought it - add the bill',
      subtitle: '${widget.header.number} · approved up to ${rm(approved)}',
      button: 'Send bill',
      color: Px.brand,
      busy: busy,
      problem: problem,
      onSubmit: _submit,
      children: [
        TextField(controller: _amount, keyboardType: _money, onChanged: (_) => setState(() {}), decoration: _field('Real amount paid (RM) *', hint: 'As on the bill')),
        if (over)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Px.amberSoft, borderRadius: BorderRadius.circular(12)),
            child: Text('This is more than the approved ${rm(approved)}. Procurement will ask why - write it in the note.',
                style: Px.t(12.5, weight: FontWeight.w600, color: Px.amber)),
          ),
        TextField(controller: _supplier, decoration: _field('Bought from', hint: 'Shop / supplier')),
        TextField(controller: _billNo, decoration: _field('Bill / receipt no.')),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('BILL OR RECEIPT *', style: Px.caps),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < _bills.length; i++)
              Stack(children: [
                ClipRRect(borderRadius: BorderRadius.circular(12), child: PurchaseFilePreview(file: _bills[i], size: 76)),
                Positioned(
                  right: 2, top: 2,
                  child: GestureDetector(
                    onTap: () => setState(() => _bills.removeAt(i)),
                    child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close_rounded, size: 14, color: Colors.white)),
                  ),
                ),
              ]),
            _tile(Icons.photo_camera_outlined, 'Camera', () => _add(PurchaseFileSource.camera)),
            _tile(Icons.photo_library_outlined, 'Gallery', () => _add(PurchaseFileSource.gallery)),
            _tile(Icons.picture_as_pdf_outlined, 'PDF', () => _add(PurchaseFileSource.pdf)),
          ]),
        ]),
        TextField(controller: _note, maxLength: 500, minLines: 1, maxLines: 3, decoration: _field('Note (optional)')),
      ],
    );
  }

  Widget _tile(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 76, height: 76,
          decoration: BoxDecoration(color: Px.brandSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: Px.line)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Px.brand),
            const SizedBox(height: 4),
            Text(label, style: Px.t(11, weight: FontWeight.w700, color: Px.brand)),
          ]),
        ),
      );
}

/// Procurement: close with "procurement use only" (selected supplier, final amount, PO no). A bill above the approved
/// amount needs a note.
class PurchaseCloseSheet extends StatefulWidget {
  const PurchaseCloseSheet({required this.header, super.key});

  final PurchaseRequest header;

  @override
  State<PurchaseCloseSheet> createState() => _PurchaseCloseSheetState();
}

class _PurchaseCloseSheetState extends State<PurchaseCloseSheet> with _Saving {
  late final _amount = TextEditingController(text: (widget.header.actualAmount ?? 0).toStringAsFixed(2));
  late final _supplier = TextEditingController(text: widget.header.supplierName ?? '');
  final _poNo = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _supplier.dispose();
    _poNo.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = purchaseNumber(_amount.text);
    if (amount <= 0) {
      setState(() => problem = 'Final amount must be more than 0.');
      return;
    }
    if (widget.header.over && _note.text.trim().isEmpty) {
      setState(() => problem = 'The bill is more than approved. Please write a note to close it, or send it back.');
      return;
    }
    save(() => sl<PurchaseRequestApi>().close(widget.header.id,
        selectedSupplier: _supplier.text, finalAmount: amount, poNo: _poNo.text, note: _note.text));
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.header;
    return _SheetFrame(
      title: 'Close ${h.number}',
      subtitle: 'Bill ${rm(h.actualAmount)} · approved ${rm(h.approvedAmount)}',
      button: 'Close request',
      color: Px.green,
      busy: busy,
      problem: problem,
      onSubmit: _submit,
      children: [
        if (h.over)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Px.redSoft, borderRadius: BorderRadius.circular(12)),
            child: Text('The bill is more than approved. A note is needed to close it.', style: Px.t(12.5, weight: FontWeight.w700, color: Px.red)),
          ),
        TextField(controller: _supplier, decoration: _field('Selected supplier')),
        TextField(controller: _amount, keyboardType: _money, decoration: _field('Final amount (RM)')),
        TextField(controller: _poNo, decoration: _field('PO no. (if any)')),
        TextField(controller: _note, maxLength: 500, minLines: 2, maxLines: 4, decoration: _field(h.over ? 'Closing note *' : 'Closing note (optional)')),
      ],
    );
  }
}
