import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/files/attachments_api.dart';
import 'package:maleva/core/employee/employee_api.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/system_helpers.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/network/api_services/master_api.dart';
import 'package:maleva/core/sale_order/sale_order_api.dart';
import 'package:maleva/core/widgets/ui/ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../vesselplanningweb/models/clearance_rules.dart';
import '../../vesselplanningweb/models/vesselplanningweb_model.dart';
import '../../vesselplanningweb/view/clearance/clearance_widgets.dart';
import '../data/vessel_report_repository.dart';
import '../model/boarding_rules.dart';

/// The boarding officer's VSL tab (OpenSpec change boarding-vsl-officer-view): the jobs of their ports under each
/// vessel, in time order by the job's own times, with a one-tap status. Shown only to boarding users; the other
/// dashboards keep the old VSL screen.
class BoardingVslView extends StatefulWidget {
  const BoardingVslView({
    super.key,
    required this.rows,
    required this.loading,
    this.refreshing = false,
    this.error,
    this.errorAt,
    this.ports,
    required this.isPlanToday,
    required this.onDay,
    required this.onReload,
    required this.onEdit,
  });

  /// The rows of `POST /api/dashboard/vessel-planning/{comId}`, as the VSL bloc loaded them.
  final List<Map<String, dynamic>> rows;

  /// First load of these days: the skeleton.
  final bool loading;

  /// Loading again while the last rows are shown (after a status change or a pull): the list stays in place.
  final bool refreshing;

  /// The last load failed: its message and when. With rows, they are the last good list and stay shown.
  final String? error;
  final DateTime? errorAt;

  /// The officer's ports the list was loaded for, comma separated: '' = none set; null = not known yet.
  final String? ports;
  final bool isPlanToday;

  /// Today (true) or Tomorrow (false): loads those days.
  final ValueChanged<bool> onDay;

  /// Loads the same days again.
  final VoidCallback onReload;

  /// Opens the full update form (times and boarding officers) for a row.
  final ValueChanged<Map<String, dynamic>> onEdit;

  @override
  State<BoardingVslView> createState() => _BoardingVslViewState();
}

class _BoardingVslViewState extends State<BoardingVslView> {
  String _search = '';
  bool _searchOpen = false;
  String? _portKey;

  Map<int, String> _statuses = const {};

  /// Lines marked done here, hidden at once while the list reloads (key: [_lineKey]).
  final Set<String> _hidden = {};

  /// Vessels opened to show their jobs (owner 2026-11-19: one button per vessel, a tap shows its jobs).
  final Set<String> _openVessels = {};

  /// Photos added here per job, for the count on the Photo button.
  final Map<int, int> _photos = {};

  /// A status saved here per job, shown until the list reloads, so the next step's button shows at once.
  final Map<int, String> _statusNow = {};

