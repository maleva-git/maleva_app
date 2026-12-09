import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/features/planning/bloc/plan_cubit.dart';
import 'package:maleva/features/planning/bloc/plan_state.dart';
import 'package:maleva/features/planning/data/planning_board_stops.dart';
import 'package:maleva/features/planning/models/plan_header.dart';
import 'package:maleva/features/planning/models/plan_line.dart';
import 'package:mocktail/mocktail.dart';

import 'plan_test_support.dart';

/// The owner's example: a plan for Mon 23 Nov; the truck ends at its job's DEST.
const monday = PlanHeader(
    planningNo: 'PL000000783',
    planningDate: '2026-11-23',
    pickupFromDate: '2026-11-23',
    pickupToDate: '2026-11-23');

PlanLine job(int so,
        {int truckId = 64,
        String truck = 'WA 1234',
        String dest = 'WESTPORTS'}) =>
    PlanLine(
      saleOrderMasterRefId: so,
      jobNo: 'TR$so',
      truckName: truck,
      truckRefid: truckId,
      destination: dest,
      customerName: 'CUSTOMER $so',
      status: 'Pending',
    );

void main() {
  group('collect', () {
    test("sends the job's DEST with the plan's FROM / TO", () {
      expect(
          PlanningBoardStops.collect(monday, [job(1, dest: ' WESTPORTS ')]), [
        {
          'truckRefId': 64,
          'kind': 'DESTINATION',
          'location': 'WESTPORTS',
          'fromDate': '2026-11-23',
          'toDate': '2026-11-23'
        },
      ]);
    });

    test(
        'a FROM to TO plan keeps both dates; the server writes DEST on the day after TO',
        () {
      const twoDays =
          PlanHeader(pickupFromDate: '2026-11-22', pickupToDate: '2026-11-23');
      final stop = PlanningBoardStops.collect(twoDays, [job(1)]).single;
      expect(stop['fromDate'], '2026-11-22');
      expect(stop['toDate'], '2026-11-23');
    });

    test("leaves out rows with no truck, or an empty or '-' DEST", () {
      expect(
          PlanningBoardStops.collect(monday,
              [job(1, truckId: 0), job(2, dest: '-'), job(3, dest: '  ')]),
          isEmpty);
    });

    test('nothing without a FROM date; a missing TO is sent as null', () {
      expect(PlanningBoardStops.collect(const PlanHeader(), [job(1)]), isEmpty);
      expect(
          PlanningBoardStops.collect(
                  const PlanHeader(pickupFromDate: '2026-11-23'), [job(1)])
              .single['toDate'],
          isNull);
    });

    test(
        "one truck with several jobs: sent in row order, so the board keeps the last job's DEST",
        () {
      final stops = PlanningBoardStops.collect(monday, [
        job(1, dest: 'KLANG'),
        job(2, truckId: 13, dest: 'NORTHPORT'),
        job(3, dest: 'PASIR GUDANG')
      ]);
      expect([
        for (final s in stops)
          if (s['truckRefId'] == 64) s['location']
      ], [
        'KLANG',
        'PASIR GUDANG'
      ]);
    });
  });

  group('plan save', () {
    setUpAll(() {
      registerFallbackValue(<String, dynamic>{});
      registerFallbackValue(<Map<String, dynamic>>[]);
    });

    late MockPlanningRepository repo;
    setUp(() {
      repo = stubbedRepo();
      when(() => repo.save(any()))
          .thenAnswer((_) async => {'ok': true, 'message': '', 'id': 900});
      when(() => repo.load(
              id: any(named: 'id'), planningNo: any(named: 'planningNo')))
          .thenAnswer((_) async =>
              LoadedPlan(editId: 900, header: const {}, lines: [job(1)]));
    });

    PlanCubit build() => PlanCubit(
        repo: repo,
        rtiFromPlanning: FakeRtiFromPlanning(),
        clock: () => DateTime(2026, 11, 23, 9));
    PlanState seeded(List<PlanLine> rows) => PlanState(
        phase: PlanPhase.ready,
        actions: const {'VIEW', 'CREATE', 'EDIT', 'DELETE'},
        header: monday,
        rows: rows);

    blocTest<PlanCubit, PlanState>(
        'sends the DESTs after the plan saved and says how many were written',
        setUp: () =>
            when(() => repo.saveBoardStops(any(), planningId: any(named: 'planningId')))
                .thenAnswer((_) async => const BoardStopsResult(
                    cellsWritten: 1, skippedTruckRefIds: [13])),
        build: build,
        seed: () => seeded(
            [job(1), job(2, truckId: 13, truck: 'WB 8020', dest: 'KLANG')]),
        act: (c) => c.save(),
        verify: (c) {
          final calls = verifyInOrder([
            () => repo.save(any()),
            () => repo.saveBoardStops(captureAny(),
                planningId: any(named: 'planningId'))
          ]);
          final stops = calls[1].captured.single as List<Map<String, dynamic>>;
          expect(stops.map((s) => s['location']), ['WESTPORTS', 'KLANG']);
        },
        expect: () => contains(isA<PlanState>().having(
            (s) => s.notice?.message,
            'notice',
            'Planning saved successfully · 1 truck location updated; not on the Truck Location Board: WB 8020')));

    blocTest<PlanCubit, PlanState>(
        'no DEST left: the board is still called with the plan id, to clear old places',
        setUp: () => when(() => repo.saveBoardStops(any(),
                planningId: any(named: 'planningId')))
            .thenAnswer((_) async => const BoardStopsResult(cellsCleared: 2)),
        build: build,
        seed: () => seeded([job(1, dest: '')]),
        act: (c) => c.save(),
        verify: (_) {
          final call = verify(() => repo.saveBoardStops(captureAny(),
              planningId: captureAny(named: 'planningId')));
          expect(call.captured, [isEmpty, 900]);
        },
        expect: () => contains(isA<PlanState>().having(
            (s) => s.notice?.message,
            'notice',
            'Planning saved successfully · 2 old truck locations cleared')));

    blocTest<PlanCubit, PlanState>(
        'a board failure keeps the saved plan and says so',
        setUp: () => when(() =>
            repo.saveBoardStops(any(),
                planningId: any(named: 'planningId'))).thenThrow(
            const ApiFailure('Truck 99 is not on the truck location board')),
        build: build,
        seed: () => seeded([job(1)]),
        act: (c) => c.save(),
        verify: (c) {
          expect(c.state.editId, 900);
          expect(c.state.saving, isFalse);
        },
        expect: () => contains(isA<PlanState>().having(
            (s) => s.notice?.message,
            'notice',
            startsWith(
                'The plan is saved, but the truck locations were not: Truck 99 is not on the truck location board'))));
  });
}
