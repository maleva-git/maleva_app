import 'package:dio/dio.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/features/cs_job_board/cs_board_api.dart';
import 'package:maleva/features/cs_job_board/cs_board_models.dart';

/// A board row as Java's `BoardRow` sends it (inside `Data1`).
Map<String, dynamic> rowJson({
  String kind = 'JOB',
  int id = 101,
  String jobNo = 'MY002606601',
  String lane = 'PLANNED',
  int customerId = 5,
  String customer = 'FUJI JAPAN',
  int jobTypeId = 3,
  String jobType = 'SEAFREIGHT FCL',
  String? vessel = 'WAN HAI 523',
  String? port = 'WESTPORT',
  String? eta = '2026-11-20T07:00:00',
  String? etb,
  String? pickupDate,
  String? deliveryDate,
  String? vesselDay = 'LATER',
  bool collected = false,
  bool filesSent = false,
  bool podSent = false,
  String? color,
  String? group,
  String? nextStep,
  String? followUpDate,
  Map<String, String>? extra,
  bool v2 = true,
}) =>
    {
      'kind': kind,
      'id': id,
      'jobNo': kind == 'ENQUIRY' ? '' : jobNo,
      'lane': lane,
      'statusId': 4,
      'status': 'NEW',
      'planTruck': id == 101 ? 'WXY 1234' : null,
      'employeeId': 13,
      'owner': 'LEKHA',
      'customerId': customerId,
      'customer': customer,
      'jobTypeId': jobTypeId,
      'jobType': jobType,
      'agentId': null,
      'vessel': vessel,
      'offVessel': null,
      'port': port,
      'offPort': null,
      'eta': eta,
      'etb': etb,
      'etd': null,
      'pickupDate': pickupDate,
      'deliveryDate': deliveryDate,
      'quantity': '2 PLT',
      'totalWeight': null,
      'awbNo': null,
      'truckRefid': null,
      'truck': null,
      'agent': null,
      'zb': null,
      'portChargesRef': null,
      'boatPo': null,
      'supply': null,
      'remarks': null,
      'remarks1': id == 101 ? 'PO 4500123' : null,
      'invoiceNo': null,
      'collected': collected,
      'filesSent': filesSent,
      'podSent': podSent,
      'vesselSoon': false,
      'vesselDay': vesselDay,
      'color': color,
      'markLabel': null,
      'legs': const [],
      if (v2) ...{
        'group': group,
        'nextStep': nextStep,
        'followUpDate': followUpDate,
        'extra': extra ?? const {},
      },
    };

/// The board as Java's `BoardView` sends it.
Map<String, dynamic> boardJson({
  List<Map<String, dynamic>>? rows,
  bool v2 = true,
  bool self = true,
  bool leader = false,
  int employeeId = 13,
  String employeeName = 'LEKHA',
  bool canManageFields = false,
}) =>
    {
      'employee': {'id': employeeId, 'name': employeeName},
      'self': self,
      'leader': leader,
      'scope': 'me',
      'lane': null,
      'vessel': null,
      'completedDays': 7,
      'members': [
        {'id': 21, 'name': 'PRIYA'},
      ],
      'counts': {'PLANNED': 2, 'TODAY': 1, 'ENQUIRY': 1},
      'vesselCounts': {'TODAY': 0, 'TOMORROW': 1, 'LATER': 2, 'PAST': 0},
      'legend': [
        {'color': 'EA9999', 'meaning': 'Urgent'}
      ],
      'rows': rows ??
          [
            rowJson(id: 101, lane: 'TODAY', pickupDate: '2026-11-18T09:00:00', v2: v2),
            rowJson(
                id: 102,
                jobNo: 'MY002606602',
                customerId: 6,
                customer: 'KEISHA',
                nextStep: 'CHASE K1 APPROVAL',
                followUpDate: '2026-11-17',
                extra: {'7': '1'},
                v2: v2),
            rowJson(id: 103, jobNo: 'MY002606603', group: 'HOLD', v2: v2),
            rowJson(kind: 'ENQUIRY', id: 9, lane: 'ENQUIRY', customer: 'DAIKIN', vessel: null, v2: v2),
          ],
      if (v2) ...{
        'v2Ready': true,
        'fields': [
          {'id': 7, 'name': 'DG', 'type': 'TICK', 'choices': [], 'customerId': null, 'customer': null, 'sortNo': 1},
          {
            'id': 8,
            'name': 'Files',
            'type': 'CHOICE',
            'choices': ['SENT', 'NOT SENT'],
            'customerId': 6,
            'customer': 'KEISHA',
            'sortNo': 2
          },
        ],
        'groups': ['HOLD', 'PENDING SUPPLIER'],
        'canManageFields': canManageFields,
      } else
        'v2Ready': false,
    };

