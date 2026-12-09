import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:maleva/core/config/app_config.dart';
import 'package:maleva/core/models/shared/r_t_i_details_view_model.dart';
import 'package:maleva/core/models/shared/r_t_i_master_view_model.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// RTIs as the screens list them: the masters and, flattened, their jobs.
class RtiList {
  const RtiList(this.masters, this.details);

  static const empty = RtiList([], []);

  final List<RTIMasterViewModel> masters;
  final List<RTIDetailsViewModel> details;
}

/// One job on an agent's stop (Java `StopReleaseService.StopJob`, read as it is).
class StopJob {
  const StopJob(
      {required this.jobId, this.jobNo, this.customer, required this.leg, this.formType, this.releaseNo, this.smkNo, this.fwJobNo,
      this.proofFiles = 0, this.smkFirst = false});

  final int jobId;
  final String? jobNo;
  final String? customer;
  final int leg;
  final String? formType;
  final String? releaseNo;

  /// Owner 2026-11-03: the SMK no from the FW job line (the agent sees this, not the job no); null = not typed yet.
  final String? smkNo;

  /// The FW job made from the stop's RTI (FW2611-0003); null when the RTI has no FW job (or on an FW job's own stop).
  final String? fwJobNo;

  /// Owner 2026-11-03: how many release proof files (photo / PDF) this release no has.
  final int proofFiles;

  /// fw6 (owner 2026-11-11): the release no belongs to the SMK no. true = the office has not typed the SMK no on the
  /// FW job yet, so no release no can be given (an older server leaves it out = false).
  final bool smkFirst;

  factory StopJob.fromJava(Map<String, dynamic> json) => StopJob(
        jobId: (json['jobId'] as num?)?.toInt() ?? 0,
        jobNo: json['jobNo'] as String?,
        customer: json['customer'] as String?,
        leg: (json['leg'] as num?)?.toInt() ?? 1,
        formType: json['formType'] as String?,
        releaseNo: json['releaseNo'] as String?,
        smkNo: JsonRead.stringOrNull(json['smkNo']),
        fwJobNo: JsonRead.stringOrNull(json['fwJobNo']),
        proofFiles: JsonRead.integer(json['proofFiles']),
        smkFirst: json['smkFirst'] == true,
      );
}

/// fw6 (owner 2026-11-11): what a row says while it waits for its SMK no.
const String smkFirstText = 'The office has not typed the SMK no yet. The release no is given after the SMK no.';

/// One release proof file (Java `AttachmentDto`): its name, the server path to open it, type and size.
class ReleaseProof {
  const ReleaseProof({required this.fileName, required this.path, this.contentType, this.sizeBytes = 0});

  final String fileName;
  final String path;
  final String? contentType;
  final int sizeBytes;

  bool get isPdf => (contentType ?? '').contains('pdf') || fileName.toLowerCase().endsWith('.pdf');

  factory ReleaseProof.fromJava(Map<String, dynamic> json) => ReleaseProof(
        fileName: JsonRead.string(json['fileName']),
        path: JsonRead.string(json['path']),
        contentType: JsonRead.stringOrNull(json['contentType']),
        sizeBytes: JsonRead.integer(json['sizeBytes']),
      );
}

/// fw2 (owner 2026-11-02): one K1 / K2 clearance stop of an FW job typed by hand (no RTI, so no RTI stop card) — Java
/// `FwStopReleaseRepository.ClearanceStop`, read as it is. [day] is yyyy-MM-dd.
class FwClearanceStop {
  const FwClearanceStop({
    required this.stopId,
    required this.fwJobId,
    this.fwJobNo,
    this.day,
    this.place,
    this.activityType,
    this.agentName,
    required this.jobs,
    required this.released,
  });

  final int stopId;
  final int fwJobId;
  final String? fwJobNo;
  final String? day;
  final String? place;
  final String? activityType;
  final String? agentName;
  final int jobs;
  final int released;

  /// Every job on the FW job has its release no.
  bool get allReleased => jobs > 0 && released >= jobs;

  factory FwClearanceStop.fromJava(Map<String, dynamic> json) => FwClearanceStop(
        stopId: JsonRead.integer(json['stopId']),
        fwJobId: JsonRead.integer(json['fwJobId']),
        fwJobNo: JsonRead.stringOrNull(json['fwJobNo']),
        day: JsonRead.stringOrNull(json['day']),
        place: JsonRead.stringOrNull(json['place']),
        activityType: JsonRead.stringOrNull(json['activityType']),
        agentName: JsonRead.stringOrNull(json['agentName']),
        jobs: JsonRead.integer(json['jobs']),
        released: JsonRead.integer(json['released']),
      );
}

