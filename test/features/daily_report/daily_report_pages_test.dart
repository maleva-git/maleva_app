import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/features/daily_report/daily_report_entry.dart';
import 'package:maleva/features/daily_report/daily_report_view_page.dart';
import 'package:maleva/features/daily_report/daily_report_models.dart';
import 'package:maleva/features/daily_report/my_daily_report_page.dart';
import 'package:maleva/features/daily_report/team_daily_reports_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_daily_report_api.dart';

void main() {
  String? clipboard;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'Username': 'lekha', 'role_id': 300});
    AppGlobals.storagenew = await SharedPreferences.getInstance();
    await AppPreferences.init();
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String?;
      return null;
    });
  });

  void tallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> openMine(WidgetTester tester, FakeDailyReportApi api,
      {Future<File?> Function(ImageSource)? pick}) async {
    tallScreen(tester);
    await tester.pumpWidget(
        MaterialApp(home: MyDailyReportPage(api: api, today: '2026-11-17', pickPhoto: pick ?? (_) async => null)));
    await tester.pumpAndSettle();
  }

  testWidgets('My Daily Report shows the sections as on the web', (tester) async {
    await openMine(tester, FakeDailyReportApi());
    for (final text in [
      '17 Nov 2026',
      'Enquiries',
      "Today's jobs",
      'Billing and POD',
      'Mail (06:00-20:00)',
      'Not changed',
      'ALL CHANGED',
      'Follow-up',
      'Other notes (optional)',
      'My trend',
      'Copy for WhatsApp',
      'Submit',
    ]) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    expect(find.textContaining('daikin.com'), findsOneWidget);
    expect(find.text('Asked by mail at 10:42'), findsOneWidget);

    // owner 2026-11-18: no EOD status line, no tiles, no mail Follow-up line, no Remarks title
    expect(find.text('All good'), findsNothing);
    expect(find.text('Needed your reply'), findsNothing);
    expect(find.text('Tomorrow jobs'), findsNothing);
    expect(find.text('Remarks'), findsNothing);
    await tester.tap(find.byKey(const Key('dr-show-all-lines')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Follow-up:'), findsNothing);
    expect(find.textContaining('Promised, no update:'), findsOneWidget);
    expect(find.textContaining('Status changes:'), findsOneWidget);
  });

  testWidgets('Submit is blocked while POD proof is missing', (tester) async {
    final api = FakeDailyReportApi(mine: report(podMissing: true));
    await openMine(tester, api);
    expect(find.textContaining('needs POD proof'), findsWidgets);
    await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
    await tester.pumpAndSettle();
    expect(api.submitted, isEmpty);
    expect(find.text('Submit the daily report'), findsNothing);
  });

  testWidgets('Submit sends the draft and shows the new status', (tester) async {
    final api = FakeDailyReportApi();
    await openMine(tester, api);
    await tester.enterText(find.byKey(const ValueKey('remarks-input')), 'Busy day');
    await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Submit').last);
    await tester.pumpAndSettle();
    expect(api.submitted.single['remarksText'], 'Busy day');
    expect(find.text('Report submitted'), findsOneWidget);
    expect(find.text('Submit again'), findsOneWidget);
  });

  testWidgets('a server refusal on Submit is shown', (tester) async {
    final api = FakeDailyReportApi(submitError: 'Your leader has seen this report; it can no longer be changed');
    await openMine(tester, api);
    await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Submit').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('it can no longer be changed'), findsOneWidget);
  });

  testWidgets('Copy for WhatsApp saves unsaved changes first and copies the server text', (tester) async {
    final api = FakeDailyReportApi();
    await openMine(tester, api);
    await tester.tap(find.text('Copy for WhatsApp'));
    await tester.pumpAndSettle();
    expect(clipboard, 'EOD REPORT LEKHA 17/11');
    expect(api.saved, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('follow-up-input')), 'Book truck');
    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pump();
    await tester.tap(find.text('Copy for WhatsApp'));
    await tester.pumpAndSettle();
    expect((api.saved.single['followUpItems'] as List).last['text'], 'Book truck');
  });

  testWidgets('Take photo uploads a POD proof of the kind chosen', (tester) async {
    final dir = Directory.systemTemp.createTempSync('dr_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/pod.jpg')..writeAsBytesSync(List.filled(100, 1));
    final sources = <ImageSource>[];
    final api = FakeDailyReportApi(mine: report(podMissing: true));
    await openMine(tester, api, pick: (s) async {
      sources.add(s);
      return file;
    });
    await tester.runAsync(() async {
      await tester.tap(find.text('Take photo'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('POD received (the POD itself)'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(sources, [ImageSource.camera]);
    expect(api.proofs, [(5, 'POD')]);
  });

  testWidgets('History lists past reports', (tester) async {
    await openMine(tester, FakeDailyReportApi());
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('16 Nov 2026'), findsOneWidget);
  });

  testWidgets('Team: members with status, open a report and mark it seen', (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi(members: const [
      DrTeamMember(employeeId: 13, employeeName: 'LEKHA', status: 'SUBMITTED', reportId: 7),
      DrTeamMember(employeeId: 14, employeeName: 'HELEN', status: 'MISSING'),
    ]);
    await tester.pumpWidget(MaterialApp(home: TeamDailyReportsPage(api: api, today: '2026-11-17')));
    await tester.pumpAndSettle();
    expect(find.text('1 to read'), findsOneWidget);
    expect(find.text('Missing'), findsOneWidget);

    await tester.tap(find.text('HELEN'));
    await tester.pumpAndSettle();
    expect(find.text('HELEN has no report for this day.'), findsOneWidget);

    await tester.tap(find.text('LEKHA'));
    await tester.pumpAndSettle();
    expect(find.text('Billing and POD'), findsOneWidget);
    expect(find.text('Take photo'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('leader-comment')), 'Good work');
    await tester.tap(find.widgetWithText(FilledButton, 'Mark as seen'));
    await tester.pumpAndSettle();
    expect(api.seenCalls, [(7, 'Good work', null)]);
    expect(find.text('Leader: Good work'), findsOneWidget);
  });

  testWidgets('the dashboard button shows Team only to a leader or Super Admin', (tester) async {
    Future<void> menu(int role, FakeDailyReportApi api) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(appBar: AppBar(actions: [DailyReportButton(api: api, roleId: role, key: UniqueKey())]))));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('daily-report-button')));
      await tester.pumpAndSettle();
    }

    await menu(300, FakeDailyReportApi());
    expect(find.text('My Daily Report'), findsOneWidget);
    expect(find.text('Team Daily Reports'), findsNothing);
    await tester.tapAt(const Offset(5, 500));
    await tester.pumpAndSettle();

    await menu(
        300, FakeDailyReportApi(members: const [DrTeamMember(employeeId: 1, employeeName: 'A', status: 'DRAFT')]));
    expect(find.text('Team Daily Reports'), findsOneWidget);
    await tester.tapAt(const Offset(5, 500));
    await tester.pumpAndSettle();

    final owner = FakeDailyReportApi();
    await menu(100, owner);
    expect(find.text('My Daily Report'), findsOneWidget);
    expect(find.text('Team Daily Reports'), findsOneWidget);
    expect(owner.teamCalls, 0);
  });

  testWidgets('owner 2026-11-18: needs attention, Tomorrow with no truck, zero lines hidden, mail customer',
      (tester) async {
    await openMine(tester, FakeDailyReportApi());
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('Mails not replied yet'), findsOneWidget);
    expect(find.text('Tomorrow: no truck yet'), findsOneWidget);
    expect(find.text("Yesterday's follow-ups not done"), findsOneWidget);
    expect(find.text('Late to billing'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dr-attention-noTruck')));
    await tester.pumpAndSettle();

    expect(find.text('Tomorrow (18/11)'), findsOneWidget);
    expect(find.text('1 pickup/delivery has no truck in Planning yet'), findsOneWidget);
    expect(find.textContaining('Delivery:'), findsNothing);
    await tester.tap(find.textContaining('Pickup:'));
    await tester.pumpAndSettle();
    expect(find.text('MY002606623'), findsOneWidget);
    expect(find.text('Pickup 18/11 14:00 · No truck in Planning yet'), findsOneWidget);
    expect(find.textContaining('Truck WXY 1234'), findsOneWidget);

    // zero lines hidden until Show all lines; section titles stay
    expect(find.textContaining('Pending billing:'), findsNothing);
    expect(find.text('Billing and POD'), findsOneWidget);
    await tester.tap(find.byKey(const Key('dr-show-all-lines')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pending billing:'), findsOneWidget);
    expect(find.textContaining('Delivery:'), findsOneWidget);

    // mail rows: customer name above the domain, no empty subject
    expect(find.text('FUJI TRANS SDN BHD'), findsOneWidget);
    expect(find.text('fujitrans.com'), findsOneWidget);
    expect(find.text('unknown.com'), findsOneWidget);
    expect(find.text('Rate please'), findsOneWidget);
  });

  testWidgets('All clear today when nothing needs attention', (tester) async {
    await openMine(tester, FakeDailyReportApi(mine: report(allClear: true)));
    expect(find.text('All clear today'), findsOneWidget);
    expect(find.text('Needs attention'), findsNothing);
  });

  testWidgets('Team: numbers per member, red first, No report yet', (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi(members: const [
      DrTeamMember(employeeId: 14, employeeName: 'HELEN', status: 'MISSING'),
      DrTeamMember(
          employeeId: 15,
          employeeName: 'ANU',
          status: 'SUBMITTED',
          reportId: 8,
          submittedAt: '2026-11-17T18:30:00',
          numbers: DrTeamNumbers(jobsCreated: 4, notReplied: 0, podMissing: 0, promised: 0, tomorrowNoTruck: 0)),
      DrTeamMember(
          employeeId: 13,
          employeeName: 'LEKHA',
          status: 'SUBMITTED',
          reportId: 7,
          numbers: DrTeamNumbers(jobsCreated: 2, notReplied: 3, podMissing: 1, tomorrowNoTruck: 2)),
    ]);
    await tester.pumpWidget(MaterialApp(home: TeamDailyReportsPage(api: api, today: '2026-11-17')));
    await tester.pumpAndSettle();
    final y = [
      for (final n in ['LEKHA', 'ANU', 'HELEN']) tester.getTopLeft(find.text(n)).dy
    ];
    expect(y[0] < y[1] && y[1] < y[2], isTrue);
    expect(find.text('No report yet'), findsOneWidget);
    expect(find.text('Submitted 18:30'), findsOneWidget);
    expect(find.text('Not replied 3'), findsOneWidget);
    expect(find.text('Tomorrow no truck 2'), findsOneWidget);
    expect(find.text('Promised 0'), findsOneWidget);
  });

  testWidgets('owner 2026-11-18: Today in short and Problems today; Submit needs an answer', (tester) async {
    final api = FakeDailyReportApi(mine: report(noProblems: false));
    await openMine(tester, api);
    expect(find.text('Today in short'), findsOneWidget);
    expect(find.text('You created 2 jobs and completed 1.'), findsOneWidget);
    expect(find.text('Problems today'), findsOneWidget);
    expect(find.text('Problems today not answered'), findsOneWidget);

    // Submit is stopped on the phone with the server's words
    await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
    await tester.pumpAndSettle();
    expect(find.text('Submit the daily report'), findsNothing);
    expect(find.text('Problems today: add the problem you faced, or tick "No problems today".'), findsOneWidget);
    expect(api.submitted, isEmpty);

    // add a problem with a job
    await tester.tap(find.byKey(const Key('dr-add-problem')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dr-problem-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Truck').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('dr-problem-about')), 'truck WXY 1234');
    await tester.tap(find.text('Pick a job'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Job number'), 'MY0026');
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MY002606609'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dr-problem-save')));
    await tester.pumpAndSettle();
    expect(find.text('Write what happened.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('dr-problem-text')), 'Truck broke down at Westports');
    await tester.tap(find.byKey(const Key('dr-problem-save')));
    await tester.pumpAndSettle();
    expect(find.text('Truck broke down at Westports'), findsOneWidget);
    expect(find.text('Problems today not answered'), findsNothing);
    final tick = tester.widget<CheckboxListTile>(find.byKey(const Key('dr-no-problems')));
    expect(tick.onChanged, isNull);
    expect(tick.value, isFalse);

    await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Submit').last);
    await tester.pumpAndSettle();
    final sent = api.submitted.single;
    final p = (sent['problems'] as List).single as Map;
    expect((p['kind'], p['about'], p['saleOrderId'], p['text']),
        ('TRUCK', 'truck WXY 1234', 9, 'Truck broke down at Westports'));
    expect(sent['noProblems'], isFalse);
  });

  testWidgets('owner 2026-11-18: driver / truck picked from the list sends refId; typing after picking clears it',
      (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi(mine: report(noProblems: false));
    await openMine(tester, api);
    await tester.tap(find.byKey(const Key('dr-add-problem')));
    await tester.pumpAndSettle();

    // Driver (the default): the first ones show on focus, then the matching ones as the person types
    await tester.tap(find.byKey(const Key('dr-problem-about')));
    await tester.pumpAndSettle();
    expect(find.text('ALI BIN AHMAD'), findsOneWidget);
    expect(find.text('MUTHU'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('dr-problem-about')), 'ali');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(api.picks.last, ('DRIVER', 'ali'));
    expect(find.text('MUTHU'), findsNothing);
    await tester.tap(find.text('ALI BIN AHMAD'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dr-problem-from-list')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('dr-problem-text')), 'Driver late');
    await tester.tap(find.byKey(const Key('dr-problem-save')));
    await tester.pumpAndSettle();

    // second problem: picked, then typed again by hand = no id
    await tester.tap(find.byKey(const Key('dr-add-problem')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dr-problem-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Truck').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dr-problem-about')));
    await tester.pumpAndSettle();
    expect(api.picks.last.$1, 'TRUCK');
    await tester.tap(find.text('WXY 1234'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dr-problem-from-list')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('dr-problem-about')), 'WXY 12345');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dr-problem-from-list')), findsNothing);
    await tester.enterText(find.byKey(const Key('dr-problem-text')), 'Truck broke down');
    await tester.tap(find.byKey(const Key('dr-problem-save')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    final sent = (api.saved.single['problems'] as List).cast<Map>();
    expect([for (final p in sent) (p['kind'], p['about'], p['refId'])],
        [('DRIVER', 'ALI BIN AHMAD', 41), ('TRUCK', 'WXY 12345', null)]);
  });

  testWidgets('No problems today tick is saved; older reports hide the part', (tester) async {
    final api = FakeDailyReportApi(mine: report(noProblems: false));
    await openMine(tester, api);
    await tester.tap(find.byKey(const Key('dr-no-problems')));
    await tester.pump();
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(api.saved.single['noProblems'], isTrue);
    expect(api.saved.single['problems'], isEmpty);

    await tester.pumpWidget(const SizedBox());
    await openMine(tester, FakeDailyReportApi(mine: report(problemsReady: false, workSummary: null)));
    expect(find.text('Problems today'), findsNothing);
    expect(find.text('Today in short'), findsNothing);
  });

  testWidgets('leader replies to a problem; read-only states', (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi(
        viewed: report(
            status: 'SUBMITTED', editable: false, canReply: true, noProblems: false, problems: [problemJson('p1')]));
    await tester.pumpWidget(MaterialApp(home: DailyReportViewPage(id: 7, leader: true, api: api)));
    await tester.pumpAndSettle();
    expect(find.text('Problems reported'), findsOneWidget);
    expect(find.text('Driver'), findsOneWidget);
    expect(find.text('driver ALI'), findsOneWidget);
    expect(find.text('Driver did not pick up the phone'), findsOneWidget);
    expect(find.byKey(const Key('dr-add-problem')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('problem-reply-p1')), 'Spoke to transport');
    await tester.tap(find.widgetWithText(TextButton, 'Reply'));
    await tester.pumpAndSettle();
    expect(api.replies, [(7, 'p1', 'Spoke to transport')]);
    expect(find.text('Leader: Spoke to transport — PUVIYARASU, 20:15'), findsOneWidget);
    expect(find.text('Problems reported'), findsNothing);
    expect(find.text('Change reply'), findsOneWidget);

    // the member's own read-only view: no reply box; ticked = green words, neither = Not answered
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
        home:
            DailyReportViewPage(id: 7, api: FakeDailyReportApi(viewed: report(status: 'SUBMITTED', editable: false)))));
    await tester.pumpAndSettle();
    expect(find.text('No problems today'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
        home: DailyReportViewPage(
            id: 7, api: FakeDailyReportApi(viewed: report(status: 'SUBMITTED', editable: false, noProblems: false)))));
    await tester.pumpAndSettle();
    expect(find.text('Not answered'), findsOneWidget);
    expect(find.text('Problems today not answered'), findsOneWidget);
  });

  testWidgets('Team: Problems chip, red with open ones, first in the list', (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi(members: const [
      DrTeamMember(
          employeeId: 15,
          employeeName: 'ANU',
          status: 'SUBMITTED',
          reportId: 8,
          numbers: DrTeamNumbers(),
          problems: 0,
          problemsOpen: 0),
      DrTeamMember(
          employeeId: 13,
          employeeName: 'LEKHA',
          status: 'SUBMITTED',
          reportId: 7,
          numbers: DrTeamNumbers(),
          problems: 2,
          problemsOpen: 1),
    ]);
    await tester.pumpWidget(MaterialApp(home: TeamDailyReportsPage(api: api, today: '2026-11-17')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('LEKHA')).dy < tester.getTopLeft(find.text('ANU')).dy, isTrue);
    expect(find.text('Problems 2 · 1 open'), findsOneWidget);
    expect(find.text('Problems 0'), findsOneWidget);
  });

  testWidgets('owner 2026-11-18: leader rates on Seen; the rating shows on the report and the team card',
      (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi();
    await tester.pumpWidget(MaterialApp(home: DailyReportViewPage(id: 7, leader: true, api: api)));
    await tester.pumpAndSettle();
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('OK'), findsWidgets);
    expect(find.text('Needs work'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rating-NEEDS_WORK')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rating-GOOD')));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Mark as seen'));
    await tester.pumpAndSettle();
    expect(api.seenCalls, [(7, '', 'GOOD')]);
    expect(find.text("Leader's rating: Good"), findsOneWidget);

    // unticking leaves it empty; no rating choice when the server is not ready
    await tester.pumpWidget(const SizedBox());
    final none = FakeDailyReportApi(viewed: report(status: 'SUBMITTED', editable: false, ratingReady: false));
    await tester.pumpWidget(MaterialApp(home: DailyReportViewPage(id: 7, leader: true, api: none)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rating-GOOD')), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Mark as seen'));
    await tester.pumpAndSettle();
    expect(none.seenCalls, [(7, '', null)]);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
        home: TeamDailyReportsPage(
            api: FakeDailyReportApi(members: const [
              DrTeamMember(
                  employeeId: 13,
                  employeeName: 'LEKHA',
                  status: 'SEEN',
                  reportId: 7,
                  numbers: DrTeamNumbers(),
                  leaderRating: 'NEEDS_WORK'),
            ]),
            today: '2026-11-17')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('member-rating-13')), findsOneWidget);
    expect(find.text('Needs work'), findsOneWidget);
  });

  testWidgets('owner 2026-11-18: On leave is a calm chip, not a missing report', (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi(members: const [
      DrTeamMember(employeeId: 16, employeeName: 'MAGES', status: 'ON_LEAVE'),
      DrTeamMember(employeeId: 14, employeeName: 'HELEN', status: 'MISSING'),
    ]);
    await tester.pumpWidget(MaterialApp(home: TeamDailyReportsPage(api: api, today: '2026-11-17')));
    await tester.pumpAndSettle();
    expect(find.text('On leave'), findsOneWidget);
    expect(find.text('On approved leave, no report needed'), findsOneWidget);
    expect(find.text('0 to read'), findsOneWidget);
    await tester.tap(find.text('MAGES'));
    await tester.pumpAndSettle();
    expect(find.text('MAGES is on leave this day.'), findsOneWidget);
  });

  testWidgets('owner 2026-11-18: Trend from the Team page and My trend', (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi(members: const [
      DrTeamMember(employeeId: 13, employeeName: 'LEKHA', status: 'SUBMITTED', reportId: 7),
    ]);
    await tester.pumpWidget(MaterialApp(home: TeamDailyReportsPage(api: api, today: '2026-11-18')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('member-trend-13')));
    await tester.pumpAndSettle();
    expect(api.trendCalls, [(13, '2026-11-16', '2026-11-18')]);
    expect(find.text('LEKHA: trend'), findsOneWidget);
    expect(find.text('Sent 18 of 20 working days · 2 late · 1 on leave · 1 missing'), findsOneWidget);
    expect(find.text('Jobs: 54 created, 41 completed'), findsOneWidget);
    expect(find.text('Customer mails: 120 needed reply, 104 replied (78 on time), 16 not replied'), findsOneWidget);
    expect(find.text('POD proof missing: 3 · Late to billing: 2'), findsOneWidget);
    expect(find.text('Problems: 6'), findsOneWidget);
    expect(find.text('Problems by type'), findsOneWidget);
    expect(find.text('Driver'), findsOneWidget);
    expect(find.text('Customer'), findsNothing);
    expect(find.text('Most named in problems'), findsOneWidget);
    expect(find.text('ALI BIN AHMAD'), findsOneWidget);
    expect(find.text('Leader ratings'), findsOneWidget);
    expect(find.text('OK'), findsNothing);

    // tap a day: its numbers
    await tester.tap(find.byKey(const ValueKey('trend-day-2026-11-16')));
    await tester.pumpAndSettle();
    expect(find.text('16 Nov 2026 · Sent'), findsOneWidget);
    expect(find.text('Jobs created 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trend-day-2026-11-17')));
    await tester.pumpAndSettle();
    expect(find.text('17 Nov 2026 · On leave'), findsOneWidget);

    await tester.tap(find.byKey(const Key('trend-month')));
    await tester.pumpAndSettle();
    expect(api.trendCalls.last, (13, '2026-11-01', '2026-11-18'));

    // My trend: no employeeId
    await tester.pumpWidget(const SizedBox());
    final mine = FakeDailyReportApi();
    await openMine(tester, mine);
    await tester.tap(find.byKey(const Key('dr-my-trend')));
    await tester.pumpAndSettle();
    expect(find.text('My trend'), findsWidgets);
    expect(mine.trendCalls.single.$1, isNull);
  });

  testWidgets('owner 2026-11-18 fair data: planned lines, done by colleague, last night mails', (tester) async {
    await openMine(tester, FakeDailyReportApi(mine: report(fair: true)));
    expect(find.text("Last night's mails not replied"), findsOneWidget);
    expect(find.textContaining('Onboarding planned today: '), findsOneWidget);
    expect(find.textContaining('3 · done 1 · by colleague 1 · pending 1'), findsOneWidget);
    expect(find.textContaining('Truck collection planned today: '), findsOneWidget);
    expect(find.textContaining('Onboarding today'), findsNothing);

    await tester.tap(find.textContaining('Onboarding planned today: '));
    await tester.pumpAndSettle();
    expect(find.text('Done by colleague · ETB 17/11 10:00'), findsOneWidget);

    final overnight = find.byKey(const Key('dr-mail-overnight'));
    expect(overnight, findsOneWidget);
    expect(find.textContaining('Last night (20:00–06:00): '), findsOneWidget);
    expect(find.textContaining('2 · 1 answered today'), findsOneWidget);
    expect(find.text('RIO LOGISTICS'), findsNothing);
    await tester.ensureVisible(find.textContaining('Last night (20:00–06:00): '));
    await tester.tap(find.textContaining('Last night (20:00–06:00): '));
    await tester.pumpAndSettle();
    expect(find.text('RIO LOGISTICS'), findsOneWidget);
    expect(find.text('DAIKIN MALAYSIA'), findsOneWidget);
    expect(find.text('Replied late · 20 min (target 15)'), findsOneWidget);
  });

  testWidgets('older report: no last night line, no colleague count', (tester) async {
    await openMine(tester, FakeDailyReportApi());
    expect(find.byKey(const Key('dr-mail-overnight')), findsNothing);
    expect(find.textContaining('by colleague'), findsNothing);
    expect(find.text("Last night's mails not replied"), findsNothing);
  });

  testWidgets('owner 2026-11-18: Sent to billing replaces Jobs completed; older report keeps it', (tester) async {
    await openMine(tester, FakeDailyReportApi(mine: report(billing: true)));
    expect(find.textContaining('Sent to billing: '), findsOneWidget);
    expect(find.textContaining('Jobs completed: '), findsNothing);
    await tester.tap(find.textContaining('Sent to billing: '));
    await tester.pumpAndSettle();
    expect(find.text('MY002606641'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await openMine(tester, FakeDailyReportApi());
    expect(find.textContaining('Jobs completed: '), findsOneWidget);
    expect(find.textContaining('Sent to billing: '), findsNothing);
    expect(find.byKey(const Key('dr-work-log')), findsNothing);
  });

  testWidgets('owner 2026-11-18: Work log at the end, folded after 8, empty text', (tester) async {
    final rows = [
      for (var i = 0; i < 10; i++)
        workLogJson(i == 9 ? null : '2026-11-17T${(9 + i).toString().padLeft(2, '0')}:05:00',
            i.isEven ? 'STATUS' : 'MAIL_REPLY', 'Row $i',
            jobNo: i == 0 ? 'MY002606699' : null),
    ];
    await openMine(tester, FakeDailyReportApi(mine: report(workLog: rows)));
    final card = find.byKey(const Key('dr-work-log'));
    expect(card, findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Work log')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('(10)')), findsOneWidget);
    // after Other notes
    expect(tester.getTopLeft(card).dy > tester.getTopLeft(find.text('Other notes (optional)')).dy, isTrue);
    expect(find.descendant(of: card, matching: find.text('09:05')), findsOneWidget);
    expect(find.text('Status'), findsWidgets);
    expect(find.text('Mail'), findsWidgets);
    expect(find.text('MY002606699'), findsOneWidget);
    expect(find.text('Row 7'), findsOneWidget);
    expect(find.text('Row 8'), findsNothing);
    expect(find.text('Show all 10'), findsOneWidget);
    // the page's bottom bar covers the end of the list in the test window: press the button itself
    tester.widget<TextButton>(find.byKey(const Key('dr-work-log-all'))).onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('Row 9'), findsOneWidget);
    expect(find.text('--:--'), findsOneWidget);

    // read-only view of a sent report shows it too
    await tester.pumpWidget(const SizedBox());
    final api = FakeDailyReportApi(viewed: report(status: 'SUBMITTED', editable: false, workLog: const []));
    tallScreen(tester);
    await tester.pumpWidget(MaterialApp(home: DailyReportViewPage(id: 7, leader: true, api: api)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dr-work-log')), findsOneWidget);
    expect(find.text('Nothing recorded in Maleva today'), findsOneWidget);
  });

  testWidgets('owner 2026-11-18: Team card To billing, trend sent to billing', (tester) async {
    tallScreen(tester);
    final api = FakeDailyReportApi(members: const [
      DrTeamMember(
          employeeId: 13,
          employeeName: 'LEKHA',
          status: 'SUBMITTED',
          reportId: 7,
          numbers: DrTeamNumbers(jobsCreated: 2, sentToBilling: 5)),
      DrTeamMember(
          employeeId: 15,
          employeeName: 'ANU',
          status: 'SUBMITTED',
          reportId: 8,
          numbers: DrTeamNumbers(jobsCreated: 1)),
    ])
      ..trendBilling = true;
    await tester.pumpWidget(MaterialApp(home: TeamDailyReportsPage(api: api, today: '2026-11-18')));
    await tester.pumpAndSettle();
    expect(find.text('To billing 5'), findsOneWidget);
    expect(find.textContaining('To billing'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('member-trend-13')));
    await tester.pumpAndSettle();
    expect(find.text('Jobs: 54 created, 37 sent to billing'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trend-day-2026-11-16')));
    await tester.pumpAndSettle();
    expect(find.text('2 sent to billing'), findsOneWidget);
  });
}
