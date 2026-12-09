import 'dart:convert';

import 'package:maleva/core/utils/json_read.dart';

/// The CS job board as the shared Java `/api/cs-board` answers it (`CsBoardDtos` in maleva-backend), read field for
/// field. The v2 parts (group, next step, follow-up, extra values, fields, groups, views, to-dos) are absent or empty
/// before `db/cs-job-board-06-views-fields.sql` is run; every reader here takes that as "v2 off".

/// The board lanes, in the server's `Lane` names.
const List<String> csLanes = [
  'ENQUIRY',
  'TODAY',
  'OVERDUE',
  'TOMORROW',
  'PLANNED',
  'COLLECTED',
  'AT_WAREHOUSE',
  'ONBOARD_DONE',
  'WAITING_POD',
  'WAITING_BILLING',
  'COMPLETED',
];

/// A Java `LocalDateTime` / `LocalDate`: ISO text ("2026-11-20T07:00:00"), or Jackson's array form
/// ([2026, 11, 20, 7, 0]) when dates are written as numbers. Null for nothing.
DateTime? csDate(dynamic value) {
  if (value == null) return null;
  if (value is List && value.length >= 3) {
    int at(int i) => i < value.length ? JsonRead.integer(value[i]) : 0;
    return DateTime(at(0), at(1), at(2), at(3), at(4), at(5));
  }
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text);
}

/// A date-only Java value as "yyyy-MM-dd", or null.
String? csDay(dynamic value) {
  if (value is List) {
    final d = csDate(value);
    return d == null ? null : _iso(d);
  }
  final text = JsonRead.stringOrNull(value);
  if (text == null) return null;
  return RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(text) ? text.substring(0, 10) : null;
}

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class CsPerson {
  const CsPerson(this.id, this.name);
  final int id;
  final String name;

  static CsPerson? fromJava(dynamic raw) {
    if (raw is! Map) return null;
    final m = JsonRead.map(raw);
    final id = JsonRead.integer(m['id']);
    if (id <= 0) return null;
    return CsPerson(id, JsonRead.string(m['name']));
  }
}

class CsLeg {
  const CsLeg({
    required this.id,
    required this.seq,
    required this.direction,
    this.vesselName,
    this.port,
    this.quantity,
    this.eta,
    this.etb,
    this.etd,
    this.linkedJobNo,
    this.remarks,
    this.done = false,
  });

  final int id;
  final int seq;
  final String direction;
  final String? vesselName;
  final String? port;
  final String? quantity;
  final DateTime? eta;
  final DateTime? etb;
  final DateTime? etd;
  final String? linkedJobNo;
  final String? remarks;
  final bool done;

  factory CsLeg.fromJava(Map<String, dynamic> m) => CsLeg(
        id: JsonRead.integer(m['id']),
        seq: JsonRead.integer(m['seq']),
        direction: JsonRead.string(m['direction']),
        vesselName: JsonRead.stringOrNull(m['vesselName']),
        port: JsonRead.stringOrNull(m['port']),
        quantity: JsonRead.stringOrNull(m['quantity']),
        eta: csDate(m['eta']),
        etb: csDate(m['etb']),
        etd: csDate(m['etd']),
        linkedJobNo: JsonRead.stringOrNull(m['linkedJobNo']),
        remarks: JsonRead.stringOrNull(m['remarks']),
        done: JsonRead.boolean(m['done']),
      );
}

/// One row of the board (`BoardRow`): a job (`kind` JOB, `id` = sale order) or an enquiry (`kind` ENQUIRY, no job
/// number yet).
class CsRow {
  const CsRow({
    required this.kind,
    required this.id,
    this.jobNo = '',
    this.lane = 'PLANNED',
    this.status,
    this.statusId,
    this.employeeId,
    this.owner,
    this.customerId,
    this.customer,
    this.jobTypeId,
    this.jobType,
    this.agentId,
    this.agent,
    this.vessel,
    this.offVessel,
    this.port,
    this.offPort,
    this.eta,
    this.etb,
    this.etd,
    this.pickupDate,
    this.deliveryDate,
    this.quantity,
    this.totalWeight,
    this.awbNo,
    this.truckId,
    this.truck,
    this.zb,
    this.portChargesRef,
    this.boatPo,
    this.supply,
    this.remarks,
    this.remarks1,
    this.collected = false,
    this.filesSent = false,
    this.podSent = false,
    this.vesselSoon = false,
    this.vesselDay,
    this.color,
    this.markLabel,
    this.legs = const [],
    this.group,
    this.nextStep,
    this.followUpDate,
    this.extra = const {},
    this.planTruck,
    this.offEta,
    this.offEtb,
    this.offEtd,
    this.clearanceDate,
  });