/// One RTI stop with its time on site and waiting (Java `SiteVisitRepository.Row`, fleet W5). Times are local ISO text.
class SiteVisit {
  const SiteVisit({
    required this.kind,
    required this.stopId,
    this.jobNo,
    this.place,
    this.arrived,
    this.left,
    this.minutes,
    required this.status,
    this.checkIn,
    this.checkInVerified,
    this.workStart,
    this.done,
    this.waitingMinutes,
  });

  /// PICKUP or DELIVERY.
  final String kind;
  final int stopId;
  final String? jobNo;
  final String? place;
  final String? arrived;
  final String? left;
  final int? minutes;

  /// MATCHED, NO_PIN, NO_GPS, NOT_SEEN or PENDING.
  final String status;
  final String? checkIn;
  final bool? checkInVerified;
  final String? workStart;
  final String? done;
  final int? waitingMinutes;

  factory SiteVisit.fromJava(Map<String, dynamic> json) => SiteVisit(
        kind: json['kind'] as String? ?? '',
        stopId: (json['stopId'] as num?)?.toInt() ?? 0,
        jobNo: json['jobNo'] as String?,
        place: json['place'] as String?,
        arrived: json['arrived'] as String?,
        left: json['left'] as String?,
        minutes: (json['minutes'] as num?)?.toInt(),
        status: json['status'] as String? ?? '',
        checkIn: json['checkIn'] as String?,
        checkInVerified: json['checkInVerified'] as bool?,
        workStart: json['workStart'] as String?,
        done: json['done'] as String?,
        waitingMinutes: (json['waitingMinutes'] as num?)?.toInt(),
      );
}

/// A tap's answer (Java `SiteVisitDtos.TapResult`): saved or not, and what to tell the driver.
class SiteVisitTap {
  const SiteVisitTap({required this.saved, required this.message});

  final bool saved;
  final String message;

  factory SiteVisitTap.fromJava(Map<String, dynamic> json) =>
      SiteVisitTap(saved: json['saved'] as bool? ?? false, message: json['message'] as String? ?? '');
}

/// fw2 (owner 2026-11-02): a stop's customs seal no (Java `StopSealRules.View`, read as it is). [kind] SEAL = the agent
/// types the seal no he puts on the truck; BREAK = he checks it against [expected] (the nos typed at the seal stops).
class StopSeal {
  const StopSeal({required this.stopId, required this.kind, this.sealNo, this.matches, this.savedBy, this.expected = const []});

  final int stopId;
  final String kind;
  final String? sealNo;
  final bool? matches;
  final String? savedBy;
  final List<String> expected;

  bool get isBreak => kind == 'BREAK';

  factory StopSeal.fromJava(Map<String, dynamic> json) => StopSeal(
        stopId: JsonRead.integer(json['stopId']),
        kind: JsonRead.string(json['kind']),
        sealNo: JsonRead.stringOrNull(json['sealNo']),
        matches: json['matches'] is bool ? json['matches'] as bool : null,
        savedBy: JsonRead.stringOrNull(json['savedBy']),
        expected: (json['expected'] is List ? json['expected'] as List : const [])
            .map((e) => e?.toString() ?? '')
            .where((e) => e.isNotEmpty)
            .toList(),
      );
}

/// Owner 2026-11-02: a K clearance stop (K1 / K2 / K3 / K8 Clearance) is marked COMPLETED only when every job on the
/// truck has its release no (the server checks the same: `StopReleaseService.releaseNeededBeforeDone`).
bool releaseNeededBeforeDone(String activityType) {
  final t = activityType.trim().toUpperCase();
  return RegExp(r'^K\d').hasMatch(t) && t.contains('CLEARANCE');
}

/// The job nos still without a release no, with the leg when a job has several of the form (empty = the stop may be
/// marked COMPLETED). Owner 2026-11-02: two or three K8 on one job ride one truck, one release no per K8 leg.
List<String> missingRelease(List<StopJob> jobs) => jobs
    .where((j) => (j.releaseNo ?? '').trim().isEmpty)
    .map((j) => '${stopJobRef(j)}${jobs.where((o) => o.jobId == j.jobId).length > 1 ? ' (leg ${j.leg})' : ''}')
    .toList();

