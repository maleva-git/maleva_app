import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// Vessel berth alarm (owner 2026-11-24, backend change vessel-berth-alarm): 30 minutes before a vessel's ETB the phones
/// of the port's boarding officers, the jobs' CS people, their team leaders and the Super Admins ring. Read straight
/// from the shared Java `/api/vessel-berth-alarms` (company and person come from the sign-in on the server).
class BerthAlarmApi {
  BerthAlarmApi(this._dio);

  final Dio _dio;

  /// `GET /api/vessel-berth-alarms/mine`: the signed-in person's alarms of the last hours, not yet "I got it" first.
  Future<List<BerthAlarm>> mine() async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/vessel-berth-alarms/mine')))
          .map(BerthAlarm.fromJava)
          .toList();

  /// `GET /api/vessel-berth-alarms/{id}`: one alarm (vessel, port, ETB, jobs with employee, who rang).
  Future<BerthAlarm> one(int id) async =>
      BerthAlarm.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/vessel-berth-alarms/$id'))));

  /// `POST /api/vessel-berth-alarms/{id}/ack`: "I got it"; the alarm stops ringing for this person.
  Future<BerthAlarm> gotIt(int id) async =>
      BerthAlarm.fromJava(JsonRead.map(await _send(() => _dio.post<dynamic>('/api/vessel-berth-alarms/$id/ack'))));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}

/// One alarm, the Java `BerthAlarmDto` fields as they are.
class BerthAlarm {
  const BerthAlarm({
    required this.id,
    required this.vesselName,
    required this.port,
    required this.etb,
    required this.jobs,
    required this.people,
    this.myWhy,
    this.myAckAt,
  });

  final int id;
  final String vesselName;
  final String port;
  final DateTime? etb;
  final List<BerthAlarmJob> jobs;
  final List<BerthAlarmPerson> people;

  /// Why it rang for me: OFFICER, CS, LEADER or SUPER_ADMIN (null: a Super Admin looking, not rung).
  final String? myWhy;

  /// When I pressed "I got it" (null = not yet).
  final DateTime? myAckAt;

  bool get waitingForMe => myWhy != null && myAckAt == null;

  factory BerthAlarm.fromJava(Map<String, dynamic> j) => BerthAlarm(
        id: JsonRead.integer(j['id']),
        vesselName: JsonRead.string(j['vesselName']),
        port: JsonRead.string(j['port']),
        etb: JsonRead.date(j['etb']),
        jobs: JsonRead.listOfMaps(j['jobs']).map(BerthAlarmJob.fromJava).toList(),
        people: JsonRead.listOfMaps(j['people']).map(BerthAlarmPerson.fromJava).toList(),
        myWhy: JsonRead.stringOrNull(j['myWhy']),
        myAckAt: JsonRead.date(j['myAckAt']),
      );
}

class BerthAlarmJob {
  const BerthAlarmJob({required this.saleOrderId, required this.jobNo, required this.leg, this.etb, this.employeeName});

  final int saleOrderId;
  final String jobNo;

  /// LOADING or OFF.
  final String leg;
  final DateTime? etb;
  final String? employeeName;

  String get legName => leg == 'OFF' ? 'Off' : 'Loading';

  factory BerthAlarmJob.fromJava(Map<String, dynamic> j) => BerthAlarmJob(
        saleOrderId: JsonRead.integer(j['saleOrderId']),
        jobNo: JsonRead.string(j['jobNo']),
        leg: JsonRead.string(j['leg']),
        etb: JsonRead.date(j['etb']),
        employeeName: JsonRead.stringOrNull(j['employeeName']),
      );
}

class BerthAlarmPerson {
  const BerthAlarmPerson({required this.employeeId, required this.name, required this.why, this.ackAt});

  final int employeeId;
  final String name;
  final String why;
  final DateTime? ackAt;

  /// The word shown next to the name.
  String get whyName => switch (why) {
        'OFFICER' => 'Boarding officer',
        'CS' => 'CS (job)',
        'LEADER' => 'Team leader',
        'SUPER_ADMIN' => 'Super Admin',
        _ => why,
      };

  factory BerthAlarmPerson.fromJava(Map<String, dynamic> j) => BerthAlarmPerson(
        employeeId: JsonRead.integer(j['employeeId']),
        name: JsonRead.string(j['name']),
        why: JsonRead.string(j['why']),
        ackAt: JsonRead.date(j['ackAt']),
      );
}