class FakeCsBoardApi extends CsBoardApi {
  FakeCsBoardApi({this.v2 = true, this.forbidWrites = false, this.forbidColleagueTodos = true}) : super(Dio());

  final bool v2;
  bool forbidWrites;
  final bool forbidColleagueTodos;

  final List<Map<String, dynamic>> boardCalls = [];
  final List<(int, Map<String, String>)> fieldWrites = [];
  final List<(int, Map<String, dynamic>)> extraWrites = [];
  final List<(int, String, String?)> events = [];
  final List<(String, bool, String)> createdViews = [];
  final List<String> createdTodos = [];
  final List<(int, bool?)> todoUpdates = [];
  final List<(int, int)> statusChanges = [];
  List<CsSavedView> savedViews = [];
  List<CsTodo> myTodos = [
    const CsTodo(id: 1, text: 'DHL REFUND', dueDate: '2026-11-17'),
  ];

  late Map<String, dynamic> currentBoard = boardJson(v2: v2);

  static const forbidden = ApiFailure('You can only change your own board', statusCode: 403);

  @override
  Future<CsBoard> board(
      {int? employeeId, String scope = 'me', String? lane, String? vessel, String q = '', int? completedDays}) async {
    boardCalls.add(
        {'employeeId': employeeId, 'scope': scope, 'lane': lane, 'vessel': vessel, 'q': q, 'completedDays': completedDays});
    if (employeeId != null && employeeId != 13) {
      return CsBoard.fromJava(boardJson(v2: v2, self: false, employeeId: employeeId, employeeName: 'PRIYA', rows: [
        rowJson(id: 201, jobNo: 'MY002606700', customer: 'RIO', v2: v2),
      ]));
    }
    return CsBoard.fromJava(currentBoard);
  }

  CsRow _row(int id) => CsBoard.fromJava(currentBoard).rows.firstWhere((r) => r.id == id);

  @override
  Future<CsRow> updateFields(CsRow row, Map<String, String> fields) async {
    if (forbidWrites) throw forbidden;
    fieldWrites.add((row.id, fields));
    return _row(row.id);
  }

  @override
  Future<CsRow> updateExtra(CsRow row,
      {String? group, String? nextStep, String? followUpDate, Map<String, String>? values}) async {
    if (forbidWrites) throw forbidden;
    extraWrites.add((
      row.id,
      {
        if (group != null) 'group': group,
        if (nextStep != null) 'nextStep': nextStep,
        if (followUpDate != null) 'followUpDate': followUpDate,
        if (values != null) 'values': values,
      }
    ));
    final json = Map<String, dynamic>.from(rowJson(id: row.id, jobNo: row.jobNo));
    if (nextStep != null) json['nextStep'] = nextStep;
    if (group != null) json['group'] = group;
    return CsRow.fromJava(json);
  }