/// The short name of a job on a stop: its SMK no from the FW job (owner 2026-11-03), else the job no until it is typed.
String stopJobRef(StopJob job) {
  final smk = (job.smkNo ?? '').trim();
  return smk.isNotEmpty ? smk : (job.jobNo ?? '${job.jobId}');
}

/// fw2: Seal, Break seal and Seal-and-break stops get "Seal no" (the customs seal of a K8 transit).
bool isSealStop(String activityType) {
  final t = activityType.trim().toUpperCase().replaceAll(RegExp(r'[\s\-]+'), '_');
  return t == 'SEAL' || t == 'BREAK_SEAL' || t == 'SEAL_AND_BREAK' || t == 'SEAL,BREAK_SEAL' || t == 'SEAL_AND_BREAK_SEAL';
}

/// True for the stops that are forwarding work (seal, break seal, both, K-form clearance): those get "Release no".
bool isForwardingStop(String activityType) {
  final t = activityType.trim().toUpperCase();
  return t.contains('SEAL') || RegExp(r'^K\d').hasMatch(t);
}

/// RTIs, from the shared Java RTI APIs (the .NET RTIApp is no longer called for
/// these, change `rti-on-shared-java-api`). Answers the Java data as it is;
/// a refusal is an [ApiFailure] with the server's message. For a driver token
/// the server keeps the list, the print and the job status to the driver's
/// own RTIs.
/// fw7 (owner 2026-11-18, "one SMK no, one job, one release no"): an SMK no, its job and its release no — Java
/// `SmkReleaseService.SmkRelease` from `/api/forwarding-jobs/releases/by-smk`, read as it is. [releaseNo] null = not
/// given yet; [onJobNow] false = an earlier trip (only an FW job row has the SMK no).
class SmkRelease {
  const SmkRelease({
    required this.smkNo,
    required this.jobId,
    this.jobNo,
    this.customer,
    required this.leg,
    this.formType,
    this.releaseNo,
    required this.onJobNow,
  });

  final String smkNo;
  final int jobId;
  final String? jobNo;
  final String? customer;
  final int leg;
  final String? formType;
  final String? releaseNo;
  final bool onJobNow;

  factory SmkRelease.fromJava(Map<String, dynamic> json) => SmkRelease(
        smkNo: JsonRead.string(json['smkNo']),
        jobId: JsonRead.integer(json['jobId']),
        jobNo: JsonRead.stringOrNull(json['jobNo']),
        customer: JsonRead.stringOrNull(json['customer']),
        leg: JsonRead.integer(json['leg']),
        formType: JsonRead.stringOrNull(json['formType']),
        releaseNo: JsonRead.stringOrNull(json['releaseNo']),
        onJobNow: JsonRead.boolean(json['onJobNow']),
      );
}

class RtiApi {
  RtiApi(this._dio, {required int Function() companyId, String javaBaseUrl = AppConfig.javaBaseUrl})
      : _companyId = companyId,
        _javaBaseUrl = javaBaseUrl;

  final Dio _dio;
  final int Function() _companyId;
  final String _javaBaseUrl;

  int get companyId => _companyId();

