import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/ui/premium.dart';

import 'vessel_edit_sheet.dart';
import 'vessel_schedule_api.dart';
import 'vessel_schedule_cubit.dart';
import 'vessel_schedule_models.dart';

/// The Vessel Schedule tab (change `vessel-schedule-tab`): the web page's vessels on the phone, nearest ETA first.
/// On top: the vessel times changed on my jobs, with Seen. Tap a vessel to change its times.
class VesselScheduleTab extends StatefulWidget {
  const VesselScheduleTab({super.key, this.api, this.now});

  /// For tests; the app uses the registered [VesselScheduleApi].
  final VesselScheduleApi? api;

  /// For tests: the moment "today" is read from.
  final DateTime Function()? now;

  @override
  State<VesselScheduleTab> createState() => _VesselScheduleTabState();
}

class _VesselScheduleTabState extends State<VesselScheduleTab> with AutomaticKeepAliveClientMixin {
  late final VesselScheduleApi _api = widget.api ?? sl<VesselScheduleApi>();
  late final VesselScheduleCubit _cubit = VesselScheduleCubit(_api)..load();
  final _search = TextEditingController();

  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  Future<void> _seen(TimeChangeGroup group) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _cubit.markSeen(group.seenIds);
      messenger.showSnackBar(const SnackBar(content: Text('Marked as seen')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not mark it as seen: $e')));
    }
  }

  Future<void> _edit(VesselRow row) async {
    final saved = await showVesselEditSheet(context, api: _api, row: row);
    if (saved == true) await _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ColoredBox(
      color: Px.page,
      child: BlocBuilder<VesselScheduleCubit, VesselScheduleState>(
        bloc: _cubit,
        builder: (context, state) => Column(children: [
          _searchBar(state),
          _chips(state),
          Expanded(child: _body(state)),
        ]),
      ),
    );
  }

