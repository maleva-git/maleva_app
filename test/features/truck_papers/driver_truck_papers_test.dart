import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/files/attachments_api.dart';
import 'package:maleva/core/fleet/expiry_api.dart';
import 'package:maleva/features/dashboard/common_tabs/truckpapers/driver_truck_papers_tab.dart';

/// The driver's truck row as `/api/master-reports/trucks/rows` writes it (made-up truck, no live data).
const _truck = {
  'id': 42,
  'truckNumber': 'ABC 1234',
  'rotexMyExp': '2026-11-20',
  'rotexSGExp': '2026-12-10',
  'puspacomExp': '2027-06-01',
  'insuranceExp': '2027-04-30',
  'apadExp': null,
  'sidExp': '2027-01-15',
  'bonamExp': '2027-01-01',
  'truckNumber1': 'TRL 5678',
  'rotexMyExp1': '2027-03-01',
  'rotexSGExp1': null,
  'puspacomExp1': '2026-12-05',
};

class _FakeExpiry extends ExpiryApi {
  _FakeExpiry(this.rows) : super(Dio(), companyId: () => 6);

  final List<Map<String, dynamic>> rows;

  @override
  Future<List<Map<String, dynamic>>> trucks({int truckId = 0, DateTime? until, DateTime? apadBonamUntil, DateTime? serviceUntil}) async =>
      rows;

  /// The driver's own row as `/api/master-reports/drivers/rows` writes it (made-up driver).
  @override
  Future<List<Map<String, dynamic>>> drivers({int driverId = 0, DateTime? until}) async => [
        {'id': 7, 'driverName': 'RAVI', 'licenseExp': '2027-02-01', 'gdlExp': '2026-11-01'},
      ];
}

/// The driver's own papers for the widget tests: only the License has a file.
Future<DriverOwnPapers> _mine() => loadDriverOwnPapers(_FakeExpiry(const []), _FakeFiles());

class _FakeFiles extends AttachmentsApi {
  _FakeFiles() : super(Dio(), companyId: () => 6);

  final asked = <String>[];

  @override
  Future<List<Map<String, dynamic>>> list({required String folder, required int recordId, String? subFolder}) async {
    asked.add('$folder/$recordId/$subFolder');
    if (folder == 'DriverMaster') {
      return subFolder == 'License'
          ? [
              {'fileName': 'license.jpg', 'path': '/Upload/6/DriverMaster/7/License/license.jpg', 'sizeBytes': 500},
            ]
          : const [];
    }
    return subFolder == 'RoadTaxMY'
        ? [
            {'fileName': 'roadtax-my.pdf', 'path': '/Upload/6/TruckMaster/42/RoadTaxMY/roadtax-my.pdf', 'sizeBytes': 2048},
          ]
        : subFolder == 'PuspakomB'
            ? [
                {'fileName': 'trailer-puspakom.jpg', 'path': '/Upload/6/TruckMaster/42/PuspakomB/trailer-puspakom.jpg', 'sizeBytes': 900},
              ]
            : const [];
  }
}

