import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'warehouse_photo_buttons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/logging/app_logger.dart';
import 'package:maleva/core/theme/app_theme.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/core/widgets/ui/layout_parts.dart';

import 'warehouse_signature_pad.dart';
import 'warehouse_stock_parts.dart';

/// Takes a photo (camera or gallery); null when the user cancels.
typedef WarehousePhotoPicker = Future<File?> Function(ImageSource source);

/// The camera / gallery, shrunk on the phone to about 1600 px JPEG before upload (as the web does).
Future<File?> pickWarehousePhoto(ImageSource source) async {
  final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
  return picked == null ? null : File(picked.path);
}

/// Several photos at once from the gallery (owner 2026-11-27); empty when the user cancels. [limit] is the room left.
typedef WarehouseManyPhotoPicker = Future<List<File>> Function(int limit);

/// The gallery, several at once, shrunk like [pickWarehousePhoto].
Future<List<File>> pickWarehousePhotos(int limit) async {
  if (limit <= 0) return const [];
  final picked = await ImagePicker().pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
  return [for (final p in picked.take(limit)) File(p.path)];
}

/// The many-photo picker to use: the real gallery when the real one-photo picker is in use; a test's own picker
/// (one photo) otherwise.
WarehouseManyPhotoPicker? warehouseManyPickerFor(WarehousePhotoPicker one, WarehouseManyPhotoPicker? many) =>
    many ?? (identical(one, pickWarehousePhoto) ? pickWarehousePhotos : null);

/// The Stock in form, the same as the web's (owner 2026-12-09): a job (or "No job yet" with a clue for CS), how it came
/// (+ handed over by and their signature), port, storage place, where stored, cargo type, pieces, what arrived,
/// received by / date / time, photos (required), Save. The running number comes from the server after saving.
class WarehouseStockForm extends StatefulWidget {
  const WarehouseStockForm(
      {super.key,
      required this.api,
      required this.onSaved,
      this.pickPhoto = pickWarehousePhoto,
      this.pickPhotos,
      this.initialJob = ''});

  /// A job number from the warehouse home search: typed into the picker and searched (picked when it matches).
  final String initialJob;

  final WarehouseStockApi api;

  /// Called with the saved item (the page refreshes the list and may open the label).
  final void Function(WarehouseStockItem item, {required bool showLabel}) onSaved;
  final WarehousePhotoPicker pickPhoto;

  /// Upload: several photos from the gallery at once (null: the real gallery, see [warehouseManyPickerFor]).
  final WarehouseManyPhotoPicker? pickPhotos;

  @override
  State<WarehouseStockForm> createState() => _WarehouseStockFormState();
}

class _WarehouseStockFormState extends State<WarehouseStockForm> with AutomaticKeepAliveClientMixin {
  /// The form keeps what was typed and the photo when the Stored tab is opened.
  @override
  bool get wantKeepAlive => true;

  final _search = TextEditingController();
  final _where = TextEditingController();
  final _pieces = TextEditingController();
  final _count = TextEditingController();
  // owner 2026-12-07 (GM's flow, ws1-09): cargo with no job yet - one clue for Customer Service
  bool _noJob = false;
  final _tracking = TextEditingController();
  final _shipper = TextEditingController();
  final _marks = TextEditingController();
  // how it came (ws1-08)
  String _arrivedBy = '';
  String _courier = '';
  final _truck = TextEditingController();
  final _truckFocus = FocusNode();
  final _driver = TextEditingController();
  final _deliveredBy = TextEditingController();
  List<String> _trucks = const [];
  bool _trucksAsked = false;
  /// The handover signature (PNG) of who brought it (ws1-10); [_round] gives the pad a fresh start after a save.
  Uint8List? _signature;
  int _round = 0;
  // what arrived (ws1-08)
  String _packageType = '';
  final _weight = TextEditingController();
  final _cbm = TextEditingController();
  final _size = TextEditingController();
  String _condition = 'GOOD';
  final _damage = TextEditingController();
  // received by / when; null date = today, null time = now
  final _receivedBy = TextEditingController();
  DateTime? _dateIn;
  TimeOfDay? _time;
  final _dateReason = TextEditingController();
  // storage place + cargo type (ws1-10); no places = Where stored is typed as before
  List<WarehouseStoragePlace> _places = const [];
  int? _locationId;
  String _cargoType = 'GENERAL';
  /// The job's load-line pieces (ws1-10) and its WRs still in store (duplicate warning).
  double? _expected;
  List<WarehouseStockItem> _inStore = const [];
  Timer? _debounce;
  int _searchNo = 0;

  List<WarehouseJob> _results = const [];
  bool _searching = false;
  String? _searchError;
  WarehouseJob? _job;

