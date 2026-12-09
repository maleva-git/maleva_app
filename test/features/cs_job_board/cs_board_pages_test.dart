import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/features/cs_job_board/cs_board_api.dart';
import 'package:maleva/features/cs_job_board/cs_board_entry.dart';
import 'package:maleva/features/cs_job_board/cs_board_logic.dart';
import 'package:maleva/features/cs_job_board/cs_board_models.dart';
import 'package:maleva/features/cs_job_board/cs_board_page.dart';

import 'fake_cs_board_api.dart';

/// Scrolls the open page (the detail list) to the top, then down until [finder] is built and on screen.
Future<void> reveal(WidgetTester tester, Finder finder) async {
  final list = find.byType(Scrollable).last;
  await tester.drag(list, const Offset(0, 5000));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(finder, 250, scrollable: list);
  await tester.pumpAndSettle();
}

void main() {
  void tallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<FakeCsBoardApi> open(WidgetTester tester, {FakeCsBoardApi? api, int roleId = 300}) async {
    tallScreen(tester);
    final fake = api ?? FakeCsBoardApi();
    await tester.pumpWidget(MaterialApp(
      home: CsJobBoardPage(api: fake, lookups: FakeLookups(), today: '2026-11-18', roleId: roleId),
    ));
    await tester.pumpAndSettle();
    return fake;
  }

  Future<void> groupBy(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const ValueKey('cs-group-by')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckedPopupMenuItem<CsGroupBy>, label));
    await tester.pumpAndSettle();
  }

  testWidgets('the board shows tabs, sections, cards, next step and to-do', (tester) async {
    final api = await open(tester);
    // the board opens on Vessel date (owner 2026-11-20): the fixture jobs berth on 20/11
    expect(find.textContaining('20/11/2026'), findsWidgets);
    await groupBy(tester, 'Section');
    for (final text in ['My jobs', 'PRIYA', 'Everyone', 'Save view', 'TO-DO', 'DHL REFUND', 'HOLD']) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    // sections: own group first, then today's collection, future jobs, enquiries
    expect(find.text("TODAY'S COLLECTION"), findsOneWidget);
    expect(find.text('FUTURE JOBS'), findsOneWidget);
    expect(find.text('NEW ENQUIRIES'), findsOneWidget);
    expect(find.text('No job yet'), findsOneWidget);
    expect(find.text('MY002606602'), findsOneWidget);
    // a follow-up from yesterday: red, overdue
    final next = tester.widget<Text>(find.byKey(const ValueKey('cs-next-102')));
    expect(next.data, 'CHASE K1 APPROVAL (overdue 17 Nov)');
    expect(next.style!.fontWeight, FontWeight.w700);
    // the extra tick field on the card; Files (KEISHA only) has no value
    expect(find.text('DG: Yes'), findsOneWidget);
    expect(find.text('Follow-ups due 1'), findsOneWidget);
    expect(api.boardCalls.single['scope'], 'me');
    expect(find.byKey(const ValueKey('cs-setup-note')), findsNothing);
  });

  testWidgets('one scroll: the jobs scroll, the tabs and search stay on top (owner 2026-11-27)', (tester) async {
    // a normal phone screen, not the tall test screen
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: CsJobBoardPage(api: FakeCsBoardApi(), lookups: FakeLookups(), today: '2026-11-18', roleId: 300),
    ));
    await tester.pumpAndSettle();
    final controls = find.byKey(const ValueKey('cs-board-controls'));
    final topBefore = tester.getTopLeft(controls).dy;
    expect(find.descendant(of: controls, matching: find.text('My jobs')), findsOneWidget);

    await tester.drag(find.byKey(const ValueKey('cs-board-list')), const Offset(0, -600));
    await tester.pumpAndSettle();
    // the list moved, the controls did not
    expect(tester.getTopLeft(controls).dy, topBefore);
    expect(find.text('My jobs'), findsOneWidget);
  });

  testWidgets('full screen: no top bar, tools on the tab row; one button brings the bar back (owner 2026-11-28)',
      (tester) async {
    await open(tester);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byKey(const ValueKey('cs-group-by')), findsOneWidget);
    expect(find.byKey(const ValueKey('cs-filters')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cs-full-screen-off')));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('Job Board'), findsOneWidget);
    expect(find.byKey(const ValueKey('cs-group-by')), findsOneWidget, reason: 'the tools move back into the bar');

    await tester.tap(find.byKey(const ValueKey('cs-full-screen-on')));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('v2 off: no to-do, no saved views, a setup note for Super Admin', (tester) async {
    await open(tester, api: FakeCsBoardApi(v2: false), roleId: 100);
    expect(find.text('TO-DO'), findsNothing);
    expect(find.text('Save view'), findsNothing);
    expect(find.byKey(const ValueKey('cs-setup-note')), findsOneWidget);
    expect(find.text('MY002606601'), findsOneWidget);
    expect(find.textContaining('CHASE'), findsNothing);
  });

  testWidgets("a teammate's tab asks for their board and hides their to-dos on 403", (tester) async {
    final api = await open(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('cs-tab-person-21')));
    await tester.tap(find.byKey(const ValueKey('cs-tab-person-21')));
    await tester.pumpAndSettle();
    expect(api.boardCalls.last['employeeId'], 21);
    expect(find.text('MY002606700'), findsOneWidget);
    expect(find.text('TO-DO'), findsNothing);

    await tester.ensureVisible(find.byKey(const ValueKey('cs-tab-all-0')));
    await tester.tap(find.byKey(const ValueKey('cs-tab-all-0')));
    await tester.pumpAndSettle();
    expect(api.boardCalls.last['scope'], 'all');
  });

  testWidgets('sections fold; Group by changes the lines; lane chip asks the server', (tester) async {
    final api = await open(tester);
    await groupBy(tester, 'Section');
    await tester.tap(find.byKey(const ValueKey('cs-section-PLANNED')));
    await tester.pumpAndSettle();
    expect(find.text('MY002606602'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cs-group-by')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckedPopupMenuItem<CsGroupBy>, 'Customer'));
    await tester.pumpAndSettle();
    expect(find.text('KEISHA'), findsWidgets);
    expect(find.text('FUJI JAPAN'), findsWidgets);
    expect(find.text('FUTURE JOBS'), findsNothing);

    // the stage is one dropdown now (owner 2026-11-28: compact top)
    await tester.ensureVisible(find.byKey(const ValueKey('cs-stage')));
    await tester.tap(find.byKey(const ValueKey('cs-stage')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cs-lane-TODAY')).last);
    await tester.pumpAndSettle();
    expect(api.boardCalls.last['lane'], 'TODAY');
  });

  testWidgets('the follow-ups due chip filters to them', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('cs-due-chip')));
    await tester.pumpAndSettle();
    expect(find.text('MY002606602'), findsOneWidget);
    expect(find.text('MY002606601'), findsNothing);
    expect(find.text('1 of 4 shown (filters on)'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('MY002606601'), findsOneWidget);
  });

  testWidgets('add and tick a to-do', (tester) async {
    final api = await open(tester);
    await tester.enterText(find.byKey(const ValueKey('cs-todo-new')), 'FUJI SOA FOLLOW UP');
    await tester.tap(find.byKey(const ValueKey('cs-todo-add')));
    await tester.pumpAndSettle();
    expect(api.createdTodos, ['FUJI SOA FOLLOW UP']);
    expect(find.text('FUJI SOA FOLLOW UP'), findsOneWidget);

    await tester.tap(find.descendant(of: find.byKey(const ValueKey('cs-todo-1')), matching: find.byType(Checkbox)));
    await tester.pumpAndSettle();
    expect(api.todoUpdates, [(1, true)]);
  });

  testWidgets('save the current view and open it as a tab', (tester) async {
    final api = await open(tester);
    await tester.tap(find.byKey(const ValueKey('cs-group-by')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckedPopupMenuItem<CsGroupBy>, 'Vessel date'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('cs-save-view')));
    await tester.tap(find.byKey(const ValueKey('cs-save-view')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('cs-view-name')), 'MY VESSELS');
    await tester.pump();
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(api.createdViews.single.$1, 'MY VESSELS');
    expect(jsonDecode(api.createdViews.single.$3)['groupBy'], 'vesselDate');
    expect(find.text('MY VESSELS'), findsOneWidget);
  });

  testWidgets('a card opens the detail; next step, an action and history', (tester) async {
    final api = await open(tester);
    await tester.tap(find.text('MY002606602'));
    await tester.pumpAndSettle();
    expect(find.text('Job details'.toUpperCase()), findsOneWidget);
    expect(find.text('Billed'), findsNothing);
    expect(find.text('POD sent (to billing)'), findsOneWidget);
    // KEISHA's own field shows on her job
    expect(find.text('Files (KEISHA)'), findsOneWidget);

    await reveal(tester, find.byKey(const ValueKey('cs-edit-nextStep')));
    await tester.tap(find.byKey(const ValueKey('cs-edit-nextStep')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('cs-edit-text')), 'WAIT FOR DO');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.extraWrites.single.$1, 102);
    expect(api.extraWrites.single.$2, {'nextStep': 'WAIT FOR DO'});

    await reveal(tester, find.byKey(const ValueKey('cs-action-COLLECTED')));
    await tester.tap(find.byKey(const ValueKey('cs-action-COLLECTED')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cargo collected'));
    await tester.pumpAndSettle();
    expect(api.events.single, (102, 'COLLECTED', null));

    await reveal(tester, find.byKey(const ValueKey('cs-edit-quantity')));
    await tester.tap(find.byKey(const ValueKey('cs-edit-quantity')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('cs-edit-text')), '4 PLT');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.fieldWrites.single.$1, 102);
    expect(api.fieldWrites.single.$2, {'quantity': '4 PLT'});

    await reveal(tester, find.text('Edited'));
    expect(find.text('Edited'), findsOneWidget); // history
  });

  testWidgets('the job status shows on the card and changes from the job page (owner 2026-11-20)', (tester) async {
    final api = await open(tester);
    expect(find.text('NEW'), findsWidgets); // the status chip on the cards
    await tester.tap(find.text('MY002606601'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cs-status')));
    await tester.pumpAndSettle();
    expect(find.text('Status of MY002606601'), findsOneWidget);
    await tester.tap(find.text('ONBOARD DONE'));
    await tester.pumpAndSettle();
    expect(api.statusChanges.single, (101, 6));
    expect(find.descendant(of: find.byKey(const ValueKey('cs-status')), matching: find.text('ONBOARD DONE')), findsOneWidget);
  });

  testWidgets('the job page shows the truck from Planning and older plans (owner 2026-11-20)', (tester) async {
    await open(tester);
    await tester.tap(find.text('MY002606601'));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('cs-truck')));
    expect(find.text('WXY 1234 · ANBALAGAN · RTI000010845'), findsOneWidget);
    expect(find.text('Plan PL0026 of 26/11 for pickup 27/11'), findsOneWidget);
    expect(find.textContaining('Older: Plan PL0020'), findsOneWidget);
    expect(find.text('LOT 5, SHAH ALAM'), findsOneWidget);
  });

  testWidgets('cards show the job type, the plan truck and the reference (owner 2026-11-20)', (tester) async {
    await open(tester);
    expect(find.textContaining('Truck WXY 1234 (plan)'), findsOneWidget);
    expect(find.text('Ref PO 4500123'), findsOneWidget);
    expect(find.textContaining('SEAFREIGHT FCL'), findsWidgets);
  });

  testWidgets('closed jobs have their own sheet, a month back, never on the open sheet (owner 2026-11-20)', (tester) async {
    final api = FakeCsBoardApi();
    api.currentBoard = boardJson(rows: [
      rowJson(id: 101, jobNo: 'MY002606601'),
      rowJson(id: 109, jobNo: 'MY002606609', lane: 'COMPLETED'),
    ])
      ..['counts'] = {'PLANNED': 1, 'COMPLETED': 1};
    await open(tester, api: api);
    expect(find.text('MY002606601'), findsOneWidget);
    expect(find.text('MY002606609'), findsNothing);
    expect(find.byKey(const ValueKey('cs-lane-COMPLETED')), findsNothing);

    await tester.tap(find.textContaining('Closed jobs'));
    await tester.pumpAndSettle();
    expect(api.boardCalls.last['lane'], 'COMPLETED');
    expect(api.boardCalls.last['completedDays'], 30);
    expect(find.text('MY002606609'), findsOneWidget);
    expect(find.byKey(const ValueKey('cs-closed-days')), findsOneWidget);
  });

  testWidgets('a picker field sends the id', (tester) async {
    final api = await open(tester);
    await tester.tap(find.text('MY002606601'));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('cs-edit-truckRefid')));
    await tester.tap(find.byKey(const ValueKey('cs-edit-truckRefid')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WXY 1234'));
    await tester.pumpAndSettle();
    expect(api.fieldWrites.single.$1, 101);
    expect(api.fieldWrites.single.$2, {'truckRefid': '44'});
  });

  testWidgets('a refused write (403) shows View only', (tester) async {
    final api = await open(tester, api: FakeCsBoardApi(forbidWrites: true));
    await tester.tap(find.text('MY002606601'));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('cs-edit-group')));
    await tester.tap(find.byKey(const ValueKey('cs-edit-group')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HOLD').last);
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('cs-detail-view-only')));
    expect(find.byKey(const ValueKey('cs-detail-view-only')), findsOneWidget);
    expect(find.text("View only: you can't change this board."), findsOneWidget);
    expect(api.extraWrites, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cs-view-only')), findsOneWidget);
  });

  testWidgets('an enquiry shows Became a job and no step ticks', (tester) async {
    await open(tester);
    await tester.tap(find.text('No job yet'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cs-enquiry-confirm')), findsOneWidget);
    expect(find.byKey(const ValueKey('cs-action-COLLECTED')), findsNothing);
    expect(find.byKey(const ValueKey('cs-edit-boatPo')), findsNothing);
  });

  group('Job Board button', () {
    setUp(() {
      if (!sl.isRegistered<CsBoardApi>()) sl.registerSingleton<CsBoardApi>(FakeCsBoardApi());
    });
    tearDown(() {
      if (sl.isRegistered<CsBoardApi>()) sl.unregister<CsBoardApi>();
    });

    testWidgets('shown to the CS roles only', (tester) async {
      Future<void> pump(int role) =>
          tester.pumpWidget(MaterialApp(home: Scaffold(appBar: AppBar(actions: [CsJobBoardButton(roleId: role)]))));
      await pump(300);
      expect(find.byKey(const ValueKey('cs-job-board-button')), findsOneWidget);
      await pump(200);
      expect(find.byKey(const ValueKey('cs-job-board-button')), findsOneWidget);
      await pump(1000);
      expect(find.byKey(const ValueKey('cs-job-board-button')), findsNothing);
    });

    testWidgets('the plain CS Job Board button on the dashboards: CS roles only, opens the board (owner 2026-11-20)',
        (tester) async {
      Future<void> pump(int role) => tester.pumpWidget(MaterialApp(home: Scaffold(body: CsJobBoardBar(roleId: role))));
      await pump(1000);
      expect(find.byKey(const ValueKey('cs-job-board-bar')), findsNothing);
      await pump(100);
      expect(find.text('CS Job Board'), findsOneWidget);
      await pump(300);
      expect(find.byKey(const ValueKey('cs-job-board-bar')), findsOneWidget);
    });
  });

  test('the fake row parses as the real one', () {
    expect(CsRow.fromJava(rowJson()).jobNo, 'MY002606601');
  });
}
