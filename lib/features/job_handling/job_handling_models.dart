import 'package:maleva/core/utils/json_read.dart';

/// How CS handles a job (changes js1-js4, the same Java APIs as the web): the job's history with its status changes,
/// why it was cancelled, who handles it ("Handled by") and the CS workload. The models read the Java fields as they
/// are; the helpers are the web's words (`jobHistory.ts`, `cancelReason.ts`, `jobHandler.ts`, `workload.ts`).

// ═══ job history (GET /api/sale-orders/{id}/history) ═══

class JobHistoryEntry {
  const JobHistoryEntry({
    required this.id,
    required this.eventType,
    this.fieldName,
    this.fromValue,
    this.toValue,
    this.note,
    this.employeeName,
    this.eventAt,
    this.source,
  });

  factory JobHistoryEntry.fromJava(Map<String, dynamic> m) => JobHistoryEntry(
        id: JsonRead.integer(m['id']),
        eventType: JsonRead.string(m['eventType']),
        fieldName: JsonRead.stringOrNull(m['fieldName']),
        fromValue: JsonRead.stringOrNull(m['fromValue']),
        toValue: JsonRead.stringOrNull(m['toValue']),
        note: JsonRead.stringOrNull(m['note']),
        employeeName: JsonRead.stringOrNull(m['employeeName']),
        eventAt: JsonRead.stringOrNull(m['eventAt']),
        source: JsonRead.stringOrNull(m['source']),
      );

  final int id;
  final String eventType;
  final String? fieldName;
  final String? fromValue;
  final String? toValue;
  final String? note;
  final String? employeeName;
  final String? eventAt;
  final String? source;
}

class JobHistoryRti {
  const JobHistoryRti({required this.rtiId, this.rtiNo, this.rtiDate, this.pickupAddress, this.deliveryAddress});

  factory JobHistoryRti.fromJava(Map<String, dynamic> m) => JobHistoryRti(
        rtiId: JsonRead.integer(m['rtiId']),
        rtiNo: JsonRead.stringOrNull(m['rtiNo']),
        rtiDate: JsonRead.stringOrNull(m['rtiDate']),
        pickupAddress: JsonRead.stringOrNull(m['pickupAddress']),
        deliveryAddress: JsonRead.stringOrNull(m['deliveryAddress']),
      );

  final int rtiId;
  final String? rtiNo;
  final String? rtiDate;
  final String? pickupAddress;
  final String? deliveryAddress;
}

class JobHistory {
  const JobHistory({required this.saleOrderId, this.jobNo, this.rtis = const [], this.entries = const []});

  factory JobHistory.fromJava(Map<String, dynamic> m) => JobHistory(
        saleOrderId: JsonRead.integer(m['saleOrderId']),
        jobNo: JsonRead.stringOrNull(m['jobNo']),
        rtis: JsonRead.listOfMaps(m['rtis']).map(JobHistoryRti.fromJava).toList(),
        entries: JsonRead.listOfMaps(m['entries']).map(JobHistoryEntry.fromJava).toList(),
      );

  final int saleOrderId;
  final String? jobNo;
  final List<JobHistoryRti> rtis;
  final List<JobHistoryEntry> entries;
}

const Map<String, String> _fieldLabels = {
  'origin': 'Origin',
  'destination': 'Destination',
  'pickupAddress': 'Pickup address',
  'pickupDate': 'Pickup date',
  'pickupStops': 'Pickup',
  'deliveryAddress': 'Delivery address',
  'deliveryDate': 'Delivery date',
  'deliveryStops': 'Delivery',
  'wareHouseAddress': 'Warehouse address',
  'wareHouseEnterDate': 'Warehouse in',
  'wareHouseExitDate': 'Warehouse out',
  'loadingvesselname': 'Vessel',
  'offvesselname': 'Off vessel',
  'eta': 'ETA',
  'etb': 'ETB',
  'etd': 'ETD',
  'oeta': 'Off ETA',
  'oetb': 'Off ETB',
  'oetd': 'Off ETD',
  'jStatus': 'Status',
  'sealBy': 'Seal by',
  'breakSealBy': 'Break seal by',
  'smkNo': 'SMK no',
  'handledBy': 'Handled by',
};