  /// The picked job's status and "change to AT WAREHOUSE" (null choice = follow the server's suggestion).
  WarehouseJobStatus? _jobStatus;
  bool? _moveChoice;
  List<String> _ports = const [];
  bool _portsLoading = true;
  String? _portsError;

  /// The chosen port (a Port Master name); starts on the job's own port (owner 2026-11-17).
  String _port = '';
  /// The photos taken / chosen, the first is the main one printed on the label (owner 2026-11-27: more than one).
  final List<File> _photos = [];
  File? get _photo => _photos.isEmpty ? null : _photos.first;
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _where.addListener(() => setState(() {}));
    final job = warehouseCleanJobNo(widget.initialJob);
    if (job.isNotEmpty) {
      _search.text = job;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _findNow();
      });
    }
    for (final c in [_pieces, _count, _tracking, _shipper, _marks, _truck, _weight, _cbm, _damage, _dateReason]) {
      c.addListener(_redraw);
    }
    _loadPorts();
    _loadPlaces();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  /// The storage places (ws1-10); none before ws1-10 or when the port has none - then nothing changes on the form.
  Future<void> _loadPlaces() async {
    try {
      final places = await widget.api.storagePlaces();
      if (mounted) setState(() => _places = places);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse storage places');
    }
  }

  /// Our trucks for "Our truck" (loaded the first time it is picked).
  Future<void> _loadTrucks() async {
    if (_trucksAsked) return;
    _trucksAsked = true;
    try {
      final trucks = await widget.api.trucks();
      if (mounted) setState(() => _trucks = trucks);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse trucks');
    }
  }

  Future<void> _loadPorts() async {
    setState(() {
      _portsLoading = true;
      _portsError = null;
    });
    try {
      final ports = await widget.api.ports();
      if (!mounted) return;
      setState(() {
        _ports = ports;
        // a job picked before the list came (from the home search) gets its port now
        if (_port.isEmpty) _port = warehouseJobPortInList(_job, ports);
      });
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock ports');
      if (mounted) setState(() => _portsError = warehouseStockErrorText(e));
    } finally {
      if (mounted) setState(() => _portsLoading = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _where.dispose();
    _pieces.dispose();
    _count.dispose();
    for (final c in [_tracking, _shipper, _marks, _truck, _driver, _deliveredBy, _weight, _cbm, _size, _damage,
      _receivedBy, _dateReason]) {
      c.dispose();
    }
    _truckFocus.dispose();
    super.dispose();
  }

  List<WarehouseStoragePlace> get _portPlaces => warehousePlacesForPort(_places, _port);

  String _two(int n) => n.toString().padLeft(2, '0');

  /// The form as the server reads it.
  WarehouseStockInDraft get _draft {
    final place = _portPlaces.where((p) => p.id == _locationId).firstOrNull;
    return WarehouseStockInDraft(
      saleOrderId: _noJob ? null : _job?.saleOrderId,
      noJob: _noJob,
      port: _port,
      whereStored: _where.text,
      pieces: _pieces.text,
      piecesCount: _count.text,
      // a place of another port (picked before the port changed) is not sent
      locationId: place?.id,
      cargoType: _cargoType,
      packageType: _packageType,
      weightKg: _weight.text,
      cbm: _cbm.text,
      dimensions: _size.text,
      condition: _condition,
      damageNote: _damage.text,
      dateIn: _dateIn == null ? '' : warehouseIsoDay(_dateIn!),
      dateInReason: _dateReason.text,
      arrivedBy: _arrivedBy,
      truckNo: _truck.text,
      driver: _driver.text,
      receivedBy: _receivedBy.text,
      receivedTime: _time == null ? '' : '${_two(_time!.hour)}:${_two(_time!.minute)}',
      courier: _courier,
      trackingNo: _tracking.text,
      shipper: _shipper.text,
      cargoMarks: _marks.text,
      deliveredBy: _deliveredBy.text,
    );
  }

  /// What still stops Save (web `draftProblem`); null when ready.
  String? get _problem {
    final now = warehouseMalaysiaNow();
    return warehouseStockInProblem(_draft,
        hasPhoto: _photo != null, today: warehouseIsoDay(now), nowTime: '${_two(now.hour)}:${_two(now.minute)}');
  }

  bool get _canSave => !_saving && _problem == null && warehousePiecesCountProblem(_count.text) == null;

  void _onSearch(String text) {
    _debounce?.cancel();
    final q = text.trim();
    if (q.length < 2) {
      _searchNo++; // an answer still on its way is dropped
      setState(() {
        _results = const [];
        _searching = false;
        _searchError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(q));
  }

  /// Search / Enter (owner 2026-11-17): search now; take the job when its number is exactly what was typed (or it is the
  /// only one found).
  Future<void> _findNow() async {
    _debounce?.cancel();
    final q = _search.text.trim();
    if (q.length < 2) return;
    await _runSearch(q, pickExact: true);
  }

  Future<void> _runSearch(String q, {bool pickExact = false}) async {
    final no = ++_searchNo;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final jobs = await widget.api.jobs(q);
      if (!mounted || no != _searchNo) return;
      setState(() => _results = jobs);
      final exact = pickExact ? warehouseJobToPick(jobs, q) : null;
      if (exact != null) _pick(exact);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock job search');
      if (!mounted || no != _searchNo) return;
      setState(() {
        _results = const [];
        _searchError = warehouseStockErrorText(e);
      });
    } finally {
      if (mounted && no == _searchNo) setState(() => _searching = false);
    }
  }

  void _pick(WarehouseJob job) {
    FocusScope.of(context).unfocus();
    setState(() {
      _job = job;
      _jobStatus = null;
      _moveChoice = null;
      _port = warehouseJobPortInList(job, _ports);
      _results = const [];
      _search.text = job.jobNo;
      _pieces.text = job.quantity;
      _saveError = null;
      _expected = null;
      _inStore = const [];
    });
    _loadJobStatus(job.saleOrderId);
    _loadJobExtras(job.saleOrderId);
  }

  /// The job's load lines and its WRs still in store (owner 2026-12-07 audit: the same cargo is not taken in twice).
  Future<void> _loadJobExtras(int saleOrderId) async {
    try {
      final entries = await widget.api.byJob(saleOrderId);
      if (mounted && _job?.saleOrderId == saleOrderId) {
        setState(() => _inStore = entries
            .where((w) => w.status != warehouseStatusCancelled && w.status != warehouseStatusOut)
            .toList());
      }
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock by job');
    }
    try {
      final expected = await widget.api.expectedPieces(saleOrderId);
      if (mounted && _job?.saleOrderId == saleOrderId) setState(() => _expected = expected);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse expected pieces');
    }
  }

  Future<void> _loadJobStatus(int saleOrderId) async {
    try {
      final status = await widget.api.jobStatus(saleOrderId);
      if (mounted && _job?.saleOrderId == saleOrderId) setState(() => _jobStatus = status);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock job status');
    }
  }

  void _changeJob() => setState(() {
        _job = null;
        _jobStatus = null;
        _moveChoice = null;
        _port = '';
        _expected = null;
        _inStore = const [];
        _search.clear();
        _pieces.clear();
        _count.clear();
      });

  void _toggleNoJob(bool on) {
    if (on) _changeJob();
    setState(() {
      _noJob = on;
      _saveError = null;
    });
  }

  void _pickPlace(int? id) {
    final place = _portPlaces.where((p) => p.id == id).firstOrNull;
    setState(() {
      _locationId = place?.id;
      if (place != null) _where.text = place.text;
    });
  }

  Future<void> _pickDate() async {
    final now = warehouseMalaysiaNow();
    final today = DateTime(now.year, now.month, now.day);
    final day = await showDatePicker(
      context: context,
      initialDate: _dateIn ?? today,
      // the server takes a date in up to 3 years back
      firstDate: DateTime(today.year - 3, today.month, today.day),
      lastDate: today,
    );
    if (day != null && mounted) setState(() => _dateIn = day == today ? null : day);
  }

  Future<void> _pickTime() async {
    final now = warehouseMalaysiaNow();
    final time = await showTimePicker(context: context, initialTime: _time ?? TimeOfDay(hour: now.hour, minute: now.minute));
    if (time != null && mounted) setState(() => _time = time);
  }

  /// After a save: an empty form again (the port list, places and trucks stay loaded).
  void _clearAll() {
    _job = null;
    _jobStatus = null;
    _moveChoice = null;
    _port = '';
    _photos.clear();
    for (final c in [_search, _where, _pieces, _count, _tracking, _shipper, _marks, _truck, _driver, _deliveredBy,
      _weight, _cbm, _size, _damage, _receivedBy, _dateReason]) {
      c.clear();
    }
    _noJob = false;
    _arrivedBy = '';
    _courier = '';
    _packageType = '';
    _condition = 'GOOD';
    _cargoType = 'GENERAL';
    _locationId = null;
    _dateIn = null;
    _time = null;
    _signature = null;
    _expected = null;
    _inStore = const [];
    _round++;
  }

  Future<void> _takePhoto(ImageSource source) async {
    try {
      final room = warehouseMaxPhotos - _photos.length;
      if (room <= 0) return;
      final many = source == ImageSource.gallery ? warehouseManyPickerFor(widget.pickPhoto, widget.pickPhotos) : null;
      final files = many != null
          ? await many(room)
          : [if (await widget.pickPhoto(source) case final File f) f];
      if (files.isNotEmpty && mounted) {
        setState(() {
          _photos.addAll(files.take(room));
          _saveError = null;
        });
      }
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock photo');
      if (mounted) setState(() => _saveError = 'Could not open the camera: $e');
    }
  }

  Future<void> _save() async {
    final job = _job;
    final photo = _photo;
    if (!_canSave || photo == null || (job == null && !_noJob)) return;
    final draft = _draft;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final saved = await widget.api.save(
          saleOrderId: _noJob ? 0 : job!.saleOrderId,
          whereStored: _where.text,
          pieces: _pieces.text,
          piecesCount: _count.text,
          port: _port,
          atWarehouse: !_noJob && warehouseMoveTicked(_moveChoice, _jobStatus),
          photo: photo,
          extraPhotos: _photos.skip(1).toList(),
          more: draft.fields,
          signature: _signature);
      if (!mounted) return;
      setState(_clearAll);
      final showLabel = await _savedDialog(saved);
      widget.onSaved(saved, showLabel: showLabel);
    } catch (e, st) {
      AppLogger.instance.logError(e, st, 'Warehouse stock save');
      if (mounted) setState(() => _saveError = warehouseStockErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _savedDialog(WarehouseStockItem saved) async {
    final answer = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Saved'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Running number'),
          const SizedBox(height: 8),
          Text(saved.runningNo,
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('${saved.portName} · ${saved.noJob ? 'NO JOB YET' : saved.jobNo}', textAlign: TextAlign.center),
          if (warehouseStatusLine(widget.api.lastSaveMessage).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(warehouseStatusLine(widget.api.lastSaveMessage),
                key: const Key('ws-saved-status'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 8),
          const Text('Write this number on the cargo, or show the label.', textAlign: TextAlign.center),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('New stock in')),
          FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.qr_code_2),
              label: const Text('Show label')),
        ],
      ),
    );
    return answer ?? false;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final mc = context.mc;
    final countProblem = warehousePiecesCountProblem(_count.text);
    final missing = _problem ?? countProblem;
    final defaultCount = warehousePiecesFromText(_pieces.text.trim().isEmpty ? (_job?.quantity ?? '') : _pieces.text);
    final received = int.tryParse(_count.text.trim()) ?? defaultCount;
    final gap = _job == null || _noJob ? null : warehouseShortOrOver(_job!.quantity, received);
    final loadLines = _count.text.trim().isEmpty || _noJob ? null : warehouseExpectedText(_expected, received);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Text('The running number is given when you save.', style: TextStyle(color: mc.muted)),
        CheckboxListTile(
          key: const Key('ws-no-job'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _noJob,
          onChanged: _saving ? null : (v) => _toggleNoJob(v ?? false),
          title: const Text("No job yet (we don't know whose cargo it is)"),
        ),
        if (_noJob) _noJobPart() else _jobPart(),
        if (_inStore.isNotEmpty) ...[
          const SizedBox(height: 12),
          _hint(
              key: const Key('ws-already-in'),
              color: Colors.amber.shade50,
              border: Colors.amber.shade300,
              text: 'This job already has cargo in store: '
                  '${_inStore.map((w) => '${w.runningNo} (${w.piecesLeft} left)').join(', ')}. '
                  'Save only if this is more cargo for the same job.'),
        ],
        if (_job != null && !_noJob) ...[const SizedBox(height: 12), _jobStatusPart()],
        const SizedBox(height: 16),
        _cameByPart(),
        const SizedBox(height: 16),
        _portPart(),
        if (_portPlaces.isNotEmpty) ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            key: ValueKey('ws-place|$_port|$_locationId|$_round'),
            initialValue: _portPlaces.any((p) => p.id == _locationId) ? _locationId : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Storage place', border: OutlineInputBorder()),
            hint: const Text('Type it below instead'),
            items: [
              const DropdownMenuItem<int>(value: null, child: Text('Type it below instead')),
              for (final p in _portPlaces)
                DropdownMenuItem(
                    value: p.id, child: Text('${p.text}${p.isHold ? ' (HOLD)' : ''}', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: _saving ? null : _pickPlace,
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          key: const Key('ws-where'),
          controller: _where,
          maxLength: 300,
          textCapitalization: TextCapitalization.sentences,
          // typing by hand drops the picked place (as the web does)
          onChanged: (_) {
            if (_locationId != null) setState(() => _locationId = null);
          },
          decoration: const InputDecoration(
            labelText: 'Where stored *',
            hintText: 'e.g. Westport warehouse, Area B, Rack 3',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: ValueKey('ws-cargo-type|$_round'),
          initialValue: _cargoType,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Cargo type', border: OutlineInputBorder()),
          items: [for (final (code, label) in warehouseCargoTypes) DropdownMenuItem(value: code, child: Text(label))],
          onChanged: _saving ? null : (v) => setState(() => _cargoType = v ?? 'GENERAL'),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('ws-pieces'),
          controller: _pieces,
          maxLength: 100,
          decoration: const InputDecoration(
            labelText: 'Pieces (optional)',
            hintText: 'e.g. 1 pallet / 3 boxes',
            helperText: 'Empty = the job quantity',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('ws-pieces-count'),
          controller: _count,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: _noJob ? 'Number of pieces *' : 'Number of pieces (optional)',
            hintText: '$defaultCount',
            helperText: _noJob ? 'Needed: there is no job to take it from' : 'Whole number, for stock out. Empty = $defaultCount',
            errorText: countProblem,
            border: const OutlineInputBorder(),
          ),
        ),
        if (_count.text.trim().isEmpty && warehouseLooksLikeWeight(_pieces.text))
          _note('"${_pieces.text.trim()}" looks like a weight. Type the number of pieces.', Colors.red.shade700,
              key: const Key('ws-weight-hint')),
        if (gap != null && gap.diff != 0)
          _note(
              gap.diff < 0
                  ? 'Short: the job says ${gap.expected}, you are taking in $received (${-gap.diff} missing). '
                      'Write it in the damage note.'
                  : 'Over: the job says ${gap.expected}, you are taking in $received (${gap.diff} more).',
              gap.diff < 0 ? Colors.red.shade700 : Colors.orange.shade800,
              key: const Key('ws-short-over')),
        if (loadLines != null)
          _note(
              'Job load lines: $loadLines',
              loadLines.startsWith('SHORT')
                  ? Colors.red.shade700
                  : loadLines.startsWith('OVER')
                      ? Colors.orange.shade800
                      : Colors.green.shade700,
              key: const Key('ws-load-lines')),
        const SizedBox(height: 16),
        _arrivedPart(),
        const SizedBox(height: 16),
        _receivedPart(),
        const SizedBox(height: 16),
        _photoPart(),
        const SizedBox(height: 20),
        if (_saveError != null) ...[WarehouseErrorBox(_saveError!), const SizedBox(height: 12)],
        if (missing != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(missing, key: const Key('ws-missing'), style: TextStyle(color: mc.muted)),
          ),
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            key: const Key('ws-save'),
            onPressed: _canSave ? _save : null,
            icon: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Saving…' : 'Save', style: const TextStyle(fontSize: 17)),
          ),
        ),
      ],
    );
  }

  Widget _note(String text, Color color, {Key? key}) => Padding(
        padding: const EdgeInsets.only(top: 4, left: 4),
        child: Text(text, key: key, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600)),
      );

  Widget _hint({Key? key, required Color color, required Color border, required String text}) => Container(
        key: key,
        padding: const EdgeInsets.all(10),
        decoration:
            BoxDecoration(color: color, border: Border.all(color: border), borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: const TextStyle(fontSize: 13, color: Colors.black87)),
      );

  /// A box with a title, like the web's fieldsets.
  Widget _box(String title, List<Widget> children, {Key? key, Color? color, Color? border}) => Container(
        key: key,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: border ?? context.mc.outline),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: context.mc.muted)),
          const SizedBox(height: 8),
          ...children,
        ]),
      );

  Widget _field(TextEditingController c, String label,
          {Key? key, String? hint, int? maxLength, TextInputType? keyboard, bool caps = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: key,
          controller: c,
          maxLength: maxLength,
          keyboardType: keyboard,
          enabled: !_saving,
          textCapitalization: caps ? TextCapitalization.characters : TextCapitalization.sentences,
          decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), counterText: ''),
        ),
      );

  Widget _chips(List<(String, String)> options, String value, ValueChanged<String> onPick,
          {required String keyPrefix, bool toggle = false}) =>
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (code, label) in options)
          ChoiceChip(
            key: Key('$keyPrefix-$code'),
            label: Text(label),
            selected: value == code,
            onSelected: _saving ? null : (_) => onPick(toggle && value == code ? '' : code),
          ),
      ]);

  /// No job yet (ws1-09): what is on the cargo, so CS finds whose it is.
  Widget _noJobPart() => _box(
        'For Customer Service: how to find the owner',
        key: const Key('ws-no-job-box'),
        color: Colors.amber.shade50,
        border: Colors.amber.shade300,
        [
          const Text('Never guess a job number. Type what is on the cargo; CS gets a bell, finds the job and links it.',
              style: TextStyle(fontSize: 13, color: Colors.black87)),
          const SizedBox(height: 8),
          if (_arrivedBy != 'COURIER')
            _field(_tracking, 'AWB / tracking no',
                key: const Key('ws-tracking-nj'), hint: 'e.g. 176-12345675', maxLength: 60, caps: true),
          _field(_shipper, 'Shipper / sent by',
              key: const Key('ws-shipper'), hint: 'e.g. Sample Marine Parts Pte Ltd', maxLength: 150),
          _field(_marks, 'What is written on the cargo',
              key: const Key('ws-marks'), hint: 'e.g. Master MV SAMPLE STAR c/o Maleva', maxLength: 300),
          const Text('One of the three is enough. The number of pieces is needed.',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
        ],
      );

  /// How it came (ws1-08) + handed over by and their signature (ws1-10).
  Widget _cameByPart() => _box('How it came', key: const Key('ws-came-by'), [
        _chips(warehouseArrivedBy, _arrivedBy, (v) {
          setState(() => _arrivedBy = v);
          if (v == 'OUR_TRUCK') _loadTrucks();
        }, keyPrefix: 'ws-arrived', toggle: true),
        if (_arrivedBy == 'COURIER') ...[
          const SizedBox(height: 10),
          _chips(warehouseCouriers, _courier, (v) => setState(() => _courier = v), keyPrefix: 'ws-courier'),
          const SizedBox(height: 8),
          _field(_tracking, 'Tracking / AWB no',
              key: const Key('ws-tracking'), hint: 'On the courier label', maxLength: 60, caps: true),
        ],
        if (_arrivedBy.endsWith('_TRUCK')) ...[
          const SizedBox(height: 10),
          if (_arrivedBy == 'OUR_TRUCK') _ourTruckField() else
            _field(_truck, 'Truck number *', key: const Key('ws-truck'), hint: 'e.g. WXY 1234', maxLength: 30, caps: true),
          _field(_driver, 'Driver', key: const Key('ws-driver'), hint: "Driver's name", maxLength: 60),
        ],
        const SizedBox(height: 10),
        _field(_deliveredBy, 'Handed over by',
            key: const Key('ws-delivered-by'), hint: 'Driver / courier name, as on their IC', maxLength: 100),
        WarehouseSignaturePad(
          key: ValueKey('ws-signature-$_round'),
          label: 'Their signature (optional)',
          enabled: !_saving,
          onChanged: (png) => setState(() => _signature = png),
        ),
      ]);

  /// Our truck: type to search our trucks ("7151"); a truck not in the list can still be typed (as the web).
  Widget _ourTruckField() => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: RawAutocomplete<String>(
          textEditingController: _truck,
          focusNode: _truckFocus,
          optionsBuilder: (value) {
            final t = value.text.trim().toUpperCase().replaceAll(' ', '');
            if (t.isEmpty) return _trucks.take(20);
            return _trucks.where((x) => x.toUpperCase().replaceAll(' ', '').contains(t)).take(20);
          },
          fieldViewBuilder: (context, controller, focus, onSubmit) => TextField(
            key: const Key('ws-truck'),
            controller: controller,
            focusNode: focus,
            enabled: !_saving,
            maxLength: 30,
            textCapitalization: TextCapitalization.characters,
            onSubmitted: (_) => onSubmit(),
            decoration: InputDecoration(
              labelText: 'Truck number *',
              hintText: _trucks.isEmpty ? 'e.g. VR 7151' : 'Search our truck, e.g. 7151',
              border: const OutlineInputBorder(),
              counterText: '',
              suffixIcon: const Icon(Icons.local_shipping_outlined),
            ),
          ),
          optionsViewBuilder: (context, onSelected, options) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240, maxWidth: 360),
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: [
                    for (final o in options) ListTile(dense: true, title: Text(o), onTap: () => onSelected(o)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  /// What arrived (ws1-08): package, kg, CBM, size, condition (+ what is wrong).
  Widget _arrivedPart() => _box('What arrived (optional)', key: const Key('ws-arrived'), [
        DropdownButtonFormField<String>(
          key: ValueKey('ws-package|$_round'),
          initialValue: _packageType.isEmpty ? '' : _packageType,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Package type', border: OutlineInputBorder()),
          items: [
            const DropdownMenuItem(value: '', child: Text('—')),
            for (final t in warehousePackageTypes) DropdownMenuItem(value: t, child: Text(warehousePackageLabel(t))),
          ],
          onChanged: _saving ? null : (v) => setState(() => _packageType = v ?? ''),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: _field(_weight, 'Weight (kg)',
                  key: const Key('ws-weight'), hint: 'e.g. 350', keyboard: const TextInputType.numberWithOptions(decimal: true))),
          const SizedBox(width: 8),
          Expanded(
              child: _field(_cbm, 'CBM (m³)',
                  key: const Key('ws-cbm'), hint: 'e.g. 1.2', keyboard: const TextInputType.numberWithOptions(decimal: true))),
        ]),
        _field(_size, 'Size', key: const Key('ws-size'), hint: 'e.g. 120x100x90 cm', maxLength: 100),
        Text('Condition', style: TextStyle(color: context.mc.muted, fontSize: 13)),
        const SizedBox(height: 4),
        _chips(warehouseConditions, _condition, (v) => setState(() => _condition = v), keyPrefix: 'ws-condition'),
        if (_condition != 'GOOD') ...[
          const SizedBox(height: 10),
          _field(_damage, 'What is wrong? *',
              key: const Key('ws-damage'), hint: 'e.g. 1 carton crushed, wet at the bottom', maxLength: 300),
          Text('Take a photo of the damage too.', style: TextStyle(color: context.mc.muted, fontSize: 12)),
        ],
      ]);

  /// Received by whom and when (ws1-08); an earlier date needs a reason.
  Widget _receivedPart() {
    final mc = context.mc;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _field(_receivedBy, 'Received by',
          key: const Key('ws-received-by'), hint: 'You (leave empty), or who received it', maxLength: 100),
      Row(children: [
        Expanded(
          child: InkWell(
            key: const Key('ws-date-in'),
            onTap: _saving ? null : _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Date received', border: OutlineInputBorder()),
              child: Text(_dateIn == null ? 'Today' : warehouseIsoDay(_dateIn!)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: InkWell(
            key: const Key('ws-time'),
            onTap: _saving ? null : _pickTime,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Time',
                border: const OutlineInputBorder(),
                suffixIcon: _time == null
                    ? null
                    : IconButton(
                        tooltip: 'Now',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: _saving ? null : () => setState(() => _time = null)),
              ),
              child: Text(_time == null ? 'Now' : '${_two(_time!.hour)}:${_two(_time!.minute)}',
                  style: TextStyle(color: _time == null ? mc.muted : null)),
            ),
          ),
        ),
      ]),
      if (_dateIn != null) ...[
        const SizedBox(height: 8),
        _field(_dateReason, 'Why earlier than today? *',
            key: const Key('ws-date-reason'),
            hint: 'e.g. old cargo found in store, came in before Maleva stock in',
            maxLength: 300),
      ],
    ]);
  }

  /// The link to the sale order (owner 2026-11-17): the job's status and "Change job status to AT WAREHOUSE".
  Widget _jobStatusPart() {
    final mc = context.mc;
    final s = _jobStatus;
    if (s == null) return Text('Reading the job status…', style: TextStyle(color: mc.muted));
    final ticked = warehouseMoveTicked(_moveChoice, s);
    return Material(
      key: const Key('ws-job-status'),
      color: mc.surface2,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(children: [
            const TextSpan(text: 'Job status: '),
            TextSpan(
                text: s.statusName.isEmpty ? '—' : s.statusName, style: const TextStyle(fontWeight: FontWeight.w800)),
          ])),
          if (s.atWarehouse)
            const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Already AT WAREHOUSE in the sale order.', style: TextStyle(color: Colors.green)))
          else if (s.canChange) ...[
            CheckboxListTile(
              key: const Key('ws-at-warehouse'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: ticked,
              onChanged: _saving ? null : (v) => setState(() => _moveChoice = v ?? false),
              title: const Text('Change job status to AT WAREHOUSE when I save'),
            ),
            if (ticked && !s.suggest)
              Text('This job is already at a later step (${s.statusName}). Tick only if the cargo really came back.',
                  key: const Key('ws-later-warning'), style: TextStyle(color: Colors.orange.shade800, fontSize: 13)),
          ] else
            Text('AT WAREHOUSE is not in the job status list, so the status stays as it is.',
                style: TextStyle(color: mc.muted, fontSize: 13)),
        ]),
      ),
    );
  }

  /// The port, picked from the company's port list (owner 2026-11-17); starts on the job's own port.
  Widget _portPart() {
    final job = _job;
    final jobPort = job == null ? '' : (job.berth.isNotEmpty ? job.berth : job.portName);
    final String help;
    if (_portsError != null) {
      help = 'The port list could not be loaded. Tap Retry.';
    } else if (job != null && jobPort.isNotEmpty && warehouseJobPortInList(job, _ports).isEmpty && !_portsLoading) {
      help = "The job's port ($jobPort) is not in the port list. Pick the port.";
    } else if (_port.isNotEmpty) {
      help = 'The label shows ${warehousePortLabel(_port)}.';
    } else {
      help = "Starts on the job's port. Change it if the cargo is at another port.";
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // rebuilt when the job (so its port) or the list changes; initialValue is read once per build of the field
      DropdownButtonFormField<String>(
        key: ValueKey('ws-port|$_port|${_ports.length}'),
        initialValue: _port.isEmpty ? null : _port,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Port *',
          border: const OutlineInputBorder(),
          helperText: help,
          helperMaxLines: 2,
        ),
        hint: Text(_portsLoading ? 'Loading ports…' : 'Pick the port'),
        items: [for (final p in _ports) DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis))],
        onChanged: _saving ? null : (value) => setState(() => _port = value ?? ''),
      ),
      if (_portsError != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: _loadPorts, icon: const Icon(Icons.refresh), label: const Text('Retry')),
        ),
    ]);
  }

  Widget _jobPart() {
    final job = _job;
    if (job != null) {
      return DetailSection(
        title: 'Job ${job.jobNo}',
        icon: Icons.work_outline,
        trailing: TextButton(onPressed: _saving ? null : _changeJob, child: const Text('Change')),
        child: Column(children: [
          for (final (label, value) in warehouseFactsOfJob(job)) KeyValueRow(label, value),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('ws-job-search'),
        controller: _search,
        onChanged: _onSearch,
        onSubmitted: (_) => _findNow(),
        textInputAction: TextInputAction.search,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: 'Job *',
          hintText: 'Type the job number, then Search',
          helperText: 'Or part of the job no, customer or ship (2+ letters)',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searching
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
              : IconButton(
                  key: const Key('ws-job-search-go'),
                  tooltip: 'Search',
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _findNow,
                ),
          border: const OutlineInputBorder(),
        ),
      ),
      if (_searchError != null) ...[const SizedBox(height: 8), WarehouseErrorBox(_searchError!)],
      if (!_searching && _searchError == null && _search.text.trim().length >= 2 && _results.isEmpty && _searchNo > 0)
        const Padding(padding: EdgeInsets.all(12), child: Text('No job found.')),
      for (final j in _results)
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: ListTile(
            key: Key('ws-job-${j.saleOrderId}'),
            title: Text(j.jobNo, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text([j.customerName, j.portName, j.fromShip, j.forShip].where((s) => s.isNotEmpty).join(' · ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pick(j),
          ),
        ),
    ]);
  }

  Widget _photoPart() {
    if (_photos.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        WarehousePhotoButtons(keyPrefix: 'ws', big: true, enabled: !_saving, onPick: _takePhoto),
        const SizedBox(height: 6),
        Text('A photo is needed to save (take one now or upload one from the phone). You can add up to '
            '$warehouseMaxPhotos photos.',
            textAlign: TextAlign.center, style: TextStyle(color: context.mc.muted)),
      ]);
    }
    final room = warehouseMaxPhotos - _photos.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // every photo as a thumbnail, the first is the main one (label); x removes one (owner 2026-11-27)
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (i, f) in _photos.indexed)
          Stack(clipBehavior: Clip.none, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(f,
                  key: i == 0 ? const Key('ws-photo-preview') : ValueKey('ws-photo-$i'),
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                      width: 96, height: 96, color: Colors.black12, alignment: Alignment.center, child: Text('Photo ${i + 1}'))),
            ),
            if (i == 0)
              Positioned(
                left: 4,
                top: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: const Color(0xFF2563EB), borderRadius: BorderRadius.circular(4)),
                  child: const Text('Main', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              ),
            Positioned(
              right: -8,
              top: -8,
              child: IconButton.filled(
                key: ValueKey('ws-photo-remove-$i'),
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                style: IconButton.styleFrom(backgroundColor: Colors.black87, minimumSize: const Size(28, 28)),
                tooltip: 'Remove photo ${i + 1}',
                onPressed: _saving ? null : () => setState(() => _photos.removeAt(i)),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
          ]),
      ]),
      const SizedBox(height: 6),
      Text('${_photos.length} of $warehouseMaxPhotos photos - the first is printed on the label.',
          key: const Key('ws-photo-count'), style: TextStyle(color: context.mc.muted, fontSize: 12)),
      if (room > 0) ...[
        const SizedBox(height: 8),
        WarehousePhotoButtons(keyPrefix: 'ws', enabled: !_saving, onPick: _takePhoto),
      ],
    ]);
  }

}
