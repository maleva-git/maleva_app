import 'package:flutter/material.dart';
import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/core/quoted_prices/quoted_prices_api.dart';
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/tr_quote_fill.dart';

const _green = Color(0xFF047857);
const _greenText = Color(0xFF064E3B);
const _amber = Color(0xFF92400E);

/// TR fill from the quotation (change qp1-tr-fill), under the items of a TR job: what was filled
/// (Undo), or the quoted price with "Use" when the line has another rate or the job is a saved one;
/// the route's other quoted lines are offered with one tap, never filled. The web's TrQuoteFillNote.
class TrQuoteNoteCard extends StatelessWidget {
  const TrQuoteNoteCard({
    super.key,
    required this.note,
    required this.lines,
    required this.productIds,
    required this.onUndo,
    required this.onUse,
    required this.onAddExtra,
  });

  final TrQuoteNote? note;
  final List<SaleEditDetailModel> lines;
  final List<int> productIds;
  final VoidCallback onUndo;
  /// No rate: the quoted (or past jobs') rate; a rate: the rate the last jobs were billed.
  final void Function([double? rate]) onUse;
  final void Function(int itemId, double rate, String name) onAddExtra;

  @override
  Widget build(BuildContext context) {
    final n = note;
    if (n == null || (n.fill == null && n.applied == null && n.extras.isEmpty)) return const SizedBox.shrink();
    final f = n.fill;
    final index = f == null ? -1 : productIds.indexOf(f.itemId);
    final sameOnJob = f != null && index >= 0 && index < lines.length && (lines[index].SalesRate - f.rate).abs() <= 0.005;
    final extras = n.extras.where((e) => !productIds.contains(e.itemId)).toList();
    final where = f == null ? '' : trWhere(f);
    final jobs = f != null && f.source == kTrSourceJobs;
    final billed = f?.billedRate;
    final billedOnJob = billed != null && index >= 0 && index < lines.length && (lines[index].SalesRate - billed).abs() <= 0.005;
    final weight = f != null && f.byWeight ? ' (truck chosen from the weight)' : '';

    String? text;
    var colour = _greenText;
    if (n.applied != null && !n.stale && f != null) {
      text = 'Filled from ${trSourceText(f)}: ${trFillText(f)}$weight. Check and save the job.';
    } else if (n.applied != null && n.stale) {
      colour = _amber;
      text = f != null
          ? 'The quotation has ${trMoney(f.rate)} for ${f.truck.isNotEmpty ? f.truck : 'this truck'} now; the line still has the filled ${trMoney(n.applied!.rate)}.'
          : 'The quotation has no price for this truck or route now; the line still has the filled ${trMoney(n.applied!.rate)}.';
    } else if (f != null && !sameOnJob) {
      text = '${jobs ? 'Last jobs' : 'Quotation'} $where: ${trMoney(f.rate)}${f.qty > 1 ? ' × ${f.qty} trucks' : ''}$weight${n.undone ? ' · undone' : ''}';
    } else if (f != null) {
      text = '${jobs ? 'Rate as on the last jobs' : 'Rate as quoted'} ($where).';
    }
    final showUse = f != null && (n.applied == null || n.stale) && !sameOnJob;

    return Container(
      key: const Key('tr_quote_note'),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (text != null)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.request_quote_outlined, size: 16, color: _green)),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: AppTypography.bodySmall(color: colour))),
          ]),
        if (n.applied != null || showUse)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 22),
            child: Wrap(spacing: 8, children: [
              if (n.applied != null)
                TextButton.icon(
                  onPressed: onUndo,
                  icon: const Icon(Icons.undo, size: 16),
                  label: const Text('Undo'),
                  style: TextButton.styleFrom(foregroundColor: Colors.black54, visualDensity: VisualDensity.compact),
                ),
              if (showUse)
                FilledButton(
                  onPressed: () => onUse(),
                  style: FilledButton.styleFrom(backgroundColor: _green, visualDensity: VisualDensity.compact),
                  child: Text('Use ${trMoney(f.rate)}'),
                ),
            ]),
          ),
        if (f != null && billed != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 22),
            child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(
                'The last ${f.billedJobs.length} jobs on this route and truck (${trJobsText(f.billedJobs)}) were billed '
                '${trMoney(billed)}, not the quoted ${trMoney(f.rate)}: the quotation may be out of date.',
                style: AppTypography.bodySmall(color: _amber),
              ),
              if (!billedOnJob)
                OutlinedButton(
                  onPressed: () => onUse(billed),
                  style: OutlinedButton.styleFrom(foregroundColor: _amber, visualDensity: VisualDensity.compact),
                  child: Text('Use ${trMoney(billed)}'),
                ),
            ]),
          ),
        if (extras.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 22),
            child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('Also on the quotation:', style: AppTypography.bodySmall(color: Colors.black54)),
              for (final e in extras)
                OutlinedButton.icon(
                  onPressed: () => onAddExtra(e.itemId, e.rate, e.itemName.isNotEmpty ? e.itemName : e.line),
                  icon: const Icon(Icons.add, size: 14),
                  label: Text('${e.itemName.isNotEmpty ? e.itemName : e.line} ${trMoney(e.rate)}'),
                  style: OutlinedButton.styleFrom(foregroundColor: _green, visualDensity: VisualDensity.compact),
                ),
            ]),
          ),
      ]),
    );
  }
}
