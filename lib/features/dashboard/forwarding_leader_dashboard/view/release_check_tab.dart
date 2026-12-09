import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/forwarding_leader/leader_api.dart';

import '../../../../core/colors/colors.dart' show Accent;
import '../bloc/leader_cubit.dart';
import '../models/day_range.dart';
import 'leader_widgets.dart';

/// Release no check (owner 2026-11-03): each form the customs Excel keyed, its release no, and the agent / place / day /
/// truck of the stop that released it. Two K8 on one job (Westport → PTP, PTP → Westport) are two cards.
class ReleaseCheckTab extends StatefulWidget {
  const ReleaseCheckTab({super.key});

  @override
  State<ReleaseCheckTab> createState() => _ReleaseCheckTabState();
}

class _ReleaseCheckTabState extends State<ReleaseCheckTab> {
  @override
  void initState() {
    super.initState();
    context.read<ReleaseCheckCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReleaseCheckCubit, ReleaseState>(builder: (context, s) {
      final cubit = context.read<ReleaseCheckCubit>();
      final d = s.data;
      return Material(
        color: LeaderColors.page,
        child: RefreshIndicator(
          color: LeaderColors.brand,
          onRefresh: cubit.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            children: [
              RangeBar(value: s.range, onChanged: cubit.setRange),
              const SizedBox(height: 8),
              LoadLine(loading: s.loading, error: s.error),
              const SizedBox(height: 6),
              if (d == null && s.loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: LeaderColors.brand))),
              if (d != null) ...[
                Row(children: [
                  Expanded(child: KpiTile(label: 'Forms', value: '${d.keyed}', sub: 'from the Excel', icon: Icons.table_chart_outlined, tone: Accent.blue)),
                  const SizedBox(width: 8),
                  Expanded(child: KpiTile(label: 'Given', value: '${d.given}', sub: 'release no in', icon: Icons.check_circle_outline, tone: Accent.green)),
                  const SizedBox(width: 8),
                  Expanded(child: KpiTile(label: 'Missing', value: '${d.missing}', sub: 'to key', icon: Icons.error_outline, tone: Accent.amber)),
                ]),
                const SizedBox(height: 12),
                _AgentFilter(agents: d.agents, selected: s.agentId, onPick: cubit.setAgent),
                const SizedBox(height: 4),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeTrackColor: LeaderColors.brand,
                  title: const Text('Only missing release no', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: LeaderColors.text)),
                  value: s.onlyMissing,
                  onChanged: cubit.setOnlyMissing,
                ),
                if (d.rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Center(child: Text(s.onlyMissing ? 'Every form has its release no.' : 'No form in these days.',
                        style: const TextStyle(color: LeaderColors.muted, fontWeight: FontWeight.w600))),
                  ),
                for (final r in d.rows) _FormCard(r: r),
              ],
            ],
          ),
        ),
      );
    });
  }
}

class _AgentFilter extends StatelessWidget {
  const _AgentFilter({required this.agents, required this.selected, required this.onPick});

  final List<ReleaseAgent> agents;
  final int? selected;
  final ValueChanged<int?> onPick;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        _chip('Every agent', null, selected == null, null),
        for (final a in agents) _chip(a.name ?? 'No agent found', a.agentId ?? 0, selected == (a.agentId ?? 0), a.missing),
      ]),
    );
  }

  Widget _chip(String label, int? id, bool on, int? missing) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          selected: on,
          onSelected: (_) => onPick(on ? null : id),
          showCheckmark: false,
          selectedColor: LeaderColors.brand,
          backgroundColor: LeaderColors.card,
          side: BorderSide(color: on ? LeaderColors.brand : LeaderColors.border),
          label: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: on ? LeaderColors.onBrand : (id == 0 ? LeaderColors.danger : LeaderColors.text))),
            if (missing != null && missing > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: on ? LeaderColors.onBrand : LeaderColors.warn, borderRadius: BorderRadius.circular(10)),
                child: Text('$missing', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: on ? LeaderColors.brand : LeaderColors.onBrand)),
              ),
            ],
          ]),
        ),
      );
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.r});

  final ReleaseRow r;

  @override
  Widget build(BuildContext context) {
    final statusColor = r.missing ? LeaderColors.warn : LeaderColors.ok;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: LeaderColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LeaderColors.border),
        boxShadow: const [BoxShadow(color: LeaderColors.shadow, blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 5, decoration: BoxDecoration(color: statusColor, borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)))),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(r.smkNo ?? r.jobNo ?? '${r.jobId}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: LeaderColors.text)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: LeaderColors.brandLight, borderRadius: BorderRadius.circular(8)),
                    child: Text(r.formText, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: LeaderColors.brand)),
                  ),
                ]),
                Text([r.jobNo, r.customer].whereType<String>().join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: LeaderColors.muted)),
                const SizedBox(height: 8),
                Row(children: [
                  const Icon(Icons.person_outline, size: 16, color: LeaderColors.muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(r.agentName == null ? 'No agent found' : '${r.agentName}${r.place == null ? '' : ' · ${r.place}'}',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: r.agentName == null ? LeaderColors.danger : LeaderColors.text)),
                  ),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  const Icon(Icons.local_shipping_outlined, size: 16, color: LeaderColors.muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      [if (r.releasedAt != null) '${dmy(r.releasedAt!)} ${hm(r.releasedAt!)}', r.truck, r.rtiNo].whereType<String>().join(' · ').ifEmpty('—'),
                      style: const TextStyle(fontSize: 12.5, color: LeaderColors.muted),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
                  child: Text(r.missing ? 'Release no missing' : 'Release no ${r.releaseNo}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: statusColor)),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
