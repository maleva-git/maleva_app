import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/rti/rti_api.dart';
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/view/work_time_picker.dart';

/// sa4 (owner 2026-11-18): the staff agent's work time, same limits as the server.
void main() {
  final now = DateTime(2026, 11, 18, 21, 0);

  test('a time today, earlier than now, can be sent', () {
    expect(workTimeProblem(DateTime(2026, 11, 18, 19, 30), now), isNull);
    expect(workTimeProblem(now.add(const Duration(minutes: 5)), now), isNull);
  });

  test('a later time or one older than 3 days is refused', () {
    expect(workTimeProblem(now.add(const Duration(hours: 1)), now), 'The work time cannot be later than now.');
    expect(workTimeProblem(DateTime(2026, 11, 14, 10, 0), now), startsWith('Pick a time in the last 3 days'));
  });

  test('the time goes to the server as local time without a zone', () {
    expect(RtiApi.workTimeParam(DateTime(2026, 11, 8, 7, 5)), '2026-11-08T07:05:00');
  });
}
