import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/lookups/job_steps.dart';
import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/core/sale_order/sale_order_api.dart';
import 'package:maleva/core/vessel_master/vessel_master_api.dart';
import 'package:maleva/features/operations/models/job_all_status_model.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_bloc.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_event.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';
import 'package:maleva/features/transaction/salesorder/add/data/salesorderadd_repository.dart';
import 'package:mocktail/mocktail.dart';

import 'sale_order_save_body_test.dart' show form;

class _Context extends Mock implements BuildContext {}

class _SaleOrders extends Mock implements SaleOrderApi {}

class _VesselMasters extends Mock implements VesselMasterApi {}

class _Repository extends Mock implements SalesOrderAddRepository {}

const _products = <Map<String, dynamic>>[
  {'id': 54, 'productCode': 'BOARD', 'productName': 'BOARDING CHARGES', 'saleRate': 60},
  {'id': 14, 'productCode': 'PTW', 'productName': 'PTW', 'saleRate': 95},
];

SaleEditDetailModel _ptw() => SaleEditDetailModel(0, 0, 14, 0, 0, 0, 2, 0, 0, 0, 0, 0, 95, 0, 190, 'PTW', 'PTW', '', 190, 1);

SaleEditDetailModel _board() =>
    SaleEditDetailModel(0, 0, 54, 0, 0, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 'BOARD', 'BOARDING CHARGES', '', 0, 1);

/// Berth or Boat and the boarding charge line (change sale-order-web-parity).
void main() {
  late _Repository repository;

  setUp(() {
    repository = _Repository();
    when(() => repository.selectProducts()).thenAnswer((_) async => _products);
  });

  SalesOrderAddBloc build() =>
      SalesOrderAddBloc(_Context(), repository, saleOrders: _SaleOrders(), vesselMasters: _VesselMasters());

  SalesOrderAddLoaded last(SalesOrderAddBloc bloc) => bloc.state as SalesOrderAddLoaded;

  SalesOrderAddLoaded withPtw() => form().copyWith(productViewList: [_ptw()], productIds: [14]);

  blocTest<SalesOrderAddBloc, SalesOrderAddState>(
    'picking BOAT adds no item line',
    build: build,
    seed: withPtw,
    act: (b) => b.add(BerthOrBoatSelected(off: false, value: 'BOAT')),
    verify: (b) {
      expect(last(b).loadBy, 'BOAT');
      expect(last(b).productViewList.map((l) => l.ProductCode), ['PTW']);
      verifyNever(() => repository.selectProducts());
    },
  );

  blocTest<SalesOrderAddBloc, SalesOrderAddState>(
    "Maleva's boat adds the boarding charge at 54 as its own line",
    build: build,
    seed: () => withPtw().copyWith(loadBy: 'BOAT'),
    act: (b) => b.add(BoatNameSelected(off: false, value: 'MALEVA')),
    verify: (b) {
      final s = last(b);
      expect(s.boatName, 'MALEVA');
      expect(s.productViewList.map((l) => l.ProductCode), ['PTW', 'BOARD']);
      expect(s.productViewList.last.SalesRate, 54);
      expect(s.productViewList.first.SalesRate, 95, reason: 'the typed line is not touched');
      expect(s.productIds, [14, 54]);
      expect(s.boatNotice, contains('BOARDING CHARGES'));
    },
  );

  blocTest<SalesOrderAddBloc, SalesOrderAddState>(
    "the agent's boat takes only the boarding charge line out",
    build: build,
    seed: () => form().copyWith(
        loadBy: 'BOAT', boatName: 'MALEVA', productViewList: [_ptw(), _board()], productIds: [14, 54]),
    act: (b) => b.add(BoatNameSelected(off: false, value: 'AGENT')),
    verify: (b) {
      expect(last(b).boatName, 'AGENT');
      expect(last(b).productViewList.map((l) => l.ProductCode), ['PTW']);
      expect(last(b).productIds, [14]);
    },
  );

  blocTest<SalesOrderAddBloc, SalesOrderAddState>(
    'going back to BERTH clears the boat name and its boarding charge',
    build: build,
    seed: () => form().copyWith(
        loadBy: 'BOAT', boatName: 'MALEVA', productViewList: [_ptw(), _board()], productIds: [14, 54]),
    act: (b) => b.add(BerthOrBoatSelected(off: false, value: 'BERTH')),
    verify: (b) {
      expect(last(b).loadBy, 'BERTH');
      expect(last(b).boatName, '');
      expect(last(b).productViewList.map((l) => l.ProductCode), ['PTW']);
    },
  );

  blocTest<SalesOrderAddBloc, SalesOrderAddState>(
    'the off vessel side keeps its own choice and never changes the item lines',
    build: build,
    seed: () => withPtw().copyWith(loadBy: 'BERTH'),
    act: (b) => b
      ..add(BerthOrBoatSelected(off: true, value: 'BOAT'))
      ..add(BoatNameSelected(off: true, value: 'MALEVA'))
      ..add(BerthOrBoatSelected(off: true, value: 'BERTH')),
    verify: (b) {
      final s = last(b);
      expect(s.loadBy, 'BERTH');
      expect(s.offLoadBy, 'BERTH');
      expect(s.offBoatName, '');
      expect(s.productViewList.map((l) => l.ProductCode), ['PTW']);
      verifyNever(() => repository.selectProducts());
    },
  );

  blocTest<SalesOrderAddBloc, SalesOrderAddState>(
    'a product list without BOARD adds nothing and says so',
    build: build,
    setUp: () => when(() => repository.selectProducts()).thenAnswer((_) async => const []),
    seed: () => withPtw().copyWith(loadBy: 'BOAT'),
    act: (b) => b.add(BoatNameSelected(off: false, value: 'MALEVA')),
    verify: (b) {
      expect(last(b).productViewList.map((l) => l.ProductCode), ['PTW']);
      expect(last(b).boatNotice, contains('not found'));
    },
  );

  blocTest<SalesOrderAddBloc, SalesOrderAddState>(
    'another job type clears the job status; the same job type keeps it',
    build: build,
    setUp: () => when(() => repository.selectAllJobStatus(any())).thenAnswer(
        (_) async => JobSteps(const [], [JobAllStatusModel(1, 2, 3, 'ASSIGNED', '', 0, 0)])),
    seed: () => form().copyWith(jobTypeId: 1, txtJobType: 'A', statusId: 6, txtJobStatus: 'DROP DONE'),
    act: (b) => b.add(JobTypeSelected('A', 1)),
    verify: (b) {
      expect(last(b).statusId, 6, reason: 'the same job type was picked again');
    },
  );

  blocTest<SalesOrderAddBloc, SalesOrderAddState>(
    'another job type clears the job status',
    build: build,
    setUp: () => when(() => repository.selectAllJobStatus(any())).thenAnswer(
        (_) async => JobSteps(const [], [JobAllStatusModel(1, 2, 3, 'ASSIGNED', '', 0, 0)])),
    seed: () => form().copyWith(jobTypeId: 1, txtJobType: 'A', statusId: 6, txtJobStatus: 'DROP DONE'),
    act: (b) => b.add(JobTypeSelected('B', 2)),
    verify: (b) {
      expect(last(b).jobTypeId, 2);
      expect(last(b).statusId, 0);
      expect(last(b).txtJobStatus, '');
    },
  );
}
