import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/dashboard/common_tabs/vesselplanningweb/models/plan_days.dart';

void main() {
  test('a saved day is shown as day/month/year; empty and other text are left alone', () {
    expect(planDay('2026-11-18'), '18/11/2026');
    expect(planDay('2026-11-18T00:00:00'), '18/11/2026');
    expect(planDay(null), '');
    expect(planDay('18 Nov'), '18 Nov');
  });
}
