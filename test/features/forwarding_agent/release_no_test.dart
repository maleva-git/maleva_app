import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/rti/rti_api.dart';
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/view/fw_clearance_strip.dart';

void main() {
  group('C3 release no on the stop card', () {
    test('only forwarding stops get the button', () {
      expect(isForwardingStop('SEAL'), isTrue);
      expect(isForwardingStop('BREAK_SEAL'), isTrue);
      expect(isForwardingStop('SEAL,BREAK_SEAL'), isTrue);
      expect(isForwardingStop('K2 Clearance'), isTrue);
      expect(isForwardingStop('PICKUP'), isFalse);
      expect(isForwardingStop(''), isFalse);
    });

    test('reads the Java stop job as it is', () {
      final job = StopJob.fromJava({
        'jobId': 22469,
        'jobNo': 'MY002605950',
        'customer': 'ACS',
        'leg': 2,
        'formType': 'K8',
        'releaseNo': null,
      });
      expect(job.jobId, 22469);
      expect(job.leg, 2);
      expect(job.releaseNo, isNull);
      expect(StopJob.fromJava({}).leg, 1);
    });
  });

  group('fw2 release no on a clearance FW job typed by hand', () {
    test('reads the Java clearance stop as it is', () {
      final stop = FwClearanceStop.fromJava({
        'stopId': 31,
        'fwJobId': 7,
        'fwJobNo': 'FW2611-0004',
        'day': '2026-11-02',
        'place': 'BUKIT KAYU HITAM',
        'activityType': 'K2 Clearance',
        'employeeId': 41,
        'agentName': 'KEVIN',
        'jobs': 3,
        'released': 1,
      });
      expect(stop.stopId, 31);
      expect(stop.fwJobNo, 'FW2611-0004');
      expect(stop.allReleased, isFalse);
      expect(FwClearanceStop.fromJava({'jobs': 2, 'released': 2}).allReleased, isTrue);
      expect(FwClearanceStop.fromJava({}).allReleased, isFalse);
    });

    test('shows the stop day as dd/MM', () {
      expect(releaseDayText('2026-11-02'), '02/11');
      expect(releaseDayText(null), '');
    });
  });

  group('fw2 seal no on the stop card', () {
    test('seal, break seal and seal-and-break stops get the button', () {
      expect(isSealStop('SEAL'), isTrue);
      expect(isSealStop('BREAK_SEAL'), isTrue);
      expect(isSealStop('SEAL_AND_BREAK'), isTrue);
      expect(isSealStop('SEAL,BREAK_SEAL'), isTrue);
      expect(isSealStop('K8 Clearance'), isFalse);
      expect(isSealStop(''), isFalse);
    });

    test('reads the Java seal view as it is', () {
      final seal = StopSeal.fromJava({
        'stopId': 9,
        'kind': 'BREAK',
        'sealNo': null,
        'matches': null,
        'expected': ['RMC 1', 'RMC 2'],
      });
      expect(seal.isBreak, isTrue);
      expect(seal.expected, ['RMC 1', 'RMC 2']);
      expect(seal.matches, isNull);
      final sealed = StopSeal.fromJava({'stopId': 8, 'kind': 'SEAL', 'sealNo': 'RMC 1'});
      expect(sealed.isBreak, isFalse);
      expect(sealed.sealNo, 'RMC 1');
      expect(sealed.expected, isEmpty);
      expect(StopSeal.fromJava({'kind': 'BREAK', 'matches': false}).matches, isFalse);
    });
  });

  group('release no before COMPLETED on a K clearance stop', () {
    test('only K clearance stops are held back', () {
      expect(releaseNeededBeforeDone('K2 Clearance'), isTrue);
      expect(releaseNeededBeforeDone('k1 clearance'), isTrue);
      expect(releaseNeededBeforeDone('SEAL'), isFalse);
      expect(releaseNeededBeforeDone('BREAK_SEAL'), isFalse);
      expect(releaseNeededBeforeDone(''), isFalse);
    });

    test('lists the jobs still without a release no', () {
      final jobs = [
        StopJob.fromJava({'jobId': 1, 'jobNo': 'MY001', 'leg': 1, 'releaseNo': 'REL-1'}),
        StopJob.fromJava({'jobId': 2, 'jobNo': 'MY002', 'leg': 1, 'releaseNo': ' '}),
        StopJob.fromJava({'jobId': 3, 'leg': 1}),
      ];
      expect(missingRelease(jobs), ['MY002', '3']);
      expect(missingRelease(jobs.sublist(0, 1)), isEmpty);
    });
  });

  test('two or three K8 on one job: one row and one release no per K8 leg (owner 2026-11-02)', () {
    const jobs = [
      StopJob(jobId: 1, jobNo: 'MY001', leg: 1, formType: 'K8', releaseNo: 'R1'),
      StopJob(jobId: 1, jobNo: 'MY001', leg: 3, formType: 'K8'),
      StopJob(jobId: 2, jobNo: 'MY002', leg: 1, formType: 'K8'),
    ];
    expect(releaseRowLabel(jobs[0], jobs), 'MY001 (no SMK no yet)  ·  K8 (leg 1)');
    expect(releaseRowLabel(jobs[2], jobs), 'MY002 (no SMK no yet)  ·  K8');
    expect(missingRelease(jobs), ['MY001 (leg 3)', 'MY002']);
  });

  test('reads the server release check (owner 2026-11-02: break seal waits when the RTI has no K clearance stop)', () {
    final c = ReleaseCheck.fromJava({'needed': true, 'missing': ['MY001 (leg 3)', 'MY002']});
    expect(c.needed, isTrue);
    expect(c.missing, ['MY001 (leg 3)', 'MY002']);
    expect(ReleaseCheck.fromJava({}).needed, isFalse);
  });

  group('SMK no from the FW job (owner 2026-11-03)', () {
    test('the row shows the SMK no, not the job no; the job no until the SMK no is typed', () {
      final jobs = [
        StopJob.fromJava({'jobId': 1, 'jobNo': 'MY001', 'leg': 1, 'formType': 'K8', 'smkNo': ' J25210100456 ', 'fwJobNo': 'FW2611-0003'}),
        StopJob.fromJava({'jobId': 2, 'jobNo': 'MY002', 'leg': 1, 'formType': 'K8', 'smkNo': ''}),
      ];
      expect(jobs[0].fwJobNo, 'FW2611-0003');
      expect(releaseRowLabel(jobs[0], jobs), 'SMK J25210100456  ·  K8');
      expect(releaseRowLabel(jobs[1], jobs), 'MY002 (no SMK no yet)  ·  K8');
      expect(missingRelease(jobs), ['J25210100456', 'MY002']);
    });
  });
}
