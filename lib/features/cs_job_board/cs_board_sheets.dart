import 'package:flutter/material.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/ui/premium.dart';

import 'cs_board_logic.dart';
import 'cs_board_models.dart';

/// The small dialogs and sheets of the job board: text, date, picker, group, colour, filters, save view.

/// The message a failed write shows; a 403 is "View only".
String csErrorText(Object error) {
  if (error is ApiFailure && error.statusCode == 403) return "View only: you can't change this board.";
  final text = error.toString();
  return text.isEmpty ? 'Something went wrong' : text;
}

bool csIsForbidden(Object error) => error is ApiFailure && error.statusCode == 403;

void csSnack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? Px.red : null,
      duration: Duration(milliseconds: error ? 3500 : 1500),
    ));
}

/// A text value: Save answers the trimmed text ("" clears), Cancel answers null.
Future<String?> csEditText(BuildContext context,
    {required String title,
    String? initial,
    int maxLength = 0,
    bool multiline = false,
    String? hint,
    bool number = false}) {
  final controller = TextEditingController(text: initial ?? '');
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        key: const ValueKey('cs-edit-text'),
        controller: controller,
        autofocus: true,
        maxLength: maxLength > 0 ? maxLength : null,
        minLines: 1,
        maxLines: multiline ? 4 : 1,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
        onSubmitted: multiline ? null : (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        if ((initial ?? '').isNotEmpty) TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Clear')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
      ],
    ),
  );
}

/// What a date / date-time pick answers: a value, a clear, or nothing (cancelled).
class CsPicked<T> {
  const CsPicked(this.value);
  final T? value;
}

/// A date and then a time; "Clear" answers CsPicked(null); cancel answers null.
Future<CsPicked<DateTime>?> csPickDateTime(BuildContext context, {DateTime? initial, required String title}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
        ListTile(
            leading: const Icon(Icons.event),
            title: const Text('Pick date and time'),
            onTap: () => Navigator.pop(ctx, 'pick')),
        if (initial != null)
          ListTile(
              leading: const Icon(Icons.clear), title: const Text('Clear'), onTap: () => Navigator.pop(ctx, 'clear')),
      ]),
    ),
  );
  if (choice == 'clear') return const CsPicked(null);
  if (choice != 'pick' || !context.mounted) return null;
  final base = initial ?? DateTime.now();
  final day = await showDatePicker(
      context: context, initialDate: base, firstDate: DateTime(2020), lastDate: DateTime(2035), helpText: title);
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
  if (time == null) return null;
  return CsPicked(DateTime(day.year, day.month, day.day, time.hour, time.minute));
}

/// A day (yyyy-MM-dd); "Clear" answers CsPicked(null) when there is one.
Future<CsPicked<String>?> csPickDay(BuildContext context, {String? initial, required String title}) async {
  if (initial != null) {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
          ListTile(
              leading: const Icon(Icons.event),
              title: const Text('Change date'),
              onTap: () => Navigator.pop(ctx, 'pick')),
          ListTile(
              leading: const Icon(Icons.clear), title: const Text('Clear'), onTap: () => Navigator.pop(ctx, 'clear')),
        ]),
      ),
    );
    if (choice == 'clear') return const CsPicked(null);
    if (choice != 'pick') return null;
  }
  if (!context.mounted) return null;
  final day = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(initial ?? '') ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: title);
  return day == null ? null : CsPicked(csIsoDay(day));
}

/// One option from a list, with a search box; answers the option, or a CsOption with id 0 for "Clear".
Future<CsOption?> csPickOption(BuildContext context,
    {required String title, required Future<List<CsOption>> Function() load, int? current, bool canClear = false}) {
  return showModalBottomSheet<CsOption>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _OptionSheet(title: title, load: load, current: current, canClear: canClear),
  );
}

class _OptionSheet extends StatefulWidget {
  const _OptionSheet({required this.title, required this.load, this.current, this.canClear = false});
  final String title;
  final Future<List<CsOption>> Function() load;
  final int? current;
  final bool canClear;

