import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/forwarding_request/forwarding_request_api.dart';
import 'package:maleva/core/forwarding_request/forwarding_request_models.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/core/widgets/ui/ui.dart';
import 'package:maleva/features/forwarding_requests/bloc/request_forwarding_cubit.dart';
import 'package:maleva/features/forwarding_requests/view/forwarding_request_card.dart';
import 'package:maleva/features/planning/widgets/date_fields.dart';

/// Customer Service's "Request FW" from the sale order: the form types the job needs (several at
/// once), each with its own estimated date-time. Bottom sheet on a phone, dialog on a tablet. Resolves to the
/// requests created, or null when closed.
Future<List<ForwardingRequest>?> showRequestForwardingSheet(
  BuildContext context, {
  required int saleOrderId,
  required String jobNo,
  ForwardingRequestApi? api,
}) {
  final body = BlocProvider(
    create: (_) => RequestForwardingCubit(api ?? sl<ForwardingRequestApi>(), saleOrderId: saleOrderId)..load(),
    child: _RequestForwardingForm(jobNo: jobNo),
  );
  if (FormFactor.of(context).isTablet) {
    return showDialog<List<ForwardingRequest>>(
      context: context,
      useRootNavigator: true,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480, maxHeight: 640), child: MalevaThemeScope(child: body)),
      ),
    );
  }
  return showModalBottomSheet<List<ForwardingRequest>>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SizedBox(height: MediaQuery.sizeOf(ctx).height * 0.9, child: MalevaThemeScope(child: body)),
    ),
  );
}

class _RequestForwardingForm extends StatefulWidget {
  const _RequestForwardingForm({required this.jobNo});

  final String jobNo;

  @override
  State<_RequestForwardingForm> createState() => _RequestForwardingFormState();
}

class _RequestForwardingFormState extends State<_RequestForwardingForm> {
  ForwardingFormEstimates estimates = {};
  final TextEditingController remarks = TextEditingController();

  Future<void> _cancelOwn(BuildContext context, ForwardingRequest r) async {
    final cubit = context.read<RequestForwardingCubit>();
    final ok = await showConfirm(context,
        title: 'Cancel forwarding request',
        message: 'Cancel this ${r.formType} request? It stays in history as cancelled, and the forwarding team is told.',
        confirmLabel: 'Cancel request',
        destructive: true);
    if (!ok) return;
    try {
      await cubit.cancel(r.id);
      if (context.mounted) showSnack(context, 'Request cancelled');
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', kind: SnackKind.error);
    }
  }

  @override
  void dispose() {
    remarks.dispose();
    super.dispose();
  }

  Future<void> _submit(BuildContext context) async {
    if (!forwardingFormsReady(estimates)) return;
    try {
      final created = await context.read<RequestForwardingCubit>().create(items: forwardingRequestItems(estimates), remarks: remarks.text);
      if (!context.mounted) return;
      showSnack(context, created.length == 1 ? 'Forwarding request created' : '${created.length} forwarding requests created');
      Navigator.of(context, rootNavigator: true).pop(created);
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', kind: SnackKind.error);
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<RequestForwardingCubit, RequestForwardingState>(
        builder: (context, state) {
          final mc = context.mc;
          final ticked = tickedForwardingForms(estimates);
          final repeated = ticked.where(state.openTypes.contains).toList();
          final canSave = forwardingFormsReady(estimates) && !state.saving;
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
              child: Row(children: [
                const Icon(Icons.assignment_outlined),
                const SizedBox(width: 8),
                Expanded(child: Text('Request forwarding · ${widget.jobNo}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
                IconButton(onPressed: state.saving ? null : () => Navigator.of(context, rootNavigator: true).pop(), icon: const Icon(Icons.close)),
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Text('FORMS NEEDED', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: mc.muted)),
                const SizedBox(height: 6),
                Row(children: [
                  for (final t in forwardingFormTypes) ...[
                    Expanded(
                      child: FilterChip(
                        label: Center(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900))),
                        selected: estimates.containsKey(t),
                        selectedColor: formTypeColor(t),
                        labelStyle: TextStyle(color: estimates.containsKey(t) ? Colors.white : null),
                        checkmarkColor: Colors.white,
                        onSelected: state.saving ? null : (_) => setState(() => estimates = toggleForwardingForm(estimates, t)),
                      ),
                    ),
                    if (t != forwardingFormTypes.last) const SizedBox(width: 6),
                  ],
                ]),
                if (repeated.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('${repeated.join(', ')} already requested for this job and still open. Saving adds another.',
                        style: TextStyle(fontSize: 12, color: mc.toneFg(StatusTone.warning))),
                  ),
                const SizedBox(height: 16),
                if (ticked.isEmpty)
                  Text('Tick the forms the job needs; each gets its own estimated date.', style: TextStyle(fontSize: 12, color: mc.muted))
                else
                  for (final t in ticked)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        FormTypeBadge(t),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DateTimeField(
                            label: '$t estimated date and time',
                            value: estimates[t] == null ? '' : toYmdHm(estimates[t]!),
                            enabled: !state.saving,
                            onChanged: (v) => setState(() => estimates = {...estimates, t: parseYmdHm(v)}),
                          ),
                        ),
                      ]),
                    ),
                const SizedBox(height: 12),
                TextField(controller: remarks, maxLength: 500, maxLines: 2, decoration: const InputDecoration(labelText: 'Remarks', hintText: 'Anything the forwarding team should know')),
                const SizedBox(height: 12),
                Text('ALREADY REQUESTED', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: mc.muted)),
                const SizedBox(height: 6),
                if (state.loading)
                  Text('Loading this job\'s requests…', style: TextStyle(fontSize: 12, color: mc.muted))
                else if (state.error != null)
                  Text(state.error!, style: TextStyle(fontSize: 12, color: mc.toneFg(StatusTone.danger)))
                else if (state.existing.isEmpty)
                  Text('No forwarding requested for this job yet.', style: TextStyle(fontSize: 12, color: mc.muted))
                else
                  for (final r in state.existing)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: FormTypeBadge(r.formType),
                      title: Text(forwardingWhen(r.estimatedDate)),
                      subtitle: Text(r.requestedBy),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        StatusPill(forwardingStatusLabel(r.status), tone: forwardingTone(r.status)),
                        if (canCancelOwnRequest(r, AppGlobals.EmpRefId, roleId: AppPreferences.getRoleId()))
                          IconButton(
                            key: Key('cancel-request-${r.id}'),
                            tooltip: 'Cancel this request',
                            icon: Icon(Icons.block, size: 20, color: mc.toneFg(StatusTone.danger)),
                            onPressed: state.saving ? null : () => _cancelOwn(context, r),
                          ),
                      ]),
                    ),
              ]),
            ),
            StickyActionBar(actions: [
              OutlinedButton(onPressed: state.saving ? null : () => Navigator.of(context, rootNavigator: true).pop(), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: canSave ? () => _submit(context) : null,
                child: Text(state.saving ? 'Saving…' : ticked.length > 1 ? 'Request ${ticked.length} forms' : 'Request'),
              ),
            ]),
          ]);
        },
      );
}
