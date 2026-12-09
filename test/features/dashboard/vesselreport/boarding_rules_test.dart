import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselplanningweb/models/clearance_rules.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselreport/model/boarding_rules.dart';

/// A row as `POST /api/dashboard/vessel-planning` answers it (camelCase); only what a test needs.
Map<String, dynamic> row(String jobNo, [Map<String, dynamic> more = const {}]) =>
    {'saleOrderMasterRefId': jobNo.hashCode, 'jobNo': jobNo, ...more};

void main() {
  final today = DateTime(2026, 11, 19);

  test('a dashboard row reads into the job model with its times, vessels, ports and officers', () {
    final job = boardingJob(row('MY1', {
      'customerName': 'FUJI', 'jobStatus': 'ASSIGNED', 'seta': '2026-11-19 12:00:00', 'soetb': '2026-11-18T09:00',
      'loadingVesselName': 'MTT KUCHING DUA', 'offVesselName': 'WH611', 'sPort': 'WESTPORT-B18', 'oPort': 'PTP-J33',
      'pkg': '3 PKG', 'agentPhone': '+60 12', 'lBoardingOfficerRefId': 41, 'lBoardingOfficerName': 'RAVI',
      'oBoardingOfficer1RefId': 52, 'employeeName': 'LEKHA M', 'lscn': '269VB1',
    }));
    expect(job.jobNo, 'MY1');
    expect(job.customerName, 'FUJI');
    expect(loadingTimes(job).eta, DateTime(2026, 11, 19, 12));
    expect(offTimes(job).etb, DateTime(2026, 11, 18, 9));
    expect(job.loadingvesselname, 'MTT KUCHING DUA');
    expect(job.offvesselname, 'WH611');
    expect(job.oPort, 'PTP-J33');
    expect(job.agentPhone, '+60 12');
    expect(job.lscn, '269VB1');
    expect(keptOfficers(job).loading, [41, 0, 0]);
    expect(keptOfficers(job).off, [0, 52, 0]);
  });

  group('where a job is listed', () {
    test('a job with one vessel: under it; with none: under No vessel', () {
      expect(officerSides(boardingJob(row('A', {'loadingVesselName': 'X'})), today), [ClearanceSide.loading]);
      expect(officerSides(boardingJob(row('B', {'offVesselName': 'Y'})), today), [ClearanceSide.off]);
      expect(officerSides(boardingJob(row('C')), today), [ClearanceSide.none]);
    });

    test('vessel to vessel: the leg of the viewed day; both when both are that day', () {
      Map<String, dynamic> v2v(String off, String load) =>
          {'offVesselName': 'OFF', 'soeta': off, 'loadingVesselName': 'LOAD', 'seta': load};
      // the offload was last week, the loading is today: only the loading
      expect(officerSides(boardingJob(row('V', v2v('2026-11-12 09:00:00', '2026-11-19 15:00:00'))), today),
          [ClearanceSide.loading]);
      // both today
      expect(officerSides(boardingJob(row('V', v2v('2026-11-19 07:00:00', '2026-11-19 15:00:00'))), today),
          [ClearanceSide.off, ClearanceSide.loading]);
      // neither today: the nearer
      expect(officerSides(boardingJob(row('V', v2v('2026-11-20 07:00:00', '2026-11-25 15:00:00'))), today),
          [ClearanceSide.off]);
      // only the off vessel has a date, and it is not today: the off vessel
      expect(officerSides(boardingJob(row('V', v2v('2026-11-21 07:00:00', ''))), today), [ClearanceSide.off]);
    });
  });

  group('the officer list', () {
    final jobs = [
      for (final r in [
        row('A', {'loadingVesselName': 'MTT KUCHING DUA', 'seta': '2026-11-19 12:00:00', 'jobStatus': 'ASSIGNED'}),
        row('B', {'loadingVesselName': 'WAN HAI 510', 'seta': '2026-11-19 07:00:00', 'jobStatus': 'DELIVERY DONE'}),
        row('C', {'offVesselName': 'OLD SHIP', 'soeta': '2026-11-10 08:00:00', 'jobStatus': 'WAITING FOR L-VESSEL'}),
        row('D'),
        row('E', {'loadingVesselName': 'UNDATED'}),
        row('V', {'offVesselName': 'HANOVER EXPRESS', 'soeta': '2026-11-12 13:15:00',
          'loadingVesselName': 'MSC ANNA', 'seta': '2026-11-19 15:30:00'}),
      ])
        boardingJob(r)
    ];
    final groups = groupForOfficer(jobs, today);

    test('vessels in time order, earlier days first, undated then No vessel last; every job is listed', () {
      expect([for (final g in groups) for (final l in g.lines) '${g.name}|${l.job.jobNo}|${l.side.name}'], [
        'OLD SHIP|C|off',
        'WAN HAI 510|B|loading',
        'MTT KUCHING DUA|A|loading',
        'MSC ANNA|V|loading',
        'UNDATED|E|loading',
        '$noVesselName|D|none',
      ]);
      expect({for (final g in groups) for (final l in g.lines) l.job.jobNo}, {'A', 'B', 'C', 'D', 'E', 'V'});
      expect(isEarlier(groups.first, today), isTrue);
      expect(isEarlier(groups[1], today), isFalse);
    });

    test('a vessel-to-vessel line names the other vessel', () {
      final line = groups.firstWhere((g) => g.name == 'MSC ANNA').lines.single;
      expect(line.other, 'Offload from HANOVER EXPRESS on 12-11 13:15');
    });

    test('counts each job once', () {
      expect(officerCounts(groups), (jobs: 6, vessels: 5, toDo: 5, done: 1));
    });
  });

  group('statuses', () {
    test('offload 10 and 28, loading 7 and 5, for every boarding officer; Done sets 28 or 5', () {
      expect(allowedStatusIds(ClearanceSide.off), [10, 28]);
      expect(allowedStatusIds(ClearanceSide.loading), [7, 5]);
      expect(allowedStatusIds(ClearanceSide.none), [7, 5]);
      expect(doneStatusId(ClearanceSide.off), 28);
      expect(doneStatusId(ClearanceSide.loading), 5);
      expect(doneStatusId(ClearanceSide.none), 5);
    });

    test('a leg is over by its own done status; unloading done leaves the loading to do', () {
      expect(legDone(ClearanceSide.off, 'UNLOADING DONE'), isTrue);
      expect(legDone(ClearanceSide.loading, ' unloading  done '), isFalse);
      expect(legDone(ClearanceSide.loading, 'DELIVERY DONE'), isTrue);
      expect(legDone(ClearanceSide.loading, 'LOADING DONE'), isTrue);
      expect(legDone(ClearanceSide.off, 'WAITING FOR BILLING'), isTrue);
      expect(legDone(ClearanceSide.loading, 'ASSIGNED'), isFalse);
      expect(legDone(ClearanceSide.none, 'DELIVERY DONE'), isTrue);
    });

    test('the mail says the status once', () {
      expect(boardingMailStatus('DELIVERY DONE'), 'DELIVERY DONE');
      expect(boardingMailStatus('ALONGSIDE'), 'ALONGSIDE Done');
    });

    test('finds a status id by its name, ignoring case and spaces', () {
      final list = {5: 'DELIVERY DONE ', 7: 'LOADING'};
      expect(statusIdOf(' delivery done', list), 5);
      expect(statusIdOf('ASSIGNED', list), isNull);
      expect(statusIdOf('', list), isNull);
    });
  });

  group('the officer day', () {
    final jobs = [
      boardingJob(row('TODAY', {'loadingVesselName': 'KUCHING', 'seta': '2026-11-19 12:00:00', 'jobStatus': 'ASSIGNED'})),
      boardingJob(row('DONE', {'loadingVesselName': 'KUCHING', 'seta': '2026-11-19 12:00:00', 'jobStatus': 'DELIVERY DONE'})),
      boardingJob(row('OLD', {'loadingVesselName': 'OLD SHIP', 'seta': '2026-11-10 08:00:00', 'jobStatus': 'ASSIGNED'})),
      boardingJob(row('LATER', {'loadingVesselName': 'NEXT WEEK', 'seta': '2026-11-25 08:00:00', 'jobStatus': 'ASSIGNED'})),
      boardingJob(row('NODATE', {'loadingVesselName': 'NO TIME SHIP', 'jobStatus': 'ASSIGNED'})),
      boardingJob(row('NOVESSEL', {'jobStatus': 'ASSIGNED'})),
      boardingJob(row('V2V', {'offVesselName': 'WH611', 'soeta': '2026-11-19 07:00:00',
        'loadingVesselName': 'MSC ANNA', 'seta': '2026-11-19 15:00:00', 'jobStatus': 'UNLOADING DONE'})),
    ];
    final today = DateTime(2026, 11, 19, 10);
    final result = officerDay(jobs, today);

    test('only the day\'s work still to do; done work and other days are not shown', () {
      expect([for (final g in result.vessels) for (final l in g.lines) '${g.number}.${g.name}|${l.job.jobNo}|${l.side.name}'],
          ['1.KUCHING|TODAY|loading', '2.MSC ANNA|V2V|loading']);
      expect(result.done, 2);
    });

    test('work with no date or no vessel is kept at the end, so nothing is lost', () {
      expect([for (final l in result.noDate) l.job.jobNo], ['NODATE', 'NOVESSEL']);
      expect(result.toDo, 4);
    });
  });

  group('server rows per vessel leg', () {
    // as /api/dashboard/vessel-planning answers: a LOADING row and, for the off vessel, an OFF row whose
    // loadingVesselName is the OFF vessel and whose offVesselName is empty
    Map<String, dynamic> base(int id) => {
          'saleOrderMasterRefId': id, 'jobNo': 'MY$id', 'jobStatus': 'ASSIGNED',
          'seta': '2026-11-19 15:00:00', 'soeta': '2026-11-19 07:00:00', 'sPort': 'WESTPORT-B18', 'oPort': 'PTP-J33',
        };

    test('an offland job (OFF row only) is an offload at its off vessel, not a loading job', () {
      final rows = boardingJobs([
        {...base(1), 'seta': '', 'vesselLeg': 'OFF', 'loadingVesselName': 'HANOVER EXPRESS', 'offVesselName': ''},
      ]);
      expect(rows, hasLength(1));
      final job = rows.single.job;
      expect(job.offvesselname, 'HANOVER EXPRESS');
      expect(job.loadingvesselname, '');
      final day = officerDay([job], DateTime(2026, 11, 19, 10));
      expect(day.vessels.single.name, 'HANOVER EXPRESS');
      expect(day.vessels.single.lines.single.side, ClearanceSide.off);
      expect(doneStatusId(day.vessels.single.lines.single.side), 28);
    });

    test('a vessel-to-vessel job (LOADING + OFF rows) is one job with both vessels, not two', () {
      final rows = boardingJobs([
        {...base(2), 'vesselLeg': 'LOADING', 'loadingVesselName': 'MSC ANNA', 'offVesselName': 'WH611'},
        {...base(2), 'vesselLeg': 'OFF', 'loadingVesselName': 'WH611', 'offVesselName': ''},
        {...base(3), 'vesselLeg': 'LOADING', 'loadingVesselName': 'WAN HAI 510', 'offVesselName': ''},
      ]);
      expect([for (final r in rows) r.job.jobNo], ['MY2', 'MY3']);
      expect(rows.first.job.loadingvesselname, 'MSC ANNA');
      expect(rows.first.job.offvesselname, 'WH611');
      final day = officerDay([for (final r in rows) r.job], DateTime(2026, 11, 19, 10));
      expect([for (final g in day.vessels) for (final l in g.lines) '${g.name}|${l.job.jobNo}|${l.side.name}'],
          ['WH611|MY2|off', 'MSC ANNA|MY2|loading', 'WAN HAI 510|MY3|loading']);
    });

    test('an OFF row first, then its LOADING row: still one job with both vessels', () {
      final rows = boardingJobs([
        {...base(4), 'vesselLeg': 'OFF', 'loadingVesselName': 'WH611', 'offVesselName': ''},
        {...base(4), 'vesselLeg': 'LOADING', 'loadingVesselName': 'MSC ANNA', 'offVesselName': ''},
      ]);
      expect(rows, hasLength(1));
      expect(rows.single.job.loadingvesselname, 'MSC ANNA');
      expect(rows.single.job.offvesselname, 'WH611');
    });

    test('a row without vesselLeg (older server) is a loading row', () {
      final rows = boardingJobs([{...base(5), 'loadingVesselName': 'X'}]);
      expect(rows.single.job.loadingvesselname, 'X');
    });
  });

  test('the days of open work on other days, and a short day name', () {
    final jobs = [
      boardingJob(row('A', {'loadingVesselName': 'X', 'seta': '2026-11-12 08:00:00', 'jobStatus': 'ASSIGNED'})),
      boardingJob(row('B', {'loadingVesselName': 'Y', 'seta': '2026-11-21 08:00:00', 'jobStatus': 'ASSIGNED'})),
      boardingJob(row('C', {'loadingVesselName': 'Z', 'seta': '2026-11-19 08:00:00', 'jobStatus': 'ASSIGNED'})),
      boardingJob(row('D', {'loadingVesselName': 'W', 'seta': '2026-11-01 08:00:00', 'jobStatus': 'DELIVERY DONE'})),
    ];
    final spread = otherWorkDays(jobs, DateTime(2026, 11, 19, 10))!;
    expect(spread.first, DateTime(2026, 11, 12));
    expect(spread.last, DateTime(2026, 11, 21));
    expect(shortDay(DateTime(2026, 11, 19)), 'Thu 19 Nov');
    expect(otherWorkDays([jobs[2]], DateTime(2026, 11, 19)), isNull);
  });

  group('leg steps: first under progress, then done (owner 2026-11-19)', () {
    const statuses = {7: 'LOADING UNDER PROGRESS', 5: 'DELIVERY DONE', 10: 'OFFLOAD UNDER PROCESS', 28: 'UNLOADING DONE'};

    test('loading: not started, started at 7, done at 5; the button sets 7 then 5', () {
      expect(legStep(ClearanceSide.loading, 'ASSIGNED', statuses), LegStep.notStarted);
      expect(legStep(ClearanceSide.loading, ' loading under progress ', statuses), LegStep.started);
      expect(legStep(ClearanceSide.loading, 'DELIVERY DONE', statuses), LegStep.done);
      expect(nextStatusId(ClearanceSide.loading, LegStep.notStarted), 7);
      expect(nextStatusId(ClearanceSide.loading, LegStep.started), 5);
    });

    test('offload: started at 10, done at 28; a vessel-to-vessel loading starts after the offload is done', () {
      expect(legStep(ClearanceSide.off, 'OFFLOAD UNDER PROCESS', statuses), LegStep.started);
      expect(legStep(ClearanceSide.off, 'UNLOADING DONE', statuses), LegStep.done);
      expect(nextStatusId(ClearanceSide.off, LegStep.notStarted), 10);
      expect(nextStatusId(ClearanceSide.off, LegStep.started), 28);
      expect(legStep(ClearanceSide.loading, 'UNLOADING DONE', statuses), LegStep.notStarted);
    });

    test('a status in words for a button', () {
      expect(statusWords(' LOADING  UNDER PROGRESS '), 'Loading under progress');
      expect(statusWords(''), '');
    });
  });
}
