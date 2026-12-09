import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/fleet/license_master_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/widgets/custom_app_bar.dart';
import 'package:maleva/core/widgets/ui/feedback.dart';

final DateFormat _show = DateFormat('dd-MM-yyyy');

String _day(DateTime? d) => d == null ? '—' : _show.format(d);

/// License Master on the phone, the same page as the web's `/LicenseMaster` (shared Java
/// `/api/license-master/rows`): the company's licences and agreements with their expiry, red once expired and grey
/// when turned off; search, category and expiry-date filters; add, edit (with the Active switch) and delete.
class LicenseMasterPage extends StatefulWidget {
  const LicenseMasterPage({super.key, this.api, this.today});

  /// For tests; the page uses the registered [LicenseMasterApi].
  final LicenseMasterApi? api;

  /// For tests; today otherwise.
  final DateTime? today;

  @override
  State<LicenseMasterPage> createState() => _LicenseMasterPageState();
}

class _LicenseMasterPageState extends State<LicenseMasterPage> {
  late final LicenseMasterApi _api = widget.api ?? sl<LicenseMasterApi>();
  late Future<List<LicenseRecord>> _rows = _api.list();
  final _search = TextEditingController();
  String? _category;
  DateTimeRange? _expiry;

  DateTime get _today => widget.today ?? DateTime.now();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final rows = _api.list();
    setState(() {
      _rows = rows;
    });
    await rows.then<Object?>((v) => v, onError: (_) => null);
  }

  Future<void> _pickExpiry() async {
    final now = _today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 30),
      initialDateRange: _expiry ?? DateTimeRange(start: now, end: now),
    );
    if (picked != null) setState(() => _expiry = picked);
  }

  Future<void> _openForm([LicenseRecord? row]) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Px.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _LicenseForm(api: _api, row: row, today: _today),
    );
    if (changed == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    return Scaffold(
      backgroundColor: Px.page,
      appBar: CustomGradientAppBar(title: 'License Master', isTablet: isTablet),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('licence_add'),
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add licence'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _reload,
          child: FutureBuilder<List<LicenseRecord>>(
            future: _rows,
            builder: (context, snap) {
              final all = snap.data ?? const <LicenseRecord>[];
              final rows = filterLicences(all,
                  search: _search.text, category: _category, expiryFrom: _expiry?.start, expiryTo: _expiry?.end);
              final expired = all.where((r) => r.isActive && r.isExpired(_today)).length;
              return LayoutBuilder(builder: (context, c) {
                final side = c.maxWidth > 760 ? (c.maxWidth - 720) / 2 : 14.0;
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(side, 14, side, 96),
                  children: [
                    if (snap.hasData)
                      PStatRow(children: [
                        PStat(label: 'Licences', value: '${all.length}', icon: Icons.verified_rounded, tone: Tone.blue),
                        PStat(
                          label: 'Expired',
                          value: '$expired',
                          icon: Icons.event_busy_rounded,
                          tone: expired > 0 ? Tone.red : Tone.green,
                        ),
                      ]),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('licence_search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search licence…',
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: Px.card,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.line)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Px.line)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final c in <String?>[null, ...LicenseRecord.categories])
                        ChoiceChip(
                          label: Text(c ?? 'All'),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                      InputChip(
                        avatar: const Icon(Icons.date_range_rounded, size: 18),
                        label: Text(_expiry == null ? 'Expiry date' : '${_day(_expiry!.start)} – ${_day(_expiry!.end)}'),
                        selected: _expiry != null,
                        onPressed: _pickExpiry,
                        onDeleted: _expiry == null ? null : () => setState(() => _expiry = null),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    if (snap.hasError)
                      PCard(
                        color: Px.redSoft,
                        child: Text('The licences could not be loaded: ${snap.error}',
                            style: Px.t(13, weight: FontWeight.w600, color: Px.red)),
                      )
                    else if (!snap.hasData)
                      const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
                    else if (rows.isEmpty)
                      PEmpty(
                        icon: Icons.verified_rounded,
                        title: all.isEmpty ? 'No licences recorded' : 'No licence matches the filter',
                        subtitle: all.isEmpty ? 'Tap Add licence to record the first one' : null,
                      )
                    else
                      for (final r in rows) ...[
                        _LicenseTile(row: r, today: _today, onTap: () => _openForm(r)),
                        const SizedBox(height: 10),
                      ],
                  ],
                );
              });
            },
          ),
        ),
      ),
    );
  }
}

/// One licence: red once expired, grey when turned off (as the web list).
class _LicenseTile extends StatelessWidget {
  const _LicenseTile({required this.row, required this.today, required this.onTap});

