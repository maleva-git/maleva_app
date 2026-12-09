import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/theme/status_tone.dart';
import 'package:maleva/core/utils/json_read.dart';
import 'package:maleva/features/daily_report/daily_report_logic.dart';
import 'package:maleva/features/daily_report/daily_report_models.dart';

import 'fake_daily_report_api.dart';

void main() {
  test('reads the Java answer from Data1 as it is', () {
    final body = {'IsSuccess': true, 'StatusCode': 200, 'Message': null, 'Data1': reportJson()};
    final r = DailyReport.fromJava(JsonRead.map(JavaResponse.data(body)));
    expect(r.employeeName, 'LEKHA');
    expect(r.figures!.jobsCreated.count, 2);
    expect(r.figures!.jobsCreated.jobs.first.jobNo, 'MY002606601');
    expect(r.figures!.mail!.received, 4);
    expect(r.figures!.podChase!.jobs.single.needsProof, isTrue);
    expect(r.followUpItems!.single.text, 'Chase FUJI for landing note');
    expect(yesterdayItems(r.yesterdayFollowUp).single.key, 'y1');
  });

  test('report day is yesterday until 06:00 Malaysia time', () {
    // 05:59 MYT on 17 Nov = 21:59 UTC on 16 Nov
    expect(reportDay(DateTime.utc(2026, 11, 16, 21, 59)), '2026-11-16');
    // 06:00 MYT on 17 Nov = 22:00 UTC on 16 Nov
    expect(reportDay(DateTime.utc(2026, 11, 16, 22, 0)), '2026-11-17');
  });

  test('a draft is late after the due time', () {
    final r = report();
    expect(isLate(r, DateTime.utc(2026, 11, 17, 11, 59)), isFalse); // 19:59 MYT
    expect(isLate(r, DateTime.utc(2026, 11, 17, 12, 1)), isTrue); // 20:01 MYT
  });

  test('POD proof missing blocks submit and shows in needs attention', () {
    final missing = report(podMissing: true);
    expect(podProofMissing(missing.figures).length, 1);
    expect(podBlockedMessage(1), '1 job moved to WAITING FOR POD today needs POD proof');
    expect(attentionItems(missing).firstWhere((a) => a.key == 'podMissing').value, 1);
    expect(podProofMissing(report().figures), isEmpty);
    expect(proofLabel(report().figures!.podChase!.jobs.single), 'Asked by mail at 10:42');
  });

  test('save body matches the web SaveRequest', () {
    var d = draftFrom(report());
    d = withFollowUp(d, '  Book truck  ');
    d = d.copyWith(yesterdayDone: {'y1': false}, remarksText: 'ok');
    d = withAddedJob(d, 'pendingBilling', const DrJob(saleOrderId: 9, jobNo: 'MY9'));
    final body = saveBody('2026-11-17', d);
    expect(body['date'], '2026-11-17');
    expect(body['remarksText'], 'ok');
    expect(body['yesterdayFollowUpDone'], isNull);
    expect((body['followUpItems'] as List).map((e) => e['text']), ['Chase FUJI for landing note', 'Book truck']);
    expect(body['yesterdayDone'], [
      {'key': 'y1', 'done': false}
    ]);
    expect(body['addedJobs'], [
      {'line': 'pendingBilling', 'saleOrderId': 9}
    ]);
    expect((body['enquiries'] as List).single['kept'], isTrue);
    expect(sameDraft(draftFrom(report()), draftFrom(report())), isTrue);
  });

  test('carry over copies a not-done item once', () {
    final item = yesterdayItems(report().yesterdayFollowUp).single;
    final once = carryOver(draftFrom(report()), item);
    expect(once.followUpItems.length, 2);
    expect(carryOver(once, item).followUpItems.length, 2);
  });

  test('to read counts submitted and late reports not yet seen', () {
    const members = [
      DrTeamMember(employeeId: 1, employeeName: 'A', status: 'SUBMITTED', reportId: 1),
      DrTeamMember(employeeId: 2, employeeName: 'B', status: 'LATE', reportId: 2),
      DrTeamMember(employeeId: 3, employeeName: 'C', status: 'SEEN', reportId: 3),
      DrTeamMember(employeeId: 4, employeeName: 'D', status: 'MISSING'),
    ];
    expect(toRead(members), 2);
  });

  test('owner 2026-11-18: the whole mailbox line, one status per mail, older reports without the line', () {
    final m = DrMailFigures.fromJava({
      'ready': true,
      'received': 6,
      'replied': 3,
      'onTime': 0,
      'late': 3,
      'medianMinutes': 34,
      'mails': [
        {'key': 'a', 'domain': 'riolog.com', 'state': 'REPLIED', 'minutes': 357, 'onTime': false, 'targetMinutes': 15},
        {'key': 'b', 'domain': 'x.com', 'state': 'REPLIED', 'minutes': 10, 'onTime': true, 'targetMinutes': 15},
        {'key': 'c', 'domain': 'gmail.com', 'state': 'WAITING'},
      ],
      'pending': {'count': 0, 'mails': []},
      'followUp': {'count': 0, 'mails': []},
      'promised': {'count': 0, 'mails': []},
      'inMailbox': 66,
      'notYours': {
        'count': 6,
        'mails': [
          {
            'key': 'y',
            'domain': 'legerogroup.com',
            'state': 'WAITING',
            'handledBy': 'puvi@maleva.com.my',
            'repliedAt': '2026-11-17T10:12:00'
          },
        ],
      },
      'autoOrInternal': 54,
      'internal': 52,
      'auto': 2,
    });
    final counts = {for (final r in drMailCounts(m)!) r.key: r};
    expect(counts['all']!.value, 66);
    expect(counts['customer']!.value, 12);
    expect(counts['yours']!.value, 6);
    expect(counts['replied']!.value, 3);
    expect(counts['replied']!.note, '0 on time · 3 late · median 34 min');
    expect(counts['waiting']!.value, 3);
    expect(counts['waiting']!.alert, isTrue);
    expect(counts['answered']!.value, 1);
    expect(counts['colleague']!.value, 5);
    expect(drHandledText(m.notYours!.mails.single), 'answered by puvi@maleva.com.my at 10:12');
    expect(counts['internal']!.label, 'Internal (Maleva staff)');
    expect(counts['internal']!.value, 52);
    expect(counts['auto']!.value, 2);
    expect(drNeededLine(m), '3 replied (0 on time, 3 late, median 34 min) · 3 not replied yet');
    expect(drMailStatus(m.mails[0]).$1, 'Replied late · 357 min (target 15)');
    expect(drMailStatus(m.mails[1]).$1, 'Replied on time · 10 min');
    expect(drMailStatus(m.mails[2]).$1, 'Not replied yet');

    final old = DrMailFigures.fromJava({'ready': true, 'received': 1, 'mails': []});
    expect(drMailCounts(old), isNull);
    expect(old.notYours, isNull);
  });

  test('owner 2026-11-18: reads Tomorrow, the mail customer and team numbers; older reports have none', () {
    final f = report().figures!;
    final t = f.tomorrow!;
    expect(t.day, '2026-11-18');
    expect(t.total, 3);
    expect(t.noTruck, 1);
    expect(t.pickup.jobs.last.state, 'NO_TRUCK');
    expect(f.mail!.mails.first.customer, 'FUJI TRANS SDN BHD');
    expect(f.mail!.mails.last.customer, isNull);
    expect(report(withTomorrow: false).figures!.tomorrow, isNull);

    final m = DrTeamMember.fromJava({
      'employeeId': 1,
      'employeeName': 'A',
      'status': 'SUBMITTED',
      'numbers': {
        'jobsCreated': 3,
        'jobsCompleted': 1,
        'notReplied': 2,
        'podMissing': null,
        'lateToBilling': 0,
        'notChanged': 4,
        'tomorrowNoTruck': 1
      },
    });
    expect(m.numbers!.jobsCreated, 3);
    expect(m.numbers!.notReplied, 2);
    expect(m.numbers!.podMissing, isNull);
    expect(teamProblems(m.numbers), 3);
    expect(DrTeamMember.fromJava({'employeeId': 2, 'employeeName': 'B', 'status': 'MISSING'}).numbers, isNull);
  });

  test('needs attention lists only the numbers above 0', () {
    final items = {for (final a in attentionItems(report(podMissing: true))) a.key: a};
    expect(items.keys, ['notReplied', 'podMissing', 'noTruck', 'yesterday']);
    expect(items['notReplied']!.value, 2);
    expect(items['noTruck']!.section, 'tomorrow');
    // ticking yesterday's item done takes it off
    expect(attentionItems(report(), {'y1': true}).map((a) => a.key), isNot(contains('yesterday')));
    expect(attentionItems(report(allClear: true)), isEmpty);
  });

  test('owner 2026-11-18: status changes are for information only, never in needs attention', () {
    expect(lineInfo['statusChanges'], contains('Shown for information, not counted for performance'));
    expect(lineInfo.containsKey('mailFollowUp'), isFalse);
    final keys = attentionItems(report(podMissing: true)).map((a) => a.key);
    expect(keys, isNot(contains('statusChanges')));
    expect(dayShort('2026-11-19'), '19/11');
    expect(noTruckLine(2), '2 pickups/deliveries have no truck in Planning yet');
  });

  test('owner 2026-11-18: leader rating is read; labels and tones', () {
    final r = report(status: 'SEEN', rating: 'needs_work');
    expect(r.leaderRating, 'NEEDS_WORK');
    expect(r.ratingReady, isTrue);
    expect(DailyReport.fromJava({...reportJson()}..remove('ratingReady')).ratingReady, isFalse);
    expect(ratingLabel('NEEDS_WORK'), 'Needs work');
    expect(ratingTone('GOOD'), StatusTone.success);
    expect(ratingTone('OK'), StatusTone.neutral);
    expect(ratingTone('NEEDS_WORK'), StatusTone.warning);
    final m = DrTeamMember.fromJava({'employeeId': 2, 'employeeName': 'B', 'status': 'SEEN', 'leaderRating': 'GOOD'});
    expect(m.leaderRating, 'GOOD');
  });

  test('owner 2026-11-18: on leave is calm and never sorted as a problem', () {
    const members = [
      DrTeamMember(employeeId: 1, employeeName: 'Amy', status: 'ON_LEAVE'),
      DrTeamMember(employeeId: 2, employeeName: 'Bob', status: 'SUBMITTED', numbers: DrTeamNumbers(notReplied: 1)),
      DrTeamMember(employeeId: 3, employeeName: 'Cat', status: 'SUBMITTED', numbers: DrTeamNumbers()),
    ];
    expect(memberProblems(members.first), 0);
    expect(sortTeam(members).map((m) => m.employeeName), ['Bob', 'Amy', 'Cat']);
    expect(statusLabel['ON_LEAVE'], 'On leave');
    expect(toRead(members), 0);
  });

  test('owner 2026-11-18: trend read from Java, ranges and plain words', () {
    final body = {'IsSuccess': true, 'StatusCode': 200, 'Data1': trendJson()};
    final t = DrTrend.fromJava(JsonRead.map(JavaResponse.data(body)));
    expect(t.days.length, 3);
    expect(t.days.first.rating, 'GOOD');
    expect(t.days[1].jobsCreated, isNull);
    expect(t.problemPeople.single.name, 'ALI BIN AHMAD');
    expect(trendTotalLines(t.totals), [
      'Sent 18 of 20 working days · 2 late · 1 on leave · 1 missing',
      'Jobs: 54 created, 41 completed',
      'Customer mails: 120 needed reply, 104 replied (78 on time), 16 not replied',
      'POD proof missing: 3 · Late to billing: 2',
      'Problems: 6',
    ]);
    expect(trendTotalLines(const DrTrendTotals(daysExpected: 1, daysSent: 1)).first, 'Sent 1 of 1 working day');
    expect(trendProblemKinds(t.problemKinds), [('Driver', 4), ('Truck', 2)]);
    expect(trendDayLines(t.days.first), contains("Leader's rating: Good"));
    expect(trendDayLines(t.days[1]), isEmpty);

    // Wednesday 18 Nov 2026: week from Monday 16; a Sunday belongs to the week before it
    expect(weekRange('2026-11-18'), (from: '2026-11-16', to: '2026-11-18'));
    expect(weekRange('2026-11-22'), (from: '2026-11-16', to: '2026-11-22'));
    expect(weekRange('2026-11-16'), (from: '2026-11-16', to: '2026-11-16'));
    expect(monthRange('2026-11-18'), (from: '2026-11-01', to: '2026-11-18'));

    expect(trendDayTone('SEEN'), StatusTone.success);
    expect(trendDayTone('LATE'), StatusTone.warning);
    expect(trendDayTone('DRAFT'), StatusTone.danger);
    expect(trendDayTone('MISSING'), StatusTone.danger);
    expect(trendDayTone('ON_LEAVE'), StatusTone.info);
    expect(trendDayTone('UPCOMING'), StatusTone.neutral);
  });

  test('team order: problems first, then name', () {
    const members = [
      DrTeamMember(employeeId: 1, employeeName: 'zara', status: 'SUBMITTED', numbers: DrTeamNumbers()),
      DrTeamMember(employeeId: 2, employeeName: 'Amy', status: 'MISSING'),
      DrTeamMember(employeeId: 3, employeeName: 'Bob', status: 'SUBMITTED', numbers: DrTeamNumbers(podMissing: 2)),
      DrTeamMember(employeeId: 4, employeeName: 'Cat', status: 'SUBMITTED', numbers: DrTeamNumbers(notReplied: 5)),
    ];
    expect(sortTeam(members).map((m) => m.employeeName), ['Cat', 'Bob', 'Amy', 'zara']);
  });

  test('owner 2026-11-18: problems today are read, sent and checked as the server does', () {
    final r = report(noProblems: false, problems: [problemJson('p1'), problemJson('p2', reply: 'Noted')]);
    expect(r.problemsReady, isTrue);
    expect(r.problems.first.jobNo, 'MY002606605');
    expect(r.workSummary, 'You created 2 jobs and completed 1.');
    expect(problemsOpen(r.problems), 1);
    expect(problemReplyLine(r.problems[1]), 'Leader: Noted — PUVIYARASU, 20:15');
    expect(problemKindLabel('AGENT'), 'Agent / vendor');

    // an older server: no problems part, nothing sent
    final old = DailyReport.fromJava({...reportJson()}
      ..remove('problemsReady')
      ..remove('workSummary'));
    expect(old.problemsReady, isFalse);
    expect(old.workSummary, isNull);
    expect(saveBody('2026-11-17', draftFrom(old))['problems'], isNull);
    expect(saveBody('2026-11-17', draftFrom(old))['noProblems'], isNull);

    var d = draftFrom(report(noProblems: false));
    expect(problemsUnanswered(d), isTrue);
    expect(withProblem(d, kind: 'TRUCK', text: '   '), same(d));
    d = d.copyWith(noProblems: true);
    expect(problemsUnanswered(d), isFalse);
    d = withProblem(d,
        kind: 'BAD', about: ' truck WXY 1234 ', text: ' Truck broke down ', saleOrderId: 9, jobNo: 'MY9');
    expect(d.noProblems, isFalse);
    final body = saveBody('2026-11-17', d);
    expect(body['problems'], [
      {
        'key': d.problems.single.key,
        'kind': 'OTHER',
        'about': 'truck WXY 1234',
        'refId': null,
        'saleOrderId': 9,
        'text': 'Truck broke down'
      }
    ]);
    expect(body['noProblems'], isFalse);
    expect(withoutProblem(d, d.problems.single.key).problems, isEmpty);
  });

  test('owner 2026-11-18: needs attention for problems - leader open ones, member not answered', () {
    final leader =
        report(canReply: true, noProblems: false, problems: [problemJson('p1'), problemJson('p2', reply: 'ok')]);
    final item = attentionItems(leader).firstWhere((a) => a.key == 'problemsOpen');
    expect(item.label, 'Problems reported');
    expect(item.value, 1);
    expect(item.section, 'problems');

    final member = report(noProblems: false);
    expect(attentionItems(member).map((a) => a.key), contains('problemsUnanswered'));
    final ticked = draftFrom(member).copyWith(noProblems: true);
    expect(attentionItems(member, null, ticked).map((a) => a.key), isNot(contains('problemsUnanswered')));
    expect(attentionItems(report(problemsReady: false, noProblems: false)).map((a) => a.key),
        isNot(contains('problemsUnanswered')));
  });

  test('team order counts open problems', () {
    const members = [
      DrTeamMember(employeeId: 1, employeeName: 'Amy', status: 'SUBMITTED', numbers: DrTeamNumbers(notReplied: 1)),
      DrTeamMember(
          employeeId: 2,
          employeeName: 'Bob',
          status: 'SUBMITTED',
          numbers: DrTeamNumbers(),
          problems: 3,
          problemsOpen: 2),
    ];
    expect(sortTeam(members).map((m) => m.employeeName), ['Bob', 'Amy']);
    final m = DrTeamMember.fromJava(
        {'employeeId': 2, 'employeeName': 'B', 'status': 'SUBMITTED', 'problems': 2, 'problemsOpen': 1});
    expect((m.problems, m.problemsOpen), (2, 1));
  });

  test('owner 2026-11-18 fair data: done by colleague, last night mails', () {
    final r = report(fair: true);
    final f = r.figures!;
    expect(f.onboardingToday.doneByOthers, 1);
    expect(planValue(f.onboardingToday), '3 · done 1 · by colleague 1 · pending 1');
    expect(planValue(f.collectionToday), '2 · done 1 · pending 1');
    expect(planValue(report().figures!.onboardingToday), '1 · done 1 · pending 0');
    expect(report().figures!.onboardingToday.doneByOthers, isNull);
    final other = f.onboardingToday.jobs.firstWhere((j) => j.state == 'DONE_OTHER');
    expect(jobNote(other), 'Done by colleague · ETB 17/11 10:00');
    expect(addableLines['onboardingToday'], 'Onboarding planned today');

    final mail = f.mail!;
    expect(mail.overnight!.count, 2);
    expect(mail.overnightAnswered, 1);
    expect(overnightLine(mail), '2 · 1 answered today');
    expect(overnightNotReplied(f), 1);
    final item = attentionItems(r).firstWhere((a) => a.key == 'overnightNotReplied');
    expect(item.label, "Last night's mails not replied");
    expect(item.section, 'mail');
    // older reports: no overnight, nothing shown
    expect(report().figures!.mail!.overnight, isNull);
    expect(attentionItems(report()).map((a) => a.key), isNot(contains('overnightNotReplied')));
  });

  test('owner 2026-11-18: sent to billing, work log, team and trend numbers; older answers keep completed', () {
    final r = DailyReport.fromJava(reportJson(billing: true, workLog: [
      workLogJson('2026-11-17T09:05:00', 'JOB_CREATED', 'Created job', jobNo: 'MY002606601'),
      workLogJson(null, 'pod_proof', 'POD proof added'),
    ]));
    final f = r.figures!;
    expect(f.sentToBilling!.count, 1);
    expect(f.sentToBilling!.jobs.single.note, 'WAITING FOR POD → WAITING FOR BILLING');
    expect(f.sentToBilling!.jobs.single.time, '2026-11-17T15:20:00');
    expect(f.workLog!.length, 2);
    expect(f.workLog!.first.jobNo, 'MY002606601');
    expect(f.workLog![1].kind, 'POD_PROOF');
    expect(workLogTime(f.workLog!.first.time), '09:05');
    expect(workLogTime(f.workLog![1].time), '--:--');
    expect(workLogKindLabel('JOB_CREATED'), 'Job');
    expect(workLogKindLabel('MAIL_REPLY'), 'Mail');
    expect(workLogKindLabel('FORWARDING'), 'Forwarding');
    expect(lineInfo['sentToBilling'], contains("the CS team's last step"));

    final old = DailyReport.fromJava(reportJson()).figures!;
    expect(old.sentToBilling, isNull);
    expect(old.workLog, isNull);
    expect(DailyReport.fromJava(reportJson(workLog: [])).figures!.workLog, isEmpty);

    final m = DrTeamMember.fromJava({
      'employeeId': 1,
      'employeeName': 'A',
      'status': 'SUBMITTED',
      'numbers': {'jobsCreated': 3, 'jobsCompleted': 0, 'sentToBilling': 4, 'lateToBilling': 0, 'notChanged': 0},
    });
    expect(m.numbers!.sentToBilling, 4);
    expect(DrTeamNumbers.fromJava(const {'jobsCreated': 1, 'jobsCompleted': 1, 'sentToBilling': null}).sentToBilling,
        isNull);

    final t = DrTrend.fromJava(trendJson(billing: true));
    expect(t.totals.sentToBilling, 37);
    expect(trendTotalLines(t.totals)[1], 'Jobs: 54 created, 37 sent to billing');
    expect(t.days.first.sentToBilling, 2);
    expect(trendDayLines(t.days.first), contains('2 sent to billing'));
    expect(trendDayLines(t.days.first), isNot(contains('Jobs completed 2')));
    final oldTrend = DrTrend.fromJava(trendJson());
    expect(oldTrend.totals.sentToBilling, isNull);
    expect(trendTotalLines(oldTrend.totals)[1], 'Jobs: 54 created, 41 completed');
    expect(trendDayLines(oldTrend.days.first), contains('Jobs completed 2'));
  });

  test('summary of the day (owner 2026-11-29): read, sent only once rp1-07 is run, cut to the limit', () {
    final on = DailyReport.fromJava({
      'employeeId': 1, 'employeeName': 'A', 'reportDate': '2026-11-29', 'dueAt': '',
      'summaryText': 'Busy day', 'summaryReady': true,
    });
    final draft = draftFrom(on);
    expect(draft.summaryText, 'Busy day');
    expect(saveBody('2026-11-29', draft)['summaryText'], 'Busy day');
    expect((saveBody('2026-11-29', draft.copyWith(summaryText: 'x' * (summaryMax + 5)))['summaryText'] as String).length,
        summaryMax);
    final off = DailyReport.fromJava({'employeeId': 1, 'employeeName': 'A', 'reportDate': '2026-11-29', 'dueAt': ''});
    expect(saveBody('2026-11-29', draftFrom(off))['summaryText'], isNull);
  });
}