const Map<String, String> _eventLabels = {
  'FIELD': 'Changed',
  'STATUS': 'Status changed',
  'DRIVER_STATUS': 'Driver status',
  'CANCEL_REASON': 'Cancel reason',
  // cc1: the invoice team's Charges check (asked CS, CS checked, pushed anyway)
  'CHARGES_CHECK': 'Charges check',
  'COLLECTED': 'Cargo collected',
  'AT_WAREHOUSE': 'At warehouse',
  'ONBOARD_DONE': 'On board done',
  'FILES_SENT': 'Job files sent',
  'POD_SENT': 'POD sent',
  'BILLED': 'Billed',
  'NOTE': 'Note',
  'HOLD_IN': 'Hold added',
  'HOLD_OUT': 'Hold ended',
  'HOLD_EDIT': 'Hold changed',
  'HOLD_REMOVED': 'Hold removed',
};

/// The row's title, as the web History panel names it.
String jobEventLabel(String eventType) => _eventLabels[eventType] ?? eventType;

String jobFieldLabel(String? field) => field == null || field.isEmpty ? 'Field' : _fieldLabels[field] ?? field;

final RegExp _isoTime = RegExp(r'(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})(?::\d{2}(?:\.\d+)?)?');

/// "2026-10-12T09:00" anywhere in the text → "12/10/2026 09:00" (00:00 shows the date only); empty → "—".
String jobHistoryValue(String? value) {
  final v = value?.trim() ?? '';
  if (v.isEmpty) return '—';
  return v.replaceAllMapped(_isoTime, (m) {
    final date = '${m[3]}/${m[2]}/${m[1]}';
    return m[4] == '00' && m[5] == '00' ? date : '$date ${m[4]}:${m[5]}';
  });
}

/// The row's one line of detail: "ETA: 12/10/2026 → 14/10/2026", the driver's status, the cancel reason, a hold.
String describeJobEntry(JobHistoryEntry e) {
  switch (e.eventType) {
    case 'FIELD':
    case 'STATUS':
      return '${jobFieldLabel(e.fieldName)}: ${jobHistoryValue(e.fromValue)} → ${jobHistoryValue(e.toValue)}';
    case 'DRIVER_STATUS':
      return jobHistoryValue(e.toValue);
    case 'CANCEL_REASON':
      return '${jobHistoryValue(e.toValue)}${e.note != null ? ' — ${e.note}' : ''}'
          '${e.fromValue != null ? ' (was ${e.fromValue})' : ''}';
    case 'HOLD_IN':
      return '${jobHistoryValue(e.toValue)}${e.note != null ? ' (${jobHistoryValue(e.note)})' : ''}';
    case 'HOLD_OUT':
    case 'HOLD_REMOVED':
      return '${jobHistoryValue(e.fromValue)}${e.note != null ? ' (${jobHistoryValue(e.note)})' : ''}';
    case 'HOLD_EDIT':
      return '${jobHistoryValue(e.fromValue)} → ${jobHistoryValue(e.toValue)}';
    default:
      return e.note ?? '';
  }
}

/// "by SHALINI · Job edit": who, and for a change the screen it came from.
String jobEntryBy(JobHistoryEntry e) {
  final parts = <String>[
    if (e.employeeName != null && e.employeeName!.trim().isNotEmpty) 'by ${e.employeeName!.trim()}',
    if ((e.eventType == 'FIELD' || e.eventType == 'STATUS') && e.note != null && e.note!.trim().isNotEmpty) e.note!.trim(),
  ];
  return parts.join(' · ');
}

// ═══ cancel reason (GET /api/sale-orders/cancel-reasons, GET/PUT /api/sale-orders/{id}/cancel-reason) ═══

class CancelReasonOption {
  const CancelReasonOption({required this.code, required this.label, required this.noteRequired});

  factory CancelReasonOption.fromJava(Map<String, dynamic> m) => CancelReasonOption(
        code: JsonRead.string(m['code']),
        label: JsonRead.string(m['label']),
        noteRequired: JsonRead.boolean(m['noteRequired']),
      );

  final String code;
  final String label;
  final bool noteRequired;
}

class JobCancelReason {
  const JobCancelReason({required this.saleOrderId, required this.cancelled, this.code, this.label, this.note, this.by, this.at});

  factory JobCancelReason.fromJava(Map<String, dynamic> m) => JobCancelReason(
        saleOrderId: JsonRead.integer(m['saleOrderId']),
        cancelled: JsonRead.boolean(m['cancelled']),
        code: JsonRead.stringOrNull(m['code']),
        label: JsonRead.stringOrNull(m['label']),
        note: JsonRead.stringOrNull(m['note']),
        by: JsonRead.stringOrNull(m['by']),
        at: JsonRead.stringOrNull(m['at']),
      );

