import 'package:flutter/material.dart';
import 'package:maleva/core/charges_check/charges_hint_api.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/save_review.dart';

// Review before save (change sale-order-review-before-save, owner 2026-12-05): the whole job on one page, grouped
// like the web's single window. Every marked row has Fix (back to the form, at that box). The job is saved only
// from here: "Save job", or "Fix first" while something stops the save. The page only reads; the form saves.

/// What the user chose on the review page.
sealed class ReviewChoice {
  const ReviewChoice();
}

class ReviewSave extends ReviewChoice {
  const ReviewSave();
}

/// Back to the form at [tabIndex], scrolled to [fieldId] when given.
class ReviewFix extends ReviewChoice {
  const ReviewFix(this.tabIndex, [this.fieldId]);
  final int tabIndex;
  final String? fieldId;
}

/// Opens the review page; null when closed with Keep editing / back.
Future<ReviewChoice?> showSaleOrderReview(
  BuildContext context,
  SaveReview review, {
  required bool isNew,
  required String headline,
  Future<ChargesHint> Function()? loadHint,
}) {
  return Navigator.of(context).push<ReviewChoice>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => SaleOrderReviewPage(review: review, isNew: isNew, headline: headline, loadHint: loadHint),
  ));
}

class SaleOrderReviewPage extends StatefulWidget {
  const SaleOrderReviewPage({super.key, required this.review, required this.isNew, required this.headline, this.loadHint});

  final SaveReview review;
  final bool isNew;

  /// `DAIKIN · IMPORT · NEW`.
  final String headline;

  /// The charges hint for the job as typed (null: not asked, e.g. no customer yet).
  final Future<ChargesHint> Function()? loadHint;

  @override
  State<SaleOrderReviewPage> createState() => _SaleOrderReviewPageState();
}

class _SaleOrderReviewPageState extends State<SaleOrderReviewPage> {
  ChargesHint _hint = ChargesHint.none;

  @override
  void initState() {
    super.initState();
    final load = widget.loadHint;
    if (load != null) {
      load().then((h) {
        if (mounted) setState(() => _hint = h);
      }).catchError((Object e) {
        // the hint never stops the review: a failure only leaves the box off
        debugPrint('charges hint: $e');
      });
    }
  }

