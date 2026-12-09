import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/forwarding_leader/leader_api.dart';

import '../../../../core/colors/colors.dart' show Accent;
import '../bloc/leader_cubit.dart';
import '../models/day_range.dart';
import 'leader_widgets.dart';

/// The leader's overview (owner 2026-11-03): KPIs, FW requests by stage, the team (role 1500) per person, the agents,
/// the customs Excel — for Today / This week / This month / the days picked. The same numbers as the web leader page.
class LeaderOverviewTab extends StatefulWidget {
  const LeaderOverviewTab({super.key});

  @override
  State<LeaderOverviewTab> createState() => _LeaderOverviewTabState();
}

class _LeaderOverviewTabState extends State<LeaderOverviewTab> {
  @override
  void initState() {
    super.initState();
    context.read<LeaderCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeaderCubit, LeaderState>(builder: (context, s) {
      final d = s.data;
      return Material(
        color: LeaderColors.page,
        child: RefreshIndicator(
          color: LeaderColors.brand,
          onRefresh: () => context.read<LeaderCubit>().load(force: true),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            children: [
              RangeBar(value: s.range, onChanged: (r) => context.read<LeaderCubit>().setRange(r)),
              const SizedBox(height: 8),
              LoadLine(loading: s.loading, error: s.error),
              const SizedBox(height: 6),
              if (d == null && s.loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: LeaderColors.brand))),
              if (d != null) ...[
                _Kpis(d: d),
                const SizedBox(height: 12),
                _Stages(r: d.requests),
                _Team(team: d.team),
                _Agents(agents: d.agents),
                _Excel(x: d.excel),
              ],
            ],
          ),
        ),
      );
    });
  }
}

class _Kpis extends StatelessWidget {
  const _Kpis({required this.d});

  final LeaderDashboard d;

  @override
  Widget build(BuildContext context) {
    final r = d.requests;
    final tiles = [
      KpiTile(label: 'FW requests', value: '${r.total}', sub: 'came in these days', icon: Icons.assignment_outlined, tone: Accent.teal),
      KpiTile(label: 'Still pending', value: '${r.pending}', sub: 'not released yet', icon: Icons.hourglass_bottom, tone: Accent.amber),
      KpiTile(label: 'Released', value: '${r.releasedPercent}%', sub: '${r.released} requests', icon: Icons.verified_outlined, tone: Accent.green),
      KpiTile(label: 'Earlier', value: '${r.openEarlier}', sub: 'before, not released', icon: Icons.history, tone: Accent.rose),
      KpiTile(label: 'Agent stops', value: '${d.agentsPending}', sub: 'still pending', icon: Icons.local_shipping_outlined, tone: Accent.blue),
      KpiTile(label: 'No SMK no', value: '${d.excel.missingSmk}', sub: 'submitted, Excel not in', icon: Icons.description_outlined, tone: Accent.purple),
    ];
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 600 ? 3 : 2;
      final w = (c.maxWidth - (cols - 1) * 10) / cols;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
    });
  }
}

class _Stages extends StatelessWidget {
  const _Stages({required this.r});

  final LeaderRequests r;

  @override
  Widget build(BuildContext context) {
    final stages = [
      ('Not drafted yet', 'Asked, documents not in', r.notDrafted, Accent.amber),
      ('To draft', 'Documents in', r.toDraft, Accent.amber),
      ('Drafted', 'Not submitted', r.drafted, Accent.blue),
      ('Submitted', 'Waiting customs', r.submitted, Accent.purple),
      ('Approved', 'Not released', r.approved, Accent.teal),
      ('Released', 'Done', r.released, Accent.green),
    ];
    final live = (r.total - r.cancelled) <= 0 ? 1 : r.total - r.cancelled;
    return LeaderCard(
      icon: Icons.assignment_outlined,
      title: 'FW requests',
      tone: Accent.teal,
      trailing: Text('${r.total} in these days', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: LeaderColors.muted)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Column(children: [
          for (var i = 0; i < stages.length; i++) _stageRow(i + 1, stages[i], live),
          const Divider(height: 18, color: LeaderColors.border),
          _line('Cancelled', r.cancelled, false),
          _line('Earlier, still not released', r.openEarlier, r.openEarlier > 0),
        ]),
      ),
    );
  }

  Widget _stageRow(int no, (String, String, int, Accent) s, int live) {
    final (label, hint, n, tone) = s;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$no. $label', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: LeaderColors.text)),
              Text(hint, style: const TextStyle(fontSize: 11.5, color: LeaderColors.muted)),
            ]),
          ),
          Text('$n', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: n == 0 ? LeaderColors.dim : no <= 2 ? LeaderColors.warn : LeaderColors.text)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: n / live, minHeight: 6, color: accent(tone), backgroundColor: LeaderColors.page),
        ),
      ]),
    );
  }

  Widget _line(String label, int n, bool alert) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: alert ? LeaderColors.danger : LeaderColors.muted, fontWeight: alert ? FontWeight.w700 : FontWeight.w500))),
          Text('$n', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: alert ? LeaderColors.danger : LeaderColors.text)),
        ]),
      );
}

