import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/purchase_request/purchase_request_api.dart';
import 'package:maleva/core/ui/premium.dart';

/// Words, colours and checks of the purchase request screens. Pure, so it is tested without the app.

const purchaseStatuses = ['REQUESTED', 'APPROVED', 'BOUGHT', 'CLOSED', 'REJECTED', 'CANCELLED'];

const purchaseDocParts = {
  'quotation': 'Supplier quotation',
  'specification': 'Specification / scope of work',
  'jobDocument': 'Job order / project document',
  'other': 'Other',
};

const maxPurchaseLines = 20;
const maxPurchaseFiles = 8;

String purchaseStatusLabel(String status) => switch (status) {
      'REQUESTED' => 'Waiting approval',
      'APPROVED' => 'Approved - to buy',
      'BOUGHT' => 'Bill added - to close',
      'CLOSED' => 'Closed',
      'REJECTED' => 'Rejected',
      'CANCELLED' => 'Cancelled',
      _ => status,
    };

/// (text colour, soft background) of a status chip.
(Color, Color) purchaseStatusColors(String status) => switch (status) {
      'REQUESTED' => (Px.amber, Px.amberSoft),
      'APPROVED' => (Px.blue, Px.blueSoft),
      'BOUGHT' => (const Color(0xFF6941C6), const Color(0xFFF4F3FF)),
      'CLOSED' => (Px.green, Px.greenSoft),
      'REJECTED' => (Px.red, Px.redSoft),
      _ => (Px.sub, Px.soft),
    };

IconData purchaseStatusIcon(String status) => switch (status) {
      'REQUESTED' => Icons.hourglass_top_rounded,
      'APPROVED' => Icons.shopping_bag_outlined,
      'BOUGHT' => Icons.receipt_long_outlined,
      'CLOSED' => Icons.verified_outlined,
      'REJECTED' => Icons.cancel_outlined,
      _ => Icons.block_outlined,
    };

String purchaseCategoryLabel(String code) => switch (code) {
      'SAFETY' => 'Safety',
      'OFFICE' => 'Office',
      'TRUCK' => 'Truck / parts',
      'TOOLS' => 'Tools',
      'IT' => 'IT',
      'CLEANING' => 'Cleaning',
      _ => 'Other',
    };

String purchaseDocLabel(String kind) => switch (kind) {
      'QUOTATION' => 'Quotation',
      'SPECIFICATION' => 'Specification',
      'JOB_DOCUMENT' => 'Job document',
      'BILL' => 'Bill / receipt',
      _ => 'Other',
    };

String purchaseActionLabel(String action) => switch (action) {
      'REQUESTED' => 'Requested',
      'APPROVED' => 'Approved',
      'REJECTED' => 'Rejected',
      'CANCELLED' => 'Cancelled',
      'BOUGHT' => 'Bought - bill added',
      'SENT_BACK' => 'Sent back to fix',
      'CLOSED' => 'Closed',
      _ => action,
    };

final _money = NumberFormat('#,##0.00', 'en');
final _when = DateFormat('dd/MM/yyyy HH:mm');

/// "RM 1,250.00".
String rm(double? amount) => 'RM ${_money.format(amount ?? 0)}';

String purchaseWhen(DateTime? at) => at == null ? '' : _when.format(at);

/// Typed text → number; empty or not a number → 0.
double purchaseNumber(String text) => double.tryParse(text.replaceAll(',', '').trim()) ?? 0;

double purchaseLineTotal(PurchaseLineDraft l) =>
    ((purchaseNumber(l.quantity) * purchaseNumber(l.unitPrice)) * 100 + 1e-7).roundToDouble() / 100;

double purchaseGrandTotal(List<PurchaseLineDraft> lines) =>
    (lines.fold<double>(0, (sum, l) => sum + purchaseLineTotal(l)) * 100 + 1e-7).roundToDouble() / 100;

/// What is wrong with the form, in the server's own words; null when it can be sent.
String? purchaseFormProblem(PurchaseRequestDraft d) {
  if (d.lines.isEmpty) return 'Please add what you want to buy (at least one item).';
  if (d.lines.length > maxPurchaseLines) return 'A request can have $maxPurchaseLines items at most. Please raise a second request.';
  for (var i = 0; i < d.lines.length; i++) {
    final l = d.lines[i];
    if (l.description.trim().isEmpty) return 'Item ${i + 1}: please write what you want to buy.';
    if (purchaseNumber(l.quantity) <= 0) return 'Item ${i + 1}: Quantity must be more than 0.';
    if (purchaseNumber(l.unitPrice) <= 0) return 'Item ${i + 1}: Estimated unit price must be more than 0.';
  }
  if (d.reason.trim().isEmpty) return 'Please write why it is needed.';
  if (d.department.trim().isEmpty) return 'Please choose the department.';
  return null;
}

/// "Safety net" or "Safety net +2 more".
String purchaseItemsLabel(PurchaseRequest r) {
  final first = (r.firstItem ?? '').trim().isEmpty ? 'Purchase' : r.firstItem!.trim();
  return r.lineCount > 1 ? '$first +${r.lineCount - 1} more' : first;
}

/// Where the request stands on the four steps: 0 requested, 1 approved, 2 bought, 3 closed; -1 = stopped.
int purchaseStep(String status) => switch (status) {
      'REQUESTED' => 0,
      'APPROVED' => 1,
      'BOUGHT' => 2,
      'CLOSED' => 3,
      _ => -1,
    };

/// What the person looking at the request should do next, in one line.
String purchaseNextStep(PurchaseRequestDetail d) {
  if (d.canReview) return 'Please approve or reject this request.';
  if (d.canAddBill) return 'Approved. Buy it, then add the bill and the real amount.';
  if (d.canClose) return 'The bill is added. Check it, then close or send it back.';
  return switch (d.header.status) {
    'REQUESTED' => 'Waiting for a procurement person to approve.',
    'APPROVED' => 'Approved. Waiting for the requester to buy and add the bill.',
    'BOUGHT' => 'Bill added. Waiting for procurement to check and close.',
    'CLOSED' => 'Closed. Nothing more to do.',
    'REJECTED' => 'Rejected. Raise a new request if it is still needed.',
    _ => 'Cancelled by the requester.',
  };
}

/// "quote.pdf" from a full path.
String purchaseFileName(String path) => path.split(RegExp(r'[/\\]')).last;

/// How many more files may be added to a list that already has [have].
int purchaseFilesLeft(int have) => have >= maxPurchaseFiles ? 0 : maxPurchaseFiles - have;

/// The suppliers whose name has [query] in it (any case), names that start with it first; 60 at most.
List<String> purchaseSupplierMatches(List<String> suppliers, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return suppliers.take(60).toList();
  final starts = <String>[];
  final has = <String>[];
  for (final s in suppliers) {
    final name = s.toLowerCase();
    if (name.startsWith(q)) {
      starts.add(s);
    } else if (name.contains(q)) {
      has.add(s);
    }
  }
  return [...starts, ...has].take(60).toList();
}

/// True when the stored file is a picture the app can show inline (the rest opens outside the app).
bool purchaseFileIsImage(String path) {
  final p = path.toLowerCase();
  return p.endsWith('.jpg') || p.endsWith('.jpeg') || p.endsWith('.png') || p.endsWith('.webp');
}
