/// The vessel berth alarm push (backend `BerthAlarmService`, type `VESSEL_BERTH_ALARM`, link `/vessel-berth-alarm/{id}`):
/// it rings the alarm tone and opens the ring screen [berthAlarmPath] for that alarm.
const String berthAlarmPushType = 'VESSEL_BERTH_ALARM';

/// The ring screen of one alarm: `/vessel_berth_alarm/12`.
const String berthAlarmPath = '/vessel_berth_alarm';

/// The local notification payload for a berth alarm push carries the route ("VESSEL_BERTH_ALARM|/vessel_berth_alarm/12").
const String _mark = '|';

bool isBerthAlarmType(String? type) => type == berthAlarmPushType;

/// The alarm id in the push link `/vessel-berth-alarm/12`; null when there is none.
int? berthAlarmIdFromLink(String? link) {
  if (link == null) return null;
  final match = RegExp(r'/vessel-berth-alarm/(\d+)').firstMatch(link);
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// Where a berth alarm push or notice opens: its ring screen (or the list of my alarms when the link has no id).
String? berthAlarmRouteFor(String? type, String? link) {
  if (!isBerthAlarmType(type)) return null;
  final id = berthAlarmIdFromLink(link);
  return id == null ? berthAlarmPath : '$berthAlarmPath/$id';
}

String? berthAlarmRouteForPush(Map<String, dynamic>? data) =>
    data == null ? null : berthAlarmRouteFor(data['type']?.toString(), data['link']?.toString());

/// The local notification payload for a berth alarm push; null for any other push.
String? berthAlarmPayloadForPush(Map<String, dynamic> data) {
  final route = berthAlarmRouteForPush(data);
  return route == null ? null : '$berthAlarmPushType$_mark$route';
}

/// The route in a local notification payload made by [berthAlarmPayloadForPush].
String? berthAlarmRouteForPayload(String? payload) {
  if (payload == null) return null;
  if (payload == berthAlarmPushType) return berthAlarmPath;
  const prefix = '$berthAlarmPushType$_mark';
  if (!payload.startsWith(prefix)) return null;
  final route = payload.substring(prefix.length);
  return route.startsWith(berthAlarmPath) ? route : null;
}