class _Team extends StatelessWidget {
  const _Team({required this.team});

  final List<LeaderStaff> team;

  @override
  Widget build(BuildContext context) {
    return LeaderCard(
      icon: Icons.groups_outlined,
      title: 'Team (Forwarding)',
      tone: Accent.blue,
      trailing: Text('${team.length} people', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: LeaderColors.muted)),
      child: team.isEmpty
          ? const Padding(padding: EdgeInsets.all(16), child: Text('No active Forwarding employee.', style: TextStyle(color: LeaderColors.muted)))
          : Column(children: [for (final p in team) _person(p)]),
    );
  }

  Widget _person(LeaderStaff p) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: LeaderColors.border))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: LeaderColors.brandLight,
              child: Text(_initials(p.name), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: LeaderColors.brand)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(p.name ?? '#${p.employeeId}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: LeaderColors.text))),
            if (p.fwJobsOpen > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: LeaderColors.warn.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                child: Text('${p.fwJobsOpen} FW open', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: LeaderColors.warn)),
              ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            StatPill(label: 'Drafted', value: p.drafted),
            StatPill(label: 'Submitted', value: p.submitted),
            StatPill(label: 'Released', value: p.released),
            StatPill(label: 'FW jobs', value: p.fwJobs),
            StatPill(label: 'SMK in', value: p.smkIn),
            StatPill(label: 'No SMK', value: p.smkMissing, warn: true),
          ]),
        ]),
      );
}

class _Agents extends StatelessWidget {
  const _Agents({required this.agents});

  final List<LeaderAgent> agents;

  @override
  Widget build(BuildContext context) {
    final pending = agents.fold<int>(0, (n, a) => n + a.pending);
    return LeaderCard(
      icon: Icons.verified_user_outlined,
      title: 'Forwarding agents',
      tone: Accent.purple,
      trailing: Text('$pending pending', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: pending > 0 ? LeaderColors.warn : LeaderColors.muted)),
      child: agents.isEmpty
          ? const Padding(padding: EdgeInsets.all(16), child: Text('No agent stop on an RTI in these days.', style: TextStyle(color: LeaderColors.muted)))
          : Column(children: [
              for (final a in agents)
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: LeaderColors.border))),
                  child: Row(children: [
                    Expanded(child: Text(a.name ?? '#${a.employeeId}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: LeaderColors.text))),
                    StatPill(label: 'Seal', value: a.seals),
                    const SizedBox(width: 5),
                    StatPill(label: 'Break', value: a.breakSeals),
                    const SizedBox(width: 5),
                    StatPill(label: 'K', value: a.clearances),
                    const SizedBox(width: 5),
                    StatPill(label: 'Pending', value: a.pending, warn: true),
                  ]),
                ),
            ]),
    );
  }
}

class _Excel extends StatelessWidget {
  const _Excel({required this.x});

  final LeaderExcel x;

  @override
  Widget build(BuildContext context) {
    return LeaderCard(
      icon: Icons.table_chart_outlined,
      title: 'Customs Excel',
      tone: Accent.green,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!x.ready)
            const Text('Upload log not set up yet (fld-01).', style: TextStyle(fontSize: 12.5, color: LeaderColors.muted))
          else ...[
            Text(x.lastUpload == null ? 'No upload yet' : 'Last upload ${dmy(x.lastUpload!)} ${hm(x.lastUpload!)}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: LeaderColors.text)),
            if (x.lastBy != null || x.lastFile != null)
              Text([x.lastBy, x.lastFile].whereType<String>().join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: LeaderColors.muted)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: StatPill(label: 'Uploads', value: x.uploads)),
              const SizedBox(width: 8),
              Expanded(child: StatPill(label: 'Rows updated', value: x.rowsUpdated)),
            ]),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: (x.missingSmk > 0 ? LeaderColors.warn : LeaderColors.ok).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              Text('${x.missingSmk}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: x.missingSmk > 0 ? LeaderColors.warn : LeaderColors.ok)),
              const SizedBox(width: 10),
              const Expanded(child: Text('submitted requests whose job still has no SMK no', style: TextStyle(fontSize: 12.5, color: LeaderColors.text))),
            ]),
          ),
        ]),
      ),
    );
  }
}

String _initials(String? name) {
  final parts = (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
}