  final int saleOrderId;
  final bool cancelled;
  final String? code;
  final String? label;
  final String? note;
  final String? by;
  final String? at;

  /// A cancelled job that has no reason yet: the app asks for one.
  bool get needsReason => cancelled && (code == null || code!.isEmpty);
}

/// A status name that means cancelled (Z-CANCEL; ids differ per company, so the name decides).
bool isCancelStatusLabel(String? label) => (label ?? '').toUpperCase().contains('CANCEL');

/// What the reason sheet may save: a reason picked, and words when the reason needs them.
bool canSaveCancelReason(CancelReasonOption? reason, String note) =>
    reason != null && (!reason.noteRequired || note.trim().isNotEmpty);

// ═══ Handled by (GET/PUT /api/sale-orders/{id}/handled-by, GET /api/customers/handler-people) ═══

class JobHandler {
  const JobHandler({
    required this.saleOrderId,
    required this.ready,
    this.handledById,
    this.handledByName,
    this.source,
    this.at,
    required this.canChange,
  });

  factory JobHandler.fromJava(Map<String, dynamic> m) => JobHandler(
        saleOrderId: JsonRead.integer(m['saleOrderId']),
        ready: JsonRead.boolean(m['ready']),
        handledById: JsonRead.intOrNull(m['handledById']),
        handledByName: JsonRead.stringOrNull(m['handledByName']),
        source: JsonRead.stringOrNull(m['source']),
        at: JsonRead.stringOrNull(m['at']),
        canChange: JsonRead.boolean(m['canChange']),
      );

  final int saleOrderId;
  final bool ready;
  final int? handledById;
  final String? handledByName;

  /// CUSTOMER / CREATOR / SYSTEM / CHANGED; DEFAULT = not stored yet.
  final String? source;
  final String? at;
  final bool canChange;
}

/// Where the job's owner came from, in a few words (the web's `handlerSourceText`).
String handlerSourceText(String? source) {
  switch ((source ?? '').toUpperCase()) {
    case 'CUSTOMER':
      return "the customer's person";
    case 'CREATOR':
      return 'who created the job';
    case 'SYSTEM':
      return 'set by the system';
    case 'CHANGED':
      return 'changed by a leader';
    case 'DEFAULT':
      return 'not saved yet';
    default:
      return '';
  }
}

/// An active Super Admin, Admin, Customer Service or Transportation employee (`CustomerHandlerService.Person`).
class HandlerPerson {
  const HandlerPerson({required this.id, required this.name, required this.roleId, required this.roleName});

  factory HandlerPerson.fromJava(Map<String, dynamic> m) => HandlerPerson(
        id: JsonRead.integer(m['id']),
        name: JsonRead.string(m['name']).trim(),
        roleId: JsonRead.integer(m['roleId']),
        roleName: JsonRead.string(m['roleName']).trim(),
      );

  final int id;
  final String name;
  final int roleId;
  final String roleName;
}

