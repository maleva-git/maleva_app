import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/core/ui/premium.dart';

import 'customer_detail_page.dart';
import 'customer_master_cubit.dart';
import 'customer_master_models.dart';

/// The admin dashboard's Customer tab (change `admin-customer-tab`): every customer of the company with its status,
/// jobs and what it still has to pay, from the same Java list the web Customer Master uses. Read only.
class CustomerMasterTab extends StatefulWidget {
  const CustomerMasterTab({super.key, this.api});

  /// For tests; the app uses the registered [CustomerApi].
  final CustomerApi? api;

  @override
  State<CustomerMasterTab> createState() => _CustomerMasterTabState();
}

class _CustomerMasterTabState extends State<CustomerMasterTab> with AutomaticKeepAliveClientMixin {
  late final CustomerApi _api = widget.api ?? sl<CustomerApi>();
  late final CustomerListCubit _cubit = CustomerListCubit(_api)..load();
  final _search = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  /// After an edit: reload the list and answer the saved customer's new row.
  Future<CustomerRow?> _reloadOne(int customerId) async {
    await _cubit.load();
    for (final r in _cubit.state.rows) {
      if (r.id == customerId) return r;
    }
    return null;
  }

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocProvider.value(
      value: _cubit,
      child: ColoredBox(
        color: Px.page,
        child: BlocBuilder<CustomerListCubit, CustomerListState>(
          builder: (context, state) => Column(children: [
            _searchBar(state),
            _chips(state),
            Expanded(child: _body(context, state)),
          ]),
        ),
      ),
    );
  }

  Widget _searchBar(CustomerListState state) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        child: TextField(
          controller: _search,
          onChanged: _cubit.setSearch,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search name or code',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: state.search.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _search.clear();
                      _cubit.setSearch('');
                    },
                  ),
            isDense: true,
            filled: true,
            fillColor: Px.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.line)),
            enabledBorder:
                OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.line)),
          ),
        ),
      );

  Widget _chips(CustomerListState state) {
    final counts = state.counts;
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          for (final f in CustomerFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(state.loaded ? '${f.label} ${counts[f]}' : f.label),
                selected: state.filter == f,
                onSelected: (_) => _cubit.setFilter(f),
                selectedColor: Px.brand,
                labelStyle: Px.t(13, weight: FontWeight.w600, color: state.filter == f ? Colors.white : Px.ink),
                backgroundColor: Px.card,
                side: const BorderSide(color: Px.line),
                showCheckmark: false,
              ),
            ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, CustomerListState state) {
    if (state.loading && !state.loaded) return const Center(child: CircularProgressIndicator());
    if (state.error != null && !state.loaded) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 40, color: Px.red),
            const SizedBox(height: 10),
            Text('Customers could not be loaded', style: Px.title),
            const SizedBox(height: 6),
            Text(state.error!, textAlign: TextAlign.center, style: Px.small),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: _cubit.load, icon: const Icon(Icons.refresh_rounded), label: const Text('Retry')),
          ]),
        ),
      );
    }
    final shown = state.shown;
    return RefreshIndicator(
      onRefresh: _cubit.load,
      child: shown.isEmpty
          ? ListView(children: const [
              SizedBox(height: 60),
              PEmpty(icon: Icons.people_outline_rounded, title: 'No customers', subtitle: 'Nothing matches this filter.'),
            ])
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
              itemCount: shown.length,
              itemBuilder: (context, i) => CustomerCard(
                row: shown[i],
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CustomerDetailPage(row: shown[i], api: _api, reload: _reloadOne),
                  ),
                ),
              ),
            ),
    );
  }
}

/// One customer in the list.
class CustomerCard extends StatelessWidget {
  const CustomerCard({super.key, required this.row, this.onTap});

  final CustomerRow row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final status = customerStatusLabel(row.status);
    final code = [row.code, row.accountCode].whereType<String>().join(' · ');
    return PCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Px.t(15, weight: FontWeight.w700)),
              if (code.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(code, maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.small),
              ],
            ]),
          ),
          if (status.isNotEmpty) ...[const SizedBox(width: 8), PChip(status, tone: customerStatusTone(row.status), dot: true)],
        ]),
        if (row.blacklisted || (row.customerType ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (row.blacklisted) const PChip('Black list', tone: Tone.red, icon: Icons.block_rounded),
            if ((row.customerType ?? '').isNotEmpty) PChip(customerTypeLabel(row.customerType), tone: Tone.brand),
          ]),
        ],
        const SizedBox(height: 10),
        Row(children: [
          _fact('Jobs this year', '${row.jobsThisYear}', sub: 'Total ${row.totalJobs}'),
          _fact('Still to pay', stillToPayText(row.payments), tone: row.owes ? Tone.red : Tone.green),
          _fact('Days to pay', row.daysToPay == null ? '—' : '${row.daysToPay} days',
              tone: daysToPayTone(row.daysToPay),
              sub: row.paidInvoicesCounted > 0 ? '${row.paidInvoicesCounted} paid' : null),
        ]),
      ]),
    );
  }

  Widget _fact(String label, String value, {Tone? tone, String? sub}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: Px.t(11, color: Px.muted, weight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Px.t(13, weight: FontWeight.w800, color: tone == null || tone == Tone.grey ? Px.ink : tone.fg)),
          if (sub != null) Text(sub, style: Px.t(11, color: Px.sub)),
        ]),
      );
}
