import 'dart:io';

import 'package:dio/dio.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/features/daily_report/daily_report_api.dart';
import 'package:maleva/features/daily_report/daily_report_models.dart';

/// A report as Java's `DailyReportView` sends it (inside `Data1`).
Map<String, dynamic> reportJson({
  int? id = 7,
  String status = 'DRAFT',
  bool editable = true,
  bool podMissing = false,
  String? leaderComment,
  bool withTomorrow = true,
  bool allClear = false,
  bool problemsReady = true,
  List<Map<String, dynamic>> problems = const [],
  bool noProblems = true,
  bool canReply = false,
  String? workSummary = 'You created 2 jobs and completed 1.',
  String? leaderRating,
  bool ratingReady = true,
  bool fair = false,
  bool billing = false,
  List<Map<String, dynamic>>? workLog,
}) =>
    {
      'id': id,
      'employeeId': 13,
      'employeeName': 'LEKHA',
      'reportDate': '2026-11-17',
      'status': status,
      'dueAt': '2026-11-17T20:00:00',
      'late': false,
      'submittedAt': status == 'DRAFT' ? null : '2026-11-17T18:40:00',
      'seenAt': status == 'SEEN' ? '2026-11-17T20:00:00' : null,
      'seenByName': status == 'SEEN' ? 'PUVIYARASU' : null,
      'leaderComment': leaderComment,
      'editable': editable,
      'sqlReady': true,
      'followUpText': '',
      'remarksText': '',
      'copyText': 'EOD REPORT LEKHA 17/11',
      'addedJobsReady': true,
      'problemsReady': problemsReady,
      'problems': problems,
      'noProblems': noProblems,
      'canReply': canReply,
      'workSummary': workSummary,
      'leaderRating': leaderRating,
      'ratingReady': ratingReady,
      'followUpItems': [
        {'key': 'f1', 'text': 'Chase FUJI for landing note', 'saleOrderId': null, 'jobNo': null, 'done': null}
      ],
      'yesterdayFollowUp': {
        'text': 'Call RIO',
        'done': null,
        'items': [
          {'key': 'y1', 'text': 'Call RIO', 'saleOrderId': null, 'jobNo': null, 'done': allClear ? true : null}
        ],
        'doneCount': 0,
        'total': 1
      },
      'figures': {
        'enquiries': [
          {'key': 'e1', 'customer': 'daikin.com', 'subject': 'Rate for 2 pallets', 'kept': true, 'manual': false}
        ],
        'jobsCreated': {
          'count': 2,
          'jobs': [
            {'saleOrderId': 1, 'jobNo': 'MY002606601', 'vessel': 'WAN HAI 523', 'status': 'NEW', 'added': false},
            {'saleOrderId': 2, 'jobNo': 'MY002606602', 'added': false},
          ]
        },
        // Owner 2026-11-18 (fair): done = by the member, doneByOthers = a colleague (state DONE_OTHER).
        'onboardingToday': fair
            ? {
                'planned': 3,
                'done': 1,
                'doneByOthers': 1,
                'pending': 1,
                'jobs': [
                  {'saleOrderId': 31, 'jobNo': 'MY002606631', 'state': 'DONE', 'note': 'ETB 17/11 08:00'},
                  {
                    'saleOrderId': 32,
                    'jobNo': 'MY002606632',
                    'state': 'DONE_OTHER',
                    'note': 'ETB 17/11 10:00 · done by a colleague'
                  },
                  {'saleOrderId': 33, 'jobNo': 'MY002606633', 'state': 'PENDING', 'note': 'ETB 17/11 15:00'},
                ]
              }
            : {'planned': 1, 'done': 1, 'pending': 0, 'jobs': []},
        'collectionToday': fair
            ? {'planned': 2, 'done': 1, 'doneByOthers': 0, 'pending': 1, 'jobs': []}
            : {'planned': 0, 'done': 0, 'pending': 0, 'jobs': []},
        'pendingBilling': {'count': 0, 'jobs': []},
        'podPending': {'count': 1, 'jobs': []},
        'stuck': {'count': 0, 'jobs': []},
        'eodStatus': 'All good',
        'jobsCompleted': {'count': 1, 'jobs': []},
        // Owner 2026-11-18: the CS team's last step; absent on older reports.
        if (billing)
          'sentToBilling': {
            'count': 1,
            'jobs': [
              {
                'saleOrderId': 41,
                'jobNo': 'MY002606641',
                'note': 'WAITING FOR POD → WAITING FOR BILLING',
                'time': '2026-11-17T15:20:00',
                'added': false
              }
            ]
          },
        if (workLog != null) 'workLog': workLog,
        'lateToBilling': {'count': 0, 'jobs': []},
        'statusChanges': {'count': 3, 'jobs': []},
        'notChanged': {'count': 0, 'jobs': []},
        'addedJobs': [],
        'mail': {
          'ready': true,
          'windowFrom': '2026-11-17T06:00:00',
          'windowTo': '2026-11-17T20:00:00',
          'mailboxes': ['cs1@maleva.my'],
          'received': allClear ? 2 : 4,
          'replied': 2,
          'onTime': 1,
          'late': 1,
          'medianMinutes': 35.0,
          'mails': [
            {
              'key': 'm1',
              'domain': 'fujitrans.com',
              'customer': 'FUJI TRANS SDN BHD',
              'subject': '',
              'receivedAt': '2026-11-17T09:05:00',
              'state': 'WAITING',
            },
            {
              'key': 'm2',
              'domain': 'unknown.com',
              'subject': 'Rate please',
              'state': 'REPLIED',
              'minutes': 5,
              'onTime': true
            },
          ],
          'pending': {'count': 2, 'mails': []},
          'followUp': {'count': 1, 'mails': []},
          'promised': {'count': 0, 'mails': []},
          'promisesComplete': true,
          'note': null,
          if (fair) ...{
            'overnight': {
              'count': 2,
              'mails': [
                {
                  'key': 'n1',
                  'domain': 'daikin.com',
                  'customer': 'DAIKIN MALAYSIA',
                  'subject': 'Booking for Monday',
                  'receivedAt': '2026-11-16T22:10:00',
                  'state': 'REPLIED',
                  'repliedAt': '2026-11-17T08:20:00',
                  'minutes': 20,
                  'onTime': false,
                  'targetMinutes': 15,
                },
                {
                  'key': 'n2',
                  'domain': 'rio.com',
                  'customer': 'RIO LOGISTICS',
                  'subject': 'Urgent DO',
                  'receivedAt': '2026-11-17T05:30:00',
                  'state': 'WAITING',
                },
              ]
            },
            'overnightAnswered': 1,
          },
        },
        if (withTomorrow)
          'tomorrow': {
            'day': '2026-11-18',
            'onboarding': {
              'count': 1,
              'jobs': [
                {
                  'saleOrderId': 21,
                  'jobNo': 'MY002606621',
                  'vessel': 'KOTA LAYANG',
                  'port': 'PTP',
                  'note': 'ETB 18/11 08:00'
                }
              ]
            },
            'pickup': {
              'count': 2,
              'jobs': [
                {
                  'saleOrderId': 22,
                  'jobNo': 'MY002606622',
                  'state': 'PLANNED',
                  'note': 'Pickup 18/11 09:00 · Truck WXY 1234 · ALI · plan PL2611-0012'
                },
                {
                  'saleOrderId': 23,
                  'jobNo': 'MY002606623',
                  'state': 'NO_TRUCK',
                  'note': 'Pickup 18/11 14:00 · No truck in Planning yet'
                },
              ]
            },
            'delivery': {'count': 0, 'jobs': []},
            'noTruck': allClear ? 0 : 1,
          },
        'podChase': {
          'ready': true,
          'note': null,
          'count': 1,
          'today': 1,
          'asked': podMissing ? 0 : 1,
          'missing': podMissing ? 1 : 0,
          'mailComplete': true,
          'mailNote': null,
          'billingStatusId': 9,
          'overdueDays': 3,
          'jobs': [
            {
              'saleOrderId': 5,
              'jobNo': 'MY002606605',
              'vessel': 'KOTA',
              'customer': 'FUJI',
              'days': 0,
              'proof': podMissing ? null : 'MAIL',
              'mailAt': podMissing ? null : '2026-11-17T10:42:00',
              'proofs': [],
              'askedTimes': 0,
              'overdue': false,
              'needsProof': true,
              'movedAt': '2026-11-17T09:00:00'
            }
          ]
        },
      },
    };