  Widget _searchBar(VesselScheduleState state) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: TextField(
          controller: _search,
          onChanged: _cubit.setSearch,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search vessel, SCN or port',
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

  Widget _chips(VesselScheduleState state) => SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          children: [
            Padding(padding: const EdgeInsets.only(right: 8), child: _portChip(state)),
            Padding(padding: const EdgeInsets.only(right: 8), child: _etaChip(state)),
            for (final f in VesselFilter.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(state.loaded ? '${f.label} ${state.count(f, _now)}' : f.label),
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

  /// The port dropdown: every port the rows use, with its number of vessels.
  Widget _portChip(VesselScheduleState state) {
    final on = state.port.isNotEmpty;
    return PopupMenuButton<String>(
      tooltip: 'Port',
      onSelected: _cubit.setPort,
      itemBuilder: (_) => [
        const PopupMenuItem(value: '', child: Text('All ports')),
        for (final p in state.ports) PopupMenuItem(value: p.value, child: Text('${p.label} (${p.count})')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: on ? Px.brand : Px.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? Px.brand : Px.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.anchor_rounded, size: 16, color: on ? Colors.white : Px.sub),
          const SizedBox(width: 6),
          Text(on ? (state.port == noPort ? 'No port' : state.port) : 'All ports',
              style: Px.t(13, weight: FontWeight.w600, color: on ? Colors.white : Px.ink)),
          Icon(Icons.arrow_drop_down_rounded, size: 20, color: on ? Colors.white : Px.sub),
        ]),
      ),
    );
  }

  /// ETA from - to: not used until days are picked; the cross clears them.
  Widget _etaChip(VesselScheduleState state) {
    final on = state.etaRangeOn;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _pickEtaDays(state),
      child: Container(
        padding: const EdgeInsets.only(left: 12, right: 6),
        decoration: BoxDecoration(
          color: on ? Px.brand : Px.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? Px.brand : Px.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.date_range_rounded, size: 16, color: on ? Colors.white : Px.sub),
          const SizedBox(width: 6),
          Text(on ? 'ETA ${vesselDayRange(state.etaFrom!, state.etaTo!)}' : 'ETA dates',
              style: Px.t(13, weight: FontWeight.w600, color: on ? Colors.white : Px.ink)),
          if (on)
            IconButton(
              tooltip: 'Clear dates',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
              onPressed: _cubit.clearEtaRange,
            )
          else
            const SizedBox(width: 6),
        ]),
      ),
    );
  }

  Future<void> _pickEtaDays(VesselScheduleState state) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(_now.year - 2),
      lastDate: DateTime(_now.year + 2, 12, 31),
      initialDateRange: state.etaRangeOn ? DateTimeRange(start: state.etaFrom!, end: state.etaTo!) : null,
      helpText: 'ETA from - to',
      saveText: 'Show',
    );
    if (picked != null) _cubit.setEtaRange(picked.start, picked.end);
  }

  /// "3 more near these dates": a vessel can come early while its ETA here is not updated yet.
  Widget _nearBar(VesselScheduleState state) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: PCard(
          onTap: () => _cubit.setWithNear(!state.withNear),
          child: Row(children: [
            const Icon(Icons.schedule_rounded, size: 18, color: Px.amber),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${state.withNear ? 'Hide' : 'Show'} ${state.nearCount} more near these dates (±$nearDays days). A vessel can come early or late.',
                style: Px.t(13, weight: FontWeight.w600),
              ),
            ),
          ]),
        ),
      );

  Widget _body(VesselScheduleState state) {
    if (state.loading && !state.loaded) return const Center(child: CircularProgressIndicator());
    if (state.error != null && !state.loaded) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 40, color: Px.red),
            const SizedBox(height: 10),
            Text('Vessel Schedule could not be loaded', style: Px.title),
            const SizedBox(height: 6),
            Text(state.error!, textAlign: TextAlign.center, style: Px.small),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: _cubit.load, icon: const Icon(Icons.refresh_rounded), label: const Text('Retry')),
          ]),
        ),
      );
    }
    final shown = state.shown(_now);
    final toSee = state.toSee;
    return RefreshIndicator(
      onRefresh: _cubit.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        children: [
          if (toSee.isNotEmpty) ToSeeCard(groups: toSee, onSeen: _seen),
          if (state.nearCount > 0) _nearBar(state),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 48),
              child: PEmpty(icon: Icons.directions_boat_outlined, title: 'No vessels', subtitle: 'Nothing matches this filter.'),
            ),
          for (final row in shown)
            VesselCard(
              row: row,
              notSeen: state.notSeenIds.contains(row.id),
              now: _now,
              rangeNote: state.rangeNote(row),
              onTap: () => _edit(row),
            ),
        ],
      ),
    );
  }
}

/// "Vessel time changed on your jobs": what the web shows on the home dashboard, with Seen.
class ToSeeCard extends StatelessWidget {
  const ToSeeCard({super.key, required this.groups, required this.onSeen});

  final List<TimeChangeGroup> groups;
  final void Function(TimeChangeGroup group) onSeen;

  @override
  Widget build(BuildContext context) => PCard(
        margin: const EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.zero,
        color: Px.redSoft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Row(children: [
              const Icon(Icons.notifications_active_rounded, size: 18, color: Px.red),
              const SizedBox(width: 8),
              Expanded(child: Text('Vessel time changed on your jobs', style: Px.t(14, weight: FontWeight.w800, color: Px.red))),
              PChip('${groups.length}', tone: Tone.red),
            ]),
          ),
          for (final group in groups) _row(group),
          const SizedBox(height: 6),
        ]),
      );

  Widget _row(TimeChangeGroup group) {
    final c = group.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.vesselName, style: Px.t(14, weight: FontWeight.w700)),
            for (final line in c.lines) Text(line, style: Px.t(13, weight: FontWeight.w700, color: Px.red)),
            if (c.reason.isNotEmpty) Text('Reason: ${c.reason}', style: Px.t(12, weight: FontWeight.w600, color: Px.sub)),
            const SizedBox(height: 2),
            Text(group.mine ? 'Your jobs: ${group.jobs}' : '${c.picName.isEmpty ? 'No person in charge' : c.picName} has not seen: ${group.jobs}',
                style: Px.small),
            Text('By ${c.changedByName.isEmpty ? 'someone' : c.changedByName}, ${vesselTime(c.changedAt)}', style: Px.t(11, color: Px.muted)),
          ]),
        ),
        if (group.seenIds.isNotEmpty) ...[
          const SizedBox(width: 8),
          FilledButton(onPressed: () => onSeen(group), child: const Text('Seen')),
        ],
      ]),
    );
  }
}