  String _statusOf(VesselPlanningWebModel job) => _statusNow[job.saleOrderMasterRefId] ?? job.jobStatus;
  DateTime _loadedAt = DateTime.now();
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadStatuses();
  }

  @override
  void didUpdateWidget(covariant BoardingVslView old) {
    super.didUpdateWidget(old);
    if (!identical(old.rows, widget.rows)) {
      _loadedAt = DateTime.now();
      _statusNow.clear();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatuses() async {
    try {
      final list = await MasterApi.getJobStatuses();
      if (mounted) setState(() => _statuses = {for (final s in list) s.Id: s.Name.trim()});
    } catch (_) {
      // the status sheet says the list could not be read
    }
  }

  DateTime get _viewDay {
    final now = DateTime.now();
    return widget.isPlanToday ? now : DateTime(now.year, now.month, now.day + 1);
  }

  @override
  Widget build(BuildContext context) => Theme(data: AppTheme.light(), child: Builder(builder: _buildList));

  Widget _buildList(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    final viewDay = _viewDay;
    final now = DateTime.now();
    // one job per job: the server lists a job once per vessel leg (boardingJobs)
    final rowOf = <VesselPlanningWebModel, Map<String, dynamic>>{};
    final all = <VesselPlanningWebModel>[];
    for (final item in boardingJobs(widget.rows)) {
      rowOf[item.job] = item.row;
      all.add(item.job);
    }
    final searched = [for (final job in all) if (matchesSearch(job, _search)) job];
    final ports = portCounts(searched);
    final portKey = _portKey != null && ports.any((p) => p.key == _portKey) ? _portKey : null;
    final shown = [for (final job in searched) if (portKey == null || isAtPort(job, portKey)) job];
    final dayWork = officerDay(shown, viewDay);
    final vessels = [
      for (final g in dayWork.vessels)
        if (g.lines.any((l) => !_hidden.contains(_lineKey(l)))) g
    ];
    final noDate = [for (final l in dayWork.noDate) if (!_hidden.contains(_lineKey(l))) l];
    final hiddenNow = _hidden.length;
    final toDo = {for (final g in vessels) for (final l in g.lines) if (!_hidden.contains(_lineKey(l))) l.job}.length +
        {for (final l in noDate) l.job}.length;
    final next = widget.isPlanToday ? vessels.indexWhere((g) => g.time != null && !g.time!.isBefore(now)) : -1;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async => widget.onReload(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // the day chips scroll; Search stays at the right edge, always in reach
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                  child: Row(children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          ChoiceChip(
                              label: Text('Today · ${shortDay(DateTime.now())}'),
                              selected: widget.isPlanToday,
                              showCheckmark: false,
                              onSelected: (_) => widget.onDay(true)),
                          const SizedBox(width: 8),
                          ChoiceChip(
                              label: Text('Tomorrow · ${shortDay(DateTime.now().add(const Duration(days: 1)))}'),
                              selected: !widget.isPlanToday,
                              showCheckmark: false,
                              onSelected: (_) => widget.onDay(false)),
                        ]),
                      ),
                    ),
                    IconButton(
                      tooltip: _searchOpen ? 'Close search' : 'Search',
                      isSelected: _searchOpen,
                      icon: const Icon(Icons.search_rounded),
                      selectedIcon: const Icon(Icons.search_off_rounded),
                      onPressed: () => setState(() {
                        _searchOpen = !_searchOpen;
                        if (!_searchOpen) {
                          _searchCtrl.clear();
                          _search = '';
                        }
                      }),
                    ),
                  ]),
                ),
                if (_searchOpen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      onChanged: (value) => setState(() => _search = value.trim()),
                      decoration: const InputDecoration(
                          hintText: 'Job, vessel, customer, port', prefixIcon: Icon(Icons.search_rounded), isDense: true),
                    ),
                  ),
                if (ports.length > 1)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Row(children: [
                      ChoiceChip(
                          label: Text('My ports  ${searched.length}'),
                          selected: portKey == null,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _portKey = null)),
                      for (final port in ports)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text('${port.name}  ${port.jobs}'),
                            selected: portKey == port.key,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _portKey = portKey == port.key ? null : port.key),
                          ),
                        ),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                  child: Row(children: [
                    _Count(value: toDo, label: 'To do', color: toDo > 0 ? context.cs.primary : null),
                    _Count(value: dayWork.done + hiddenNow, label: 'Done'),
                    _Count(value: vessels.length, label: 'Vessels'),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Text(
                      widget.refreshing
                          ? 'Refreshing... · times as on the job'
                          : 'Updated ${clockText(_loadedAt)} · pull down to refresh · times as on the job',
                      style: text.bodySmall?.copyWith(color: mc.faint)),
                ),
                if (widget.ports != null) _PortsLine(ports: widget.ports!),
                if (widget.refreshing) const LinearProgressIndicator(minHeight: 2),
                if (widget.error != null && widget.rows.isNotEmpty)
                  _StaleBanner(
                    message: 'Could not refresh${widget.errorAt == null ? '' : ' at ${clockText(widget.errorAt!)}'}. '
                        'This list is from ${clockText(_loadedAt)} and may be out of date.',
                    onRetry: widget.onReload,
                  ),
              ]),
            ),
            if (widget.loading)
              // SkeletonList and the state boxes scroll inside: they need the bounded height SliverFillRemaining gives
              const SliverFillRemaining(child: SkeletonList(count: 5))
            else if (widget.error != null && widget.rows.isEmpty)
              SliverFillRemaining(
                child: ErrorState(
                  title: 'Could not load your jobs',
                  message: 'Check the phone\'s signal, then try again. This does not mean there are no jobs.',
                  onRetry: widget.onReload,
                ),
              )
            else if (vessels.isEmpty && noDate.isEmpty)
              SliverFillRemaining(
                child: _emptyState(all: all, shown: shown, dayWork: dayWork),
              )
            else ...[
              for (var i = 0; i < vessels.length; i++)
                () {
                  final group = vessels[i];
                  final lines = [for (final line in group.lines) if (!_hidden.contains(_lineKey(line))) line];
                  // a search, or a single vessel, shows its jobs at once
                  final open = _openVessels.contains(group.key) || _search.isNotEmpty || vessels.length == 1;
                  return SliverMainAxisGroup(slivers: [
                    PinnedHeaderSliver(
                      child: _VesselButton(
                        group: group,
                        jobs: lines.length,
                        day: viewDay,
                        open: open,
                        isNext: next == i,
                        onTap: _search.isNotEmpty || vessels.length == 1
                            ? null
                            : () => setState(() =>
                                _openVessels.contains(group.key) ? _openVessels.remove(group.key) : _openVessels.add(group.key)),
                      ),
                    ),
                    if (open) SliverList.list(children: [for (final line in lines) _row(context, line, rowOf[line.job]!)]),
                  ]);
                }(),
              if (noDate.isNotEmpty) ...[
                const SliverToBoxAdapter(child: _DayLine('No date on the job: check with the office')),
                SliverList.list(children: [for (final line in noDate) _row(context, line, rowOf[line.job]!)]),
              ],
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  /// Said under an empty list, so the officer knows a job marked done left on purpose and is not lost.
  static const _doneNote = 'Jobs already done are not shown here; the office sees them on Cargo Clearance.';

  /// Why the list is empty, in words the officer can act on.
  Widget _emptyState({
    required List<VesselPlanningWebModel> all,
    required List<VesselPlanningWebModel> shown,
    required OfficerDay dayWork,
  }) {
    final day = widget.isPlanToday ? 'today' : 'tomorrow';
    if (widget.ports != null && widget.ports!.trim().isEmpty) {
      return EmptyState(
        icon: Icons.location_off_outlined,
        title: 'No ports set for you',
        message: 'The list shows the jobs of your ports. Ask the office to set your ports in Employee Master.',
        actionLabel: 'Refresh',
        onAction: widget.onReload,
      );
    }
    if (all.isEmpty) {
      return EmptyState(
        icon: Icons.directions_boat_outlined,
        title: 'No open job at your ports',
        message: 'The server sent no open job for your ports. A job shows here when its loading or off port is '
            'written exactly like one of your ports above. If you expected jobs, tell the office.',
        actionLabel: 'Refresh',
        onAction: widget.onReload,
      );
    }
    if (shown.length < all.length) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No job matches',
        message: 'Clear the search or the port to see all your work.',
        actionLabel: 'Show all',
        onAction: () => setState(() {
          _searchCtrl.clear();
          _search = '';
          _portKey = null;
        }),
      );
    }
    final otherDays = all.length - dayWork.done;
    final spread = otherWorkDays(all, _viewDay);
    final when = spread == null
        ? ''
        : spread.first == spread.last
            ? ' (${shortDay(spread.first)})'
            : ' (${shortDay(spread.first)} to ${shortDay(spread.last)})';
    if (dayWork.done == 0 && otherDays > 0) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: 'No work for $day',
        message: '$otherDays open job${otherDays == 1 ? ' is' : 's are'} at your ports on other days$when. '
            '${widget.isPlanToday ? 'Look at Tomorrow, or ' : ''}ask the office if a job should be $day.\n'
            '$_doneNote',
        actionLabel: widget.isPlanToday ? 'See tomorrow' : 'See today',
        onAction: () => widget.onDay(!widget.isPlanToday),
      );
    }
    return EmptyState(
      icon: Icons.task_alt_rounded,
      title: 'All done for $day',
      message: 'No work is left for you on this day.\n$_doneNote',
      actionLabel: 'Refresh',
      onAction: widget.onReload,
    );
  }

  String _lineKey(VesselLine line) => '${line.job.saleOrderMasterRefId}|${line.side.name}';

  Widget _row(BuildContext context, VesselLine line, Map<String, dynamic> row) {
    final status = _statusOf(line.job);
    return _OfficerJobRow(
      key: ValueKey(_lineKey(line)),
      line: line,
      status: status,
      steps: _stepNames(line.side),
      step: legStep(line.side, status, _statuses),
      photos: _photos[line.job.saleOrderMasterRefId] ?? 0,
      onOpen: () => _openStatus(context, line, row),
      onPhoto: () => _addPhoto(context, line.job),
      onStart: () => _markStarted(context, line),
      onDone: () => _markDone(context, line),
    );
  }

  /// The leg's two steps in words, from the company's status list (the usual names when the list is not read).
  (String, String) _stepNames(ClearanceSide side) {
    final off = side == ClearanceSide.off;
    return (
      statusWords(_statuses[startStatusId(side)] ?? (off ? 'Offload under process' : 'Loading under progress')),
      statusWords(_statuses[doneStatusId(side)] ?? (off ? 'Unloading done' : 'Delivery done')),
    );
  }

  /// Step 1 in one tap: the leg's start status ("under progress"), saved alone like Done. The row stays and its
  /// button turns into step 2; Undo puts the old status back.
  Future<void> _markStarted(BuildContext context, VesselLine line) async {
    final messenger = ScaffoldMessenger.of(context);
    final job = line.job;
    final id = job.saleOrderMasterRefId;
    final statusId = startStatusId(line.side);
    final name = _statuses[statusId];
    if (name == null) {
      messenger.showSnackBar(const SnackBar(content: Text('The status list is not loaded yet. Pull down to refresh, then try again.')));
      _loadStatuses();
      return;
    }
    final before = _statusOf(job);
    final previous = statusIdOf(before, _statuses);
    final officers = keptOfficers(job);
    setState(() => _statusNow[id] = name);
    try {
      await sl<SaleOrderApi>().vesselUpdate(id,
          jobStatusId: statusId, loadingOfficers: officers.loading, offOfficers: officers.off);
    } catch (error) {
      if (mounted) setState(() => _statusNow[id] = before);
      messenger.showSnackBar(SnackBar(content: Text('${job.jobNo} not saved: $error')));
      return;
    }
    messenger.hideCurrentSnackBar();
    final bar = messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 5),
      content: Text('${job.jobNo}: ${statusWords(name)}. Tap step 2 when the work is over.'),
      action: previous == null ? null : SnackBarAction(label: 'Undo', onPressed: () {}),
    ));
    final reason = await bar.closed;
    if (reason == SnackBarClosedReason.action && previous != null) {
      try {
        await sl<SaleOrderApi>().vesselUpdate(id,
            jobStatusId: previous, loadingOfficers: officers.loading, offOfficers: officers.off);
        if (mounted) setState(() => _statusNow[id] = before);
        messenger.showSnackBar(SnackBar(content: Text('${job.jobNo}: back to ${_statuses[previous] ?? 'the old status'}')));
      } catch (error) {
        messenger.showSnackBar(SnackBar(content: Text('Undo not saved: $error')));
      }
    }
    widget.onReload();
  }

  /// Done in one tap: the leg's done status, saved alone (no dates; the job's officers kept). The row leaves at
  /// once; Undo puts the old status back. The boarding mail (when the job has photos) goes only after the Undo
  /// time is over, so an undone tap never reaches the customer.
  Future<void> _markDone(BuildContext context, VesselLine line) async {
    final messenger = ScaffoldMessenger.of(context);
    final job = line.job;
    final statusId = doneStatusId(line.side);
    final name = _statuses[statusId];
    if (name == null) {
      messenger.showSnackBar(const SnackBar(content: Text('The status list is not loaded yet. Pull down to refresh, then try again.')));
      _loadStatuses();
      return;
    }
    // the status shown now: step 1 saved here a moment ago, so Undo goes back to "under progress"
    final previous = statusIdOf(_statusOf(job), _statuses);
    final key = _lineKey(line);
    setState(() => _hidden.add(key));
    final officers = keptOfficers(job);
    try {
      await sl<SaleOrderApi>().vesselUpdate(job.saleOrderMasterRefId,
          jobStatusId: statusId, loadingOfficers: officers.loading, offOfficers: officers.off);
    } catch (error) {
      if (mounted) setState(() => _hidden.remove(key));
      messenger.showSnackBar(SnackBar(content: Text('${job.jobNo} not saved: $error')));
      return;
    }
    messenger.hideCurrentSnackBar();
    final bar = messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 5),
      content: Text('${job.jobNo} done: $name'),
      action: previous == null ? null : SnackBarAction(label: 'Undo', onPressed: () {}),
    ));
    final reason = await bar.closed;
    if (reason == SnackBarClosedReason.action && previous != null) {
      try {
        await sl<SaleOrderApi>().vesselUpdate(job.saleOrderMasterRefId,
            jobStatusId: previous, loadingOfficers: officers.loading, offOfficers: officers.off);
        if (mounted) setState(() => _hidden.remove(key));
        messenger.showSnackBar(SnackBar(content: Text('${job.jobNo}: back to ${_statuses[previous] ?? 'the old status'}')));
      } catch (error) {
        messenger.showSnackBar(SnackBar(content: Text('Undo not saved: $error')));
      }
      widget.onReload();
      return;
    }
    await _sendBoardingMail(job.saleOrderMasterRefId, name);
    widget.onReload();
  }

  /// The "Boarding Status Updated" mail and WhatsApp with the job's boarding photos, as the old boarding screen sent
  /// it: only when the job has photos. A failure is told, the status stays saved.
  Future<void> _sendBoardingMail(int saleOrderId, String statusName) async {
    try {
      final names = await sl<AttachmentsApi>().imageNames(folder: 'SalesOrder', recordId: saleOrderId, subFolder: 'Boarding');
      if (names.isEmpty) return;
      await sl<SaleOrderApi>().sendBoardingMail(saleOrderId,
          statusName: boardingMailStatus(statusName),
          imageUrls: [for (final n in names) '${AppGlobals.imagepath}SalesOrder/$saleOrderId/Boarding/$n']);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Status saved; the photo mail was not sent: $error')));
      }
    }
  }

  /// Camera or gallery, then the photo is stored with the job's boarding photos.
  Future<void> _addPhoto(BuildContext context, VesselPlanningWebModel job) async {
    final messenger = ScaffoldMessenger.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Photo for ${job.jobNo}', style: Theme.of(sheet).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.pop(sheet, ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Take photo'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(sheet, ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Choose from gallery'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ]),
        ),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker().pickImage(source: source, imageQuality: 80, maxWidth: 2000);
    if (file == null) return;
    final name = await SystemHelpers.upload(File(file.path), job.saleOrderMasterRefId, 'SalesOrder', 'Boarding');
    if (name.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text('${job.jobNo}: photo not saved. Check the signal and try again.')));
      return;
    }
    final count = (_photos[job.saleOrderMasterRefId] ?? 0) + 1;
    if (mounted) setState(() => _photos[job.saleOrderMasterRefId] = count);
    messenger.showSnackBar(SnackBar(content: Text('${job.jobNo}: photo saved ($count)')));
  }

  Future<void> _openStatus(BuildContext context, VesselLine line, Map<String, dynamic> row) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => Theme(
        data: Theme.of(context),
        child: _StatusSheet(
          line: line,
          status: _statusOf(line.job),
          statuses: _statuses,
          viewDay: _viewDay,
          onEdit: () {
            Navigator.pop(sheet);
            widget.onEdit(row);
          },
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    // a step from the sheet works like the row's button (done: the row leaves, the photo mail after Undo)
    if (picked == doneStatusId(line.side)) return _markDone(context, line);
    if (picked == startStatusId(line.side)) return _markStarted(context, line);
    await _saveStatus(context, line.job, picked);
  }

  /// Saves the status only: no date is sent (the server keeps them) and the job's own boarding officers are sent.
  Future<void> _saveStatus(BuildContext context, VesselPlanningWebModel job, int statusId, {bool undo = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    final previous = statusIdOf(_statusOf(job), _statuses);
    final officers = keptOfficers(job);
    try {
      await sl<SaleOrderApi>().vesselUpdate(job.saleOrderMasterRefId,
          jobStatusId: statusId, loadingOfficers: officers.loading, offOfficers: officers.off);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Status not saved: $error')));
      return;
    }
    final name = _statuses[statusId] ?? 'the new status';
    if (mounted && _statuses.containsKey(statusId)) setState(() => _statusNow[job.saleOrderMasterRefId] = name);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 5),
      content: Text(undo ? '${job.jobNo}: back to $name' : '${job.jobNo}: $name saved'),
      action: undo || previous == null || previous == statusId
          ? null
          : SnackBarAction(label: 'Undo', onPressed: () => _saveStatus(context, job, previous, undo: true)),
    ));
    widget.onReload();
  }
}

