import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/lookups/customer_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:url_launcher/url_launcher.dart';

import 'customer_edit_page.dart';
import 'customer_master_cubit.dart';
import 'customer_master_models.dart';

/// A customer's page from the admin Customer tab (change `admin-customer-tab`): status, Job details and Payments
/// (the same two boxes as Edit Customer on the web), black list, contacts and tax details. Read only.
class CustomerDetailPage extends StatefulWidget {
  const CustomerDetailPage({super.key, required this.row, required this.api, this.reload});

  final CustomerRow row;
  final CustomerApi api;

  /// Reloads the customer list after a save and answers this customer's new row (null keeps the old one).
  final Future<CustomerRow?> Function(int customerId)? reload;

  @override
  State<CustomerDetailPage> createState() => _CustomerDetailPageState();
}

class _CustomerDetailPageState extends State<CustomerDetailPage> {
  late CustomerRow row = widget.row;
  late final CustomerDetailCubit _cubit = CustomerDetailCubit(widget.api, widget.row.id)..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  /// Edit (change `app-customer-edit`); after a save the page shows the saved values.
  Future<void> _edit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerEditPage(
          customerId: row.id,
          api: widget.api,
          suggestedRating: _cubit.state.payments.data?.suggestedRating ?? row.suggestedRating,
        ),
      ),
    );
    if (saved != true || !mounted) return;
    final fresh = await widget.reload?.call(row.id);
    if (!mounted) return;
    if (fresh != null) setState(() => row = fresh);
    _cubit.load();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
        value: _cubit,
        child: Scaffold(
          backgroundColor: Px.page,
          appBar: AppBar(
            title: Text(row.displayName ?? row.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            backgroundColor: Px.brand,
            foregroundColor: Colors.white,
            actions: [
              TextButton.icon(
                onPressed: _edit,
                icon: const Icon(Icons.edit_rounded, color: Colors.white),
                label: const Text('Edit', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          body: BlocBuilder<CustomerDetailCubit, CustomerDetailState>(
            builder: (context, state) => RefreshIndicator(
              onRefresh: context.read<CustomerDetailCubit>().load,
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 32), children: [
                _header(state),
                if (row.blacklisted) _blacklist(),
                const PSection('Job details'),
                _jobs(context, state.jobs),
                const PSection('Payments'),
                _payments(context, state.payments),
                const PSection('Contacts'),
                _contacts(context),
                const PSection('Company details'),
                _company(),
              ]),
            ),
          ),
        ),
      );

  Widget _header(CustomerDetailState state) {
    final status = state.jobs.data?.status ?? row.status;
    final label = customerStatusLabel(status);
    final rating = ratingLabel(row.paymentRating);
    final suggested = ratingLabel(state.payments.data?.suggestedRating ?? row.suggestedRating);
    return PCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(row.name, style: Px.title),
        const SizedBox(height: 4),
        Text([row.code, row.accountCode, row.companyCode].whereType<String>().join(' · '), style: Px.small),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (label.isNotEmpty) PChip(label, tone: customerStatusTone(status), dot: true),
          if ((row.customerType ?? '').isNotEmpty) PChip(customerTypeLabel(row.customerType)),
          if ((row.currency ?? '').isNotEmpty) PChip(row.currency!, tone: Tone.grey),
          if (rating.isNotEmpty) PChip('Pays: $rating', tone: ratingTone(row.paymentRating)),
          if (rating.isEmpty && suggested.isNotEmpty) PChip('Suggest: $suggested', tone: Tone.grey),
        ]),
        if (customerStatusHint(status).isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(customerStatusHint(status), style: Px.small),
        ],
      ]),
    );
  }

  Widget _blacklist() => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: PCard(
          color: Px.redSoft,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.block_rounded, color: Px.red),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('On the black list', style: Px.t(14, weight: FontWeight.w800, color: Px.red)),
                if (row.blacklistReason != null) ...[const SizedBox(height: 4), Text(row.blacklistReason!, style: Px.body)],
                if (row.blacklistedDate != null) ...[
                  const SizedBox(height: 2),
                  Text('Since ${dayText(row.blacklistedDate)}', style: Px.small),
                ],
              ]),
            ),
          ]),
        ),
      );

  Widget _box<T>(BuildContext context, BoxState<T> box, VoidCallback retry, Widget Function(T data) child) {
    if (box.loading) {
      return const PCard(child: Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())));
    }
    if (box.error != null || box.data == null) {
      return PCard(
        child: Row(children: [
          Expanded(child: Text(box.error ?? 'Not loaded', style: Px.t(13, color: Px.red))),
          TextButton(onPressed: retry, child: const Text('Retry')),
        ]),
      );
    }
    return PCard(child: child(box.data as T));
  }

  Widget _jobs(BuildContext context, BoxState<CustomerJobSummary> box) =>
      _box(context, box, context.read<CustomerDetailCubit>().loadJobs, (j) {
        return Column(children: [
          PRow('Since the start', '${j.totalJobs}', strong: true),
          PRow('Kind', 'MY ${j.shipSpareJobs} · TR ${j.transportJobs}'),
          PRow('This year', '${j.jobsThisYear}'),
          PRow('This month', '${j.jobsThisMonth}'),
          PRow('Open now', '${j.openJobs}'),
          PRow('Cancelled', '${j.cancelledJobs}'),
          PRow('First job', dayText(j.firstJobDate)),
          PRow('Last job', dayText(j.lastJobDate)),
          PRow('Customer since', dayText(j.registeredOn)),
        ]);
      });

  Widget _payments(BuildContext context, BoxState<CustomerPaymentSummary> box) =>
      _box(context, box, context.read<CustomerDetailCubit>().loadPayments, (p) {
        final owes = owesMoney(p.byCurrency);
        final currency = paymentCurrency(p.byCurrency, fallback: row.currency);
        final oldTone = (p.oldestUnpaidDays ?? 0) > oldUnpaidDays ? Px.red : Px.ink;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Still to pay', style: Px.label),
          const SizedBox(height: 2),
          Text(stillToPayText(p.byCurrency),
              style: Px.t(20, weight: FontWeight.w800, color: owes ? Px.red : Px.green, spacing: -0.4)),
          if (p.unpaidInvoices > 0) Text('${p.unpaidInvoices} unpaid', style: Px.small),
          const SizedBox(height: 8),
          PRow('Invoiced', moneyLinesText(p.byCurrency, (m) => m.invoiced)),
          PRow('Paid', moneyLinesText(p.byCurrency, (m) => m.paid)),
          if (p.byCurrency.any((m) => m.credit.abs() >= 0.005)) PRow('Credit notes', moneyLinesText(p.byCurrency, (m) => m.credit)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(children: [
              Expanded(flex: 5, child: Text('Oldest unpaid', style: Px.t(14, color: Px.sub))),
              Expanded(
                flex: 6,
                child: Text(dayWithAge(p.oldestUnpaidDate, p.oldestUnpaidDays),
                    textAlign: TextAlign.right, style: Px.t(14, weight: FontWeight.w600, color: oldTone)),
              ),
            ]),
          ),
          PRow('Last payment',
              p.lastPaymentDate == null ? 'None yet' : '${dayText(p.lastPaymentDate)} · ${moneyText(currency, p.lastPaymentAmount)}'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(children: [
              Expanded(flex: 5, child: Text('Days to pay (12 months)', style: Px.t(14, color: Px.sub))),
              Expanded(
                flex: 6,
                child: Text(
                    p.daysToPay == null ? '—' : '${p.daysToPay} days · ${p.paidInvoicesCounted} paid',
                    textAlign: TextAlign.right,
                    style: Px.t(14, weight: FontWeight.w700, color: daysToPayTone(p.daysToPay) == Tone.grey ? Px.sub : daysToPayTone(p.daysToPay).fg)),
              ),
            ]),
          ),
        ]);
      });

  Widget _contacts(BuildContext context) {
    final people = <(String, String?, String?, String?)>[
      ('Office', null, row.mobileNo ?? row.whatsapp, row.email),
      ('Owner', row.ownerName, row.ownerPhone, row.ownerEmail),
      ('Other', row.otherName, row.otherPhone, row.otherEmail),
    ].where((p) => p.$2 != null || p.$3 != null || p.$4 != null).toList();
    return PCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (people.isEmpty) Text('No contacts saved', style: Px.small),
        for (final p in people)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.$2 == null ? p.$1 : '${p.$1} · ${p.$2}', style: Px.t(14, weight: FontWeight.w700)),
                  if (p.$3 != null) Text(p.$3!, style: Px.small),
                  if (p.$4 != null) Text(p.$4!, style: Px.small),
                ]),
              ),
              if (p.$3 != null)
                IconButton(
                  tooltip: 'Call',
                  icon: const Icon(Icons.call_rounded, color: Px.green),
                  onPressed: () => _open(context, Uri(scheme: 'tel', path: p.$3!.replaceAll(RegExp(r'[^0-9+]'), ''))),
                ),
              if (p.$4 != null)
                IconButton(
                  tooltip: 'E-mail',
                  icon: const Icon(Icons.mail_outline_rounded, color: Px.blue),
                  onPressed: () => _open(context, Uri(scheme: 'mailto', path: p.$4!.split(RegExp(r'[;,\s]+')).first)),
                ),
            ]),
          ),
        if (row.address.isNotEmpty) ...[
          const PDivider(),
          const SizedBox(height: 8),
          Text('Address', style: Px.label),
          const SizedBox(height: 2),
          Text(row.address.join(', '), style: Px.body),
        ],
      ]),
    );
  }

  Widget _company() => PCard(
        child: Column(children: [
          PRow('Customer TIN', row.tinNo ?? ''),
          PRow('SST no', row.sstNo ?? ''),
          PRow('Registration no', row.registrationNo ?? ''),
          PRow('MSIC code', row.msicCode ?? ''),
          PRow('Payment terms', row.termsName ?? ''),
        ]),
      );

  Future<void> _open(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await launchUrl(uri)) {
      messenger.showSnackBar(SnackBar(content: Text('Could not open ${uri.path}')));
    }
  }
}
