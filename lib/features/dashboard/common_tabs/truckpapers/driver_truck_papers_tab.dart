import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/files/attachments_api.dart';
import 'package:maleva/core/files/file_links.dart';
import 'package:maleva/core/fleet/expiry_api.dart';
import 'package:maleva/core/ui/premium.dart';
import 'package:maleva/core/utils/json_read.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Folder of the truck papers on the server (the web's Truck Master files them there, per truck).
const String truckPapersFolder = 'TruckMaster';

/// One paper: its name, the sub-folder its files are in, and its expiry field on the truck / driver row (null when the
/// paper has no expiry date, e.g. IC or Geran).
class TruckPaper {
  const TruckPaper(this.label, this.subFolder, this.expiryField, {this.trailer = false});

  final String label;
  final String subFolder;
  final String? expiryField;

  /// A paper of the trailer (Truck Number B).
  final bool trailer;
}

/// The papers a driver sees (owner 2026-11-30: Roadtax MY, Roadtax SG, Puspakom, Insurance, APAD, SID, and the trailer's Roadtax
/// MY / SG and Puspakom; not Bond). The
/// sub-folders are the web's `TRUCK_DOCUMENT_SUBFOLDERS`; the server lets a driver read only these, for their truck.
const List<TruckPaper> driverTruckPapers = [
  TruckPaper('Roadtax MY', 'RoadTaxMY', 'rotexMyExp'),
  TruckPaper('Roadtax SG', 'RoadTaxSG', 'rotexSGExp'),
  TruckPaper('Puspakom', 'Puspakom', 'puspacomExp'),
  TruckPaper('Insurance', 'Insurance', 'insuranceExp'),
  TruckPaper('APAD', 'APAD', 'apadExp'),
  TruckPaper('SID', 'SID', 'sidExp'),
  TruckPaper('Roadtax MY', 'RoadTaxMYB', 'rotexMyExp1', trailer: true),
  TruckPaper('Roadtax SG', 'RoadTaxSGB', 'rotexSGExp1', trailer: true),
  TruckPaper('Puspakom', 'PuspakomB', 'puspacomExp1', trailer: true),
];

/// Folder of the driver's own papers (the web's Driver Master files them there, per driver id).
const String driverPapersFolder = 'DriverMaster';

/// The driver's own papers (owner 2026-12-01): the web's `DRIVER_DOCUMENTS`; the server lets a driver read only these,
/// for their own id. License and GDL show their expiry from the driver record.
const List<TruckPaper> driverOwnPapers = [
  TruckPaper('IC', 'IC', null),
  TruckPaper('License', 'License', 'licenseExp'),
  TruckPaper('GDL', 'GDL', 'gdlExp'),
  TruckPaper('Roadtax', 'RoadTax', null),
  TruckPaper('Geran', 'Geran', null),
];

/// The driver's own papers, loaded together.
class DriverOwnPapers {
  const DriverOwnPapers({required this.driverId, required this.driverName, required this.expiry, required this.files});

  final int driverId;
  final String driverName;
  final Map<String, DateTime?> expiry;
  final Map<String, List<PaperFile>> files;
}

/// Loads the driver's own record (`/api/master-reports/drivers/rows`, the server answers only that driver) and each
/// paper's files (`/api/attachments`, folder DriverMaster/<driver>/<paper>).
Future<DriverOwnPapers> loadDriverOwnPapers(ExpiryApi expiry, AttachmentsApi files) async {
  final rows = await expiry.drivers();
  final me = rows.isEmpty ? const <String, dynamic>{} : rows.first;
  final driverId = JsonRead.integer(me['id']);
  if (driverId <= 0) throw StateError('Your driver record could not be found.');
  final lists = await Future.wait(driverOwnPapers.map(
      (p) => files.list(folder: driverPapersFolder, recordId: driverId, subFolder: p.subFolder)));
  return DriverOwnPapers(
    driverId: driverId,
    driverName: JsonRead.string(me['driverName']),
    expiry: {for (final p in driverOwnPapers) p.subFolder: p.expiryField == null ? null : JsonRead.date(me[p.expiryField])},
    files: {
      for (var i = 0; i < driverOwnPapers.length; i++)
        driverOwnPapers[i].subFolder: lists[i].map(PaperFile.fromJson).toList(),
    },
  );
}

/// One stored file (`fileName`, `path`, `sizeBytes` of the Java answer).
class PaperFile {
  const PaperFile({required this.name, required this.path, required this.size});

  factory PaperFile.fromJson(Map<String, dynamic> j) =>
      PaperFile(name: JsonRead.string(j['fileName']), path: JsonRead.string(j['path']), size: JsonRead.integer(j['sizeBytes']));