/// The last load failed while an older list is shown: say so, with Retry, so nobody works from it unaware.
class _StaleBanner extends StatelessWidget {
  const _StaleBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final amber = mc.toneFg(StatusTone.warning);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(color: mc.toneBg(StatusTone.warning), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.wifi_off_rounded, size: 18, color: amber),
        const SizedBox(width: 8),
        Expanded(
          child: Text(message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: amber, fontWeight: FontWeight.w600)),
        ),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ]),
    );
  }
}

/// One vessel as one button: its time, name, other times and job count. A tap opens it to show its jobs, and
/// closes it again (owner 2026-11-19).
class _VesselButton extends StatelessWidget {
  const _VesselButton({
    required this.group,
    required this.jobs,
    required this.day,
    required this.open,
    this.isNext = false,
    this.onTap,
  });

  final VesselGroup group;
  final int jobs;
  final DateTime day;
  final bool open;
  final bool isNext;

  /// Null when the vessel is always open (a search, or the only vessel).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final cs = context.cs;
    final text = Theme.of(context).textTheme;
    final time = group.time;
    final lead = time == null ? '--:--' : timeOn(time, day);
    final leadLabel = group.eta != null ? 'ETA' : (group.etb != null ? 'ETB' : 'no time');
    final others = [
      if (group.eta != null && group.etb != null) 'ETB ${timeOn(group.etb!, day)}',
      if (group.etd != null) 'ETD ${timeOn(group.etd!, day)}',
    ].join(' · ');
    final count = '$jobs job${jobs == 1 ? '' : 's'}';
    return Semantics(
      button: onTap != null,
      expanded: open,
      label: '${group.name}, $leadLabel $lead, $count. ${onTap == null ? '' : open ? 'Tap to hide the jobs.' : 'Tap to show the jobs.'}',
      excludeSemantics: true,
      child: Material(
        color: open ? mc.surface2 : cs.surface,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: mc.outline),
                left: BorderSide(color: isNext ? cs.primary : Colors.transparent, width: 3),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(13, 10, 12, 10),
            child: Row(children: [
              SizedBox(
                width: 72,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(lead,
                        maxLines: 1,
                        style: text.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
                  ),
                  Text(leadLabel, style: text.labelSmall?.copyWith(color: mc.faint)),
                ]),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(group.name,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (others.isNotEmpty)
                    Text(others,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: mc.muted, fontFeatures: const [FontFeature.tabularFigures()])),
                ]),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: open ? cs.surface : mc.primarySoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(count,
                    style: text.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: open ? cs.onSurface : mc.onPrimarySoft)),
              ),
              if (onTap != null) Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: mc.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "Your ports: WESTPORT-B18, NORTHPORT- B10": what the list is for, so an empty list can be checked at a glance.
