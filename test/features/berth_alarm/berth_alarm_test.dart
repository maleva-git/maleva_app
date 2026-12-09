import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/berth_alarm/berth_alarm_api.dart';
import 'package:maleva/features/berth_alarm/push_route.dart';
import 'package:maleva/features/mail_monitor/mine/push_route.dart';

void main() {
  group('berth alarm push route', () {
    test('a berth alarm push opens its ring screen', () {
      final data = {'type': 'VESSEL_BERTH_ALARM', 'link': '/vessel-berth-alarm/12'};
      expect(routeForPush(data), '/vessel_berth_alarm/12');
      expect(routeForPayload(berthAlarmPayloadForPush(data)), '/vessel_berth_alarm/12');
    });

    test('without an id it opens my alarms; other pushes are not berth alarms', () {
      expect(berthAlarmRouteFor('VESSEL_BERTH_ALARM', null), '/vessel_berth_alarm');
      expect(berthAlarmRouteForPush({'type': 'RTI_STOPS_TODAY'}), isNull);
      expect(berthAlarmPayloadForPush({'type': 'MAIL_UNREAD'}), isNull);
      expect(berthAlarmRouteForPayload('MAIL_UNREAD'), isNull);
    });
  });

  test('reads the Java BerthAlarmDto as it is', () {
    final alarm = BerthAlarm.fromJava({
      'id': 12,
      'vesselName': 'CMA CGM PETRA',
      'port': 'WESTPORT',
      'etb': '2026-11-24T10:30:00',
      'jobs': [
        {'saleOrderId': 1, 'jobNo': 'MY001', 'leg': 'LOADING', 'etb': '2026-11-24T10:30:00', 'employeeId': 11, 'employeeName': 'Shalini'},
        {'saleOrderId': 2, 'jobNo': 'MY002', 'leg': 'OFF', 'employeeName': 'Ravi'},
      ],
      'people': [
        {'employeeId': 50, 'name': 'Ali', 'why': 'OFFICER', 'rings': 1, 'ackAt': null},
      ],
      'myWhy': 'OFFICER',
      'myAckAt': null,
    });
    expect(alarm.vesselName, 'CMA CGM PETRA');
    expect(alarm.etb, DateTime(2026, 11, 24, 10, 30));
    expect(alarm.jobs.map((j) => '${j.jobNo} ${j.legName} ${j.employeeName}'), ['MY001 Loading Shalini', 'MY002 Off Ravi']);
    expect(alarm.people.single.whyName, 'Boarding officer');
    expect(alarm.waitingForMe, isTrue);
  });
}
