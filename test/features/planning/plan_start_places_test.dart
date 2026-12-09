import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/planning/bloc/plan_cubit.dart';
import 'package:maleva/features/planning/bloc/plan_state.dart';
import 'package:maleva/features/planning/data/planning_board_stops.dart';
import 'package:maleva/features/planning/models/plan_line.dart';
import 'package:mocktail/mocktail.dart';

import 'plan_test_support.dart';

/// The board week of Sun 22 Nov 2026: truck 64 worked plan PL000000842 on Mon 23,
/// ending at SINGAPORE; truck 13 had a place typed by hand.
final week = <String, dynamic>{
  'days': [
    '2026-11-22',
    '2026-11-23',
    '2026-11-24',
    '2026-11-25',
    '2026-11-26',
    '2026-11-27',
    '2026-11-28'
  ],
  'rows': [
    {
      'truckRefId': 64,
      'cells': [
        {'kind': 'NONE', 'place': ''},
        {
          'kind': 'WORKING',
          'place': 'SINGAPORE',
          'planNo': 'PL000000842',
          'route': 'PTP → SINGAPORE'
        },
      ],
    },
    {
      'truckRefId': 13,
      'cells': [
        {'kind': 'NONE', 'place': ''},
        {'kind': 'HAND', 'place': 'WORKSHOP'},
      ],
    },
  ],
};

void main() {
  test('the day before FROM, across a month', () {
    expect(PlanStartPlace.dayBefore('2026-11-24'), '2026-11-23');
    expect(PlanStartPlace.dayBefore('2026-12-01 08:00'), '2026-11-30');
    expect(PlanStartPlace.dayBefore(''), isNull);
  });

  test("reads only trucks working on a plan that day, at that plan's DEST", () {
    expect(PlanStartPlace.fromWeek(week, '2026-11-23'),
        {64: const PlanStartPlace(place: 'SINGAPORE', planNo: 'PL000000842')});
    expect(PlanStartPlace.fromWeek(week, '2026-12-01'), isEmpty);
  });

  test("ORIGIN stays the job's origin; the truck's place from yesterday's plan is given beside it", () {
    const state = PlanState(startPlaces: {64: PlanStartPlace(place: 'SINGAPORE')});
    expect(state.startPlaceOf(PlanLine(truckRefid: 64, origin: 'PTP'))?.place, 'SINGAPORE');
    expect(state.startPlaceOf(PlanLine(truckRefid: 13, origin: 'PTP')), isNull);
    expect(state.startPlaceOf(PlanLine(origin: 'PTP')), isNull);
  });

  test("opening the screen asks the board for the FROM day's start places",
      () async {
    final repo = stubbedRepo();
    when(() => repo.startPlaces(any())).thenAnswer(
        (_) async => {64: const PlanStartPlace(place: 'SINGAPORE')});
    final cubit = PlanCubit(
        repo: repo,
        rtiFromPlanning: FakeRtiFromPlanning(),
        clock: () => DateTime(2026, 11, 24, 9));
    await cubit.start();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.startPlaces[64]?.place, 'SINGAPORE');
    verify(() => repo.startPlaces('2026-11-24')).called(1);
    await cubit.close();
  });
}
