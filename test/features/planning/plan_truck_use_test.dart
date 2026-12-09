import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/planning/data/plan_truck_use.dart';
import 'package:maleva/features/planning/models/fleet_options.dart';
import 'package:maleva/features/planning/models/plan_line.dart';
import 'package:maleva/features/planning/view/phone/phone_by_truck_view.dart';
import 'package:maleva/features/planning/widgets/phone_plan_bars.dart';

void main() {
  const fleet = [
    TruckOption(id: 1, name: 'QD 7151'),
    TruckOption(id: 2, name: 'BPR 7151'),
    TruckOption(id: 3, name: 'APL 7151', raw: {'truckStatus': 'WORKSHOP'}),
    TruckOption(id: 4, name: 'JTB 7151'),
  ];

  test("counts the fleet trucks used, the free ones (workshop last) and jobs with no truck", () {
    final use = PlanTruckUse.of([
      PlanLine(uid: 1, truckRefid: 1),
      PlanLine(uid: 2, truckRefid: 1),
      PlanLine(uid: 3, truckRefid: 99), // an outside truck: not in the fleet
      PlanLine(uid: 4),
    ], fleet);
    expect((use.fleetSize, use.fleetUsed, use.jobsWithoutTruck, use.percent), (4, 1, 1, 25));
    expect(use.free.map((t) => t.name), ['BPR 7151', 'JTB 7151', 'APL 7151']);
  });

  test('labels one plan day or a range', () {
    expect(planDaysLabel('2026-11-25', '2026-11-25'), 'Wed 25 Nov');
    expect(planDaysLabel('2026-11-25', '2026-11-26'), 'Wed 25 – Thu 26 Nov');
    expect(planDaysLabel('2026-11-30', '2026-12-01'), 'Mon 30 Nov – Tue 1 Dec');
    expect(planDaysLabel('', ''), '');
  });

  test('By truck: no-truck jobs first, then trucks by first pickup, jobs by trip', () {
    final lanes = TruckLane.group([
      PlanLine(uid: 1, truckRefid: 2, truckName: 'BPR 7151', sPickupDate: '2026-11-25 07:00', tripNo: 2),
      PlanLine(uid: 2, truckRefid: 1, truckName: 'QD 7151', sPickupDate: '2026-11-25 06:00'),
      PlanLine(uid: 3, sPickupDate: '2026-11-25 09:00'),
      PlanLine(uid: 4, truckRefid: 2, truckName: 'BPR 7151', sPickupDate: '2026-11-25 10:00', tripNo: 1),
    ]);
    expect(lanes.map((l) => l.truckName), ['', 'QD 7151', 'BPR 7151']);
    expect(lanes.last.jobs.map((j) => j.uid), [4, 1]);
  });
}