DailyReport report(
        {String status = 'DRAFT',
        bool editable = true,
        bool podMissing = false,
        String? comment,
        bool withTomorrow = true,
        bool allClear = false,
        bool problemsReady = true,
        List<Map<String, dynamic>> problems = const [],
        bool noProblems = true,
        bool canReply = false,
        String? workSummary = 'You created 2 jobs and completed 1.',
        String? rating,
        bool ratingReady = true,
        bool fair = false,
        bool billing = false,
        List<Map<String, dynamic>>? workLog}) =>
    DailyReport.fromJava(reportJson(
        fair: fair,
        billing: billing,
        workLog: workLog,
        status: status,
        editable: editable,
        podMissing: podMissing,
        leaderComment: comment,
        withTomorrow: withTomorrow,
        allClear: allClear,
        problemsReady: problemsReady,
        problems: problems,
        noProblems: noProblems,
        canReply: canReply,
        workSummary: workSummary,
        leaderRating: rating,
        ratingReady: ratingReady));

/// One problem as Java's `Problem` sends it.
Map<String, dynamic> problemJson(String key, {String? reply}) => {
      'key': key,
      'kind': 'DRIVER',
      'about': 'driver ALI',
      'saleOrderId': 5,
      'jobNo': 'MY002606605',
      'text': 'Driver did not pick up the phone',
      'reply': reply,
      'repliedBy': reply == null ? null : 'PUVIYARASU',
      'repliedAt': reply == null ? null : '2026-11-17T20:15:00',
    };