  final LicenseRecord row;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final expired = row.isActive && row.isExpired(today);
    final textColor = !row.isActive ? Px.muted : (expired ? Px.red : Px.ink);
    return PCard(
      key: Key('licence_${row.id}'),
      onTap: onTap,
      color: expired ? Px.redSoft : null,
      child: Row(children: [
        PIcon(Icons.verified_rounded, tone: !row.isActive ? Tone.grey : (expired ? Tone.red : Tone.blue), size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(row.licenseName, style: Px.t(15, weight: FontWeight.w700, color: textColor)),
            const SizedBox(height: 4),
            Text('Date ${_day(row.lDate)}  ·  Expiry ${_day(row.expiryDate)}', style: Px.t(12, color: textColor == Px.ink ? Px.sub : textColor)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (row.category != null && row.category!.isNotEmpty) PChip(row.category!, tone: Tone.brand),
              if (expired) const PChip('Expired', tone: Tone.red, dot: true),
              if (!row.isActive) const PChip('Inactive', tone: Tone.grey),
            ]),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: Px.muted),
      ]),
    );
  }
}

/// Add or edit one licence (the web's form card): Date, Licence name, Expiry date, Category, and Active when
/// editing; Delete when editing. Pops true when something was saved or deleted.
class _LicenseForm extends StatefulWidget {
  const _LicenseForm({required this.api, required this.row, required this.today});

  final LicenseMasterApi api;
  final LicenseRecord? row;
  final DateTime today;

  @override
  State<_LicenseForm> createState() => _LicenseFormState();
}

class _LicenseFormState extends State<_LicenseForm> {
  late final TextEditingController _name = TextEditingController(text: widget.row?.licenseName ?? '');
  late DateTime _lDate = widget.row?.lDate ?? widget.today;
  late DateTime _expiry = widget.row?.expiryDate ?? widget.today;
  late String? _category = LicenseRecord.categories.contains(widget.row?.category) ? widget.row?.category : null;
  late bool _active = widget.row?.isActive ?? true;
  bool _busy = false;

  bool get _editing => widget.row != null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(widget.today.year + 30),
      );

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return showSnack(context, 'Enter the licence name', kind: SnackKind.error);
    setState(() => _busy = true);
    try {
      await widget.api.save(
        id: widget.row?.id,
        lDate: _lDate,
        licenseName: name,
        expiryDate: _expiry,
        category: _category,
        active: _active,
      );
      if (!mounted) return;
      showSnack(context, _editing ? 'Licence updated' : 'Licence added');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, '$e', kind: SnackKind.error);
    }
  }

  Future<void> _delete() async {
    final row = widget.row!;
    final ok = await showConfirm(
      context,
      title: 'Delete Licence',
      message: 'Delete licence "${row.licenseName}"? It will no longer appear in the list.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.delete(row.id);
      if (!mounted) return;
      showSnack(context, 'Licence "${row.licenseName}" deleted');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, '$e', kind: SnackKind.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget dateField(String label, DateTime value, ValueChanged<DateTime> onPicked, Key key) => InkWell(
          key: key,
          borderRadius: BorderRadius.circular(14),
          onTap: _busy
              ? null
              : () async {
                  final d = await _pick(value);
                  if (d != null) setState(() => onPicked(d));
                },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(_show.format(value), style: Px.body),
          ),
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: Px.line, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            Text(_editing ? 'Edit licence' : 'Add licence', style: Px.title),
            const SizedBox(height: 16),
            dateField('Date', _lDate, (d) => _lDate = d, const Key('licence_date')),
            const SizedBox(height: 12),
            TextField(
              key: const Key('licence_name'),
              controller: _name,
              enabled: !_busy,
              maxLength: 1000,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Licence name',
                counterText: '',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 12),
            dateField('Expiry date', _expiry, (d) => _expiry = d, const Key('licence_expiry')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              key: const Key('licence_category'),
              initialValue: _category,
              decoration: InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('—')),
                for (final c in LicenseRecord.categories) DropdownMenuItem<String?>(value: c, child: Text(c)),
              ],
              onChanged: _busy ? null : (v) => setState(() => _category = v),
            ),
            if (_editing) ...[
              const SizedBox(height: 4),
              SwitchListTile(
                key: const Key('licence_active'),
                contentPadding: EdgeInsets.zero,
                title: Text('Active', style: Px.body),
                subtitle: Text('Turn off to keep the licence greyed in the list', style: Px.small),
                value: _active,
                onChanged: _busy ? null : (v) => setState(() => _active = v),
              ),
            ],
            const SizedBox(height: 16),
            Row(children: [
              if (_editing) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('licence_delete'),
                    onPressed: _busy ? null : _delete,
                    style: OutlinedButton.styleFrom(foregroundColor: Px.red, side: const BorderSide(color: Px.red)),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Delete'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton.icon(
                  key: const Key('licence_save'),
                  onPressed: _busy ? null : _save,
                  icon: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_rounded),
                  label: Text(_editing ? 'Update' : 'Save'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
