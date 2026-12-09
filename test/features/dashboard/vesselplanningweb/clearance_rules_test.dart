import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/vessel_changes/vessel_changes_models.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselplanningweb/models/clearance_rules.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselplanningweb/models/vesselplanningweb_model.dart';

/// A job as the Java search answers it; only the keys a test needs.
VesselPlanningWebModel job(String no, {int id = 0, Map<String, dynamic> more = const {}}) =>
    VesselPlanningWebModel.fromJson({'JobNo': no, 'SaleOrderMasterRefId': id, 'SortBy': 0, ...more});

void main() {
  final today = DateTime(2026, 11, 19);

  group('vessel times', () {
    test('reads the server forms and treats 1900 and empty as no time', () {
      expect(clearanceTime('2026-11-19 12:05:00'), DateTime(2026, 11, 19, 12, 5));
      expect(clearanceTime('2026-11-19T12:05'), DateTime(2026, 11, 19, 12, 5));
      expect(clearanceTime('19/11/2026 12:05'), DateTime(2026, 11, 19, 12, 5));
      expect(clearanceTime('2026-11-19'), DateTime(2026, 11, 19));
      expect(clearanceTime('1900-01-01 00:00:00'), isNull);
      expect(clearanceTime(''), isNull);
      expect(clearanceTime('soon'), isNull);
    });

    test('a time on the day shows the clock only; another day shows the day too', () {
      expect(timeOn(DateTime(2026, 11, 19, 6), today), '06:00');
      expect(timeOn(DateTime(2026, 11, 21, 15, 30), today), '21-11 15:30');
    });

    test('says how much later or earlier in words', () {
      final at = DateTime(2026, 11, 19, 13, 15);
      expect(deltaText(at, DateTime(2026, 11, 19, 15, 30)), '2h 15m later');
      expect(deltaText(at, DateTime(2026, 11, 19, 12, 30)), '45m earlier');
      expect(deltaText(at, DateTime(2026, 11, 20, 16, 15)), '1d 3h later');
      expect(deltaText(at, at), '');
    });

    test('a leg uses its S value, else the plain one', () {
      final j = job('A', more: {'SETA': '', 'ETA': '2026-11-19 07:00:00', 'SOETB': '2026-11-19 09:00:00'});
      expect(loadingTimes(j).lead, DateTime(2026, 11, 19, 7));
      expect(offTimes(j).lead, DateTime(2026, 11, 19, 9));
    });
  });

  group('jobs by vessel', () {
    final jobs = [
      job('A', more: {'Loadingvesselname': 'MTT KUCHING DUA', 'SETA': '2026-11-19 11:00:00'}),
      job('B', more: {'Loadingvesselname': 'WAN HAI 510', 'SETA': '2026-11-19 07:00:00'}),
      job('C', more: {'Loadingvesselname': 'mtt  kuching dua', 'SETA': '2026-11-19 09:59:00', 'SETB': '2026-11-19 16:00:00'}),
      job('D', more: {'Offvesselname': 'HANOVER EXPRESS', 'SOETA': '2026-11-19 08:00:00'}),
      job('E'),
      job('F', more: {'Loadingvesselname': 'UNDATED'}),
    ];
    List<String> lines(List<VesselGroup> groups) => [
          for (final g in groups)
            for (final l in g.lines) '${g.number}.${g.name}|${l.job.jobNo}|${l.side.name}'
        ];

    test('vessels run in time order; undated vessels, then jobs with no vessel, last', () {
      expect(lines(groupByVessel(jobs)), [
        '1.WAN HAI 510|B|loading',
        '2.HANOVER EXPRESS|D|off',
        '3.MTT KUCHING DUA|A|loading',
        '3.MTT KUCHING DUA|C|loading',
        '4.UNDATED|F|loading',
        '0.$noVesselName|E|none',
      ]);
    });

    test('no job is left out, and the heading has the earliest times and the job count', () {
      final groups = groupByVessel(jobs);
      expect({for (final g in groups) for (final l in g.lines) l.job.jobNo}, {'A', 'B', 'C', 'D', 'E', 'F'});
      final kuching = groups.firstWhere((g) => g.name == 'MTT KUCHING DUA');
      expect(kuching.jobs, 2);
      expect(kuching.eta, DateTime(2026, 11, 19, 9, 59));
      expect(kuching.etb, DateTime(2026, 11, 19, 16));
      expect(vesselCount(groups), 4);
    });

    test('a vessel-to-vessel job is under both vessels and is the same job', () {
      final v2v = job('V', id: 7, more: {
        'Offvesselname': 'KOTA LAYANG', 'SOETA': '2026-11-19 07:00:00',
        'Loadingvesselname': 'MSC ANNA', 'SETA': '2026-11-21 15:30:00',
      });
      final groups = groupByVessel([v2v]);
      expect([for (final g in groups) '${g.name}|${g.lines.single.side.name}|${g.lines.single.other}'], [
        'KOTA LAYANG|off|Then onboard MSC ANNA on 21-11 15:30',
        'MSC ANNA|loading|Offload from KOTA LAYANG on 19-11 07:00',
      ]);
      expect(identical(groups[0].lines.single.job, groups[1].lines.single.job), isTrue);
      // one tick for both lines
      groups[0].lines.single.job.isChecked = true;
      expect(groups[1].lines.single.job.isChecked, isTrue);
    });

    test('the same vessel on both sides is one line', () {
      final groups = groupByVessel([job('S', more: {'Offvesselname': 'X', 'Loadingvesselname': 'x'})]);
      expect(groups.single.lines.single.side, ClearanceSide.loading);
      expect(groups.single.lines.single.other, '');
    });

    test('a vessel is done when every job of it is done', () {
      final done = job('A', more: {'Loadingvesselname': 'X', 'JobStatus': 'DELIVERY DONE'});
      final open = job('B', more: {'Loadingvesselname': 'X', 'JobStatus': 'ASSIGNED'});
      expect(groupByVessel([done]).single.allDone, isTrue);
      expect(groupByVessel([done, open]).single.allDone, isFalse);
      expect(isDoneStatus('WAITING FOR BILLING'), isTrue);
      expect(isDoneStatus('Z-CANCEL'), isFalse);
    });
  });

  group('ports', () {
    final jobs = [
      job('A', more: {'SPort': 'WESTPORT-B18'}),
      job('B', more: {'SPort': 'westport-b18 '}),
      job('C', more: {'SPort': '', 'OPort': 'NORTHPORT- B10'}),
      job('D', more: {'SPort': 'PTP-J33', 'OPort': 'WESTPORT-B18'}),
      job('E'),
    ];

    test('an offland job shows and counts at its off vessel port', () {
      expect(mainPort(jobs[2]), 'NORTHPORT- B10');
      expect([for (final p in portCounts(jobs)) '${p.name}|${p.jobs}'],
          ['NORTHPORT- B10|1', 'PTP-J33|1', 'WESTPORT-B18|3']);
      expect([for (final j in jobs.where((j) => isAtPort(j, 'WESTPORT-B18'))) j.jobNo], ['A', 'B', 'D']);
    });
  });

  group('quick days', () {
    test('match the web: today, tomorrow, three days, Monday to Sunday', () {
      final thursday = DateTime(2026, 11, 19, 10, 42);
      expect(quickRange(QuickDay.today, thursday), (from: today, to: today));
      expect(quickRange(QuickDay.tomorrow, thursday).from, DateTime(2026, 11, 20));
      expect(quickRange(QuickDay.threeDays, thursday).to, DateTime(2026, 11, 21));
      expect(quickRange(QuickDay.week, thursday), (from: DateTime(2026, 11, 16), to: DateTime(2026, 11, 22)));
      expect(activeQuickDay(today, today, thursday), QuickDay.today);
      expect(activeQuickDay(DateTime(2026, 11, 1), today, thursday), isNull);
    });
  });

  group('ETA changed', () {
    const later = EtaCheck(saleOrderId: 7, leg: 'OFF', vesselName: 'X', currentEta: '2026-11-19T13:15',
        portEta: '2026-11-19T15:30', etaDiffers: true, portLabel: 'PTP');
    const same = EtaCheck(saleOrderId: 8, leg: 'LOADING', vesselName: 'Y');

    test('keeps only the legs that differ, by job', () {
      final changed = changedByJob([later, same]);
      expect(changed.keys, [7]);
      final v2v = job('V', id: 7);
      expect(changeFor(changed, v2v, ClearanceSide.off), later);
      expect(changeFor(changed, v2v, ClearanceSide.loading), isNull);
      expect(changeFor(changed, job('N', id: 9), ClearanceSide.off), isNull);
    });

    test('says the port time, the old time and the difference', () {
      final text = changeText(later, today)!;
      expect(text.headline, '15:30');
      expect(text.detail, 'was 13:15 · 2h 15m later');
      expect(text.sentence, 'PTP changed the ETA: 15:30, was 13:15 (2h 15m later)');
    });

    test('uses the ETD when only that differs, and is nothing without a port time', () {
      const etd = EtaCheck(saleOrderId: 1, leg: 'LOADING', vesselName: 'X', currentEtd: '2026-11-19 20:00:00',
          portEtd: '2026-11-20 02:00:00', etdDiffers: true);
      expect(changeText(etd, today)!.sentence, 'Port changed the ETD: 20-11 02:00, was 20:00 (6h later)');
      expect(changeText(const EtaCheck(saleOrderId: 1, leg: 'OFF', vesselName: 'X', etaDiffers: true), today), isNull);
    });
  });

  group('now line', () {
    final groups = groupByVessel([
      job('A', more: {'Loadingvesselname': 'EARLY', 'SETA': '2026-11-19 06:00:00'}),
      job('B', more: {'Loadingvesselname': 'NOON', 'SETA': '2026-11-19 12:00:00'}),
      job('C', more: {'Loadingvesselname': 'LATE', 'SETA': '2026-11-19 18:00:00'}),
    ]);

    test('sits before the first vessel still to come, only when today is searched', () {
      expect(nowIndex(groups, DateTime(2026, 11, 19, 10, 42), today, today), 1);
      expect(nowIndex(groups, DateTime(2026, 11, 19, 23), today, today), 3);
      expect(nowIndex(groups, DateTime(2026, 11, 19, 5), today, today), isNull);
      expect(nowIndex(groups, DateTime(2026, 11, 18, 10), today, today), isNull);
    });
  });

  test('search looks at the job, its vessels, ports, status and person in charge', () {
    final j = job('MY002606739', more: {'OPort': 'PTP-J33', 'Offvesselname': 'HANOVER EXPRESS', 'PICName': 'LEKHA M'});
    expect(matchesSearch(j, 'hanover'), isTrue);
    expect(matchesSearch(j, 'ptp'), isTrue);
    expect(matchesSearch(j, 'lekha'), isTrue);
    expect(matchesSearch(j, ''), isTrue);
    expect(matchesSearch(j, 'westport'), isFalse);
  });
}
