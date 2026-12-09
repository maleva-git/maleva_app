import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/vessel_time_must.dart';

import 'sale_order_save_body_test.dart' show form;

const _mayFill = {
  'chkLETA': true, 'chkLETB': true, 'chkLETD': true, 'chkOETA': true,
  'txtLPort': true, 'txtOPort': true, 'txtLoadingVessel': true, 'txtOffVessel': true,
};

SalesOrderAddLoaded _job({int editId = 0, String jobType = 'ANY JOB TYPE'}) =>
    form(editId: editId).copyWith(txtJobType: jobType, fieldPermission: _mayFill);

/// Change job-type-must-fill: a new job needs the boxes its job type ticks "Must fill".
void main() {
  test('reads the must-fill names from the job type rows', () {
    expect(
        mustFillNames([(name: ' o  port ', mandatory: 1), (name: 'L PORT', mandatory: 0), (name: 'L ETA', mandatory: 1)]),
        {'O PORT', 'L ETA'});
  });

  test('nothing ticked must-fill: nothing is asked for, whatever the job type is called', () {
    for (final name in ['SEA FRIEGHT IMPORT', 'VESSEL TO VESSEL', 'OFFLAND VESSEL']) {
      expect(missingMustFill(_job(jobType: name), const {}), isNull, reason: name);
    }
  });

  test('each must-fill box is asked for in screen order, with its own message', () {
    const must = {'L PORT', 'O ETA', 'O ETB'};
    var s = _job();
    expect(missingMustFill(s, must), 'Please select Loading Port (L Port)');
    s = s.copyWith(txtLPort: 'PTP');
    expect(missingMustFill(s, must), 'Please enter Off Vessel ETA');
    s = s.copyWith(checkBoxValueOETA: true);
    expect(missingMustFill(s, must), 'Please enter Off Vessel ETB');
    expect(missingMustFill(s.copyWith(checkBoxValueOETB: true), must), isNull);
  });

  test('vessel names can be must-fill', () {
    expect(missingMustFill(_job(), const {'OFF VESSEL NAME'}), 'Please enter Off Vessel name');
    expect(missingMustFill(_job().copyWith(txtOffVessel: 'MV TEST'), const {'OFF VESSEL NAME'}), isNull);
  });

  test('a box the job type does not show is not asked for', () {
    expect(missingMustFill(_job().copyWith(visibleOETA: false), const {'O ETA'}), isNull);
  });

  test('a box the person may not fill is not asked for', () {
    expect(missingMustFill(_job().copyWith(fieldPermission: const {}), const {'O ETA', 'L PORT'}), isNull);
  });

  test('the job type name decides nothing', () {
    expect(missingMustFill(_job(jobType: 'VESSEL TO VESSEL'), const {'O ETA'}), 'Please enter Off Vessel ETA');
  });

  test('a saved job is checked the same as a new job', () {
    final saved = _job(editId: 77);
    expect(missingMustFill(saved, const {'O ETA', 'L PORT'}), 'Please select Loading Port (L Port)');
    expect(missingMustFill(saved.copyWith(txtLPort: 'PTP'), const {'O ETA', 'L PORT'}), 'Please enter Off Vessel ETA');
    expect(missingMustFill(saved, const {}), isNull);
  });
}