class _PortsLine extends StatelessWidget {
  const _PortsLine({required this.ports});

  final String ports;

  @override
  Widget build(BuildContext context) {
    final names = [for (final p in ports.split(',')) if (p.trim().isNotEmpty) p.trim()];
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(children: [
        Icon(Icons.place_outlined, size: 14, color: context.mc.faint),
        const SizedBox(width: 4),
        Expanded(
          child: Text(names.isEmpty ? 'No ports set for you' : 'Your ports: ${names.join(', ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(
                  color: names.isEmpty ? context.mc.toneFg(StatusTone.warning) : context.mc.muted,
                  fontWeight: names.isEmpty ? FontWeight.w600 : null)),
        ),
      ]),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label, this.color});

  final int value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Semantics(
        label: '$value $label',
        excludeSemantics: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$value',
              style: text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700, color: color, fontFeatures: const [FontFeature.tabularFigures()])),
          Text(label, style: text.bodySmall?.copyWith(color: context.mc.muted)),
        ]),
      ),
    );
  }
}

/// A section title between the vessels.
class _DayLine extends StatelessWidget {
  const _DayLine(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Text(label.toUpperCase(),
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: context.mc.muted, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
      );
}

/// One job at one vessel: job number and the work there, customer and package, status; then the two big actions,
/// Photo and Done. Tapping the job opens its sheet (other statuses, details, call agent, times and officers).
class _OfficerJobRow extends StatelessWidget {
  const _OfficerJobRow({
    super.key,
    required this.line,
    required this.photos,
    required this.onOpen,
    String? status,
    this.steps,
    this.step = LegStep.notStarted,
    this.onPhoto,
    this.onStart,
    this.onDone,
  }) : _status = status;

