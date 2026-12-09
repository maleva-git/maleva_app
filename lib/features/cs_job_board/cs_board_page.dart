import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/features/planning/data/planning_repository.dart';
import 'package:maleva/features/planning/view/sale_order_update/sale_order_update_page.dart';

import 'cs_board_api.dart';
import 'cs_board_card.dart';
import 'cs_board_detail_page.dart';
import 'cs_board_enquiry_sheet.dart';
import 'cs_board_entry.dart';
import 'cs_board_logic.dart';
import 'cs_board_models.dart';
import 'cs_board_sheets.dart';

/// Which sheet tab is open, like the Excel's tabs: my jobs, a teammate, my team (a leader), everyone, a saved view.
class CsTab {
  const CsTab(this.kind, [this.id = 0]);
  static const mine = CsTab('mine');
  static const team = CsTab('team');
  static const all = CsTab('all');

  final String kind;
  final int id;

  @override
  bool operator ==(Object other) => other is CsTab && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}

/// The CS job board on the phone (design/cs-board-v2.md; the web `features/cs-job-board`): person tabs and saved views,
/// search, Group by, filters, lane counts, folding coloured sections of compact cards, the to-do lines, and a detail
/// page per job. Same Java `/api/cs-board` endpoints as the web.
class CsJobBoardPage extends StatefulWidget {
  const CsJobBoardPage({super.key, this.api, this.lookups, this.today, this.roleId, this.openSaleOrder});

  /// For tests; the app uses the registered [CsBoardApi], the shared lookups and the phone's date.
  final CsBoardApi? api;
  final CsBoardLookups? lookups;
  final String? today;
  final int? roleId;
  final Future<void> Function(BuildContext context, CsRow row)? openSaleOrder;

  @override
  State<CsJobBoardPage> createState() => _CsJobBoardPageState();
}

class _CsJobBoardPageState extends State<CsJobBoardPage> {
  late final CsBoardApi _api = widget.api ?? sl<CsBoardApi>();
  late final CsBoardLookups _lookups = widget.lookups ?? RegisteredCsBoardLookups();
  late final String _today = widget.today ?? csToday();
  late final int _role = widget.roleId ?? AppPreferences.getRoleId();

  /// Full screen: no top bar, the tools sit on the tab row; one button brings the bar back (owner 2026-11-28, as the
  /// web board). On by default; the choice is kept on the phone.
  late bool _fullScreen = _loadFullScreen();
  static const _fullScreenKey = 'csJobBoard.fullScreen';

  static bool _loadFullScreen() {
    try {
      return AppGlobals.storagenew.getString(_fullScreenKey) != 'off';
    } catch (_) {
      return true;
    }
  }

  void _setFullScreen(bool on) {
    setState(() => _fullScreen = on);
    try {
      AppGlobals.storagenew.setString(_fullScreenKey, on ? 'on' : 'off');
    } catch (_) {
      // not kept; the board still works
    }
  }

  final _search = TextEditingController();
  Timer? _debounce;

  CsTab _tab = CsTab.mine;
  CsBoard? _board;
  bool _loading = true;
  String? _error;
  int _asked = 0;

  int? _me;
  final Map<int, String> _teammates = {};
  bool _leader = false;

  String? _lane;
  int _closedDays = csClosedDefaultDays;
  bool get _closed => _lane == csClosedLane;
  String? _vessel;
  // Vessel date first, today on top (owner 2026-11-20, as the web board).
  CsGroupBy _groupBy = CsGroupBy.vesselDate;
  CsRowFilter _filter = const CsRowFilter();
  final Set<String> _folded = {};
  final Set<CsTab> _viewOnlyTabs = {};

  List<CsSavedView> _views = const [];
  CsViewConfig? _openConfig;

  List<CsTodo>? _todos;