  @override
  State<_OptionSheet> createState() => _OptionSheetState();
}

class _OptionSheetState extends State<_OptionSheet> {
  late final Future<List<CsOption>> _options = widget.load();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(children: [
          ListTile(
            title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: widget.canClear && widget.current != null
                ? TextButton(onPressed: () => Navigator.pop(context, const CsOption(0, '')), child: const Text('Clear'))
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const ValueKey('cs-option-search'),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search', isDense: true),
              onChanged: (v) => setState(() => _q = v.trim().toUpperCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<CsOption>>(
              future: _options,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) return Center(child: Text(csErrorText(snap.error!)));
                final list = (snap.data ?? const <CsOption>[])
                    .where((o) => _q.isEmpty || o.name.toUpperCase().contains(_q))
                    .toList();
                if (list.isEmpty) return const Center(child: Text('Nothing found'));
                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => ListTile(
                    dense: true,
                    title: Text(list[i].name),
                    trailing: list[i].id == widget.current ? const Icon(Icons.check, color: Px.green) : null,
                    onTap: () => Navigator.pop(context, list[i]),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// The row's own group: pick one the company uses, or type a new one. Answers the name, "" to clear, null to cancel.
Future<String?> csPickGroup(BuildContext context, {String? current, required List<String> groups}) {
  final controller = TextEditingController(text: current ?? '');
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Group', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 4),
            const Text('A group puts the job in its own section (HOLD, PENDING SUPPLIER DETAIL).',
                style: TextStyle(color: Px.sub, fontSize: 12)),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('cs-group-text'),
              controller: controller,
              maxLength: 100,
              textCapitalization: TextCapitalization.characters,
              decoration:
                  const InputDecoration(hintText: 'Type a new group', border: OutlineInputBorder(), isDense: true),
              onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
            ),
            if (groups.isNotEmpty)
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final g in groups) ActionChip(label: Text(g), onPressed: () => Navigator.pop(ctx, g)),
              ]),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if ((current ?? '').isNotEmpty)
                TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Remove group')),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
            ]),
          ]),
        ),
      ),
    ),
  );
}

/// The row colour and its words; answers (color, label), color "" clears; null cancels.
Future<(String, String)?> csPickColour(BuildContext context,
    {String? current, String? label, required List<CsLegendEntry> legend}) {
  final words = TextEditingController(text: label ?? '');
  String? chosen = current?.toUpperCase();
  String meaningOf(String hex) =>
      legend.where((e) => e.color.toUpperCase() == hex).map((e) => e.meaning).firstOrNull ?? '';
  return showModalBottomSheet<(String, String)>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Colour mark', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (final (hex, name) in csPalette)
                  Tooltip(
                    message: meaningOf(hex).isEmpty ? name : '$name: ${meaningOf(hex)}',
                    child: InkWell(
                      key: ValueKey('cs-colour-$hex'),
                      onTap: () => setSheet(() => chosen = hex),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: csHexColor(hex),
                          shape: BoxShape.circle,
                          border: Border.all(color: chosen == hex ? Px.ink : Px.line, width: chosen == hex ? 3 : 1),
                        ),
                      ),
                    ),
                  ),
              ]),
              if (chosen != null && meaningOf(chosen!).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Means: ${meaningOf(chosen!)}', style: const TextStyle(color: Px.sub)),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: words,
                maxLength: 100,
                decoration: const InputDecoration(hintText: 'Words with the colour (optional)', isDense: true),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (current != null)
                  TextButton(onPressed: () => Navigator.pop(ctx, ('', '')), child: const Text('Remove colour')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: chosen == null ? null : () => Navigator.pop(ctx, (chosen!, words.text.trim())),
                  child: const Text('Save'),
                ),
              ]),
            ]),
          ),
        ),
      ),
    ),
  );
}

/// The screen filters plus the server's vessel day: what the filter sheet answers.
class CsFilterChoice {
  const CsFilterChoice(this.filter, this.vessel);
  final CsRowFilter filter;
  final String? vessel;
}