/// Overrides every API call the screens make, so no real Dio request (and no pending timer) is left.
class FakeDailyReportApi extends DailyReportApi {
  FakeDailyReportApi({DailyReport? mine, this.members = const [], this.submitError, DailyReport? viewed})
      : mine = mine ?? report(),
        viewed = viewed ?? report(status: 'SUBMITTED', editable: false),
        super(Dio());

  /// What `GET /{id}` returns.
  DailyReport viewed;
  final replies = <(int, String, String)>[];

  DailyReport mine;
  List<DrTeamMember> members;
  String? submitError;

  final saved = <Map<String, dynamic>>[];
  final submitted = <Map<String, dynamic>>[];
  final proofs = <(int, String)>[];
  final seenCalls = <(int, String, String?)>[];
  final trendCalls = <(int?, String, String)>[];
  int teamCalls = 0;

  /// The trend answer has `sentToBilling` (owner 2026-11-18).
  bool trendBilling = false;

  @override
  Future<DailyReport> me(String date) async => mine;

  @override
  Future<DailyReport> save(Map<String, dynamic> body) async {
    saved.add(body);
    return mine;
  }

  @override
  Future<DailyReport> refresh(String date) async => mine;

  @override
  Future<DailyReport> submit(Map<String, dynamic> body) async {
    if (submitError != null) throw ApiFailure(submitError!, statusCode: 400);
    submitted.add(body);
    return mine = report(status: 'SUBMITTED');
  }

  @override
  Future<DrTeamDay> team(String date) async {
    teamCalls++;
    return DrTeamDay(date: date, members: members);
  }

