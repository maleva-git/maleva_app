import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// Forwarding Leader (role 1700): the shared Java endpoints the web leader pages use
/// (`/api/forwarding-leader/dashboard`, `/api/forwarding-leader/release-check`). Fields read as Java sends them.
class LeaderApi {
  LeaderApi(this._dio);

  final Dio _dio;

  /// Days [from, to] both included, `yyyy-MM-dd`.
  Future<LeaderDashboard> dashboard(String from, String to) async => LeaderDashboard.fromJava(JsonRead.map(
      await _send(() => _dio.get<dynamic>('/api/forwarding-leader/dashboard', queryParameters: {'from': from, 'to': to}))));

  /// [agentId] null = every agent, 0 = forms with no agent found.
  Future<ReleaseReport> releaseCheck(String from, String to, {int? agentId, bool onlyMissing = false}) async =>
      ReleaseReport.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/forwarding-leader/release-check',
          queryParameters: {'from': from, 'to': to, if (agentId != null) 'agentId': agentId, 'onlyMissing': onlyMissing}))));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}

int _i(Map<String, dynamic> m, String k) => JsonRead.integer(m[k]);

/// The days' FW requests by stage now; openEarlier = earlier requests still not released.
class LeaderRequests {
  const LeaderRequests({this.total = 0, this.notDrafted = 0, this.toDraft = 0, this.drafted = 0, this.submitted = 0,
      this.approved = 0, this.released = 0, this.cancelled = 0, this.openEarlier = 0});

  final int total, notDrafted, toDraft, drafted, submitted, approved, released, cancelled, openEarlier;

  int get pending => notDrafted + toDraft + drafted + submitted + approved;

  /// Released of the live (not cancelled) requests, 0-100.
  int get releasedPercent {
    final live = total - cancelled;
    return live > 0 ? (released * 100 / live).round() : 0;
  }

  factory LeaderRequests.fromJava(Map<String, dynamic> m) => LeaderRequests(
      total: _i(m, 'total'), notDrafted: _i(m, 'notDrafted'), toDraft: _i(m, 'toDraft'), drafted: _i(m, 'drafted'),
      submitted: _i(m, 'submitted'), approved: _i(m, 'approved'), released: _i(m, 'released'), cancelled: _i(m, 'cancelled'),
      openEarlier: _i(m, 'openEarlier'));
}

class LeaderStaff {
  const LeaderStaff({required this.employeeId, this.name, this.drafted = 0, this.submitted = 0, this.released = 0,
      this.fwJobs = 0, this.fwJobsOpen = 0, this.smkIn = 0, this.smkMissing = 0});

  final int employeeId;
  final String? name;
  final int drafted, submitted, released, fwJobs, fwJobsOpen, smkIn, smkMissing;

  factory LeaderStaff.fromJava(Map<String, dynamic> m) => LeaderStaff(
      employeeId: _i(m, 'employeeId'), name: JsonRead.stringOrNull(m['name']), drafted: _i(m, 'drafted'),
      submitted: _i(m, 'submitted'), released: _i(m, 'released'), fwJobs: _i(m, 'fwJobs'), fwJobsOpen: _i(m, 'fwJobsOpen'),
      smkIn: _i(m, 'smkIn'), smkMissing: _i(m, 'smkMissing'));
}

class LeaderAgent {
  const LeaderAgent({required this.employeeId, this.name, this.seals = 0, this.breakSeals = 0, this.clearances = 0, this.pending = 0});

  final int employeeId;
  final String? name;
  final int seals, breakSeals, clearances, pending;

  factory LeaderAgent.fromJava(Map<String, dynamic> m) => LeaderAgent(
      employeeId: _i(m, 'employeeId'), name: JsonRead.stringOrNull(m['name']), seals: _i(m, 'seals'),
      breakSeals: _i(m, 'breakSeals'), clearances: _i(m, 'clearances'), pending: _i(m, 'pending'));
}

class LeaderExcel {
  const LeaderExcel({this.ready = false, this.lastUpload, this.lastBy, this.lastFile, this.uploads = 0, this.rowsUpdated = 0, this.missingSmk = 0});

  final bool ready;
  final DateTime? lastUpload;
  final String? lastBy, lastFile;
  final int uploads, rowsUpdated, missingSmk;

