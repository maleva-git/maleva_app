import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/sea_freight/sea_freight_models.dart';
import 'package:maleva/features/transaction/salesorder/add/sea_freight/sea_freight_cubit.dart';

void main() {
  group('SeaFreightRules', () {
    test('cleans and checks ISO 6346 numbers (same answers as the backend and web)', () {
      expect(SeaFreightRules.clean(' csqu 305438-3 '), 'CSQU3054383');
      expect(SeaFreightRules.checkDigitOk('CSQU3054383'), isTrue);
      expect(SeaFreightRules.checkDigitOk('MSCU1234566'), isTrue);
      expect(SeaFreightRules.checkDigitOk('MAEU1234567'), isTrue);
      expect(SeaFreightRules.checkDigitOk('CSQU3054384'), isFalse);
    });

    test('a garbled number is an error, a wrong check digit only a warning', () {
      expect(SeaFreightRules.hint('ABC12').error, isNotNull);
      expect(SeaFreightRules.hint('CSQU3054384').error, isNull);
      expect(SeaFreightRules.hint('CSQU3054384').warning, isNotNull);
      expect(SeaFreightRules.hint('CSQU3054383').warning, isNull);
    });
  });

  group('SeaFreightDraft', () {
    test('reads the edit answer', () {
      final d = SeaFreightDraft.fromJava({
        'ready': true,
        'freightLoad': 'FCL',
        'cbm': null,
        'containers': [
          {'id': 4, 'containerNo': 'CSQU3054383', 'size': 40, 'type': 'HC', 'sealNo': 'S1', 'weightKg': 1200.5},
        ],
      });
      expect(d.freightLoad, 'FCL');
      expect(d.containers.single.id, 4);
      expect(d.containers.single.summary, "40' HC · seal S1 · 1200.5 kg");
    });

    test('a new job must choose; repeated numbers are refused', () {
      expect(const SeaFreightDraft().problems(isNewJob: true, blNo: ''), ['Sea freight: choose FCL or LCL.']);
      expect(const SeaFreightDraft().problems(isNewJob: false, blNo: ''), isEmpty);
      const twice = SeaFreightDraft(freightLoad: 'FCL', containers: [
        SeaContainer(containerNo: 'CSQU3054383'),
        SeaContainer(containerNo: 'csqu 3054383'),
      ]);
      expect(twice.problems(isNewJob: false, blNo: 'BL1').single, contains('typed twice'));
    });

    test('once FCL or LCL is chosen, a container no. and the BL no. are must', () {
      expect(const SeaFreightDraft(freightLoad: 'LCL').problems(isNewJob: false, blNo: ' '),
          ['Sea freight: type at least one container no.', 'Sea freight: type the BL Copy no.']);
      expect(const SeaFreightDraft(freightLoad: 'FCL', containers: [SeaContainer(containerNo: 'CSQU3054383')])
          .problems(isNewJob: true, blNo: 'MEDUKL1'), isEmpty);
    });

    test('LCL sends the CBM and its containers; FCL sends cleaned containers and no CBM', () {
      const lcl = SeaFreightDraft(freightLoad: 'LCL', cbm: '3.5', containers: [SeaContainer(containerNo: 'CSQU3054383')]);
      expect(lcl.toJava()['cbm'], 3.5);
      expect((lcl.toJava()['containers'] as List).single['containerNo'], 'CSQU3054383');
      const fcl = SeaFreightDraft(freightLoad: 'FCL', cbm: '9', containers: [SeaContainer(id: 2, containerNo: 'csqu-3054383', size: 20)]);
      final body = fcl.toJava();
      expect(body['cbm'], isNull);
      expect((body['containers'] as List).single, {
        'id': 2, 'containerNo': 'CSQU3054383', 'size': 20, 'type': null, 'sealNo': null, 'packages': null, 'weightKg': null, 'cbm': null,
      });
    });
  });

  group('SeaFreightCubit', () {
    SeaFreightCubit cubitWithSeaTypes() => SeaFreightCubit(null)
      ..emit(SeaFreightState(jobTypes: SeaJobTypes.fromJava({
        'ready': true,
        'jobTypes': [
          {'jobTypeId': 3, 'mode': 'IMPORT'},
        ],
      })));

    test('hidden and sends nothing for a job type that is not sea freight', () {
      final cubit = cubitWithSeaTypes()..setJobType(9);
      expect(cubit.state.mode, isNull);
      expect(cubit.request(), isNull);
      expect(cubit.problems(isNewJob: true, blNo: ''), isEmpty);
    });

    test('a sea job type shows the card; typed values stay when the job type changes', () {
      final cubit = cubitWithSeaTypes()
        ..setJobType(3)
        ..setFreightLoad('FCL')
        ..putContainer(null, const SeaContainer(containerNo: 'CSQU3054383'));
      expect(cubit.state.mode, 'IMPORT');
      cubit.setJobType(9);
      expect(cubit.request(), isNull);
      cubit.setJobType(3);
      expect((cubit.request()!['containers'] as List), hasLength(1));
    });

    test('saved values do not replace what was typed', () {
      final cubit = cubitWithSeaTypes()
        ..setJobType(3)
        ..setFreightLoad('LCL')
        ..setSaved({'freightLoad': 'FCL', 'containers': <dynamic>[]});
      expect(cubit.state.draft.freightLoad, 'LCL');
    });

    test('job types not ready (SQL not run): no card', () {
      final cubit = SeaFreightCubit(null)
        ..emit(SeaFreightState(jobTypes: SeaJobTypes.fromJava({'ready': false, 'jobTypes': <dynamic>[]})))
        ..setJobType(3);
      expect(cubit.state.mode, isNull);
    });
  });
}