  final String kind;
  final int id;
  final String jobNo;
  final String lane;
  final String? status;

  /// The truck Planning gave the job for its pickup day now; null when not planned for it (owner 2026-11-20).
  final String? planTruck;

  /// The off vessel's ETA / ETB (sale order Off Vessel tab): an off-land job's vessel times (owner 2026-11-25).
  final DateTime? offEta;
  final DateTime? offEtb;
  final DateTime? offEtd;

  /// The sale order's Clearance Date, yyyy-MM-dd (owner 2026-11-27: Today's clearance); null when none.
  final String? clearanceDate;

  /// The job's JobStatusMaster id (the current one in the status list); null for an enquiry.
  final int? statusId;
  final int? employeeId;
  final String? owner;
  final int? customerId;
  final String? customer;
  final int? jobTypeId;
  final String? jobType;
  final int? agentId;
  final String? agent;
  final String? vessel;
  final String? offVessel;
  final String? port;
  final String? offPort;
  final DateTime? eta;
  final DateTime? etb;
  final DateTime? etd;
  final DateTime? pickupDate;
  final DateTime? deliveryDate;
  final String? quantity;
  final String? totalWeight;
  final String? awbNo;
  final int? truckId;
  final String? truck;
  final String? zb;
  final String? portChargesRef;
  final String? boatPo;
  final String? supply;
  final String? remarks;
  final String? remarks1;
  final bool collected;
  final bool filesSent;
  final bool podSent;
  final bool vesselSoon;
  final String? vesselDay;

  /// Six hex digits the user chose (the Excel fill), or null.
  final String? color;
  final String? markLabel;
  final List<CsLeg> legs;

  /// v2: the row's own group (overrides the computed section).
  final String? group;
  final String? nextStep;

  /// v2: yyyy-MM-dd.
  final String? followUpDate;

  /// v2: extra field values, key = the field id as text.
  final Map<String, String> extra;

  bool get isEnquiry => kind == 'ENQUIRY';

  /// The job number, or "Enquiry #id" before there is one.
  String get title => jobNo.isNotEmpty ? jobNo : 'Enquiry #$id';

  /// Same row (kind and id): what a write answer replaces.
  bool same(CsRow other) => other.kind == kind && other.id == id;

  static int? _ref(dynamic v) {
    final n = JsonRead.intOrNull(v);
    return n == null || n <= 0 ? null : n;
  }