/// One vessel in the list: the ETA is the big fact; chips say what needs a look.
class VesselCard extends StatelessWidget {
  const VesselCard({super.key, required this.row, required this.notSeen, required this.now, this.rangeNote, this.onTap});

  /// Why the vessel is in the picked ETA days when its own ETA is not.
  final EtaRangeReason? rangeNote;

  final VesselRow row;
  final bool notSeen;
  final DateTime now;
  final VoidCallback? onTap;

  ({String text, Tone tone}) get _when {
    final eta = row.eta;
    if (eta == null) return (text: 'No ETA', tone: Tone.grey);
    final today = DateTime(now.year, now.month, now.day);
    final days = DateTime(eta.year, eta.month, eta.day).difference(today).inDays;
    if (days < 0) return (text: 'Arrived / past', tone: Tone.grey);
    if (days == 0) return (text: 'Today', tone: Tone.red);
    if (days == 1) return (text: 'Tomorrow', tone: Tone.amber);
    return (text: 'In $days days', tone: Tone.blue);
  }

  @override
  Widget build(BuildContext context) {
    final when = _when;
    return PCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.vesselName, maxLines: 2, overflow: TextOverflow.ellipsis, style: Px.t(15, weight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text([if (row.scn.isNotEmpty) 'SCN ${row.scn}' else 'No SCN', if (row.port.isNotEmpty) row.port].join(' · '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.small),
            ]),
          ),
          const SizedBox(width: 8),
          PChip(when.text, tone: when.tone, dot: true),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _fact('ETA', vesselTime(row.eta), strong: true),
          _fact('ETB', vesselTime(row.etb)),
          _fact('ETD', vesselTime(row.etd)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (row.statusName.isNotEmpty) PChip(row.statusName, tone: Tone.green, icon: Icons.flag_outlined),
          if (row.officerNames.isNotEmpty)
            PChip('${row.officerNames.join(', ')} · RM ${row.boardingRate} each', tone: Tone.brand, icon: Icons.badge_outlined),
          PChip('${row.jobCount} open ${row.jobCount == 1 ? 'job' : 'jobs'}', tone: Tone.brand, icon: Icons.work_outline_rounded),
          if (notSeen) const PChip('Not seen', tone: Tone.red, icon: Icons.visibility_off_outlined),
          if (rangeNote == EtaRangeReason.port)
            const PChip('In your dates by the port ETA', tone: Tone.red, icon: Icons.date_range_rounded),
          if (rangeNote == EtaRangeReason.job)
            const PChip('In your dates by a job ETA', tone: Tone.red, icon: Icons.date_range_rounded),
          if (rangeNote == EtaRangeReason.noEta)
            const PChip('No ETA yet', tone: Tone.grey, icon: Icons.date_range_rounded),
          if (rangeNote == EtaRangeReason.near)
            const PChip('ETA near your dates', tone: Tone.grey, icon: Icons.date_range_rounded),
          // a job's ETA was changed on the job, not on the vessel: open the vessel to check
          if (row.etaDiffers.isNotEmpty)
            PChip('${row.etaDiffers.length} ${row.etaDiffers.length == 1 ? 'job has' : 'jobs have'} another ETA',
                tone: Tone.red, icon: Icons.warning_amber_rounded),
          if (row.portDiffers)
            PChip('${row.portName} says ${vesselTime(row.portEta ?? row.portEtd)}', tone: Tone.amber, icon: Icons.anchor_rounded),
        ]),
      ]),
    );
  }

  Widget _fact(String label, String value, {bool strong = false}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: Px.t(11, color: Px.muted, weight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(value, style: Px.t(strong ? 15 : 13, weight: strong ? FontWeight.w800 : FontWeight.w600)),
        ]),
      );
}