  final VesselLine line;
  final int photos;
  final VoidCallback onOpen;
  final String? _status;

  /// The leg's two steps in words (start, done); null on the Pre Alert list.
  final (String, String)? steps;
  final LegStep step;

  /// Null on the Pre Alert list (a look ahead, nothing to do yet): no steps, no Photo / step buttons.
  final VoidCallback? onPhoto;
  final VoidCallback? onStart;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    final job = line.job;
    final tone = sideTone(line.side);
    final status = (_status ?? job.jobStatus).trim();
    final statusTone = statusToneOf(status);
    final pkg = job.pkg.trim() == '/' ? '' : job.pkg.trim();
    final second = [job.customerName.trim(), pkg].where((v) => v.isNotEmpty).join(' · ');
    final steps = this.steps;
    final started = step != LegStep.notStarted;

    return Material(
      color: context.cs.surface,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: mc.outline))),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(job.jobNo.isEmpty ? '#${job.saleOrderMasterRefId}' : job.jobNo,
                    style: text.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
              if (line.side != ClearanceSide.none)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: mc.toneBg(tone), borderRadius: BorderRadius.circular(6)),
                  child: Text(sideLabel(line.side),
                      style: text.labelMedium?.copyWith(color: mc.toneFg(tone), fontWeight: FontWeight.w700)),
                ),
            ]),
            if (second.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(second, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium?.copyWith(color: mc.muted)),
              ),
            // vessel to vessel: the job's other vessel, set apart so it is not missed (owner 2026-11-19)
            if (line.other.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  Icon(Icons.swap_vert_rounded, size: 16, color: context.cs.primary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(line.other,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: context.cs.primary, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: mc.toneFg(statusTone), shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(status.isEmpty ? 'No status' : status,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                ),
                Text('More', style: text.labelMedium?.copyWith(color: mc.faint)),
                Icon(Icons.chevron_right_rounded, size: 18, color: mc.faint),
              ]),
            ),
            // the leg's two steps in their order (owner 2026-11-19): first under progress, then done
            if (steps != null && onDone != null) ...[
              const SizedBox(height: 10),
              _LegSteps(side: line.side, step: step, first: steps.$1, second: steps.$2),
            ],
            if (onDone != null) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPhoto,
                  icon: const Icon(Icons.photo_camera_outlined, size: 20),
                  label: Text(photos == 0 ? 'Photo' : 'Photo ($photos)'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                // one button for the next step: step 1 starts the work, step 2 finishes it
                child: steps == null
                    ? FilledButton.icon(
                        onPressed: onDone,
                        icon: const Icon(Icons.check_rounded, size: 20),
                        label: Text(line.side == ClearanceSide.off ? 'Offload done' : 'Job done'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      )
                    : FilledButton.icon(
                        onPressed: started ? onDone : (onStart ?? onDone),
                        icon: Icon(started ? Icons.check_rounded : Icons.play_arrow_rounded, size: 20),
                        label: Text(started ? '2 · ${steps.$2}' : '1 · ${steps.$1}',
                            maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      ),
              ),
            ]),
            ],
          ]),
        ),
      ),
    );
  }
}