  final String name;
  final String path;
  final int size;

  bool get isPdf => name.toLowerCase().endsWith('.pdf');
  bool get isImage => RegExp(r'\.(png|jpe?g|gif|webp)$', caseSensitive: false).hasMatch(name);
}

/// The driver's truck with its papers, loaded together.
class DriverTruckPapers {
  const DriverTruckPapers({
    required this.truckId,
    required this.truckNumber,
    required this.trailerNumber,
    required this.expiry,
    required this.files,
  });

  final int truckId;
  final String truckNumber;

  /// Truck Number B (the trailer), empty when none.
  final String trailerNumber;
  final Map<String, DateTime?> expiry;
  final Map<String, List<PaperFile>> files;

  /// Show the trailer's papers when the truck has a trailer number, a trailer date or a trailer file.
  bool get hasTrailer =>
      trailerNumber.isNotEmpty ||
      driverTruckPapers.where((p) => p.trailer).any((p) => expiry[p.subFolder] != null || (files[p.subFolder]?.isNotEmpty ?? false));
}

/// Loads the truck on the driver's record (`/api/master-reports/trucks/rows`, the server answers only that truck)
/// and each paper's files (`/api/attachments`, folder TruckMaster/<truck>/<paper>).
Future<DriverTruckPapers> loadDriverTruckPapers(ExpiryApi expiry, AttachmentsApi files) async {
  final rows = await expiry.trucks();
  if (rows.isEmpty) throw const _NoTruck();
  final truck = rows.first;
  final truckId = JsonRead.integer(truck['id']);
  if (truckId <= 0) throw const _NoTruck();
  final lists = await Future.wait(driverTruckPapers.map(
      (p) => files.list(folder: truckPapersFolder, recordId: truckId, subFolder: p.subFolder)));
  return DriverTruckPapers(
    truckId: truckId,
    truckNumber: JsonRead.string(truck['truckNumber']),
    trailerNumber: JsonRead.string(truck['truckNumber1']).trim(),
    expiry: {for (final p in driverTruckPapers) p.subFolder: JsonRead.date(truck[p.expiryField!])},
    files: {
      for (var i = 0; i < driverTruckPapers.length; i++)
        driverTruckPapers[i].subFolder: lists[i].map(PaperFile.fromJson).toList(),
    },
  );
}

class _NoTruck implements Exception {
  const _NoTruck();

  @override
  String toString() => 'No truck is assigned to you yet. Please ask the office to assign your truck.';
}

/// Driver dashboard, 3rd tab "My Papers" (owner 2026-11-30 / 12-01): the driver's own papers (IC, License, GDL, Roadtax,
/// Geran), then the papers of the truck the office assigned to the driver, each with its expiry date and its files to
/// open or share. Read only; the office uploads them on Driver Master / Truck Master.
class DriverTruckPapersTab extends StatefulWidget {
  const DriverTruckPapersTab({super.key, this.load, this.loadMine, this.today});

  /// For tests; loads from the registered APIs otherwise.
  final Future<DriverTruckPapers> Function()? load;

  /// For tests; loads the driver's own papers from the registered APIs otherwise.
  final Future<DriverOwnPapers> Function()? loadMine;

  /// For tests; today otherwise.
  final DateTime? today;

  @override
  State<DriverTruckPapersTab> createState() => _DriverTruckPapersTabState();
}

class _DriverTruckPapersTabState extends State<DriverTruckPapersTab> {
  late Future<DriverTruckPapers> _data = _load();
  late Future<DriverOwnPapers> _mine = _loadMine();

  Future<DriverTruckPapers> _load() =>
      widget.load != null ? widget.load!() : loadDriverTruckPapers(sl<ExpiryApi>(), sl<AttachmentsApi>());

  Future<DriverOwnPapers> _loadMine() =>
      widget.loadMine != null ? widget.loadMine!() : loadDriverOwnPapers(sl<ExpiryApi>(), sl<AttachmentsApi>());

