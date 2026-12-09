import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/operations/models/job_all_status_model.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/status_steps.dart';

JobAllStatusModel _status(int id, String name, int sort) => JobAllStatusModel(sort, 1, id, name, '', 0, sort);

final _statuses = [
  _status(3, 'ASSIGNED', 0),
  _status(5, 'PICK UP DONE', 1),
  _status(6, 'DROP DONE', 2),
  _status(7, 'AT WAREHOUSE ', 3),
  _status(11, 'TBA', 4),
  _status(12, 'Z-CANCEL ', 5),
];

void main() {
  test('numbers the path and marks done, now, next and later', () {
    final steps = statusSteps(_statuses, 5);
    expect(steps[3], const StatusStep(1, 4, JobStepState.done));
    expect(steps[5], const StatusStep(2, 4, JobStepState.now));
    expect(steps[6], const StatusStep(3, 4, JobStepState.next));
    expect(steps[7], const StatusStep(4, 4, JobStepState.later));
  });

  test('Z-CANCEL and TBA are not steps', () {
    final steps = statusSteps(_statuses, 5);
    expect(steps.containsKey(11), isFalse);
    expect(steps.containsKey(12), isFalse);
    expect(isOffPath(' z-cancel '), isTrue);
    expect(isOffPath('ASSIGNED'), isFalse);
  });

  test('with no status, or a job in TBA, nothing is done and the first step is next', () {
    for (final current in [0, 11, 99]) {
      final steps = statusSteps(_statuses, current);
      expect(steps[3]!.state, JobStepState.next, reason: 'current $current');
      expect(steps.values.any((s) => s.state == JobStepState.done || s.state == JobStepState.now), isFalse);
    }
  });

  test('a cancelled job has nothing done and no next step', () {
    final steps = statusSteps(_statuses, 12);
    expect(steps.values.every((s) => s.state == JobStepState.later), isTrue);
  });

  test('the last step has no next', () {
    final steps = statusSteps(_statuses, 7);
    expect(steps[7]!.state, JobStepState.now);
    expect(steps.values.any((s) => s.state == JobStepState.next), isFalse);
  });
}