/// A leg's work as two numbered steps in their order, with the work named first ("Loading" / "Offload") so the
/// officer sees which job it is: a done step has a tick, the next step is filled, a later step is grey.
class _LegSteps extends StatelessWidget {
  const _LegSteps({required this.side, required this.step, required this.first, required this.second});

  final ClearanceSide side;
  final LegStep step;
  final String first;
  final String second;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    final work = side == ClearanceSide.off ? 'Offload' : 'Loading';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: mc.toneBg(sideTone(side == ClearanceSide.none ? ClearanceSide.loading : side)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$work steps', style: text.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: mc.muted)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _StepItem(
                number: 1, label: first, state: step == LegStep.notStarted ? _StepState.next : _StepState.done),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
            child: Icon(Icons.arrow_forward_rounded, size: 16, color: mc.faint),
          ),
          Expanded(
            child: _StepItem(
                number: 2,
                label: second,
                state: switch (step) {
                  LegStep.notStarted => _StepState.later,
                  LegStep.started => _StepState.next,
                  LegStep.done => _StepState.done,
                }),
          ),
        ]),
      ]),
    );
  }
}

enum _StepState { done, next, later }

class _StepItem extends StatelessWidget {
  const _StepItem({required this.number, required this.label, required this.state});

  final int number;
  final String label;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    final done = state == _StepState.done;
    final next = state == _StepState.next;
    final green = mc.toneFg(StatusTone.success);
    return Semantics(
      label: 'Step $number, $label, ${done ? 'done' : next ? 'next' : 'later'}',
      excludeSemantics: true,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? green : (next ? cs.primary : cs.surface),
            border: Border.all(color: done ? green : (next ? cs.primary : mc.outline), width: 1.5),
          ),
          child: done
              ? Icon(Icons.check_rounded, size: 14, color: cs.onPrimary)
              : Text('$number',
                  style: text.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: next ? cs.onPrimary : mc.faint)),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(
                  fontWeight: next ? FontWeight.w700 : FontWeight.w500,
                  color: next ? cs.onSurface : (done ? mc.muted : mc.faint))),
        ),
      ]),
    );
  }
}

/// The status sheet: the leg's two steps in their order as large buttons (one tap returns the id), then the job's
/// details, Call agent and the full update form.
class _StatusSheet extends StatelessWidget {
  const _StatusSheet({
    required this.line,
    required this.statuses,
    required this.viewDay,
    String? status,
    this.onEdit,
  }) : _status = status;

  final VesselLine line;
  final String? _status;
  final Map<int, String> statuses;
  final DateTime viewDay;

