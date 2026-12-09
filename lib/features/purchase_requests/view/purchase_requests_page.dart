import 'dart:async';
import 'package:maleva/features/ir_report/presentation/ir_report_button.dart';

import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/purchase_request/purchase_request_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/menu/menulist.dart';

import '../purchase_request_text.dart';
import 'purchase_request_detail_page.dart';
import 'purchase_request_form_page.dart';

/// Purchase requests (procurement request form, owner 2026-11-12). Every employee raises a request and follows their
/// own; a procurement person (role 1900 or the extra job) also sees everyone's and approves / closes them.
/// [home] is the procurement sign-in's dashboard: the same page with the side menu instead of a back arrow.
class PurchaseRequestsPage extends StatefulWidget {
  const PurchaseRequestsPage({this.home = false, super.key});

  final bool home;

  @override
  State<PurchaseRequestsPage> createState() => _PurchaseRequestsPageState();
}

class _PurchaseRequestsPageState extends State<PurchaseRequestsPage> {
  final _api = sl<PurchaseRequestApi>();
  final _search = TextEditingController();
  Timer? _debounce;
  PurchaseRequestMe? _me;
  PurchaseRequestListing _listing = const PurchaseRequestListing(requests: [], counts: {});
  bool _all = false;
  String _status = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final me = await _api.me();
      if (!mounted) return;
      setState(() {
        _me = me;
        _all = me.canSeeAll;
      });
    } catch (_) {
      // the list below shows the problem
    }
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final listing = await _api.list(all: _all, status: _status, q: _search.text);
      if (mounted) setState(() => _listing = listing);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _typed(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  Future<void> _newRequest() async {
    // the form's department list comes with "me"; try once more when it did not load
    if (_me == null) await _start();
    if (!mounted) return;
    if (_me == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The form could not be loaded. Please try again.')));
      return;
    }
    final sent = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => PurchaseRequestFormPage(me: _me)));
    if (sent == true) _load();
  }

  Future<void> _open(PurchaseRequest r) async {
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => PurchaseRequestDetailPage(id: r.id, number: r.number)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final canSeeAll = _me?.canSeeAll ?? false;
    return Scaffold(
      backgroundColor: Px.page,
      drawer: widget.home ? const Menulist() : null,
      appBar: AppBar(
        title: const Text('Purchase Requests'),
        flexibleSpace: Container(decoration: const BoxDecoration(gradient: Px.gradient)),
        foregroundColor: Colors.white,
        // owner 2026-12-09: Incident Reports on every role's home (Procurement's home is this page)
        actions: [if (widget.home) const IrReportButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newRequest,
        backgroundColor: Px.brand,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_shopping_cart_rounded),
        label: const Text('New request'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
          children: [
            if (canSeeAll) _scopeSwitch(),
            if (canSeeAll) const SizedBox(height: 10),
            TextField(
              controller: _search,
              onChanged: _typed,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'PRF no, item, person, supplier',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.line)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.line)),
              ),
            ),
            const SizedBox(height: 10),
            _statusChips(),
            const SizedBox(height: 12),
            if (_loading) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
            if (!_loading && _error != null) _message(Icons.error_outline_rounded, _error!, Px.red),
            if (!_loading && _error == null && _listing.requests.isEmpty)
              _message(Icons.shopping_cart_outlined, 'No request here yet.\nNeed to buy something for work? Tap "New request".', Px.sub),
            if (!_loading) for (final r in _listing.requests) _card(r, showRequester: canSeeAll && _all),
          ],
        ),
      ),
    );
  }

  Widget _scopeSwitch() => SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, label: Text('All requests'), icon: Icon(Icons.groups_2_outlined)),
          ButtonSegment(value: false, label: Text('My requests'), icon: Icon(Icons.person_outline_rounded)),
        ],
        selected: {_all},
        onSelectionChanged: (picked) {
          setState(() => _all = picked.first);
          _load();
        },
      );

  Widget _statusChips() {
    final total = _listing.counts.values.fold<int>(0, (sum, n) => sum + n);
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _chip('', 'All', total, Px.brand, Px.brandSoft),
          for (final s in purchaseStatuses.where((s) => s != 'CANCELLED'))
            _chip(s, purchaseStatusLabel(s), _listing.counts[s] ?? 0, purchaseStatusColors(s).$1, purchaseStatusColors(s).$2),
        ],
      ),
    );
  }

  Widget _chip(String status, String label, int count, Color color, Color soft) {
    final selected = _status == status;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: selected,
        showCheckmark: false,
        onSelected: (_) {
          setState(() => _status = status);
          _load();
        },
        backgroundColor: Colors.white,
        selectedColor: soft,
        side: BorderSide(color: selected ? color : Px.line),
        label: Text('$label  $count', style: Px.t(12, weight: FontWeight.w700, color: selected ? color : Px.sub)),
      ),
    );
  }

  Widget _message(IconData icon, String text, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(children: [
          Icon(icon, size: 44, color: color.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: Px.t(13, color: color)),
        ]),
      );

  Widget _card(PurchaseRequest r, {required bool showRequester}) {
    final (color, soft) = purchaseStatusColors(r.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Px.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Px.line),
        boxShadow: Px.shadow,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(r),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12)),
                child: Icon(purchaseStatusIcon(r.status), size: 20, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(purchaseItemsLabel(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.t(15, weight: FontWeight.w700)),
                  Text('${r.number} · ${purchaseWhen(r.requestedAt)}', style: Px.small),
                ]),
              ),
              if (r.urgent)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: Px.red, borderRadius: BorderRadius.circular(999)),
                  child: Text('URGENT', style: Px.t(10, weight: FontWeight.w800, color: Colors.white)),
                ),
            ]),
            if (showRequester) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.person_outline_rounded, size: 15, color: Px.sub),
                const SizedBox(width: 4),
                Expanded(
                  child: Text([r.requesterName, if ((r.department ?? '').isNotEmpty) r.department!].join(' · '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.t(12.5, color: Px.sub, weight: FontWeight.w600)),
                ),
              ]),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _amount('Estimate', rm(r.estimatedAmount), Px.ink)),
              if (r.approvedAmount != null) Expanded(child: _amount('Approved', rm(r.approvedAmount), Px.blue)),
              if (r.actualAmount != null) Expanded(child: _amount('Bill', rm(r.actualAmount), r.over ? Px.red : Px.green)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(999)),
                child: Text(purchaseStatusLabel(r.status), style: Px.t(11.5, weight: FontWeight.w700, color: color)),
              ),
              const Spacer(),
              Text(purchaseCategoryLabel(r.category), style: Px.small),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, size: 18, color: Px.muted),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _amount(String label, String value, Color color) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label.toUpperCase(), style: Px.caps),
        const SizedBox(height: 2),
        Text(value, style: Px.t(13.5, weight: FontWeight.w800, color: color)),
      ]);
}