  @override
  Future<List<DrHistoryRow>> history({int? employeeId, required String from, required String to}) async =>
      const [DrHistoryRow(id: 3, reportDate: '2026-11-16', status: 'SEEN', eodStatus: 'Done')];

  @override
  Future<List<DrJob>> jobSearch(String q) async => const [DrJob(saleOrderId: 9, jobNo: 'MY002606609')];

  final picks = <(String, String)>[];

  @override
  Future<List<DrPick>> pick(String kind, String q) async {
    picks.add((kind, q));
    const all = {
      'DRIVER': [DrPick(id: 41, name: 'ALI BIN AHMAD'), DrPick(id: 42, name: 'MUTHU')],
      'TRUCK': [DrPick(id: 51, name: 'WXY 1234')],
    };
    return [
      for (final p in all[kind] ?? const <DrPick>[])
        if (p.name.toLowerCase().contains(q.trim().toLowerCase())) p
    ];
  }

  @override
  Future<DailyReport> podProof(
      {required String date, required int saleOrderId, required String kind, required File file}) async {
    proofs.add((saleOrderId, kind));
    return mine = report();
  }

  @override
  Future<DailyReport> byId(int id) async => viewed;

  @override
  Future<DailyReport> replyProblem(int id, String key, String reply) async {
    replies.add((id, key, reply));
    return viewed = report(
        status: 'SUBMITTED',
        editable: false,
        canReply: true,
        noProblems: false,
        problems: [problemJson(key, reply: reply)]);
  }

  @override
  Future<DailyReport> seen(int id, String comment, {String? rating}) async {
    seenCalls.add((id, comment, rating));
    return report(status: 'SEEN', editable: false, comment: comment, rating: rating);
  }

  @override
  Future<DrTrend> trend({int? employeeId, required String from, required String to}) async {
    trendCalls.add((employeeId, from, to));
    return DrTrend.fromJava(trendJson(employeeId: employeeId ?? 13, from: from, to: to, billing: trendBilling));
  }
}

/// A trend as Java's `Trend` sends it (inside `Data1`).
Map<String, dynamic> trendJson(
        {int employeeId = 13, String from = '2026-11-16', String to = '2026-11-18', bool billing = false}) =>
    {
      'employeeId': employeeId,
      'employeeName': 'LEKHA',
      'from': from,
      'to': to,
      'totals': {
        'daysExpected': 20,
        'daysSent': 18,
        'daysLate': 2,
        'daysOnLeave': 1,
        'daysMissing': 1,
        'jobsCreated': 54,
        'jobsCompleted': 41,
        'mailNeeded': 120,
        'mailReplied': 104,
        'mailOnTime': 78,
        'notReplied': 16,
        'podMissing': 3,
        'lateToBilling': 2,
        'problems': 6,
        if (billing) 'sentToBilling': 37,
      },
      'days': [
        {
          'date': '2026-11-16',
          'status': 'SENT',
          'jobsCreated': 3,
          'jobsCompleted': 2,
          'mailNeeded': 7,
          'notReplied': 1,
          'podMissing': 0,
          'lateToBilling': 0,
          'problems': 1,
          'rating': 'GOOD',
          if (billing) 'sentToBilling': 2,
        },
        {'date': '2026-11-17', 'status': 'ON_LEAVE'},
        {'date': '2026-11-18', 'status': 'MISSING'},
      ],
      'problemKinds': {'DRIVER': 4, 'TRUCK': 2, 'CUSTOMER': 0},
      'problemPeople': [
        {'name': 'ALI BIN AHMAD', 'count': 3}
      ],
      'ratings': {'GOOD': 2, 'NEEDS_WORK': 1, 'OK': 0},
    };

/// A work log row as Java's `WorkLogEntry` sends it.
Map<String, dynamic> workLogJson(String? time, String kind, String text, {String? jobNo}) => {
      'time': time,
      'kind': kind,
      'text': text,
      'saleOrderId': jobNo == null ? null : 1,
      'jobNo': jobNo,
    };
