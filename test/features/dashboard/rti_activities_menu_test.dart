import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/session/work_jobs.dart';
import 'package:maleva/features/dashboard/work_tabs/work_tabs.dart';

/// RTI Activities in the side menu for the forwarding agent extra job on other dashboards (owner, 2026-11-02).
void main() {
  test('another main role with the forwarding agent job gets the menu entry', () {
    expect(rtiActivitiesInMenu(const WorkJobs(1000, {'FORWARDINGAGENT'})), isTrue);
    expect(rtiActivitiesInMenu(const WorkJobs(300, {'FORWARDINGAGENT'})), isTrue);
    expect(rtiActivitiesInMenu(const WorkJobs(100, {'FORWARDINGAGENT', 'BOARDINGOFFICER'})), isTrue);
  });

  test('no forwarding agent job, no entry', () {
    expect(rtiActivitiesInMenu(const WorkJobs(1000, {})), isFalse);
    expect(rtiActivitiesInMenu(const WorkJobs(1000, {'BOARDINGOFFICER'})), isFalse);
  });

  test('boarding and forwarding agent dashboards already have the tab', () {
    expect(rtiActivitiesInMenu(const WorkJobs(1400, {})), isFalse);
    expect(rtiActivitiesInMenu(const WorkJobs(1400, {'FORWARDINGAGENT'})), isFalse);
    expect(rtiActivitiesInMenu(const WorkJobs(500, {'BOARDINGOFFICER', 'FORWARDINGAGENT'})), isFalse);
    expect(rtiActivitiesInMenu(const WorkJobs(600, {'BOARDINGOFFICERADMIN', 'FORWARDINGAGENT'})), isFalse);
  });
}