  Future<void> _reload() async {
    final next = _load();
    final mine = _loadMine();
    setState(() {
      _data = next;
      _mine = mine;
    });
    await Future.wait<Object?>([
      next.then<Object?>((v) => v, onError: (_) => null),
      mine.then<Object?>((v) => v, onError: (_) => null),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final today = widget.today ?? DateTime.now();
    return RefreshIndicator(
      onRefresh: _reload,
      child: FutureBuilder<DriverTruckPapers>(
        future: _data,
        builder: (context, snap) => LayoutBuilder(builder: (context, c) {
          final side = c.maxWidth > 760 ? (c.maxWidth - 720) / 2 : 14.0;
          final d = snap.data;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side, 14, side, 28),
            children: [
              _MyPapers(future: _mine, today: today),
              if (snap.hasError)
                PEmpty(
                  icon: Icons.local_shipping_rounded,
                  title: snap.error is _NoTruck || '${snap.error}'.contains('No Truck Assigned') ? 'No truck assigned' : 'Could not load your truck',
                  subtitle: '${snap.error}',
                )
              else if (d == null)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
              else ...[
                PHero(
                  label: 'Your truck',
                  value: d.truckNumber.isEmpty ? 'Truck #${d.truckId}' : d.truckNumber,
                  footnote: d.trailerNumber.isEmpty
                      ? 'Roadtax, Puspakom, insurance, APAD and SID papers from the office'
                      : 'With trailer ${d.trailerNumber} · papers from the office',
                  icon: Icons.local_shipping_rounded,
                ),
                const PSection('Truck papers', subtitle: 'Tap a file to open it'),
                for (final p in driverTruckPapers.where((p) => !p.trailer)) ...[
                  _PaperCard(paper: p, expiry: d.expiry[p.subFolder], files: d.files[p.subFolder] ?? const [], today: today),
                  const SizedBox(height: 10),
                ],
                if (d.hasTrailer) ...[
                  PSection('Trailer papers', subtitle: d.trailerNumber.isEmpty ? 'Truck Number B' : 'Trailer ${d.trailerNumber}'),
                  for (final p in driverTruckPapers.where((p) => p.trailer)) ...[
                    _PaperCard(paper: p, expiry: d.expiry[p.subFolder], files: d.files[p.subFolder] ?? const [], today: today),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ],
          );
        }),
      ),
    );
  }
}

final DateFormat _day = DateFormat('dd-MM-yyyy');

/// The driver's own papers, at the top of the tab; loaded apart from the truck so a driver with no truck still sees them.
class _MyPapers extends StatelessWidget {
  const _MyPapers({required this.future, required this.today});

  final Future<DriverOwnPapers> future;
  final DateTime today;

  @override
  Widget build(BuildContext context) => FutureBuilder<DriverOwnPapers>(
        future: future,
        builder: (context, snap) {
          final d = snap.data;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PSection('My papers', subtitle: d == null || d.driverName.isEmpty ? 'From the office' : d.driverName),
            if (snap.hasError)
              PCard(
                color: Px.redSoft,
                child: Text('Your papers could not be loaded: ${snap.error}', style: Px.t(13, weight: FontWeight.w600, color: Px.red)),
              )
            else if (d == null)
              const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
            else
              for (final p in driverOwnPapers) ...[
                _PaperCard(paper: p, expiry: d.expiry[p.subFolder], files: d.files[p.subFolder] ?? const [], today: today),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 8),
          ]);
        },
      );
}

class _PaperCard extends StatelessWidget {
  const _PaperCard({required this.paper, required this.expiry, required this.files, required this.today});

  final TruckPaper paper;
  final DateTime? expiry;
  final List<PaperFile> files;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final state = expiryOf(expiry, today);
    final dated = paper.expiryField != null;
    return PCard(
      key: Key('paper_${paper.subFolder}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          PIcon(Icons.description_rounded, tone: dated ? state.tone : Tone.brand, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(paper.label, style: Px.title),
              if (dated) ...[
                const SizedBox(height: 2),
                Text(expiry == null ? 'No expiry date' : 'Expires ${_day.format(expiry!)}', style: Px.small),
              ],
            ]),
          ),
          if (dated) PChip(state.label(expiry, today), tone: state.tone, dot: true),
        ]),
        const SizedBox(height: 10),
        if (files.isEmpty)
          Text('No file uploaded yet', style: Px.t(13, color: Px.muted))
        else
          for (final f in files) _FileRow(file: f),
      ]),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.file});

  final PaperFile file;

  Future<void> _open(BuildContext context) async {
    final url = fileUrl(file.path);
    final ok = url.isNotEmpty && await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open ${file.name}')));
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Material(
          color: Px.soft,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: Key('file_${file.name}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => _open(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(children: [
                Icon(
                  file.isPdf ? Icons.picture_as_pdf_rounded : (file.isImage ? Icons.image_rounded : Icons.insert_drive_file_rounded),
                  color: file.isPdf ? Px.red : Px.blue,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Px.t(14, weight: FontWeight.w600)),
                ),
                IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_rounded, size: 20, color: Px.sub),
                  onPressed: () => SharePlus.instance.share(ShareParams(text: fileUrl(file.path), subject: file.name)),
                ),
                const Icon(Icons.open_in_new_rounded, size: 18, color: Px.muted),
              ]),
            ),
          ),
        ),
      );
}