  /// RTIs with their driver and truck names and their jobs
  /// (`/api/rti-masters/with-jobs`). A [search] RTI number replaces the other
  /// filters; 0 means any. Dates are `yyyy-MM-dd`.
  Future<RtiList> withJobs({
    String fromDate = '',
    String toDate = '',
    int driverId = 0,
    int truckId = 0,
    int employeeId = 0,
    String search = '',
  }) async {
    final rows = JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/rti-masters/with-jobs', queryParameters: {
          'companyId': companyId,
          if (_dateOnly(fromDate) != null) 'fromDate': _dateOnly(fromDate),
          if (_dateOnly(toDate) != null) 'toDate': _dateOnly(toDate),
          if (driverId != 0) 'driverId': driverId,
          if (truckId != 0) 'truckId': truckId,
          if (employeeId != 0) 'employeeId': employeeId,
          if (search.trim().isNotEmpty) 'search': search.trim(),
        })));
    return RtiList(
      [for (final r in rows) RTIMasterViewModel.fromJava(r)],
      [for (final r in rows) for (final j in JsonRead.listOfMaps(r['jobs'])) RTIDetailsViewModel.fromJava(j)],
    );
  }

  /// The RTI report PDF's full URL: `/api/rti-masters/{id}/report-ticket`
  /// prepares it; the answered link needs no token and expires in minutes.
  /// The driver's trips by their real day (`GET /api/rti-masters/trips`, Java `DriverTrip` maps as they are): the first
  /// stop's date decides the day, not the RTI date. A driver token gets only its own trips.
  Future<List<Map<String, dynamic>>> trips(String fromDay, String toDay) async => JsonRead.listOfMaps(await _send(() =>
      _dio.get<dynamic>('/api/rti-masters/trips', queryParameters: {'companyId': companyId, 'from': fromDay, 'to': toDay})));

  /// The driver taps "Got it" on his trip (`PUT /api/rti-masters/trips/{rtiId}/seen`).
  Future<void> tripSeen(int rtiId) async {
    await _send(() => _dio.put<dynamic>('/api/rti-masters/trips/$rtiId/seen', queryParameters: {'companyId': companyId}));
  }

  Future<String> reportUrl(int rtiId) async {
    final data = JsonRead.map(await _send(() =>
        _dio.get<dynamic>('/api/rti-masters/$rtiId/report-ticket', queryParameters: {'companyId': companyId})));
    final url = JsonRead.string(JsonRead.field(data, 'Url'));
    if (url.isEmpty) throw const ApiFailure('The RTI report could not be prepared');
    return url.startsWith('http') ? url : '$_javaBaseUrl$url';
  }

  /// Every RTI number of the company (`/api/rti-masters/company/{id}`, a bare
  /// list): `{Id, CNumber}` pairs, as the job number pickers keep them.
  Future<List<Map<String, dynamic>>> numbers() async {
    try {
      final response = await _dio.get<dynamic>('/api/rti-masters/company/$companyId');
      return [
        for (final r in JsonRead.listOfMaps(response.data))
          {'CNumber': JsonRead.string(JsonRead.field(r, 'cNumberDisplay')), 'Id': JsonRead.integer(r['id'])},
      ];
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  /// A job's RTI status from the driver's screen: the server sets it, then
  /// emails and WhatsApps the transport staff with the photos.
  Future<void> updateJobStatus(int saleOrderId, String statusName, List<String> imageUrls) async {
    await _send(() => _dio.post<dynamic>('/api/rti-masters/jobs/$saleOrderId/status',
        queryParameters: {'companyId': companyId}, data: {'statusName': statusName, 'imageUrls': imageUrls}));
  }

  /// PDO / TransportDB: the RTI status of job lines (`id` 0 adds, else the
  /// line's `statusId`; `rtiMasterRefId`, `rtiDetailsRefId`, ... `active` /
  /// `verify`, null = leave as it is) with a photo per line, keyed by the
  /// line's RTIDetails id. Answers the last saved status id. For a driver the
  /// server keeps it to their own RTIs.
  Future<int> saveStatuses(List<Map<String, dynamic>> statuses, {Map<int, File> photos = const {}}) async {
    final form = FormData();
    form.files.add(MapEntry('statuses',
        MultipartFile.fromString(jsonEncode(statuses), contentType: DioMediaType('application', 'json'))));
    for (final p in photos.entries) {
      form.files.add(MapEntry('photo_${p.key}', await MultipartFile.fromFile(p.value.path, filename: p.value.uri.pathSegments.last)));
    }
    return JsonRead.integer(await _send(() =>
        _dio.post<dynamic>('/api/rti-masters/job-statuses', queryParameters: {'companyId': companyId}, data: form)));
  }

  /// Sends the RTI to its truck's WhatsApp group (`POST /api/rti-masters/{id}/share-whatsapp`
  /// body `{companyId}`, employee tokens only): `{sent, rtiNo, truck, group, messages, detail,
  /// documentSkipped}` from `Data1` (`R/api/rtiShareApi.ts:37-40`).
  Future<Map<String, dynamic>> shareWhatsApp(int rtiId) async =>
      JsonRead.map(await _send(() => _dio.post<dynamic>('/api/rti-masters/$rtiId/share-whatsapp', data: {'companyId': companyId})));

  /// The route stops due in the days (`/api/rti-route-activities`), one
  /// employee's when [employeeId] is given; oldest ETA first.
  Future<List<Map<String, dynamic>>> routeActivities({
    required String fromDate,
    required String toDate,
    int employeeId = 0,
  }) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/rti-route-activities', queryParameters: {
            'companyRefId': companyId,
            'fromDate': _dateOnly(fromDate),
            'toDate': _dateOnly(toDate),
            if (employeeId != 0) 'employeeRefId': employeeId,
          })));

  /// The signed-in agent's 06:00 alarm of today (`/api/rti-morning-briefing/today`): `sent`, `stopCount`,
  /// `ackAt` (null until "Got it"). `sent` is false when no alarm went out (or the follow-up is switched off).
  Future<Map<String, dynamic>> morningAlarmToday() async =>
      JsonRead.map(await _send(() => _dio.get<dynamic>('/api/rti-morning-briefing/today')));

  /// "Got it" for today's alarm; answers the same shape as [morningAlarmToday].
  Future<Map<String, dynamic>> morningAlarmGotIt() async =>
      JsonRead.map(await _send(() => _dio.post<dynamic>('/api/rti-morning-briefing/today/ack')));

  /// One route stop pending (0) or completed (1).
  /// C3 (forwarding clean-up, owner 2026-10-26): the jobs on the stop's RTI with the leg the release no goes to and the
  /// release no saved there (shared Java `/api/forwarding-flow/stops/{id}/jobs`). Only the agent's own stops.
  /// Before COMPLETED (owner 2026-11-02): does this stop wait for release nos (K clearance stop, or the break seal when
  /// the RTI has no K clearance stop), and which are missing (`GET /api/forwarding-flow/stops/{id}/release-check`).
  Future<ReleaseCheck> releaseCheck(int stopId) async =>
      ReleaseCheck.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/forwarding-flow/stops/$stopId/release-check'))));

  Future<List<StopJob>> stopJobs(int stopId) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/forwarding-flow/stops/$stopId/jobs')))
          .map(StopJob.fromJava)
          .toList();

  /// fw2: a seal / break-seal stop's seal no (`GET /api/forwarding-flow/stops/{id}/seal`); the agent's own stops only.
  Future<StopSeal> stopSeal(int stopId) async =>
      StopSeal.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/forwarding-flow/stops/$stopId/seal'))));

  /// fw2: the seal agent types the seal no he puts on the truck.
  Future<StopSeal> saveStopSeal(int stopId, String sealNo) async => StopSeal.fromJava(JsonRead.map(
      await _send(() => _dio.put<dynamic>('/api/forwarding-flow/stops/$stopId/seal', data: {'sealNo': sealNo.trim()}))));

  /// fw2: the break-seal agent answers: the seal no matches, or is different ([seen] = what he sees).
  Future<StopSeal> checkStopSeal(int stopId, {required bool matches, String? seen}) async => StopSeal.fromJava(JsonRead.map(
      await _send(() => _dio.put<dynamic>('/api/forwarding-flow/stops/$stopId/seal-check',
          data: {'matches': matches, if (seen != null) 'sealNo': seen.trim()}))));

  /// fw2: the agent's K1 / K2 clearance stops of FW jobs typed by hand, with a day in [from, to] (shared Java
  /// `/api/forwarding-jobs/clearance-stops`; his own only — the server checks). Empty when FW Job Order is off.
  Future<List<FwClearanceStop>> fwClearanceStops(DateTime from, DateTime to) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/forwarding-jobs/clearance-stops',
              queryParameters: {'from': _day(from), 'to': _day(to)})))
          .map(FwClearanceStop.fromJava)
          .toList();

  /// Release nos per FW job (owner 2026-11-02, `GET /api/forwarding-jobs/release-nos`): the agent's FW jobs in the
  /// range, each with the stop where he gives them and every job leg's release no. [pending] true = still to give,
  /// false = all given. The server returns only his own stops.
  Future<ReleaseNosPage> releaseNos(DateTime from, DateTime to, {bool? pending}) async =>
      ReleaseNosPage.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/forwarding-jobs/release-nos',
          queryParameters: {'from': _day(from), 'to': _day(to), if (pending != null) 'pending': pending}))));

  /// fw7: the job of an SMK no and the release no given for it (`GET /api/forwarding-jobs/releases/by-smk`). The
  /// server refuses an SMK no on no job or on two jobs.
  Future<SmkRelease> releaseBySmk(String smkNo) async =>
      SmkRelease.fromJava(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/forwarding-jobs/releases/by-smk',
          queryParameters: {'smkNo': smkNo.trim()}))));

  /// fw7: gives the release no of one SMK no (`PUT /api/forwarding-jobs/releases/by-smk`); nothing else on the job
  /// changes. Answers the SMK no again.
  Future<SmkRelease> saveReleaseBySmk(String smkNo, String releaseNo) async =>
      SmkRelease.fromJava(JsonRead.map(await _send(() => _dio.put<dynamic>('/api/forwarding-jobs/releases/by-smk',
          data: {'smkNo': smkNo.trim(), 'releaseNo': releaseNo.trim()}))));

  /// fw2: the jobs on a clearance FW job stop, with the leg and release no of each (same shape as [stopJobs]).
  Future<List<StopJob>> fwStopJobs(int stopId) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/forwarding-jobs/stops/$stopId/jobs')))
          .map(StopJob.fromJava)
          .toList();

  /// fw2: saves one job's release no on a clearance FW job stop; answers the stop's jobs again.
  Future<List<StopJob>> saveFwStopRelease(int stopId, int jobId, String releaseNo, {int? leg}) async =>
      JsonRead.listOfMaps(await _send(() => _dio.put<dynamic>('/api/forwarding-jobs/stops/$stopId/release',
              data: {'jobId': jobId, 'releaseNo': releaseNo.trim(), if (leg != null) 'leg': leg})))
          .map(StopJob.fromJava)
          .toList();

  /// Owner 2026-11-03: the photos / PDFs of one release no (folder per SMK no on the server). [fwJob] = a clearance stop of
  /// an FW job typed by hand (`/api/forwarding-jobs/...`), else an RTI stop (`/api/forwarding-flow/...`).
  Future<List<ReleaseProof>> releaseFiles(int stopId, int jobId, int leg, {bool fwJob = false}) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>(_proofUrl(stopId, fwJob), queryParameters: {'jobId': jobId, 'leg': leg})))
          .map(ReleaseProof.fromJava)
          .toList();

  /// Uploads photos / PDFs ([files] = local paths with their names) to one release no; answers its files.
  Future<List<ReleaseProof>> addReleaseFiles(int stopId, int jobId, int leg, List<({String path, String name})> files,
      {bool fwJob = false}) async {
    final form = FormData.fromMap({
      'files': [for (final f in files) await MultipartFile.fromFile(f.path, filename: f.name)],
    });
    return JsonRead.listOfMaps(await _send(() => _dio.post<dynamic>(_proofUrl(stopId, fwJob),
            queryParameters: {'jobId': jobId, 'leg': leg}, data: form)))
        .map(ReleaseProof.fromJava)
        .toList();
  }

  Future<List<ReleaseProof>> removeReleaseFile(int stopId, int jobId, int leg, String path, {bool fwJob = false}) async =>
      JsonRead.listOfMaps(await _send(() => _dio.delete<dynamic>(_proofUrl(stopId, fwJob),
              queryParameters: {'jobId': jobId, 'leg': leg, 'path': path})))
          .map(ReleaseProof.fromJava)
          .toList();

  /// The full address to open a proof file (the server serves `/Upload/...`).
  String fileUrl(String path) => path.startsWith('http') ? path : '$_javaBaseUrl$path';

  static String _proofUrl(int stopId, bool fwJob) =>
      fwJob ? '/api/forwarding-jobs/stops/$stopId/release-files' : '/api/forwarding-flow/stops/$stopId/release-files';

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// C3: saves one job's release no from the stop card; answers the stop's jobs again.
  Future<List<StopJob>> saveStopRelease(int stopId, int jobId, String releaseNo, {int? leg}) async =>
      JsonRead.listOfMaps(await _send(() => _dio.put<dynamic>('/api/forwarding-flow/stops/$stopId/release',
              data: {'jobId': jobId, 'releaseNo': releaseNo.trim(), if (leg != null) 'leg': leg})))
          .map(StopJob.fromJava)
          .toList();

  /// Fleet W5 "Time on site": each pickup / delivery of the RTI with when the truck arrived and left (GPS) and the
  /// driver's start time (`GET /api/site-visits`, Java `SiteVisitRepository.Row`, read as it is). A driver token gets
  /// its own RTIs only (the server checks).
  Future<List<SiteVisit>> siteVisits(int rtiId) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('/api/site-visits', queryParameters: {'companyId': companyId, 'rtiId': rtiId})))
          .map(SiteVisit.fromJava)
          .toList();

  /// Are the driver's taps switched on? (`GET /api/site-visits/settings`, `driverTaps`). False = GPS only: the app shows
  /// the times but no buttons. A failure reads as off.
  Future<bool> siteVisitTapsOn() async {
    try {
      return JsonRead.map(await _send(() => _dio.get<dynamic>('/api/site-visits/settings')))['driverTaps'] == true;
    } catch (_) {
      return false;
    }
  }

  /// The driver's taps at a stop (fleet W5): `check-in` at the gate (the server checks it against the truck's GPS and
  /// refuses it when the truck is clearly elsewhere), `work-start` ("Start loading / unloading") and `done`. The first
  /// tap counts. A refusal is an [ApiFailure] with the server's message.
  Future<SiteVisitTap> siteVisitTap(String action, String stopKind, int stopId) async => SiteVisitTap.fromJava(JsonRead.map(
      await _send(() => _dio.put<dynamic>('/api/site-visits/$action',
          queryParameters: {'companyId': companyId}, data: {'stopKind': stopKind, 'stopId': stopId}))));

  /// [workTime]: sa4 (owner 2026-11-18) — the time a staff agent did the work, picked when he marks a done step; the
  /// server requires it from a staff agent once sa4-01 is run and ignores it for everyone else.
  Future<void> setRouteActivityStatus(int id, int status, {DateTime? workTime}) async {
    await _send(() => _dio.put<dynamic>('/api/rti-route-activities/$id/status', queryParameters: {
          'companyRefId': companyId,
          'status': status,
          if (workTime != null) 'workTime': workTimeParam(workTime),
        }));
  }

  /// sa4: `2026-11-18T19:30:00`, Malaysia local time as picked (no zone, the server reads it as local).
  static String workTimeParam(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)}T${two(t.hour)}:${two(t.minute)}:00';
  }

  /// sa4: is the signed-in employee a staff agent today, and must the app ask the work time when he marks a stop
  /// (`GET /api/forwarding-jobs/staff-agents/me`). Any failure = do not ask (the server still refuses a missing time).
  Future<bool> askWorkTime() async {
    try {
      return JsonRead.boolean(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/forwarding-jobs/staff-agents/me')))['askTime']);
    } catch (_) {
      return false;
    }
  }

  static String? _dateOnly(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    return text.length >= 10 ? text.substring(0, 10) : text;
  }

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}