  factory CsRow.fromJava(Map<String, dynamic> m) {
    final extraRaw = m['extra'];
    return CsRow(
      kind: (JsonRead.stringOrNull(m['kind']) ?? 'JOB').toUpperCase(),
      id: JsonRead.integer(m['id']),
      jobNo: JsonRead.string(m['jobNo']).trim(),
      lane: JsonRead.stringOrNull(m['lane'])?.toUpperCase() ?? 'PLANNED',
      status: JsonRead.stringOrNull(m['status']),
      planTruck: JsonRead.stringOrNull(m['planTruck']),
      statusId: _ref(m['statusId']),
      employeeId: _ref(m['employeeId']),
      owner: JsonRead.stringOrNull(m['owner']),
      customerId: _ref(m['customerId']),
      customer: JsonRead.stringOrNull(m['customer']),
      jobTypeId: _ref(m['jobTypeId']),
      jobType: JsonRead.stringOrNull(m['jobType']),
      agentId: _ref(m['agentId']),
      agent: JsonRead.stringOrNull(m['agent']),
      vessel: JsonRead.stringOrNull(m['vessel']),
      offVessel: JsonRead.stringOrNull(m['offVessel']),
      port: JsonRead.stringOrNull(m['port']),
      offPort: JsonRead.stringOrNull(m['offPort']),
      eta: csDate(m['eta']),
      etb: csDate(m['etb']),
      etd: csDate(m['etd']),
      offEta: csDate(m['offEta']),
      offEtb: csDate(m['offEtb']),
      offEtd: csDate(m['offEtd']),
      clearanceDate: csDay(m['clearanceDate']),
      pickupDate: csDate(m['pickupDate']),
      deliveryDate: csDate(m['deliveryDate']),
      quantity: JsonRead.stringOrNull(m['quantity']),
      totalWeight: JsonRead.stringOrNull(m['totalWeight']),
      awbNo: JsonRead.stringOrNull(m['awbNo']),
      truckId: _ref(m['truckRefid']),
      truck: JsonRead.stringOrNull(m['truck']),
      zb: JsonRead.stringOrNull(m['zb']),
      portChargesRef: JsonRead.stringOrNull(m['portChargesRef']),
      boatPo: JsonRead.stringOrNull(m['boatPo']),
      supply: JsonRead.stringOrNull(m['supply']),
      remarks: JsonRead.stringOrNull(m['remarks']),
      remarks1: JsonRead.stringOrNull(m['remarks1']),
      collected: JsonRead.boolean(m['collected']),
      filesSent: JsonRead.boolean(m['filesSent']),
      podSent: JsonRead.boolean(m['podSent']),
      vesselSoon: JsonRead.boolean(m['vesselSoon']),
      vesselDay: JsonRead.stringOrNull(m['vesselDay'])?.toUpperCase(),
      color: JsonRead.stringOrNull(m['color']),
      markLabel: JsonRead.stringOrNull(m['markLabel']),
      legs: JsonRead.listOfMaps(m['legs']).map(CsLeg.fromJava).toList(),
      group: JsonRead.stringOrNull(m['group']),
      nextStep: JsonRead.stringOrNull(m['nextStep']),
      followUpDate: csDay(m['followUpDate']),
      extra: extraRaw is Map
          ? {
              for (final e in extraRaw.entries)
                if (e.value != null) e.key.toString(): e.value.toString(),
            }
          : const {},
    );
  }
}

/// A team-defined field (`FieldDef`): TEXT, DATE, TICK, CHOICE or NUMBER; with [customerId] only on that customer's
/// rows.
class CsField {
  const CsField({
    required this.id,
    required this.name,
    this.type = 'TEXT',
    this.choices = const [],
    this.customerId,
    this.customer,
    this.sortNo = 0,
  });

  final int id;
  final String name;
  final String type;
  final List<String> choices;
  final int? customerId;
  final String? customer;
  final int sortNo;

  /// The field has a value cell on [row] (a customer's field only on that customer's rows).
  bool appliesTo(CsRow row) => customerId == null || customerId == row.customerId;

  factory CsField.fromJava(Map<String, dynamic> m) {
    final rawChoices = m['choices'];
    final customerId = JsonRead.intOrNull(m['customerId']);
    return CsField(
      id: JsonRead.integer(m['id']),
      name: JsonRead.string(m['name']),
      type: (JsonRead.stringOrNull(m['type']) ?? 'TEXT').toUpperCase(),
      choices: rawChoices is List
          ? rawChoices.map((c) => c?.toString().trim() ?? '').where((c) => c.isNotEmpty).toList()
          : const [],
      customerId: customerId == null || customerId <= 0 ? null : customerId,
      customer: JsonRead.stringOrNull(m['customer']),
      sortNo: JsonRead.integer(m['sortNo']),
    );
  }
}

class CsLegendEntry {
  const CsLegendEntry(this.color, this.meaning);
  final String color;
  final String meaning;

  factory CsLegendEntry.fromJava(Map<String, dynamic> m) =>
      CsLegendEntry(JsonRead.string(m['color']), JsonRead.string(m['meaning']));
}

/// The board (`BoardView`): whose it is, the scope, the rows of the asked lane and every lane's count.
class CsBoard {
  const CsBoard({
    this.employee,
    this.self = true,
    this.leader = false,
    this.scope = 'me',
    this.lane,
    this.vessel,
    this.completedDays = 7,
    this.members = const [],
    this.counts = const {},
    this.vesselCounts = const {},
    this.legend = const [],
    this.rows = const [],
    this.v2Ready = false,
    this.fields = const [],
    this.groups = const [],
    this.canManageFields = false,
  });

  final CsPerson? employee;
  final bool self;
  final bool leader;
  final String scope;
  final String? lane;
  final String? vessel;
  final int completedDays;
  final List<CsPerson> members;
  final Map<String, int> counts;
  final Map<String, int> vesselCounts;
  final List<CsLegendEntry> legend;
  final List<CsRow> rows;
  final bool v2Ready;

