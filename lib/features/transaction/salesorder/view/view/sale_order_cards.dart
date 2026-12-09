import 'package:flutter/material.dart';
import 'package:maleva/core/colors/colors.dart' as colour;
import 'package:maleva/core/theme/app_typography.dart';
import 'package:maleva/features/transaction/salesorder/models/sale_order_master_model.dart';

// The Sales Order list on a phone (owner 2026-12-05: "easy to view on the page, good look"): one card per job
// instead of the 15-column table, a search box over the loaded jobs, and a big "New sale order" button. Tablets
// keep the table. The colour is the list's own rule: red = no pickup and no ETA, yellow = no pickup, green otherwise.

/// The list's colour rule for a job (unchanged from the table).
Color jobStripColor(SaleOrderMasterModel m) {
  final hasPickup = m.SPickupDate.trim().isNotEmpty;
  final hasETA = m.SETA.trim().isNotEmpty;
  final hasOETA = m.SOETA.trim().isNotEmpty;
  if (!hasPickup && !hasETA && !hasOETA) return colour.red;
  if (!hasPickup) return colour.yellow;
  if (hasETA || hasOETA) return colour.green;
  return m.JobMasterRefId == 10 ? colour.brand : colour.green;
}

/// Words in any order across order no, customer, end customer, vessels, port, status and handler.
bool jobMatches(SaleOrderMasterModel m, String query) {
  final words = query.toUpperCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final text = [
    m.BillNoDisplay, m.CustomerName, m.EndCustomerName, m.Loadingvesselname, m.Offvesselname, m.SPort, m.JobStatus,
    m.HandledByName, m.EmployeeName,
  ].join(' ').toUpperCase();
  return words.every(text.contains);
}

/// The phone list: search, a count, and a card per job.
class SaleOrderPhoneList extends StatefulWidget {
  const SaleOrderPhoneList({
    super.key,
    required this.jobs,
    required this.onOpen,
    required this.onDo,
    required this.onInvoice,
    this.header,
  });

  /// Shown under the search (the filters in use).
  final Widget? header;

  final List<SaleOrderMasterModel> jobs;
  final ValueChanged<SaleOrderMasterModel> onOpen;
  final ValueChanged<SaleOrderMasterModel> onDo;
  final ValueChanged<SaleOrderMasterModel> onInvoice;

  @override
  State<SaleOrderPhoneList> createState() => _SaleOrderPhoneListState();
}

class _SaleOrderPhoneListState extends State<SaleOrderPhoneList> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _query.isEmpty ? widget.jobs : widget.jobs.where((j) => jobMatches(j, _query)).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: TextField(
          key: const Key('job-search'),
          controller: _search,
          textCapitalization: TextCapitalization.characters,
          onChanged: (v) => setState(() => _query = v.trim()),
          decoration: InputDecoration(
            hintText: 'Search job no, customer, vessel…',
            prefixIcon: const Icon(Icons.search_rounded, color: colour.brand),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: colour.border)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: colour.brand, width: 1.5)),
          ),
        ),
      ),
      if (widget.header != null) Padding(padding: const EdgeInsets.only(top: 4), child: widget.header!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
        child: Row(children: [
          Text(
            _query.isEmpty ? '${widget.jobs.length} jobs' : '${shown.length} of ${widget.jobs.length} jobs',
            key: const Key('job-count'),
            style: AppTypography.bodySmall(color: colour.textSub).copyWith(fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          Text('Tap a job to open it', style: AppTypography.bodySmall(color: colour.textSub)),
        ]),
      ),
      Expanded(
        child: shown.isEmpty
            ? Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.search_off_rounded, size: 48, color: colour.border),
                  const SizedBox(height: 8),
                  Text(_query.isEmpty ? 'No jobs in these dates' : 'No job matches "$_query"',
                      style: AppTypography.bodyLarge(color: colour.textSub)),
                ]),
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 150),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: shown.length,
                itemBuilder: (_, i) => SaleOrderJobCard(
                  job: shown[i],
                  onOpen: () => widget.onOpen(shown[i]),
                  onDo: () => widget.onDo(shown[i]),
                  onInvoice: () => widget.onInvoice(shown[i]),
                ),
              ),
      ),
    ]);
  }
}