Future<CsFilterChoice?> csFilterSheet(BuildContext context,
    {required CsRowFilter filter,
    required String? vessel,
    required List<CsRow> rows,
    required bool v2Ready,
    required Map<String, int> vesselCounts,
    required String today}) {
  var customers = {...filter.customerIds};
  var jobTypes = {...filter.jobTypeIds};
  var ports = {...filter.ports};
  var dueOnly = filter.dueOnly;
  var vesselDay = vessel;
  final customerOptions = customersOf(rows);
  final jobTypeOptions = jobTypesOf(rows);
  final portOptions = portsOf(rows);
  final due = countFollowUpsDue(rows, today);

  Widget title(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: Px.ink)),
      );

  return showModalBottomSheet<CsFilterChoice>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.8,
          child: Column(children: [
            ListTile(
              title: const Text('Filters', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              trailing: TextButton(
                onPressed: () => setSheet(() {
                  customers = {};
                  jobTypes = {};
                  ports = {};
                  dueOnly = false;
                  vesselDay = null;
                }),
                child: const Text('Clear all'),
              ),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                if (v2Ready)
                  SwitchListTile(
                    key: const ValueKey('cs-filter-due'),
                    contentPadding: EdgeInsets.zero,
                    title: Text('Follow-ups due ($due)'),
                    subtitle: const Text('Follow-up date today or past'),
                    value: dueOnly,
                    onChanged: (v) => setSheet(() => dueOnly = v),
                  ),
                title('Vessel'),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (day, label) in csVesselDays)
                    FilterChip(
                      label: Text('$label ${vesselCounts[day] ?? 0}'),
                      selected: vesselDay == day,
                      onSelected: (on) => setSheet(() => vesselDay = on ? day : null),
                    ),
                ]),
                if (customerOptions.isNotEmpty) title('Customer'),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final o in customerOptions)
                    FilterChip(
                      label: Text(o.name),
                      selected: customers.contains(o.id),
                      onSelected: (on) => setSheet(() => on ? customers.add(o.id) : customers.remove(o.id)),
                    ),
                ]),
                if (jobTypeOptions.isNotEmpty) title('Job type'),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final o in jobTypeOptions)
                    FilterChip(
                      label: Text(o.name),
                      selected: jobTypes.contains(o.id),
                      onSelected: (on) => setSheet(() => on ? jobTypes.add(o.id) : jobTypes.remove(o.id)),
                    ),
                ]),
                if (portOptions.isNotEmpty) title('Port'),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final p in portOptions)
                    FilterChip(
                      label: Text(p),
                      selected: ports.contains(p),
                      onSelected: (on) => setSheet(() => on ? ports.add(p) : ports.remove(p)),
                    ),
                ]),
                const SizedBox(height: 16),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('cs-filter-apply'),
                  onPressed: () => Navigator.pop(
                      ctx,
                      CsFilterChoice(
                        CsRowFilter(
                            customerIds: customers.toList(),
                            jobTypeIds: jobTypes.toList(),
                            ports: ports.toList(),
                            dueOnly: dueOnly),
                        vesselDay,
                      )),
                  child: const Text('Show jobs'),
                ),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// Name and Shared for a new saved view; null cancels.
Future<(String, bool)?> csSaveViewDialog(BuildContext context) {
  final name = TextEditingController();
  var shared = false;
  return showDialog<(String, bool)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: const Text('Save this view'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            key: const ValueKey('cs-view-name'),
            controller: name,
            autofocus: true,
            maxLength: 100,
            decoration: const InputDecoration(hintText: 'Name (FUJI KOREA)', border: OutlineInputBorder()),
            onChanged: (_) => setDialog(() {}),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Share with the team'),
            value: shared,
            onChanged: (v) => setDialog(() => shared = v),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: name.text.trim().isEmpty ? null : () => Navigator.pop(ctx, (name.text.trim(), shared)),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> csConfirm(BuildContext context, String text, {String yes = 'Yes'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;