  @override
  Future<CsJobPreview> preview(int id) async => CsJobPreview.fromJava({
        'handledBy': 'LEKHA',
        'pickupAddress': 'LOT 5, SHAH ALAM',
        'current': {'planId': 2, 'planNo': 'PL0026', 'planDate': '2026-11-26', 'pickupDay': '2026-11-27', 'truck': 'WXY 1234', 'driver': 'ANBALAGAN', 'rtiNo': 'RTI000010845'},
        'older': [
          {'planId': 1, 'planNo': 'PL0020', 'planDate': '2026-11-20', 'pickupDay': '2026-11-21', 'truck': 'VIPS 7151'}
        ],
      });

  @override
  Future<List<CsOption>> statusChoices(int saleOrderId) async =>
      const [CsOption(4, 'NEW'), CsOption(5, 'AT WAREHOUSE'), CsOption(6, 'ONBOARD DONE')];

  @override
  Future<CsRow?> changeStatus(CsRow row, int statusId) async {
    if (forbidWrites) throw forbidden;
    statusChanges.add((row.id, statusId));
    final json = Map<String, dynamic>.from(rowJson(id: row.id, jobNo: row.jobNo))
      ..['statusId'] = statusId
      ..['status'] = 'ONBOARD DONE';
    return CsRow.fromJava(json);
  }

  @override
  Future<CsRow> recordEvent(int id, String type, {String? note}) async {
    if (forbidWrites) throw forbidden;
    events.add((id, type, note));
    return CsRow.fromJava(rowJson(id: id, collected: type == 'COLLECTED'));
  }

  @override
  Future<List<CsTimelineEntry>> timeline(CsRow row) async => [
        CsTimelineEntry.fromJava({
          'id': 1,
          'eventType': 'FIELD',
          'fieldName': 'nextStep',
          'fromValue': null,
          'toValue': 'CHASE K1 APPROVAL',
          'note': null,
          'employeeName': 'LEKHA',
          'eventAt': '2026-11-17T10:00:00',
        }),
      ];

  @override
  Future<CsRow> setMark(CsRow row, String color, String label) async => _row(row.id);

  @override
  Future<List<CsSavedView>> views() async => v2 ? savedViews : const [];

  @override
  Future<CsSavedView> createView(String name, bool shared, String config) async {
    createdViews.add((name, shared, config));
    final view = CsSavedView(id: 50 + createdViews.length, name: name, shared: shared, config: config);
    savedViews = [...savedViews, view];
    return view;
  }

  @override
  Future<void> deleteView(int id) async => savedViews = savedViews.where((v) => v.id != id).toList();

  @override
  Future<List<CsTodo>> todos({int? employeeId}) async {
    if (employeeId != null && forbidColleagueTodos) {
      throw const ApiFailure('Only a leader can read a member\'s to-dos', statusCode: 403);
    }
    return myTodos;
  }

  @override
  Future<CsTodo> createTodo(String text, {String? group, String? dueDate}) async {
    createdTodos.add(text);
    final todo = CsTodo(id: 10 + createdTodos.length, text: text);
    myTodos = [...myTodos, todo];
    return todo;
  }

  @override
  Future<CsTodo> updateTodo(int id, {String? text, String? group, String? dueDate, bool? done}) async {
    todoUpdates.add((id, done));
    myTodos = [
      for (final t in myTodos)
        t.id == id ? CsTodo(id: t.id, text: t.text, dueDate: t.dueDate, done: done ?? t.done) : t,
    ];
    return myTodos.firstWhere((t) => t.id == id);
  }

  @override
  Future<void> deleteTodo(int id) async => myTodos = myTodos.where((t) => t.id != id).toList();
}

class FakeLookups implements CsBoardLookups {
  @override
  Future<List<CsOption>> customers() async => const [CsOption(5, 'FUJI JAPAN'), CsOption(6, 'KEISHA')];

  @override
  Future<List<CsOption>> jobTypes() async => const [CsOption(3, 'SEAFREIGHT FCL')];

  @override
  Future<List<CsOption>> trucks() async => const [CsOption(44, 'WXY 1234')];
}