/// One job: order no and status, customer, vessel with its ETA (or pickup), handler, and DO / invoice / open.
class SaleOrderJobCard extends StatelessWidget {
  const SaleOrderJobCard({super.key, required this.job, required this.onOpen, required this.onDo, required this.onInvoice});

  final SaleOrderMasterModel job;
  final VoidCallback onOpen;
  final VoidCallback onDo;
  final VoidCallback onInvoice;

  @override
  Widget build(BuildContext context) {
    final tone = jobStripColor(job);
    final vessel = job.Loadingvesselname.trim().isNotEmpty ? job.Loadingvesselname.trim() : job.Offvesselname.trim();
    final eta = job.Loadingvesselname.trim().isNotEmpty ? job.SETA.trim() : job.SOETA.trim();
    final handler = job.HandledByName.trim().isNotEmpty ? job.HandledByName.trim() : job.EmployeeName.trim();
    return Padding(
      key: ValueKey('job-card-${job.Id}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onOpen,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colour.border),
              boxShadow: const [BoxShadow(color: Color(0x0A1555F3), blurRadius: 8, offset: Offset(0, 2))],
            ),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // the list's colour rule as a side bar
                Container(width: 5, color: tone),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Text(job.BillNoDisplay.trim().isEmpty ? 'Job ${job.Id}' : job.BillNoDisplay.trim(),
                              style: AppTypography.bodyLarge(color: colour.brand, fontWeight: FontWeight.w800)),
                        ),
                        if (job.JobStatus.trim().isNotEmpty)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: tone.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(job.JobStatus.trim().toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall(color: tone == colour.yellow ? Colors.orange.shade900 : tone)
                                      .copyWith(fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 4),
                      Text(job.CustomerName.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyLarge(color: colour.textMain, fontWeight: FontWeight.w600)),
                      if (job.EndCustomerName.trim().isNotEmpty)
                        Text('for ${job.EndCustomerName.trim()}',
                            style: AppTypography.bodySmall(color: colour.textSub), overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 6),
                      Wrap(spacing: 12, runSpacing: 4, children: [
                        if (vessel.isNotEmpty) _info(Icons.directions_boat_outlined, eta.isEmpty ? vessel : '$vessel · $eta'),
                        if (job.SPickupDate.trim().isNotEmpty) _info(Icons.local_shipping_outlined, job.SPickupDate.trim()),
                        if (job.SPort.trim().isNotEmpty) _info(Icons.place_outlined, job.SPort.trim()),
                      ]),
                      const SizedBox(height: 4),
                      Row(children: [
                        if (handler.isNotEmpty) ...[
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: colour.brandLight,
                            child: Text(handler.substring(0, 1).toUpperCase(),
                                style: AppTypography.bodySmall(color: colour.brand).copyWith(fontSize: 10, fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(handler,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall(color: colour.textSub)),
                          ),
                        ] else
                          const Spacer(),
                        _action(Icons.assignment_outlined, 'DO', Colors.orange.shade700, onDo, 'job-do-${job.Id}'),
                        _action(Icons.receipt_long_outlined, 'Invoice', Colors.purple, onInvoice, 'job-invoice-${job.Id}'),
                        const Icon(Icons.chevron_right_rounded, color: colour.textSub),
                      ]),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _info(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: colour.textSub),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall(color: colour.textSub)),
        ),
      ]);

  Widget _action(IconData icon, String tip, Color color, VoidCallback onTap, String key) => IconButton(
        key: Key(key),
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
        icon: Icon(icon, size: 20, color: color),
      );
}

/// The big "New sale order" button (bottom right of the list).
class NewSaleOrderButton extends StatelessWidget {
  const NewSaleOrderButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
        key: const Key('new-sale-order'),
        heroTag: 'new-sale-order',
        onPressed: onPressed,
        backgroundColor: colour.brand,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New sale order', style: TextStyle(fontWeight: FontWeight.w700)),
      );
}