  /// Null on the Pre Alert list: the sheet shows the job only (no status buttons, no update form).
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final mc = context.mc;
    final cs = context.cs;
    final text = Theme.of(context).textTheme;
    final job = line.job;
    final status = (_status ?? job.jobStatus).trim();
    final current = status.toUpperCase();
    // in step order: the start status, then the done status
    final ids = [for (final id in allowedStatusIds(line.side)) if (statuses.containsKey(id)) id];
    final inSteps = ids.any((id) => statuses[id]!.trim().toUpperCase() == current);
    final off = line.side == ClearanceSide.off;
    final times = off ? offTimes(job) : loadingTimes(job);
    final vessel = off ? job.offvesselname.trim() : job.loadingvesselname.trim();
    final agent = (off ? job.oAgentName : job.agentName).trim();
    final phone = (off ? job.oAgentPhone : job.agentPhone).trim();
    final when = [
      if (times.eta != null) 'ETA ${timeOn(times.eta!, viewDay)}',
      if (times.etb != null) 'ETB ${timeOn(times.etb!, viewDay)}',
      if (times.etd != null) 'ETD ${timeOn(times.etd!, viewDay)}',
    ].join(' · ');
    final pkg = job.pkg.trim() == '/' ? '' : job.pkg.trim();

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: SafeArea(
          top: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(job.jobNo, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  Text([vessel.isEmpty ? noVesselName : vessel, sideLabel(line.side), mainPort(job)]
                      .where((v) => v.isNotEmpty)
                      .join(' · '),
                      style: text.bodyMedium?.copyWith(color: mc.muted)),
                ]),
              ),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded), tooltip: 'Close'),
            ]),
            if (onEdit != null) ...[
            const SizedBox(height: 12),
            Text('${line.side == ClearanceSide.off ? 'Offload' : 'Loading'} steps',
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (!inSteps) _StatusButton(label: status.isEmpty ? 'No status' : status, current: true),
            for (var i = 0; i < ids.length; i++)
              statuses[ids[i]]!.trim().toUpperCase() == current
                  ? _StatusButton(label: 'Step ${i + 1} · ${statusWords(statuses[ids[i]]!)}', current: true)
                  : _StatusButton(
                      label: 'Step ${i + 1} · ${statusWords(statuses[ids[i]]!)}',
                      onTap: () => Navigator.pop(context, ids[i])),
            if (statuses.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('The status list could not be read. Pull down on the list to refresh, then try again.',
                    style: text.bodyMedium?.copyWith(color: mc.toneFg(StatusTone.warning))),
              )
            else if (ids.every((id) => statuses[id]!.toUpperCase() == current))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('There is no other status you can set for this job here. Use Times, officers or ask the office.',
                    style: text.bodyMedium?.copyWith(color: mc.muted)),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('One tap saves the status. Undo shows for 5 seconds.',
                    style: text.bodySmall?.copyWith(color: mc.faint)),
              ),
            ],
            Divider(color: mc.outline, height: 28),
            _Fact('Status', onEdit == null ? job.jobStatus.trim() : ''),
            _Fact('Customer', job.customerName.trim()),
            _Fact('Times', when),
            _Fact('Package', pkg),
            _Fact('Agent', [agent, phone].where((v) => v.isNotEmpty).join(' · ')),
            _Fact('CS', job.employeeName.trim()),
            _Fact('Remarks', job.remarks.trim()),
            if (line.other.isNotEmpty) _Fact('Vessel to vessel', line.other),
            const SizedBox(height: 12),
            Row(children: [
              if (phone.isNotEmpty) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: const Text('Call agent'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              if (onEdit != null)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Times, officers'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: cs.onSurface),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({required this.label, this.current = false, this.onTap});

  final String label;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: current ? mc.primarySoft : cs.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: current ? cs.primary : mc.outline, width: current ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                Icon(current ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                    color: current ? cs.primary : mc.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label,
                      style: text.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700, color: current ? mc.onPrimarySoft : cs.onSurface)),
                ),
                Text(current ? 'Now' : 'Set',
                    style: text.labelMedium?.copyWith(color: current ? mc.onPrimarySoft : cs.primary, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 104, child: Text(label, style: text.bodyMedium?.copyWith(color: context.mc.muted))),
        Expanded(child: Text(value, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// The boarding officer's Pre Alert tab (owner 2026-11-19): the vessels coming to their ports, tomorrow or the next
/// days, in the VSL tab's design, day by day. A look ahead: no Photo or Done here. The Pre Alert PDF is one tap away.
class BoardingPreAlertView extends StatefulWidget {
  const BoardingPreAlertView({super.key, required this.onPdf, this.load});

  /// Opens the Pre Alert PDF form.
  final VoidCallback onPdf;

  /// The data call, for tests; the shared vessel-planning call with the officer's ports when null.
  final Future<List<Map<String, dynamic>>> Function(DateTime from, DateTime to)? load;

  @override
  State<BoardingPreAlertView> createState() => _BoardingPreAlertViewState();
}

class _BoardingPreAlertViewState extends State<BoardingPreAlertView> {
  AheadRange _range = AheadRange.tomorrow;

  /// Vessels opened to show their jobs, by day and vessel.
  final Set<String> _openVessels = {};
  List<Map<String, dynamic>> _rows = const [];
  AheadRange? _rowsRange;
  bool _loading = true;
  String? _error;
  bool _noPorts = false;
  String? _ports;
  DateTime _loadedAt = DateTime.now();
  String? _portKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<Map<String, dynamic>>> _fetch(DateTime from, DateTime to) async {
    // read directly so a failed lookup shows as an error, never as "no ports"
    final ports = await sl<EmployeeApi>().portNames(AppGlobals.storagenew.getInt('EmpRefId') ?? 0);
    _ports = ports.join(',');
    if (ports.isEmpty) {
      _noPorts = true;
      return const [];
    }
    _noPorts = false;
    String day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return VesselReportRepository().fetchVesselPlanningData(
      comid: AppGlobals.storagenew.getInt('Comid') ?? 0,
      fromDate: day(from),
      toDate: day(to),
      search: ports.join(','),
    );
  }

  Future<void> _load() async {
    final range = _range;
    final days = aheadDays(range, DateTime.now());
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await (widget.load ?? _fetch)(days.first, days.last);
      if (!mounted || range != _range) return;
      setState(() {
        _rows = rows;
        _rowsRange = range;
        _loadedAt = DateTime.now();
        _loading = false;
      });
    } catch (error) {
      if (!mounted || range != _range) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Theme(data: AppTheme.light(), child: Builder(builder: _buildList));

  Widget _buildList(BuildContext context) {
    final mc = context.mc;
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final rows = _rowsRange == _range ? _rows : const <Map<String, dynamic>>[];
    final jobs = [for (final item in boardingJobs(rows)) item.job];
    final ports = portCounts(jobs);
    final portKey = _portKey != null && ports.any((p) => p.key == _portKey) ? _portKey : null;
    final shown = [for (final job in jobs) if (portKey == null || isAtPort(job, portKey)) job];
    final days = [for (final day in aheadDays(_range, now)) (day: day, work: officerDay(shown, day))];
    final noDate = days.isEmpty ? const <VesselLine>[] : days.first.work.noDate;
    final vesselCount = {for (final d in days) for (final g in d.work.vessels) g.key}.length;
    final jobCount = {for (final d in days) for (final g in d.work.vessels) for (final l in g.lines) l.job}.length;
    final empty = days.every((d) => d.work.vessels.isEmpty) && noDate.isEmpty;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(children: [
                    for (final range in AheadRange.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(aheadLabels[range]!),
                          selected: _range == range,
                          showCheckmark: false,
                          onSelected: (_) {
                            if (_range == range) return;
                            setState(() => _range = range);
                            _load();
                          },
                        ),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('PDF'),
                      onPressed: widget.onPdf,
                    ),
                  ]),
                ),
                if (ports.length > 1)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Row(children: [
                      ChoiceChip(
                          label: Text('My ports  ${jobs.length}'),
                          selected: portKey == null,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _portKey = null)),
                      for (final port in ports)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text('${port.name}  ${port.jobs}'),
                            selected: portKey == port.key,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _portKey = portKey == port.key ? null : port.key),
                          ),
                        ),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                  child: Row(children: [
                    _Count(value: vesselCount, label: 'Vessels coming', color: vesselCount > 0 ? context.cs.primary : null),
                    _Count(value: jobCount, label: 'Jobs'),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Text(
                      _loading && rows.isNotEmpty
                          ? 'Refreshing... · times as on the job'
                          : 'Updated ${clockText(_loadedAt)} · pull down to refresh · times as on the job',
                      style: text.bodySmall?.copyWith(color: mc.faint)),
                ),
                if (_ports != null) _PortsLine(ports: _ports!),
                if (_loading && rows.isNotEmpty) const LinearProgressIndicator(minHeight: 2),
                if (_error != null && rows.isNotEmpty)
                  _StaleBanner(
                    message: 'Could not refresh. This list is from ${clockText(_loadedAt)} and may be out of date.',
                    onRetry: _load,
                  ),
              ]),
            ),
            if (_loading && rows.isEmpty)
              // SkeletonList and the state boxes scroll inside: they need the bounded height SliverFillRemaining gives
              const SliverFillRemaining(child: SkeletonList(count: 4))
            else if (_error != null && rows.isEmpty)
              SliverFillRemaining(
                child: ErrorState(
                  title: 'Could not load the coming vessels',
                  message: 'Check the phone\'s signal, then try again. This does not mean no vessel is coming.',
                  onRetry: _load,
                ),
              )
            else if (empty)
              SliverFillRemaining(
                child: EmptyState(
                  icon: Icons.directions_boat_outlined,
                  title: _noPorts ? 'No ports set for you' : 'No vessel coming',
                  message: _noPorts
                      ? 'Ask the office to set your ports in Employee Master.'
                      : 'No job at your ports ${_range == AheadRange.tomorrow ? 'tomorrow' : 'in these days'}.',
                  actionLabel: 'Refresh',
                  onAction: _load,
                ),
              )
            else ...[
              for (final d in days)
                if (d.work.vessels.isNotEmpty) ...[
                  SliverToBoxAdapter(child: _DayLine(aheadDayTitle(d.day, now))),
                  for (final group in d.work.vessels)
                    () {
                      final key = '${d.day}|${group.key}';
                      final open = _openVessels.contains(key) || vesselCount == 1;
                      return SliverMainAxisGroup(slivers: [
                        PinnedHeaderSliver(
                          child: _VesselButton(
                            group: group,
                            jobs: group.lines.length,
                            day: d.day,
                            open: open,
                            onTap: vesselCount == 1
                                ? null
                                : () => setState(() => _openVessels.contains(key) ? _openVessels.remove(key) : _openVessels.add(key)),
                          ),
                        ),
                        if (open)
                          SliverList.list(children: [
                            for (final line in group.lines)
                              _OfficerJobRow(
                                key: ValueKey('${d.day}|${line.job.saleOrderMasterRefId}|${line.side.name}'),
                                line: line,
                                photos: 0,
                                onOpen: () => _openJob(context, line, d.day),
                              ),
                          ]),
                      ]);
                    }(),
                ],
              if (noDate.isNotEmpty) ...[
                const SliverToBoxAdapter(child: _DayLine('No date on the job: check with the office')),
                SliverList.list(children: [
                  for (final line in noDate)
                    _OfficerJobRow(
                      key: ValueKey('nodate|${line.job.saleOrderMasterRefId}|${line.side.name}'),
                      line: line,
                      photos: 0,
                      onOpen: () => _openJob(context, line, now),
                    ),
                ]),
              ],
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  void _openJob(BuildContext context, VesselLine line, DateTime day) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheet) => Theme(data: Theme.of(context), child: _StatusSheet(line: line, statuses: const {}, viewDay: day)),
      );
}