/// "SMK J25210100456 · K8", or "… (leg 2)" when the job has several legs of that form on the stop. Owner 2026-11-03: the
/// agent goes by the FW job's SMK no, not the job no; before the SMK no is typed the row says so, with the job no.
String releaseRowLabel(StopJob job, List<StopJob> all, {bool withForm = true}) {
  final smk = (job.smkNo ?? '').trim();
  final no = smk.isNotEmpty ? 'SMK $smk' : '${job.jobNo ?? job.jobId} (no SMK no yet)';
  final several = all.where((j) => j.jobId == job.jobId).length > 1;
  final form = withForm ? '  ·  ${job.formType ?? 'K8'}' : '';
  return '$no$form${several ? ' (leg ${job.leg})' : ''}';
}

/// Java `StopReleaseService.ReleaseCheck`, read as it is.
class ReleaseCheck {
  const ReleaseCheck({required this.needed, required this.missing});

  final bool needed;
  final List<String> missing;

  factory ReleaseCheck.fromJava(Map<String, dynamic> json) => ReleaseCheck(
        needed: json['needed'] == true,
        missing: ((json['missing'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

/// One job leg on a release no card (Java `ReleaseNosRules.Row`).
class ReleaseNoRow {
  const ReleaseNoRow(
      {required this.jobId, this.jobNo, this.customer, required this.leg, this.formType, this.releaseNo, this.smkNo, this.smkFirst = false});

  final int jobId;
  final String? jobNo;
  final String? customer;
  final int leg;
  final String? formType;
  final String? releaseNo;

  /// fw6 (owner 2026-11-11): the FW job row's SMK no, and whether the release no still waits for it.
  final String? smkNo;
  final bool smkFirst;

  bool get given => (releaseNo ?? '').trim().isNotEmpty;

  factory ReleaseNoRow.fromJava(Map<String, dynamic> json) => ReleaseNoRow(
        jobId: JsonRead.integer(json['jobId']),
        jobNo: JsonRead.stringOrNull(json['jobNo']),
        customer: JsonRead.stringOrNull(json['customer']),
        leg: JsonRead.integer(json['leg']) == 0 ? 1 : JsonRead.integer(json['leg']),
        formType: JsonRead.stringOrNull(json['formType']),
        releaseNo: JsonRead.stringOrNull(json['releaseNo']),
        smkNo: JsonRead.stringOrNull(json['smkNo']),
        smkFirst: json['smkFirst'] == true,
      );
}

/// One FW job with the stop where its release nos are given (Java `ReleaseNosRules.Card`). [source] RTI = an RTI stop
/// (saved like the RTI stop card), FW = a hand-typed FW job stop. [day] is yyyy-MM-dd.
class ReleaseNoCard {
  const ReleaseNoCard({
    required this.fwJobId,
    this.fwJobNo,
    this.day,
    this.truck,
    required this.fromRti,
    required this.source,
    required this.stopId,
    this.place,
    this.activityType,
    this.agentName,
    required this.given,
    required this.total,
    required this.rows,
  });

  final int fwJobId;
  final String? fwJobNo;
  final String? day;
  final String? truck;
  final bool fromRti;
  final String source;
  final int stopId;
  final String? place;
  final String? activityType;
  final String? agentName;
  final int given;
  final int total;
  final List<ReleaseNoRow> rows;

  bool get allGiven => total > 0 && given >= total;

  /// The same FW job showing only [shown] rows (SMK search, owner 2026-11-30); given / total stay the FW job's.
  ReleaseNoCard withRows(List<ReleaseNoRow> shown) => ReleaseNoCard(
        fwJobId: fwJobId,
        fwJobNo: fwJobNo,
        day: day,
        truck: truck,
        fromRti: fromRti,
        source: source,
        stopId: stopId,
        place: place,
        activityType: activityType,
        agentName: agentName,
        given: given,
        total: total,
        rows: shown,
      );

  factory ReleaseNoCard.fromJava(Map<String, dynamic> json) => ReleaseNoCard(
        fwJobId: JsonRead.integer(json['fwJobId']),
        fwJobNo: JsonRead.stringOrNull(json['fwJobNo']),
        day: JsonRead.stringOrNull(json['day']),
        truck: JsonRead.stringOrNull(json['truck']),
        fromRti: json['fromRti'] == true,
        source: JsonRead.stringOrNull(json['source']) ?? 'RTI',
        stopId: JsonRead.integer(json['stopId']),
        place: JsonRead.stringOrNull(json['place']),
        activityType: JsonRead.stringOrNull(json['activityType']),
        agentName: JsonRead.stringOrNull(json['agentName']),
        given: JsonRead.integer(json['given']),
        total: JsonRead.integer(json['total']),
        rows: JsonRead.listOfMaps(json['rows']).map(ReleaseNoRow.fromJava).toList(),
      );
}

/// The page (Java `ReleaseNosRules.Page`): the cards and how many release nos are still to give in the range.
class ReleaseNosPage {
  const ReleaseNosPage({required this.pending, required this.cards});

  final int pending;
  final List<ReleaseNoCard> cards;

  factory ReleaseNosPage.fromJava(Map<String, dynamic> json) => ReleaseNosPage(
        pending: JsonRead.integer(json['pending']),
        cards: JsonRead.listOfMaps(json['cards']).map(ReleaseNoCard.fromJava).toList(),
      );
}

/// "MY001 · K8", with "(leg 2)" when the job has several legs of the form on the card.
String releaseNoRowLabel(ReleaseNoRow row, List<ReleaseNoRow> all) {
  final several = all.where((r) => r.jobId == row.jobId).length > 1;
  return '${row.jobNo ?? row.jobId}  ·  ${row.formType ?? 'K8'}${several ? ' (leg ${row.leg})' : ''}';
}

/// Owner 2026-12-08: the SMK no shown next to the job no on a release no row ("SMK J25D11006879"), or "No SMK yet".
String releaseNoRowSmk(ReleaseNoRow row) {
  final smk = (row.smkNo ?? '').trim();
  return smk.isEmpty ? 'No SMK yet' : 'SMK $smk';
}