  /// Empty unless [v2Ready].
  final List<CsField> fields;
  final List<String> groups;
  final bool canManageFields;

  static Map<String, int> _counts(dynamic raw) =>
      raw is Map ? {for (final e in raw.entries) e.key.toString().toUpperCase(): JsonRead.integer(e.value)} : const {};

  factory CsBoard.fromJava(Map<String, dynamic> m) {
    final v2 = JsonRead.boolean(m['v2Ready']);
    return CsBoard(
      employee: CsPerson.fromJava(m['employee']),
      self: m['self'] == null ? true : JsonRead.boolean(m['self']),
      leader: JsonRead.boolean(m['leader']),
      scope: JsonRead.stringOrNull(m['scope'])?.toLowerCase() ?? 'me',
      lane: JsonRead.stringOrNull(m['lane']),
      vessel: JsonRead.stringOrNull(m['vessel']),
      completedDays: JsonRead.integer(m['completedDays'], fallback: 7),
      members: (m['members'] is List ? m['members'] as List : const [])
          .map(CsPerson.fromJava)
          .whereType<CsPerson>()
          .toList(),
      counts: _counts(m['counts']),
      vesselCounts: _counts(m['vesselCounts']),
      legend: JsonRead.listOfMaps(m['legend']).map(CsLegendEntry.fromJava).toList(),
      rows: JsonRead.listOfMaps(m['rows']).map(CsRow.fromJava).toList(),
      v2Ready: v2,
      fields: v2 ? (JsonRead.listOfMaps(m['fields']).map(CsField.fromJava).where((f) => f.id > 0).toList()) : const [],
      groups: v2 && m['groups'] is List
          ? (m['groups'] as List).map((g) => g?.toString().trim() ?? '').where((g) => g.isNotEmpty).toList()
          : const [],
      canManageFields: v2 && JsonRead.boolean(m['canManageFields']),
    );
  }

  CsBoard withRow(CsRow row) => CsBoard(
        employee: employee,
        self: self,
        leader: leader,
        scope: scope,
        lane: lane,
        vessel: vessel,
        completedDays: completedDays,
        members: members,
        counts: counts,
        vesselCounts: vesselCounts,
        legend: legend,
        rows: [for (final r in rows) r.same(row) ? row : r],
        v2Ready: v2Ready,
        fields: fields,
        groups: groups,
        canManageFields: canManageFields,
      );

  /// The sum of every lane's count.
  int get total => csLanes.fold(0, (sum, lane) => sum + (counts[lane] ?? 0));
}

/// A saved view (`ViewDto`); [config] is the JSON text the web (or the app) wrote.
class CsSavedView {
  const CsSavedView({
    required this.id,
    required this.name,
    this.shared = false,
    this.mine = true,
    this.ownerId,
    this.owner,
    this.config = '{}',
    this.sortNo = 0,
  });

  final int id;
  final String name;
  final bool shared;
  final bool mine;
  final int? ownerId;
  final String? owner;
  final String config;
  final int sortNo;

  factory CsSavedView.fromJava(Map<String, dynamic> m) {
    final raw = m['config'];
    return CsSavedView(
      id: JsonRead.integer(m['id']),
      name: JsonRead.string(m['name']),
      shared: JsonRead.boolean(m['shared']),
      mine: JsonRead.boolean(m['mine']),
      ownerId: JsonRead.intOrNull(m['ownerId']),
      owner: JsonRead.stringOrNull(m['owner']),
      // The server sends the stored text; an object (an older answer) is written back as text.
      config: raw is Map ? jsonEncode(raw) : (JsonRead.stringOrNull(raw) ?? '{}'),
      sortNo: JsonRead.integer(m['sortNo']),
    );
  }
}

/// A person's own to-do line (`TodoDto`).
class CsTodo {
  const CsTodo({
    required this.id,
    this.employeeId,
    this.group,
    this.text = '',
    this.dueDate,
    this.done = false,
    this.doneAt,
    this.createdAt,
  });

  final int id;
  final int? employeeId;
  final String? group;
  final String text;

  /// yyyy-MM-dd.
  final String? dueDate;
  final bool done;
  final DateTime? doneAt;
  final DateTime? createdAt;