  bool get _v2 => _board?.v2Ready ?? false;
  bool get _superAdmin => _role == 100;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  int? get _employeeId => switch (_tab.kind) {
        'person' => _tab.id,
        'view' => _openConfig?.employeeId,
        _ => null,
      };

  String get _scope => switch (_tab.kind) {
        'team' => 'team',
        'all' => 'all',
        'view' => _openConfig?.scope ?? 'me',
        _ => 'me',
      };

  Future<void> _load() async {
    final asked = ++_asked;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final board = await _api.board(
          employeeId: _employeeId,
          scope: _scope,
          lane: _lane,
          vessel: _vessel,
          q: _search.text,
          completedDays: _closed ? _closedDays : null);
      if (!mounted || asked != _asked) return;
      setState(() {
        _board = board;
        if (board.self && _scope == 'me' && board.employee != null) _me ??= board.employee!.id;
        if (_tab == CsTab.mine) _leader = board.leader;
        for (final p in [...board.members, if (!board.self && board.employee != null) board.employee!]) {
          if (p.id != _me) _teammates[p.id] = p.name;
        }
        _teammates.remove(_me);
      });
      if (board.v2Ready) {
        _loadViews();
        _loadTodos();
      }
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'CS board load');
      if (mounted && asked == _asked) setState(() => _error = csErrorText(e));
    } finally {
      if (mounted && asked == _asked) setState(() => _loading = false);
    }
  }

  Future<void> _loadViews() async {
    try {
      final views = await _api.views();
      if (mounted) setState(() => _views = views);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'CS board views');
    }
  }

  /// My to-dos on My jobs; a colleague's on their tab only when the server shows them (a 403 is left out quietly).
  Future<void> _loadTodos() async {
    final tab = _tab;
    if (tab != CsTab.mine && tab.kind != 'person') {
      setState(() => _todos = null);
      return;
    }
    try {
      final todos = await _api.todos(employeeId: tab.kind == 'person' ? tab.id : null);
      if (mounted && tab == _tab) setState(() => _todos = todos);
    } catch (e) {
      if (mounted && tab == _tab) setState(() => _todos = null);
    }
  }

  void _openTab(CsTab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _todos = null;
      if (tab.kind == 'view') {
        final view = _views.where((v) => v.id == tab.id).firstOrNull;
        final config = CsViewConfig.parse(view?.config);
        _openConfig = config;
        _lane = config.lane;
        _vessel = config.vessel;
        _search.text = config.search;
        _groupBy = config.groupBy;
        _filter = CsRowFilter(customerIds: config.customerIds, jobTypeIds: config.jobTypeIds, ports: config.ports);
      } else if (_openConfig != null) {
        _openConfig = null;
      }
    });
    _load();
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  void _replaceRow(CsRow row) {
    final board = _board;
    if (board != null && mounted) setState(() => _board = board.withRow(row));
  }

  Future<void> _openRow(CsRow row) async {
    final board = _board;
    if (board == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CsRowDetailPage(
          api: _api,
          lookups: _lookups,
          row: row,
          board: board,
          today: _today,
          onChanged: _replaceRow,
          onForbidden: () => setState(() => _viewOnlyTabs.add(_tab)),
          openSaleOrder: widget.openSaleOrder ?? _defaultOpenSaleOrder(),
        ),
      ),
    );
    if (mounted) _load();
  }

  Future<void> Function(BuildContext, CsRow)? _defaultOpenSaleOrder() {
    if (widget.api != null || !sl.isRegistered<PlanningRepository>()) return null;
    return (ctx, row) async {
      await SaleOrderUpdatePage.open(ctx, saleOrderId: row.id, jobNo: row.jobNo);
    };
  }

  Future<void> _openFilters() async {
    final board = _board;
    if (board == null) return;
    final choice = await csFilterSheet(context,
        filter: _filter,
        vessel: _vessel,
        rows: board.rows,
        v2Ready: _v2,
        vesselCounts: board.vesselCounts,
        today: _today);
    if (choice == null || !mounted) return;
    final reload = choice.vessel != _vessel;
    setState(() {
      _filter = choice.filter;
      _vessel = choice.vessel;
    });
    if (reload) _load();
  }

  Future<void> _saveView() async {
    final answer = await csSaveViewDialog(context);
    if (answer == null || !mounted) return;
    final config = CsViewConfig(
      scope: _scope,
      employeeId: _employeeId,
      lane: _lane,
      vessel: _vessel,
      search: _search.text,
      customerIds: _filter.customerIds,
      jobTypeIds: _filter.jobTypeIds,
      ports: _filter.ports,
      groupBy: _groupBy,
      columns: _openConfig?.columns,
      density: _openConfig?.density ?? 'compact',
    );
    try {
      final view = await _api.createView(answer.$1, answer.$2, config.serialize());
      if (!mounted) return;
      csSnack(context, 'View saved');
      await _loadViews();
      if (mounted && view.id > 0) {
        setState(() {
          _tab = CsTab('view', view.id);
          _openConfig = config;
        });
      }
    } catch (e) {
      if (mounted) csSnack(context, csErrorText(e), error: true);
    }
  }

  bool _canDeleteView(CsSavedView v) => v.mine || (v.shared && (_leader || _superAdmin));

  Future<void> _viewMenu(CsSavedView v) async {
    if (!_canDeleteView(v)) return;
    if (!await csConfirm(context, 'Remove the view "${v.name}"?', yes: 'Remove')) return;
    try {
      await _api.deleteView(v.id);
      if (!mounted) return;
      csSnack(context, 'View removed');
      if (_tab == CsTab('view', v.id)) _openTab(CsTab.mine);
      _loadViews();
    } catch (e) {
      if (mounted) csSnack(context, csErrorText(e), error: true);
    }
  }

  Future<void> _newEnquiry() async {
    final row = await csNewEnquiry(context, api: _api, lookups: _lookups);
    if (row == null || !mounted) return;
    csSnack(context, 'Enquiry added');
    _load();
  }

  // ─── to-dos ───

  Future<bool> _todoWrite(Future<void> Function() call) async {
    try {
      await call();
      await _loadTodos();
      return true;
    } catch (e) {
      if (mounted) csSnack(context, csErrorText(e), error: true);
      return false;
    }
  }

  Future<bool> _addTodo(String text) => _todoWrite(() => _api.createTodo(text));

  void _todoDue(CsTodo t) async {
    final picked = await csPickDay(context, initial: t.dueDate, title: 'Due date');
    if (picked == null) return;
    _todoWrite(() => _api.updateTodo(t.id, dueDate: picked.value ?? ''));
  }

  void _todoGroup(CsTodo t) async {
    final group = await csPickGroup(context, current: t.group, groups: _board?.groups ?? const []);
    if (group == null) return;
    _todoWrite(() => _api.updateTodo(t.id, group: group));
  }

  void _todoDelete(CsTodo t) async {
    if (!await csConfirm(context, 'Delete "${t.text}"?', yes: 'Delete')) return;
    _todoWrite(() => _api.deleteTodo(t.id));
  }

  // ─── build ───

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Px.page,
      appBar: _fullScreen
          ? null
          : AppBar(
              title: const Text('Job Board'),
              actions: [
                ..._tools(),
                IconButton(
                  key: const ValueKey('cs-full-screen-on'),
                  tooltip: 'Full screen: hide this bar',
                  icon: const Icon(Icons.fullscreen),
                  onPressed: () => _setFullScreen(true),
                ),
              ],
            ),
      floatingActionButton: _board == null || _viewOnlyTabs.contains(_tab)
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('cs-new-enquiry'),
              onPressed: _newEnquiry,
              icon: const Icon(Icons.add),
              label: const Text('New enquiry'),
            ),
      body: _fullScreen ? SafeArea(bottom: false, child: _body()) : _body(),
    );
  }

  /// Group by, Filters and More: in the top bar, or on the tab row in full screen.
  List<Widget> _tools() => [
        PopupMenuButton<CsGroupBy>(
          key: const ValueKey('cs-group-by'),
          tooltip: 'Group by',
          icon: const Icon(Icons.view_stream_outlined),
          onSelected: (g) => setState(() => _groupBy = g),
          itemBuilder: (_) => [
            const PopupMenuItem<CsGroupBy>(enabled: false, child: Text('Group by')),
            for (final g in CsGroupBy.values)
              if (_v2 || g != CsGroupBy.group)
                CheckedPopupMenuItem(value: g, checked: g == _groupBy, child: Text(csGroupByLabels[g]!)),
          ],
        ),
        IconButton(
          key: const ValueKey('cs-filters'),
          tooltip: 'Filters',
          icon: Badge(
            isLabelVisible: _filter.active || _vessel != null,
            smallSize: 8,
            child: const Icon(Icons.filter_list),
          ),
          onPressed: _openFilters,
        ),
        if (_board?.canManageFields ?? false)
          PopupMenuButton<String>(
            key: const ValueKey('cs-more'),
            onSelected: (_) => csSnack(context, 'Manage fields on the web (Job Board > Fields).'),
            itemBuilder: (_) => const [PopupMenuItem(value: 'fields', child: Text('Manage fields'))],
          ),
      ];

  Widget _body() {
    final board = _board;
    final header = <Widget>[
      _tabsBar(),
      _searchBar(),
      // Open / Closed and the Stage dropdown on one row (owner 2026-11-28: compact, the jobs get the screen)
      if (board != null) _sheetMode(board),
    ];
    if (board == null) {
      return _pinned(header, [
        if (_loading) const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
        if (_error != null) _message(_error!, error: true),
      ]);
    }
    final rows = filterRows(
        _closed ? board.rows : csOpenRows(board.rows),
        CsRowFilter(
          customerIds: _filter.customerIds,
          jobTypeIds: _filter.jobTypeIds,
          ports: _filter.ports,
          dueOnly: _v2 && _filter.dueOnly,
          clearanceToday: _filter.clearanceToday,
        ),
        _today);
    final groupBy = !_v2 && _groupBy == CsGroupBy.group ? CsGroupBy.section : _groupBy;
    final sections = groupRows(rows, groupBy, _today);
    final fields = _openConfig?.extraFields(board.fields) ?? board.fields;
    final showOwner = _scope != 'me';
    final todos = _todos;
    final todoEditable = _tab == CsTab.mine && board.self;
    final items = <Widget>[
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      if (_error != null) _message(_error!, error: true),
      if (_viewOnlyTabs.contains(_tab))
        _note("View only: you can see this board but can't change it.", key: 'cs-view-only'),
      if (!_v2 && _superAdmin)
        _note('Run db/cs-job-board-06-views-fields.sql to turn on views, fields, next step and to-do.',
            key: 'cs-setup-note'),
      if (_v2 && todos != null && (todoEditable || todos.isNotEmpty))
        CsTodoSection(
          todos: todos,
          editable: todoEditable,
          today: _today,
          onAdd: _addTodo,
          onDone: (t, done) => _todoWrite(() => _api.updateTodo(t.id, done: done)),
          onDue: _todoDue,
          onGroup: _todoGroup,
          onDelete: _todoDelete,
        ),
      if (_v2 && countFollowUpsDue(board.rows, _today) > 0 && !_filter.dueOnly)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              key: const ValueKey('cs-due-chip'),
              avatar: const Icon(Icons.alarm, size: 16, color: Px.red),
              label: Text('Follow-ups due ${countFollowUpsDue(board.rows, _today)}',
                  style: const TextStyle(color: Px.red, fontWeight: FontWeight.w700)),
              onPressed: () => setState(() => _filter = CsRowFilter(
                  customerIds: _filter.customerIds,
                  jobTypeIds: _filter.jobTypeIds,
                  ports: _filter.ports,
                  dueOnly: true,
                  clearanceToday: _filter.clearanceToday)),
            ),
          ),
        ),
      // Today's clearance: jobs whose sale order Clearance Date is today, like Today's collection (owner 2026-11-27)
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            key: const ValueKey('cs-clearance-chip'),
            avatar: const Icon(Icons.fact_check_outlined, size: 16, color: Color(0xFF0F766E)),
            label: Text(
                "Today's clearance ${countClearanceToday(_closed ? board.rows : csOpenRows(board.rows), _today)}",
                style: const TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.w700)),
            selected: _filter.clearanceToday,
            selectedColor: const Color(0xFFCCFBF1),
            onSelected: (on) => setState(() => _filter = _filter.withClearanceToday(on)),
          ),
        ),
      ),
      if (_filter.active)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Row(children: [
            Expanded(
                child: Text('${rows.length} of ${board.rows.length} shown (filters on)',
                    style: const TextStyle(color: Px.sub, fontSize: 12))),
            TextButton(
                onPressed: () => setState(() => _filter = const CsRowFilter()), child: const Text('Clear filters')),
          ]),
        ),
      if (sections.isEmpty && !_loading) _message(board.rows.isEmpty ? 'No jobs here' : 'No jobs match the filters'),
      for (final s in sections) ...[
        if (groupBy != CsGroupBy.none)
          CsSectionHeader(
            section: s,
            folded: _folded.contains(s.key),
            onTap: () => setState(() => _folded.contains(s.key) ? _folded.remove(s.key) : _folded.add(s.key)),
          ),
        if (!_folded.contains(s.key) || groupBy == CsGroupBy.none)
          for (final r in s.rows)
            CsRowCard(
              row: r,
              today: _today,
              fields: fields,
              v2Ready: _v2,
              showOwner: showOwner,
              onTap: () => _openRow(r),
            ),
      ],
      const SizedBox(height: 96),
    ];
    return _pinned(header, items);
  }

  /// Tabs, search, open / closed and the stage chips stay on top; only the jobs below scroll (owner 2026-11-27: one
  /// scroll, as the web board, and no scrolling back up to change a tab or filter). Pull down on the list to refresh.
  Widget _pinned(List<Widget> header, List<Widget> items) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            key: const ValueKey('cs-board-controls'),
            color: Theme.of(context).scaffoldBackgroundColor,
            elevation: 1,
            child: Column(
                mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: header),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                  key: const ValueKey('cs-board-list'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: items),
            ),
          ),
        ],
      );

  Widget _tabsBar() {
    final chips = <Widget>[
      _tabChip(CsTab.mine, 'My jobs'),
      for (final e in (_teammates.entries.toList()..sort((a, b) => a.value.compareTo(b.value))))
        _tabChip(CsTab('person', e.key), e.value),
      if (_leader) _tabChip(CsTab.team, 'My team'),
      _tabChip(CsTab.all, 'Everyone'),
      if (_v2)
        for (final v in _views)
          GestureDetector(
            onLongPress: () => _viewMenu(v),
            child:
                _tabChip(CsTab('view', v.id), v.name, icon: v.shared ? Icons.group_outlined : Icons.bookmark_outline),
          ),
      if (_v2)
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ActionChip(
            key: const ValueKey('cs-save-view'),
            avatar: const Icon(Icons.add, size: 16),
            label: const Text('Save view'),
            onPressed: _saveView,
          ),
        ),
    ];
    final tabs = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(_fullScreen ? 4 : 12, 6, 12, 2),
      child: Row(children: chips),
    );
    if (!_fullScreen) return tabs;
    return Row(children: [
      if (Navigator.of(context).canPop())
        IconButton(
          key: const ValueKey('cs-back'),
          tooltip: 'Back',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      Expanded(child: tabs),
      ..._tools(),
      IconButton(
        key: const ValueKey('cs-full-screen-off'),
        tooltip: 'Show the top bar',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.fullscreen_exit),
        onPressed: () => _setFullScreen(false),
      ),
    ]);
  }

  Widget _tabChip(CsTab tab, String label, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(right: 4),
        child: ChoiceChip(
          key: ValueKey('cs-tab-${tab.kind}-${tab.id}'),
          avatar: icon == null ? null : Icon(icon, size: 14),
          label: Text(label, style: const TextStyle(fontSize: 12)),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          selected: _tab == tab,
          onSelected: (_) => _openTab(tab),
        ),
      );

  Widget _searchBar() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
        child: TextField(
          key: const ValueKey('cs-search'),
          controller: _search,
          textInputAction: TextInputAction.search,
          onChanged: _onSearch,
          onSubmitted: (_) {
            _debounce?.cancel();
            _load();
          },
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            prefixIcon: const Icon(Icons.search, size: 18),
            prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 32),
            hintText: 'Job no, customer, vessel, AWB, port',
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _search.clear();
                      _load();
                    }),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Px.line)),
          ),
        ),
      );

  /// The Excel section lines as one small Stage dropdown with counts (owner 2026-11-28: compact, as the web).
  Widget _stageDropdown(CsBoard board) {
    final all = board.total - (board.counts[csClosedLane] ?? 0);
    final tone = _lane == null ? csBlankTone : laneMetaOf(_lane!).tone;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: _lane == null ? Colors.white : tone.background,
        border: Border.all(color: Px.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          key: const ValueKey('cs-stage'),
          value: _lane,
          isDense: true,
          icon: const Icon(Icons.arrow_drop_down, size: 18),
          style: TextStyle(color: tone.foreground, fontSize: 12, fontWeight: FontWeight.w700),
          items: [
            DropdownMenuItem<String?>(
                value: null, key: const ValueKey('cs-lane-ALL'), child: Text('All stages ($all)')),
            for (final lane in csLanes)
              if (lane != csClosedLane)
                DropdownMenuItem<String?>(
                  value: lane,
                  key: ValueKey('cs-lane-$lane'),
                  child: Text('${laneMetaOf(lane).label} (${board.counts[lane] ?? 0})'),
                ),
          ],
          onChanged: (lane) {
            if (lane == _lane) return;
            setState(() => _lane = lane);
            _load();
          },
        ),
      ),
    );
  }

  /// Open jobs | Closed jobs for the board that is open, with how far back on the closed sheet (owner 2026-11-20).
  Widget _sheetMode(CsBoard board) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
        child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SegmentedButton<bool>(
            key: const ValueKey('cs-sheet-mode'),
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            segments: [
              ButtonSegment(value: false, label: Text('Open jobs ${board.total - (board.counts[csClosedLane] ?? 0)}')),
              ButtonSegment(
                  value: true, label: Text(_closed ? 'Closed jobs ${board.counts[csClosedLane] ?? 0}' : 'Closed jobs')),
            ],
            selected: {_closed},
            onSelectionChanged: (s) {
              setState(() => _lane = s.first ? csClosedLane : null);
              _load();
            },
          ),
          if (!_closed) _stageDropdown(board),
          if (_closed)
            DropdownButton<int>(
              key: const ValueKey('cs-closed-days'),
              value: _closedDays,
              underline: const SizedBox.shrink(),
              items: [
                for (final e in csClosedWindows.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (days) {
                if (days == null) return;
                setState(() => _closedDays = days);
                _load();
              },
            ),
        ]),
      );

  Widget _message(String text, {bool error = false}) => Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child:
              Text(text, textAlign: TextAlign.center, style: TextStyle(color: error ? Px.red : Px.sub, fontSize: 14)),
        ),
      );

  Widget _note(String text, {required String key}) => Container(
        key: ValueKey(key),
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Px.amberSoft, borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: const TextStyle(color: Px.amber, fontSize: 12.5)),
      );
}
