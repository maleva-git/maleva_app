import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/vessel_schedule/vessel_schedule_models.dart';

void main() {
  final now = DateTime(2026, 11, 11, 10);
  VesselRow row(int id, {DateTime? eta, String scn = 'S', DateTime? portEta}) =>
      VesselRow(id: id, vesselName: 'V$id', scn: scn, port: '', eta: eta, portEta: portEta, portSource: portEta == null ? '' : 'PTP');

  final rows = [
    row(1, eta: DateTime(2026, 11, 20, 8)),
    row(2),
    row(3, eta: DateTime(2026, 11, 1, 8)),
    row(4, eta: DateTime(2026, 11, 11, 23)),
    row(5, eta: DateTime(2026, 11, 9, 8)),
    row(6, eta: DateTime(2026, 11, 14, 10), scn: ''),
  ];

  test('a row is read from the Java answer, the port time too, and 1900 is no date', () {
    final r = VesselRow.fromJson({
      'id': 7, 'vesselName': 'MSC ANNA', 'scn': 'KD1234', 'port': 'WESTPORT', 'eta': '2026-11-15T08:00:00',
      'etb': '1900-01-01T00:00:00', 'etd': null, 'jobNo': null, 'updatedAt': '2026-11-11T09:05:31', 'jobCount': 12,
      'portTime': {'source': 'PTP', 'eta': '2026-11-17T06:30:00', 'etd': null},
    });
    expect(r.eta, DateTime(2026, 11, 15, 8));
    // no status picked on the web page; a save from the app sends none, so the server keeps the row's
    expect(r.statusName, '');
    expect(VesselRow.fromJson({'id': 8, 'vesselName': 'A', 'statusId': 14, 'statusName': ' JOB COMPLETE '}).statusName, 'JOB COMPLETE');
    expect(r.toSave(scn: 'KD1234').containsKey('statusId'), isFalse);
    expect(r.etb, isNull);
    expect(r.jobCount, 12);
    expect(r.portDiffers, isTrue);
    expect(r.portName, 'PTP');
    expect(vesselTime(r.portEta), '17 Nov 06:30');
  });

  test('the save sends the whole row with Java times, empty texts as null', () {
    final r = row(7, eta: DateTime(2026, 11, 15, 8));
    expect(r.toSave(scn: ' kd1 ', eta: DateTime(2026, 11, 17, 6, 30)), {
      'id': 7, 'vesselName': 'V7', 'scn': 'kd1', 'port': null, 'eta': '2026-11-17T06:30:00', 'etb': null, 'etd': null, 'jobNo': null,
    });
  });

  test('working order: coming vessels nearest first, then no ETA, then past vessels latest first', () {
    expect([for (final r in sortVessels(rows, now)) r.id], [4, 6, 1, 2, 5, 3]);
  });

  test('filters by ETA day, not seen, port differs, no SCN, and by search', () {
    List<int> ids(VesselFilter f, {String search = '', Set<int> notSeen = const {}}) =>
        [for (final r in filterVessels(rows, f, search, now, notSeen)) r.id];
    // row 2 has no ETA yet: it can arrive on any day, so the day filters keep it
    expect(ids(VesselFilter.today), [4, 2]);
    expect(ids(VesselFilter.next3), [4, 6, 2]);
    expect(ids(VesselFilter.week), [4, 6, 2]);
    expect(ids(VesselFilter.notSeen, notSeen: {3}), [3]);
    expect(ids(VesselFilter.noScn), [6]);
    expect(ids(VesselFilter.all, search: 'v5'), [5]);
    expect(vesselMatches(row(9, eta: DateTime(2026, 11, 15, 8), portEta: DateTime(2026, 11, 17, 6, 30)), VesselFilter.portDiffers, now, {}), isTrue);
  });

  test('times out of order are named, times in order are not', () {
    expect(timeOrderIssue(DateTime(2026, 11, 15, 8), DateTime(2026, 11, 15, 6), null), 'ETB is before ETA');
    expect(timeOrderIssue(null, DateTime(2026, 11, 15, 8), DateTime(2026, 11, 15, 6)), 'ETD is before ETB');
    expect(timeOrderIssue(DateTime(2026, 11, 15, 8), null, DateTime(2026, 11, 14, 6)), 'ETD is before ETA');
    expect(timeOrderIssue(DateTime(2026, 11, 15, 8), DateTime(2026, 11, 15, 9), DateTime(2026, 11, 16)), isNull);
  });

  test('my changes come first, then what my people have not seen; one group per vessel', () {
    VesselTimeChange change(int id, {bool mine = false, bool forLeader = false, String pic = ''}) => VesselTimeChange(
        id: id, vesselEntryId: 10, vesselName: 'MSC ANNA', saleOrderId: 500 + id, jobNo: 'JB-$id', picName: pic,
        newEta: DateTime(2026, 11, 17, 6, 30), mine: mine, canMarkSeen: mine, forLeader: forLeader);
    final groups = groupTimeChanges([
      change(1, mine: true), change(2, mine: true), change(3, forLeader: true, pic: 'KAMATCHI'), change(4, pic: 'OTHER'),
    ]);
    expect(groups, hasLength(2));
    expect(groups[0].mine, isTrue);
    expect(groups[0].jobs, 'JB-1, JB-2');
    expect(groups[0].seenIds, [1, 2]);
    expect(groups[1].first.picName, 'KAMATCHI');
    expect(groups[1].seenIds, isEmpty);
  });

  test('the port filter lists the ports with counts, "No port" last, and narrows the list', () {
    final list = [
      VesselRow(id: 1, vesselName: 'A', scn: '', port: 'WESTPORT', eta: DateTime(2026, 11, 12)),
      VesselRow(id: 2, vesselName: 'B', scn: '', port: 'PTP', eta: DateTime(2026, 11, 13)),
      VesselRow(id: 3, vesselName: 'C', scn: '', port: ' WESTPORT ', eta: DateTime(2026, 11, 14)),
      VesselRow(id: 4, vesselName: 'D', scn: '', port: '', eta: DateTime(2026, 11, 15)),
    ];
    expect([for (final p in vesselPortOptions(list)) '${p.label} ${p.count}'], ['PTP 1', 'WESTPORT 2', 'No port 1']);
    expect([for (final r in filterVessels(list, VesselFilter.all, '', now, {}, port: 'WESTPORT')) r.id], [1, 3]);
    expect([for (final r in filterVessels(list, VesselFilter.all, '', now, {}, port: noPort)) r.id], [4]);
    expect(filterVessels(list, VesselFilter.all, '', now, {}), hasLength(4));
  });

  test('the jobs whose ETA is not the row\'s are read, and the filter finds the row', () {
    final r = VesselRow.fromJson({
      'id': 7, 'vesselName': 'MSC ANNA', 'scn': 'KD1234', 'eta': '2026-11-15T08:00:00',
      'etaDiffers': [
        {'saleOrderId': 502, 'jobNo': 'JB-502', 'leg': 'OFF', 'eta': '2026-11-20T09:00:00', 'picName': 'LEKHA'},
        {'jobNo': 'no id'},
      ],
    });
    expect(r.etaDiffers, hasLength(1));
    expect(r.etaDiffers.single.legName, 'Off');
    expect(vesselTime(r.etaDiffers.single.eta), '20 Nov 09:00');
    expect(vesselMatches(r, VesselFilter.jobDiffers, now, {}), isTrue);
    expect(vesselMatches(row(1), VesselFilter.jobDiffers, now, {}), isFalse);
  });

  group('ETA from - to', () {
    final d11 = DateTime(2026, 11, 11);
    final list = [
      row(1, eta: DateTime(2026, 11, 11, 23)),
      row(2, eta: DateTime(2026, 11, 14, 8), portEta: DateTime(2026, 11, 11, 6)),
      VesselRow(id: 3, vesselName: 'V3', scn: 'S', port: '', eta: DateTime(2026, 11, 14, 8), etaDiffers: [
        VesselJobDiff(saleOrderId: 9, jobNo: 'JB-9', eta: DateTime(2026, 11, 11, 10)),
      ]),
      row(4, eta: DateTime(2026, 11, 14, 8)),
      row(5, eta: DateTime(2026, 11, 20, 8)),
      row(6),
    ];

    test('a vessel the port or a job puts in the days is found, though its own ETA is another day', () {
      expect([for (final r in list) etaRangeReason(r, d11, d11)],
          [EtaRangeReason.eta, EtaRangeReason.port, EtaRangeReason.job, EtaRangeReason.near, null, EtaRangeReason.noEta]);
      expect(filterVessels(list, VesselFilter.all, '', now, {}, etaFrom: d11, etaTo: d11).map((r) => r.id), [1, 2, 3, 6]);
    });

    test('near vessels come only when asked, and no days means every vessel', () {
      expect(filterVessels(list, VesselFilter.all, '', now, {}, etaFrom: d11, etaTo: d11, withNear: true).map((r) => r.id).toSet(),
          {1, 2, 3, 4, 6});
      expect(filterVessels(list, VesselFilter.all, '', now, {}).length, 6);
      expect(vesselDayRange(d11, d11), '11 Nov');
      expect(vesselDayRange(d11, DateTime(2026, 11, 14)), '11 Nov - 14 Nov');
    });
  });

  test('reads the vessel boarding officers in order with the pay each gets', () {
    final row = VesselRow.fromJson({
      'id': 7, 'vesselName': 'MSC ANNA', 'scn': 'KD1234',
      'officers': [{'id': 41, 'name': 'ALI'}, {'id': 42, 'name': ''}],
    });
    expect(row.officerNames, ['ALI', 'Employee 42']);
    expect(row.boardingRate, 30);
    expect(VesselRow.fromJson({'id': 8, 'vesselName': 'X', 'scn': ''}).officerNames, isEmpty);
  });
}
