import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/forwarding_leader/leader_api.dart';
import 'package:maleva/features/dashboard/forwarding_leader_dashboard/bloc/leader_cubit.dart';
import 'package:maleva/features/dashboard/forwarding_leader_dashboard/models/day_range.dart';
import 'package:maleva/features/dashboard/forwarding_leader_dashboard/view/leader_overview_tab.dart';
import 'package:maleva/features/dashboard/forwarding_leader_dashboard/view/release_check_tab.dart';
import 'package:mocktail/mocktail.dart';

class _Api extends Mock implements LeaderApi {}

final _wed = DateTime(2026, 11, 4);

const _java = {
  'requests': {'total': 120, 'notDrafted': 18, 'toDraft': 9, 'drafted': 11, 'submitted': 14, 'approved': 6, 'released': 58, 'cancelled': 4, 'openEarlier': 3},
  'team': [
    {'employeeId': 1, 'name': 'Kavitha Ramasamy', 'drafted': 22, 'submitted': 19, 'released': 15, 'fwJobs': 8, 'fwJobsOpen': 2, 'smkIn': 20, 'smkMissing': 2},
    {'employeeId': 2, 'name': 'Ramesh', 'drafted': 0, 'submitted': 0, 'released': 0, 'fwJobs': 0, 'fwJobsOpen': 0, 'smkIn': 0, 'smkMissing': 0},
  ],
  'agents': [
    {'employeeId': 7, 'name': 'Siva', 'seals': 31, 'breakSeals': 0, 'clearances': 0, 'pending': 2},
    {'employeeId': 8, 'name': 'Fazun', 'seals': 0, 'breakSeals': 27, 'clearances': 4, 'pending': 3},
  ],
  'excel': {'ready': true, 'lastUpload': '2026-11-03T14:05:00', 'lastBy': 'Kavitha', 'lastFile': 'DeclarationDetails_Nov.xlsx', 'uploads': 4, 'rowsUpdated': 212, 'missingSmk': 7},
};

const _release = {
  'keyed': 212, 'given': 180, 'missing': 32,
  'agents': [
    {'agentId': 9, 'name': 'Ravi', 'forms': 28, 'missing': 11},
    {'agentId': null, 'name': 'No agent found', 'forms': 3, 'missing': 3},
  ],
  'rows': [
    {'jobId': 2123, 'jobNo': 'J25210102123', 'customer': 'CIVA', 'leg': 1, 'form': 'K8', 'several': true, 'smkNo': 'SMK-A111', 'agentId': 9,
     'agentName': 'Ravi', 'place': 'PTP', 'releasedAt': '2026-11-03T10:00:00', 'truck': 'WXX 1234', 'rtiNo': 'RTI000123', 'releaseNo': null, 'missing': true, 'found': 'BY_ORDER'},
    {'jobId': 2123, 'jobNo': 'J25210102123', 'customer': 'CIVA', 'leg': 2, 'form': 'K8', 'several': true, 'smkNo': 'SMK-B222', 'agentId': 8,
     'agentName': 'Fazun', 'place': 'Westport', 'releasedAt': '2026-11-03T16:00:00', 'truck': 'WXX 1234', 'rtiNo': 'RTI000123', 'releaseNo': 'R-55821', 'missing': false, 'found': 'BY_ORDER'},
  ],
};

Future<void> _fonts() async {
  const dir = '/Users/mageswaranmuthusamy/codemaleva/fluttersdk/flutter/bin/cache/artifacts/material_fonts';
  if (!Directory(dir).existsSync()) return;
  final roboto = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
    final file = File('$dir/$f');
    if (file.existsSync()) roboto.addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync().buffer)));
  await icons.load();
}

Widget _app(Widget child, LeaderApi api) => MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      home: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => LeaderCubit(api, clock: () => _wed)),
          BlocProvider(create: (_) => ReleaseCheckCubit(api, clock: () => _wed)),
        ],
        child: Scaffold(body: child),
      ),
    );

void main() {
  test('date presets: today, this week Mon-Sun, this month, last month', () {
    expect(DayRange.preset(RangePreset.today, _wed), DayRange(DateTime(2026, 11, 4), DateTime(2026, 11, 4)));
    expect(DayRange.preset(RangePreset.week, _wed), DayRange(DateTime(2026, 11, 2), DateTime(2026, 11, 8)));
    expect(DayRange.preset(RangePreset.month, _wed), DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)));
    expect(DayRange.preset(RangePreset.lastMonth, _wed), DayRange(DateTime(2026, 10, 1), DateTime(2026, 10, 31)));
    expect(DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 15)).presetOn(_wed), RangePreset.custom);
    expect(DayRange.preset(RangePreset.month, _wed).fromText, '2026-11-01');
  });

  test('reads the Java answer as sent', () {
    final d = LeaderDashboard.fromJava(Map<String, dynamic>.from(_java));
    expect(d.requests.pending, 58);
    expect(d.requests.releasedPercent, 50);
    expect(d.agentsPending, 5);
    expect(d.team.first.smkMissing, 2);
    final r = ReleaseReport.fromJava(Map<String, dynamic>.from(_release));
    expect(r.rows.map((x) => x.formText), ['K8 #1', 'K8 #2']);
    expect(r.agents.last.agentId, isNull);
  });

  test('a range seen in the last minute is not fetched again', () async {
    final api = _Api();
    when(() => api.dashboard(any(), any())).thenAnswer((_) async => LeaderDashboard.fromJava(Map<String, dynamic>.from(_java)));
    final cubit = LeaderCubit(api, clock: () => _wed);
    await cubit.load();
    await cubit.setRange(DayRange.preset(RangePreset.today, _wed));
    await cubit.setRange(DayRange.preset(RangePreset.month, _wed));
    verify(() => api.dashboard('2026-11-01', '2026-11-30')).called(1);
    verify(() => api.dashboard('2026-11-04', '2026-11-04')).called(1);
  });

  for (final width in [360.0, 800.0]) {
    testWidgets('overview fits $width wide', (tester) async {
      await _fonts();
      final api = _Api();
      when(() => api.dashboard(any(), any())).thenAnswer((_) async => LeaderDashboard.fromJava(Map<String, dynamic>.from(_java)));
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const LeaderOverviewTab(), api));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Kavitha Ramasamy'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
    });
  }

  testWidgets('release no check shows each K8 of a job with its own agent', (tester) async {
    await _fonts();
    final api = _Api();
    when(() => api.releaseCheck(any(), any(), agentId: any(named: 'agentId'), onlyMissing: any(named: 'onlyMissing')))
        .thenAnswer((_) async => ReleaseReport.fromJava(Map<String, dynamic>.from(_release)));
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const ReleaseCheckTab(), api));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('K8 #1'), findsOneWidget);
    expect(find.text('Ravi · PTP'), findsOneWidget);
    expect(find.text('Release no R-55821'), findsOneWidget);
  });
}