/// The people whose name or role holds [query] (any case), Customer Service first, then by name.
List<HandlerPerson> filterHandlerPeople(List<HandlerPerson> people, String query) {
  const order = {300: 0, 1000: 1, 200: 2, 100: 3};
  final q = query.trim().toLowerCase();
  final out = people
      .where((p) => p.id > 0 && p.name.isNotEmpty)
      .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.roleName.toLowerCase().contains(q))
      .toList()
    ..sort((a, b) {
      final r = (order[a.roleId] ?? 9).compareTo(order[b.roleId] ?? 9);
      return r != 0 ? r : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  return out;
}

// ═══ CS workload (GET /api/sale-orders/workload) ═══

enum WorkloadState { waiting, ok, stuck, noDate, noRule }

WorkloadState workloadStateOf(String? s) {
  switch ((s ?? '').toUpperCase()) {
    case 'WAITING':
      return WorkloadState.waiting;
    case 'OK':
      return WorkloadState.ok;
    case 'STUCK':
      return WorkloadState.stuck;
    case 'NO_DATE':
      return WorkloadState.noDate;
    default:
      return WorkloadState.noRule;
  }
}

const Map<WorkloadState, String> workloadStateLabels = {
  WorkloadState.stuck: 'Stuck',
  WorkloadState.waiting: 'Waiting',
  WorkloadState.ok: 'On time',
  WorkloadState.noDate: 'No date',
  WorkloadState.noRule: 'Open',
};

class WorkloadPerson {
  const WorkloadPerson({
    this.handledById,
    required this.name,
    required this.open,
    required this.waiting,
    required this.stuck,
    required this.noDate,
    required this.oldestDays,
  });

  factory WorkloadPerson.fromJava(Map<String, dynamic> m) => WorkloadPerson(
        handledById: JsonRead.intOrNull(m['handledById']),
        name: JsonRead.string(m['name']),
        open: JsonRead.integer(m['open']),
        waiting: JsonRead.integer(m['waiting']),
        stuck: JsonRead.integer(m['stuck']),
        noDate: JsonRead.integer(m['noDate']),
        oldestDays: JsonRead.integer(m['oldestDays']),
      );

  /// null = the jobs with no owner.
  final int? handledById;
  final String name;
  final int open;
  final int waiting;
  final int stuck;
  final int noDate;
  final int oldestDays;
}

class WorkloadJob {
  const WorkloadJob({
    required this.id,
    this.jobNo,
    this.customer,
    this.handledById,
    this.handledByName,
    required this.status,
    required this.state,
    this.date,
    required this.days,
    required this.reason,
  });

  factory WorkloadJob.fromJava(Map<String, dynamic> m) => WorkloadJob(
        id: JsonRead.integer(m['id']),
        jobNo: JsonRead.stringOrNull(m['jobNo']),
        customer: JsonRead.stringOrNull(m['customer']),
        handledById: JsonRead.intOrNull(m['handledById']),
        handledByName: JsonRead.stringOrNull(m['handledByName']),
        status: JsonRead.string(m['status']),
        state: workloadStateOf(JsonRead.stringOrNull(m['state'])),
        date: JsonRead.stringOrNull(m['date']),
        days: JsonRead.integer(m['days']),
        reason: JsonRead.string(m['reason']),
      );

  final int id;
  final String? jobNo;
  final String? customer;
  final int? handledById;
  final String? handledByName;
  final String status;
  final WorkloadState state;
  final String? date;
  final int days;
  final String reason;
}

class Workload {
  const Workload({
    required this.ready,
    this.asOf,
    this.people = const [],
    this.jobs = const [],
    this.officeLimits = const {},
    this.dateGraceDays = 0,
  });

  factory Workload.fromJava(Map<String, dynamic> m) => Workload(
        ready: JsonRead.boolean(m['ready']),
        asOf: JsonRead.stringOrNull(m['asOf']),
        people: JsonRead.listOfMaps(m['people']).map(WorkloadPerson.fromJava).toList(),
        jobs: JsonRead.listOfMaps(m['jobs']).map(WorkloadJob.fromJava).toList(),
        officeLimits: JsonRead.map(m['officeLimits']).map((k, v) => MapEntry(k, JsonRead.integer(v))),
        dateGraceDays: JsonRead.integer(m['dateGraceDays']),
      );

  final bool ready;
  final String? asOf;
  final List<WorkloadPerson> people;
  final List<WorkloadJob> jobs;
  final Map<String, int> officeLimits;
  final int dateGraceDays;
}

/// Which jobs the list shows.
enum WorkloadView { stuck, all, waiting, noDate }

const Map<WorkloadView, String> workloadViewLabels = {
  WorkloadView.stuck: 'Stuck',
  WorkloadView.all: 'All open',
  WorkloadView.waiting: 'Waiting',
  WorkloadView.noDate: 'No date',
};

/// The jobs of one person ([everyone] true = all people; [person] null = no owner) in one view, waiting last, then
/// most days first (the web's `jobsFor`).
List<WorkloadJob> workloadJobsFor(List<WorkloadJob> jobs,
    {required bool everyone, int? person, required WorkloadView view}) {
  bool inView(WorkloadJob j) => switch (view) {
        WorkloadView.all => true,
        WorkloadView.stuck => j.state == WorkloadState.stuck,
        WorkloadView.waiting => j.state == WorkloadState.waiting,
        WorkloadView.noDate => j.state == WorkloadState.noDate,
      };
  final out = jobs.where((j) => everyone || j.handledById == person).where(inView).toList()
    ..sort((a, b) {
      final w = (a.state == WorkloadState.waiting ? 1 : 0).compareTo(b.state == WorkloadState.waiting ? 1 : 0);
      return w != 0 ? w : b.days.compareTo(a.days);
    });
  return out;
}

/// Roles that open CS Workload, as the web menu: Super Admin, Admin, Customer Service.
bool canOpenCsWorkload(int roleId) => roleId == 100 || roleId == 200 || roleId == 300;
