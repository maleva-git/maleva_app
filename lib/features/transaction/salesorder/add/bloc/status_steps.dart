import 'package:maleva/features/operations/models/job_all_status_model.dart';

/// The job type's statuses read as the job's path (the web's `sale-order/utils/statusSteps.ts`):
/// they come in working order (Master > JobStatus Details), so each one is a step - done, the one
/// the job is in now, the next one, or a later one.
enum JobStepState { done, now, next, later }

class StatusStep {
  const StatusStep(this.step, this.total, this.state);

  /// 1 for the first status of the job type.
  final int step;
  final int total;
  final JobStepState state;

  @override
  bool operator ==(Object other) =>
      other is StatusStep && other.step == step && other.total == total && other.state == state;

  @override
  int get hashCode => Object.hash(step, total, state);

  @override
  String toString() => 'StatusStep($step of $total, ${state.name})';
}

String _name(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim().toUpperCase();

/// Statuses that are not a step of the path (owner 2026-11-17): Z-CANCEL ends a job at any point,
/// and TBA is a job that is not confirmed yet. They stay in the list, without a step number.
const Set<String> _offPath = {'Z-CANCEL', 'TBA'};

/// A job in one of these has no next step either.
const Set<String> _endsTheJob = {'Z-CANCEL'};

bool isOffPath(String statusName) => _offPath.contains(_name(statusName));

/// The step of every status of the path, by status id. With no current status (0), one that is not
/// in the list, or TBA, nothing is done yet and the first status is next. A cancelled job
/// (Z-CANCEL) has nothing done and no next step. Z-CANCEL and TBA themselves get no entry.
Map<int, StatusStep> statusSteps(List<JobAllStatusModel> statuses, int currentStatusId) {
  final path = [for (final s in statuses) if (s.Status > 0 && !isOffPath(s.StatusName)) s];
  final nowIndex = currentStatusId <= 0 ? -1 : path.indexWhere((s) => s.Status == currentStatusId);
  var ended = false;
  if (currentStatusId > 0) {
    for (final s in statuses) {
      if (s.Status == currentStatusId && _endsTheJob.contains(_name(s.StatusName))) ended = true;
    }
  }
  final steps = <int, StatusStep>{};
  for (var i = 0; i < path.length; i++) {
    final JobStepState state;
    if (i == nowIndex) {
      state = JobStepState.now;
    } else if (i < nowIndex) {
      state = JobStepState.done;
    } else if (i == nowIndex + 1 && !ended) {
      state = JobStepState.next;
    } else {
      state = JobStepState.later;
    }
    steps[path[i].Status] = StatusStep(i + 1, path.length, state);
  }
  return steps;
}