void main() {
  final today = DateTime(2026, 11, 30);

  test('loads the assigned truck, its papers and the trailer papers, never Bond', () async {
    final files = _FakeFiles();
    final d = await loadDriverTruckPapers(_FakeExpiry([Map<String, dynamic>.from(_truck)]), files);

    expect(d.truckId, 42);
    expect(d.truckNumber, 'ABC 1234');
    expect(files.asked, [
      'TruckMaster/42/RoadTaxMY',
      'TruckMaster/42/RoadTaxSG',
      'TruckMaster/42/Puspakom',
      'TruckMaster/42/Insurance',
      'TruckMaster/42/APAD',
      'TruckMaster/42/SID',
      'TruckMaster/42/RoadTaxMYB',
      'TruckMaster/42/RoadTaxSGB',
      'TruckMaster/42/PuspakomB',
    ]);
    expect(d.trailerNumber, 'TRL 5678');
    expect(d.hasTrailer, isTrue);
    expect(d.expiry['PuspakomB'], DateTime(2026, 12, 5));
    expect(d.expiry['RoadTaxMY'], DateTime(2026, 11, 20));
    expect(d.expiry['APAD'], isNull);
    expect(d.files['RoadTaxMY']!.single.name, 'roadtax-my.pdf');
    expect(d.files['SID'], isEmpty);
  });

  test('a driver with no truck gets a clear message', () async {
    expect(
      () => loadDriverTruckPapers(_FakeExpiry(const []), _FakeFiles()),
      throwsA(predicate((e) => '$e'.contains('No truck is assigned'))),
    );
  });

  testWidgets('shows the truck, each paper with its expiry and files', (tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<DriverTruckPapers> load() => loadDriverTruckPapers(_FakeExpiry([Map<String, dynamic>.from(_truck)]), _FakeFiles());
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DriverTruckPapersTab(load: load, loadMine: _mine, today: today))));
    await tester.pumpAndSettle();

    expect(find.text('ABC 1234'), findsOneWidget);
    for (final label in ['Roadtax MY', 'Roadtax SG', 'Puspakom']) {
      expect(find.text(label), findsNWidgets(2)); // truck and trailer
    }
    for (final label in ['Insurance', 'APAD', 'SID']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Bond'), findsNothing);
    expect(find.text('Trailer papers'), findsOneWidget);
    expect(find.text('Trailer TRL 5678'), findsOneWidget);
    expect(find.text('Expired'), findsNWidgets(2)); // Roadtax MY 20-11-2026, own GDL 01-11-2026
    expect(find.text('Expires 20-11-2026'), findsOneWidget);
    expect(find.text('No expiry date'), findsNWidgets(2)); // APAD, trailer Roadtax SG
    expect(find.text('roadtax-my.pdf'), findsOneWidget);
    expect(find.text('trailer-puspakom.jpg'), findsOneWidget);
    expect(find.text('No file uploaded yet'), findsNWidgets(11)); // 7 truck + 4 own papers
  });

  testWidgets('hides the trailer section when the truck has no trailer', (tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final noTrailer = Map<String, dynamic>.from(_truck)
      ..['truckNumber1'] = ''
      ..['rotexMyExp1'] = null
      ..['puspacomExp1'] = null;
    final files = _FakeFiles();
    Future<DriverTruckPapers> load() async {
      final d = await loadDriverTruckPapers(_FakeExpiry([noTrailer]), files);
      return DriverTruckPapers(
        truckId: d.truckId,
        truckNumber: d.truckNumber,
        trailerNumber: d.trailerNumber,
        expiry: d.expiry,
        files: {...d.files, 'PuspakomB': const []},
      );
    }

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DriverTruckPapersTab(load: load, loadMine: _mine, today: today))));
    await tester.pumpAndSettle();
    expect(find.text('Trailer papers'), findsNothing);
    expect(find.text('APAD'), findsOneWidget);
  });

  test('loads the driver\'s own five papers from their own folder', () async {
    final files = _FakeFiles();
    final d = await loadDriverOwnPapers(_FakeExpiry(const []), files);
    expect(d.driverId, 7);
    expect(d.driverName, 'RAVI');
    expect(files.asked, [
      'DriverMaster/7/IC',
      'DriverMaster/7/License',
      'DriverMaster/7/GDL',
      'DriverMaster/7/RoadTax',
      'DriverMaster/7/Geran',
    ]);
    expect(d.expiry['License'], DateTime(2027, 2, 1));
    expect(d.expiry['IC'], isNull);
    expect(d.files['License']!.single.name, 'license.jpg');
  });

  testWidgets('shows my papers first, even with no truck assigned', (tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<DriverTruckPapers> load() => loadDriverTruckPapers(_FakeExpiry(const []), _FakeFiles());
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DriverTruckPapersTab(load: load, loadMine: _mine, today: today))));
    await tester.pumpAndSettle();

    expect(find.text('My papers'), findsOneWidget);
    expect(find.text('RAVI'), findsOneWidget);
    for (final label in ['IC', 'License', 'GDL', 'Roadtax', 'Geran']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('license.jpg'), findsOneWidget);
    expect(find.text('Expires 01-02-2027'), findsOneWidget); // License
    expect(find.text('Expired'), findsOneWidget); // GDL
    expect(find.text('No expiry date'), findsNothing); // IC / Roadtax / Geran show no date line
    expect(find.text('No truck assigned'), findsOneWidget);
  });

  testWidgets('says when no truck is assigned', (tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<DriverTruckPapers> load() => loadDriverTruckPapers(_FakeExpiry(const []), _FakeFiles());
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DriverTruckPapersTab(load: load, loadMine: _mine, today: today))));
    await tester.pumpAndSettle();
    expect(find.text('No truck assigned'), findsOneWidget);
  });
}