  factory LeaderExcel.fromJava(Map<String, dynamic> m) => LeaderExcel(
      ready: JsonRead.boolean(m['ready']), lastUpload: JsonRead.date(m['lastUpload']), lastBy: JsonRead.stringOrNull(m['lastBy']),
      lastFile: JsonRead.stringOrNull(m['lastFile']), uploads: _i(m, 'uploads'), rowsUpdated: _i(m, 'rowsUpdated'),
      missingSmk: _i(m, 'missingSmk'));
}

class LeaderDashboard {
  const LeaderDashboard({required this.requests, required this.team, required this.agents, required this.excel});

  final LeaderRequests requests;
  final List<LeaderStaff> team;
  final List<LeaderAgent> agents;
  final LeaderExcel excel;

  int get agentsPending => agents.fold(0, (n, a) => n + a.pending);

  factory LeaderDashboard.fromJava(Map<String, dynamic> m) => LeaderDashboard(
        requests: LeaderRequests.fromJava(JsonRead.map(m['requests'])),
        team: [for (final r in JsonRead.listOfMaps(m['team'])) LeaderStaff.fromJava(r)],
        agents: [for (final r in JsonRead.listOfMaps(m['agents'])) LeaderAgent.fromJava(r)],
        excel: LeaderExcel.fromJava(JsonRead.map(m['excel'])),
      );
}

/// One form (job leg) the customs Excel keyed, its release no and who released it.
class ReleaseRow {
  const ReleaseRow({required this.jobId, this.jobNo, this.customer, required this.leg, this.form, this.several = false,
      this.smkNo, this.agentId, this.agentName, this.place, this.releasedAt, this.truck, this.rtiNo, this.releaseNo,
      this.missing = true, this.found = 'NONE'});

  final int jobId, leg;
  final String? jobNo, customer, form, smkNo, agentName, place, truck, rtiNo, releaseNo;
  final bool several, missing;
  final int? agentId;
  final DateTime? releasedAt;

  /// FW_JOB / BY_ORDER / ONLY_STOP / JOB_LEG / NONE: how the agent was found.
  final String found;

  /// "K8 #2" when the job has several of that form, else "K8".
  String get formText => '${form ?? '—'}${several ? ' #$leg' : ''}';

  factory ReleaseRow.fromJava(Map<String, dynamic> m) => ReleaseRow(
      jobId: _i(m, 'jobId'), jobNo: JsonRead.stringOrNull(m['jobNo']), customer: JsonRead.stringOrNull(m['customer']),
      leg: JsonRead.integer(m['leg'], fallback: 1), form: JsonRead.stringOrNull(m['form']), several: JsonRead.boolean(m['several']),
      smkNo: JsonRead.stringOrNull(m['smkNo']), agentId: JsonRead.intOrNull(m['agentId']), agentName: JsonRead.stringOrNull(m['agentName']),
      place: JsonRead.stringOrNull(m['place']), releasedAt: JsonRead.date(m['releasedAt']), truck: JsonRead.stringOrNull(m['truck']),
      rtiNo: JsonRead.stringOrNull(m['rtiNo']), releaseNo: JsonRead.stringOrNull(m['releaseNo']), missing: JsonRead.boolean(m['missing']),
      found: JsonRead.stringOrNull(m['found']) ?? 'NONE');
}

class ReleaseAgent {
  const ReleaseAgent({this.agentId, this.name, this.forms = 0, this.missing = 0});

  final int? agentId;
  final String? name;
  final int forms, missing;

  factory ReleaseAgent.fromJava(Map<String, dynamic> m) => ReleaseAgent(
      agentId: JsonRead.intOrNull(m['agentId']), name: JsonRead.stringOrNull(m['name']), forms: _i(m, 'forms'), missing: _i(m, 'missing'));
}

class ReleaseReport {
  const ReleaseReport({this.keyed = 0, this.given = 0, this.missing = 0, this.agents = const [], this.rows = const []});

  final int keyed, given, missing;
  final List<ReleaseAgent> agents;
  final List<ReleaseRow> rows;

  factory ReleaseReport.fromJava(Map<String, dynamic> m) => ReleaseReport(
        keyed: _i(m, 'keyed'), given: _i(m, 'given'), missing: _i(m, 'missing'),
        agents: [for (final r in JsonRead.listOfMaps(m['agents'])) ReleaseAgent.fromJava(r)],
        rows: [for (final r in JsonRead.listOfMaps(m['rows'])) ReleaseRow.fromJava(r)],
      );
}