  List<UsualCharge> get _usual => _hint.enabled ? _hint.missing : const [];

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    final blocking = review.blocking;
    final warnings = review.warnings + _usual.length;
    return Scaffold(
      backgroundColor: colour.surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: colour.brandDark,
        elevation: 0,
        leading: IconButton(
            tooltip: 'Keep editing', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
        title: Text(widget.isNew ? 'Check the new job' : 'Check your changes',
            style: AppTypography.heading2(color: colour.brandDark)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _Banner(blocking: blocking.length, warnings: warnings, changes: widget.isNew ? 0 : review.changes),
          if (widget.headline.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(widget.headline,
                  key: const Key('review-headline'), style: AppTypography.bodyLarge(color: colour.brandDark, fontWeight: FontWeight.bold)),
            ),
          for (final s in review.sections) ...[
            _SectionCard(section: s),
            if (s.title == 'Items & charges' && _usual.isNotEmpty) _UsualCard(hint: _hint),
          ],
        ],
      ),
      bottomNavigationBar: _Buttons(firstBlocking: review.firstBlocking),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.blocking, required this.warnings, required this.changes});
  final int blocking;
  final int warnings;
  final int changes;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon, String text) = blocking > 0
        ? (colour.red.withValues(alpha: 0.1), colour.red, Icons.block_rounded,
            '${blocking == 1 ? '1 thing' : '$blocking things'} to fix before saving'
                '${warnings > 0 ? ', $warnings to check' : ''}.')
        : warnings > 0
            ? (Colors.orange.withValues(alpha: 0.12), Colors.orange.shade800, Icons.warning_amber_rounded,
                '$warnings ${warnings == 1 ? 'thing looks' : 'things look'} wrong. Check, or save as it is.')
            : (colour.green.withValues(alpha: 0.12), colour.green, Icons.check_circle_outline_rounded,
                'Everything looks right.');
    return Container(
      key: const Key('review-banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(icon, color: fg, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: AppTypography.bodyLarge(color: fg)),
            if (changes > 0)
              Text('$changes ${changes == 1 ? 'change' : 'changes'} since you opened the job (marked blue).',
                  style: AppTypography.bodySmall(color: colour.brand)),
          ]),
        ),
      ]),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});
  final ReviewSection section;

  @override
  Widget build(BuildContext context) {
    final problems = section.problems;
    final stops = section.rows.any((r) => r.blocks);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: stops ? colour.red.withValues(alpha: 0.5) : problems > 0 ? Colors.orange.shade300 : colour.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 4, 2),
          child: Row(children: [
            Expanded(
                child: Text(section.title,
                    style: AppTypography.bodyLarge(color: colour.brandDark, fontWeight: FontWeight.bold))),
            if (problems > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: (stops ? colour.red : Colors.orange).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10)),
                child: Text(stops ? 'Fix' : '$problems to check',
                    style: AppTypography.bodySmall(color: stops ? colour.red : Colors.orange.shade800)),
              ),
            TextButton.icon(
              onPressed: () => Navigator.pop(context, ReviewFix(section.tabIndex)),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Edit'),
            ),
          ]),
        ),
        const Divider(height: 1, color: colour.border),
        for (final r in section.rows) _Row(row: r),
        const SizedBox(height: 8),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row});
  final ReviewRow row;

  @override
  Widget build(BuildContext context) {
    final Color valueColor = switch (row.level) {
      ReviewLevel.ok => row.changed ? colour.brand : colour.textMain,
      ReviewLevel.warning => Colors.orange.shade800,
      ReviewLevel.missing => colour.red,
    };
    final fix = row.marked || row.changed;
    return InkWell(
      key: Key('review-row-${row.label}'),
      onTap: fix ? () => Navigator.pop(context, ReviewFix(row.tabIndex, row.fieldId)) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 112, child: Text(row.label, style: AppTypography.bodySmall(color: colour.textSub))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.value, style: AppTypography.bodyLarge(color: valueColor)),
              if (row.note != null && row.marked)
                Row(children: [
                  Icon(row.blocks ? Icons.block_rounded : Icons.warning_amber_rounded, size: 13, color: valueColor),
                  const SizedBox(width: 4),
                  Flexible(child: Text(row.note!, style: AppTypography.bodySmall(color: valueColor))),
                ]),
              if (row.changed)
                Text(row.was!.isEmpty ? 'Changed (was empty)' : 'Changed (was ${row.was})',
                    style: AppTypography.bodySmall(color: colour.brand)),
            ]),
          ),
          if (row.marked)
            TextButton(
              key: Key('review-fix-${row.label}'),
              style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: row.blocks ? colour.red : Colors.orange.shade800),
              onPressed: () => Navigator.pop(context, ReviewFix(row.tabIndex, row.fieldId)),
              child: const Text('Fix'),
            )
          else
            const SizedBox(width: 8),
        ]),
      ),
    );
  }
}

/// The web's "Usually also charged on jobs like this" (cc1 step 3), read only.
class _UsualCard extends StatelessWidget {
  const _UsualCard({required this.hint});
  final ChargesHint hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('review-usual-charges'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.lightbulb_outline_rounded, size: 18, color: Colors.orange.shade800),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Usually also charged on jobs like this',
                style: AppTypography.bodyLarge(color: Colors.orange.shade900, fontWeight: FontWeight.bold)),
          ),
        ]),
        if (hint.comparedLabel.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(hint.comparedLabel, style: AppTypography.bodySmall(color: colour.textSub)),
          ),
        const SizedBox(height: 6),
        for (final m in hint.missing)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Expanded(child: Text(m.name, style: AppTypography.bodyLarge(color: colour.textMain))),
              Text('${m.rateText} · ${m.jobsWith}/${m.jobs} jobs', style: AppTypography.bodySmall(color: colour.textSub)),
            ]),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => Navigator.pop(context, const ReviewFix(ReviewTab.job, kItemsFieldId)),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Add on the items'),
          ),
        ),
      ]),
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.firstBlocking});
  final ReviewRow? firstBlocking;

  @override
  Widget build(BuildContext context) {
    final fix = firstBlocking;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: colour.border))),
        child: Row(children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => Navigator.pop(context),
              child: const Text('Keep editing'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              key: const Key('review-save'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: fix == null ? colour.brand : colour.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: Icon(fix == null ? Icons.save_rounded : Icons.edit_rounded),
              // something stops the save: open its box instead of saving
              onPressed: () =>
                  Navigator.pop(context, fix == null ? const ReviewSave() : ReviewFix(fix.tabIndex, fix.fieldId)),
              label: Text(fix == null ? 'Save job' : 'Fix first'),
            ),
          ),
        ]),
      ),
    );
  }
}
