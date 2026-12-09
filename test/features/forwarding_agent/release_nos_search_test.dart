import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/rti/rti_api.dart';
import 'package:maleva/features/forwarding_agent/release_nos/release_nos_cubit.dart';
import 'package:maleva/features/forwarding_agent/release_nos/release_nos_tab.dart' show ReleaseNosTab;
import 'package:mocktail/mocktail.dart';

/// Owner 2026-11-30: search the Release no tab by SMK no (or job no) and give the release no of an SMK no found anywhere.
class _Api extends Mock implements RtiApi {}

final _page = ReleaseNosPage.fromJava({
  'pending': 2,
  'cards': [
    {
      'fwJobId': 7,
      'fwJobNo': 'FW2611-0005',
      'day': '2026-11-02',
      'truck': 'SP 7151',
      'fromRti': true,
      'source': 'RTI',
      'stopId': 101,
      'place': 'WESTPORT',
      'activityType': 'BREAK_SEAL',
      'given': 1,
      'total': 2,
      'rows': [
        {'jobId': 1, 'jobNo': 'MY002606242', 'leg': 1, 'formType': 'K8', 'releaseNo': '12345', 'smkNo': 'J25D11006879'},
        {'jobId': 2, 'jobNo': 'MY002606241', 'leg': 1, 'formType': 'K8', 'smkNo': 'J25D11006870'},
      ],
    },
    {
      'fwJobId': 8,
      'fwJobNo': 'FW2611-0006',
      'day': '2026-11-03',
      'truck': 'QD 7151',
      'fromRti': true,
      'source': 'RTI',
      'stopId': 102,
      'place': 'PTP',
      'activityType': 'BREAK_SEAL',
      'given': 0,
      'total': 1,
      'rows': [
        {'jobId': 3, 'jobNo': 'MY002606759', 'leg': 1, 'formType': 'K8', 'smkNo': 'J25D11006986'},
      ],
    },
  ],
});

const _found =
    SmkRelease(smkNo: 'J25D11007074', jobId: 9, jobNo: 'MY002606900', customer: 'ALLIN', leg: 1, formType: 'K8', onJobNow: true);

void main() {
  setUpAll(() => registerFallbackValue(DateTime(2026)));

  test('filters rows by SMK no or job no, ignoring case and spaces; the FW job keeps its given / total', () {
    final cards = _page.cards;
    final bySmk = filterReleaseCards(cards, 'j25d11 006870');
    expect(bySmk.single.fwJobNo, 'FW2611-0005');
    expect(bySmk.single.rows.single.jobNo, 'MY002606241');
    expect(bySmk.single.total, 2);
    expect(filterReleaseCards(cards, '6986').single.fwJobNo, 'FW2611-0006');
    expect(filterReleaseCards(cards, 'MY002606242').single.rows.single.smkNo, 'J25D11006879');
    expect(filterReleaseCards(cards, 'X999'), isEmpty);
    expect(filterReleaseCards(cards, '  '), same(cards));
  });

  test('a search reads pending and given together; an SMK no not in the list is found and its release no saved', () async {
    final api = _Api();
    when(() => api.releaseNos(any(), any(), pending: any(named: 'pending'))).thenAnswer((_) async => _page);
    when(() => api.releaseBySmk('J25D11007074')).thenAnswer((_) async => _found);
    when(() => api.saveReleaseBySmk('J25D11007074', 'R-777')).thenAnswer((_) async => const SmkRelease(
        smkNo: 'J25D11007074', jobId: 9, jobNo: 'MY002606900', leg: 1, formType: 'K8', releaseNo: 'R-777', onJobNow: true));
    final cubit = ReleaseNosCubit(api, now: DateTime(2026, 11, 30));
    await cubit.load();
    verify(() => api.releaseNos(any(), any(), pending: true)).called(1);

    await cubit.setSearch('J25D11007074');
    verify(() => api.releaseNos(any(), any(), pending: null)).called(1);
    expect(cubit.state.visibleCards, isEmpty);

    await cubit.findSmk();
    expect(cubit.state.found?.jobNo, 'MY002606900');
    expect(() => cubit.saveFound(' '), throwsA(isA<Object>()));
    await cubit.saveFound(' R-777 ');
    expect(cubit.state.found?.releaseNo, 'R-777');
    expect(cubit.state.savingKey, isNull);
    await cubit.close();
  });

  testWidgets('the tab has the SMK search; a missing SMK no shows Find, then the release no box', (tester) async {
    final api = _Api();
    when(() => api.releaseNos(any(), any(), pending: any(named: 'pending'))).thenAnswer((_) async => _page);
    when(() => api.releaseBySmk('J25D11007074')).thenAnswer((_) async => _found);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ReleaseNosTab(api: api))));
    await tester.pumpAndSettle();
    expect(find.text('FW2611-0005'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('release-smk-search')), '6986');
    await tester.pumpAndSettle();
    expect(find.text('FW2611-0006'), findsOneWidget);
    expect(find.text('FW2611-0005'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('release-smk-search')), 'J25D11007074');
    await tester.pumpAndSettle();
    expect(find.text('Find this SMK no'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('release-smk-find')));
    await tester.pumpAndSettle();
    expect(find.text('SMK J25D11007074'), findsOneWidget);
    expect(find.text('Release no not given yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('release-smk-box')), findsOneWidget);
  });
}