  factory CsTodo.fromJava(Map<String, dynamic> m) => CsTodo(
        id: JsonRead.integer(m['id']),
        employeeId: JsonRead.intOrNull(m['employeeId']),
        group: JsonRead.stringOrNull(m['group']),
        text: JsonRead.string(m['text']),
        dueDate: csDay(m['dueDate']),
        done: JsonRead.boolean(m['done']),
        doneAt: csDate(m['doneAt']),
        createdAt: csDate(m['createdAt']),
      );
}

/// One line of a job's or an enquiry's history (`TimelineEntry`).
class CsTimelineEntry {
  const CsTimelineEntry({
    required this.id,
    required this.eventType,
    this.fieldName,
    this.fromValue,
    this.toValue,
    this.note,
    this.employeeName,
    this.eventAt,
  });

  final int id;
  final String eventType;
  final String? fieldName;
  final String? fromValue;
  final String? toValue;
  final String? note;
  final String? employeeName;
  final DateTime? eventAt;

  factory CsTimelineEntry.fromJava(Map<String, dynamic> m) => CsTimelineEntry(
        id: JsonRead.integer(m['id']),
        eventType: JsonRead.string(m['eventType']).toUpperCase(),
        fieldName: JsonRead.stringOrNull(m['fieldName']),
        fromValue: JsonRead.stringOrNull(m['fromValue']),
        toValue: JsonRead.stringOrNull(m['toValue']),
        note: JsonRead.stringOrNull(m['note']),
        employeeName: JsonRead.stringOrNull(m['employeeName']),
        eventAt: csDate(m['eventAt']),
      );
}

/// A picker option (customer, job type, truck, person).
class CsOption {
  const CsOption(this.id, this.name);
  final int id;
  final String name;
}

/// One plan row of a job (`JobPreview.PlanTruck`): the plan, the day, the truck, the driver, its RTI.
class CsPlanTruck {
  const CsPlanTruck(
      {required this.planId, this.planNo, this.planDate, this.pickupDay, this.truck, this.driver, this.tripNo, this.rtiNo});

  final int planId;
  final String? planNo;
  final DateTime? planDate;
  final DateTime? pickupDay;
  final String? truck;
  final String? driver;
  final int? tripNo;
  final String? rtiNo;

  factory CsPlanTruck.fromJava(Map<String, dynamic> m) => CsPlanTruck(
        planId: JsonRead.integer(m['planId']),
        planNo: JsonRead.stringOrNull(m['planNo']),
        planDate: JsonRead.date(m['planDate']),
        pickupDay: JsonRead.date(m['pickupDay']),
        truck: JsonRead.stringOrNull(m['truck']),
        driver: JsonRead.stringOrNull(m['driver']),
        tripNo: m['tripNo'] == null ? null : JsonRead.integer(m['tripNo']),
        rtiNo: JsonRead.stringOrNull(m['rtiNo']),
      );
}

/// The sale order's details beyond the board row and the job's trucks from Planning (`GET /api/cs-board/{id}/preview`,
/// owner 2026-11-20), read as Java sends them. [current] is the plan for the job's pickup day now; [older] the plans
/// for an earlier pickup day, newest first.
class CsJobPreview {
  const CsJobPreview(
      {this.handledBy,
      this.origin,
      this.destination,
      this.pickupAddress,
      this.deliveryAddress,
      this.agent,
      this.current,
      this.older = const []});

  final String? handledBy;
  final String? origin;
  final String? destination;
  final String? pickupAddress;
  final String? deliveryAddress;
  final String? agent;
  final CsPlanTruck? current;
  final List<CsPlanTruck> older;

  factory CsJobPreview.fromJava(Map<String, dynamic> m) => CsJobPreview(
        handledBy: JsonRead.stringOrNull(m['handledBy']),
        origin: JsonRead.stringOrNull(m['origin']),
        destination: JsonRead.stringOrNull(m['destination']),
        pickupAddress: JsonRead.stringOrNull(m['pickupAddress']),
        deliveryAddress: JsonRead.stringOrNull(m['deliveryAddress']),
        agent: JsonRead.stringOrNull(m['agent']),
        current: m['current'] is Map ? CsPlanTruck.fromJava(JsonRead.map(m['current'])) : null,
        older: JsonRead.listOfMaps(m['older']).map(CsPlanTruck.fromJava).toList(),
      );
}
