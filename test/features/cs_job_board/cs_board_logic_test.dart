import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/cs_job_board/cs_board_api.dart';
import 'package:maleva/features/cs_job_board/cs_board_logic.dart';
import 'package:maleva/features/cs_job_board/cs_board_models.dart';

import 'fake_cs_board_api.dart';

CsRow row({
  int id = 1,
  String lane = 'PLANNED',
  String? group,
  String? deliveryDate,
  String? vesselDay,
  String? etb,
  String? eta,
  String? pickupDate,
  String? vessel,
  String? port,
  String? followUpDate,
  int customerId = 5,
  int jobTypeId = 3,
}) =>
    CsRow.fromJava(rowJson(
      id: id,
      lane: lane,
      group: group,
      deliveryDate: deliveryDate,
      vesselDay: vesselDay,
      etb: etb,
      eta: eta,
      pickupDate: pickupDate,
      vessel: vessel,
      port: port,
      followUpDate: followUpDate,
      customerId: customerId,
      jobTypeId: jobTypeId,
    ));

void main() {
  const today = '2026-11-18';

  group('models read the Java answer as it is', () {
    test('a v2 board with fields, groups and extra values', () {
      final board = CsBoard.fromJava(boardJson());
      expect(board.v2Ready, isTrue);
      expect(board.employee!.name, 'LEKHA');
      expect(board.members.single.name, 'PRIYA');
      expect(board.counts['PLANNED'], 2);
      expect(board.total, 4);
      expect(board.fields.map((f) => f.name), ['DG', 'Files']);
      expect(board.fields[1].choices, ['SENT', 'NOT SENT']);
      expect(board.groups, ['HOLD', 'PENDING SUPPLIER']);
      final keisha = board.rows.firstWhere((r) => r.id == 102);
      expect(keisha.nextStep, 'CHASE K1 APPROVAL');
      expect(keisha.followUpDate, '2026-11-17');
      expect(keisha.extra, {'7': '1'});
      expect(board.rows.last.isEnquiry, isTrue);
      expect(board.rows.last.title, 'Enquiry #9');
      expect(board.rows.first.eta, DateTime(2026, 11, 20, 7));
    });

    test('an older answer without the v2 parts reads as v2 off', () {
      final json = boardJson(v2: false);
      final board = CsBoard.fromJava(json);
      expect(board.v2Ready, isFalse);
      expect(board.fields, isEmpty);
      expect(board.groups, isEmpty);
      expect(board.rows.first.group, isNull);
      expect(board.rows.first.extra, isEmpty);
      // missing everything: still a board
      final empty = CsBoard.fromJava(const {});
      expect(empty.rows, isEmpty);
      expect(empty.self, isTrue);
    });

    test('fields are ignored while v2 is not ready, even if sent', () {
      final json = boardJson()..['v2Ready'] = false;
      expect(CsBoard.fromJava(json).fields, isEmpty);
    });

    test('dates as Jackson arrays and LocalDate text', () {
      expect(csDate([2026, 11, 20, 7, 30]), DateTime(2026, 11, 20, 7, 30));
      expect(csDay([2026, 11, 5]), '2026-11-05');
      expect(csDay('2026-11-05'), '2026-11-05');
      expect(csDay(''), isNull);
      expect(csDate(null), isNull);
    });

    test('a saved view, a to-do and a history line', () {
      final view = CsSavedView.fromJava({
        'id': 3,
        'name': 'FUJI KOREA',
        'shared': true,
        'mine': false,
        'ownerId': 21,
        'owner': 'PRIYA',
        'config': '{"groupBy":"vesselDate"}',
        'sortNo': 0
      });
      expect(view.shared, isTrue);
      expect(CsViewConfig.parse(view.config).groupBy, CsGroupBy.vesselDate);
      final asObject = CsSavedView.fromJava({
        'id': 4,
        'name': 'X',
        'config': {'scope': 'all'}
      });
      expect(CsViewConfig.parse(asObject.config).scope, 'all');

      final todo = CsTodo.fromJava({'id': 1, 'text': 'DHL REFUND', 'dueDate': '2026-11-20', 'done': false});
      expect(todo.dueDate, '2026-11-20');

      final line = CsTimelineEntry.fromJava(
          {'id': 1, 'eventType': 'field', 'fieldName': 'group', 'fromValue': null, 'toValue': 'HOLD'});
      expect(timelineTitle(line), 'Edited');
      expect(timelineText(line), 'group: HOLD');
    });
  });

  group('sections (sections.ts)', () {
    test('derived section: overdue, today, today delivery, today vessel, lane', () {
      expect(derivedSectionOf(row(lane: 'OVERDUE'), today), 'OVERDUE');
      expect(derivedSectionOf(row(lane: 'TODAY'), today), 'TODAY');
      expect(derivedSectionOf(row(lane: 'COLLECTED', deliveryDate: '2026-11-18T15:00:00'), today), 'TODAY_DELIVERY');
      expect(derivedSectionOf(row(lane: 'WAITING_POD', deliveryDate: '2026-11-18T15:00:00'), today), 'WAITING_POD');
      expect(derivedSectionOf(row(lane: 'PLANNED', vesselDay: 'TODAY'), today), 'TODAY_VESSEL');
      expect(derivedSectionOf(row(lane: 'ONBOARD_DONE', vesselDay: 'TODAY'), today), 'ONBOARD_DONE');
      expect(derivedSectionOf(row(lane: 'PLANNED'), today), 'PLANNED');
    });

    test('a group overrides the section and comes first, by name', () {
      final sections = groupRows([
        row(id: 1, lane: 'PLANNED'),
        row(id: 2, lane: 'OVERDUE'),
        row(id: 3, group: 'PENDING'),
        row(id: 4, group: 'hold'),
        row(id: 5, group: 'HOLD'),
      ], CsGroupBy.section, today);
      expect(sections.map((s) => s.key), ['group:HOLD', 'group:PENDING', 'OVERDUE', 'PLANNED']);
      expect(sections.first.rows.map((r) => r.id), [4, 5]);
      expect(sectionKeyOf(row(group: 'Hold'), today), 'group:HOLD');
      expect(sections[2].label, 'Past date, not updated');
    });

    test('section order follows the day', () {
      final sections = groupRows([
        row(id: 1, lane: 'COMPLETED'),
        row(id: 2, lane: 'ENQUIRY'),
        row(id: 3, lane: 'TOMORROW'),
        row(id: 4, lane: 'TODAY'),
      ], CsGroupBy.section, today);
      expect(sections.map((s) => s.key), ['TODAY', 'TOMORROW', 'ENQUIRY', 'COMPLETED']);
    });

    test('by vessel date: ETB else ETA, by day, none last, today marked', () {
      final sections = groupRows([
        row(id: 1, eta: null),
        row(id: 2, eta: '2026-11-20T07:00:00'),
        row(id: 3, etb: '2026-11-18T10:00:00', eta: '2026-11-25T00:00:00'),
      ], CsGroupBy.vesselDate, today);
      expect(sections.map((s) => s.key), ['vesselDate:2026-11-18', 'vesselDate:2026-11-20', 'vesselDate:none']);
      expect(sections.first.label, '18/11/2026 (Wednesday) · today');
      expect(sections.last.label, 'No vessel date');
    });

    test('by collection date, vessel, port, customer, job type, group, none', () {
      final rows = [
        row(id: 1, pickupDate: '2026-11-19T08:00:00', vessel: 'wan hai', port: 'westport', group: 'HOLD'),
        row(id: 2, vessel: 'WAN HAI', port: null, customerId: 6),
        row(id: 3, vessel: null),
      ];
      expect(groupRows(rows, CsGroupBy.collectionDate, today).map((s) => s.key),
          ['collectionDate:2026-11-19', 'collectionDate:none']);
      final byVessel = groupRows(rows, CsGroupBy.vessel, today);
      expect(byVessel.map((s) => s.key), ['vessel:WAN HAI', 'vessel:none']);
      expect(byVessel.first.rows.length, 2);
      expect(byVessel.last.label, '(no vessel yet)');
      expect(groupRows(rows, CsGroupBy.port, today).map((s) => s.label), ['WESTPORT', 'No port']);
      expect(groupRows(rows, CsGroupBy.customer, today).single.label, 'FUJI JAPAN');
      expect(groupRows(rows, CsGroupBy.jobType, today).single.label, 'SEAFREIGHT FCL');
      expect(groupRows(rows, CsGroupBy.group, today).map((s) => s.label), ['HOLD', 'No group']);
      expect(groupRows(rows, CsGroupBy.none, today).single.rows.length, 3);
      expect(groupRows(const [], CsGroupBy.none, today), isEmpty);
    });
  });

  group('follow-ups and filters (rowFilters.ts)', () {
    test('due today or past; overdue only past', () {
      expect(isFollowUpDue('2026-11-18', today), isTrue);
      expect(isFollowUpDue('2026-11-17', today), isTrue);
      expect(isFollowUpDue('2026-11-19', today), isFalse);
      expect(isFollowUpDue(null, today), isFalse);
      expect(isFollowUpOverdue('2026-11-18', today), isFalse);
      expect(isFollowUpOverdue('2026-11-17', today), isTrue);
      expect(countFollowUpsDue([row(followUpDate: '2026-11-18'), row(followUpDate: '2026-12-01'), row()], today), 1);
    });

    test('customer, job type, port and due filters', () {
      final rows = [
        row(id: 1, customerId: 5, port: 'Westport'),
        row(id: 2, customerId: 6, port: 'NORTHPORT', followUpDate: '2026-11-10'),
        row(id: 3, customerId: 6, jobTypeId: 9, port: null),
      ];
      List<int> ids(CsRowFilter f) => filterRows(rows, f, today).map((r) => r.id).toList();
      expect(ids(const CsRowFilter()), [1, 2, 3]);
      expect(ids(const CsRowFilter(customerIds: [6])), [2, 3]);
      expect(ids(const CsRowFilter(jobTypeIds: [9])), [3]);
      expect(ids(const CsRowFilter(ports: ['westport'])), [1]);
      expect(ids(const CsRowFilter(dueOnly: true)), [2]);
      expect(portsOf(rows), ['NORTHPORT', 'WESTPORT']);
      expect(customersOf(rows).map((o) => o.id), containsAll([5, 6]));
    });
  });

  group('view config (viewConfig.ts)', () {
    test('reads leniently: broken JSON is the plain board', () {
      final c = CsViewConfig.parse('not json');
      expect(c.scope, 'me');
      expect(c.groupBy, CsGroupBy.vesselDate);
      expect(c.columns, isNull);
      final odd = CsViewConfig.parse(jsonEncode({
        'scope': 'nobody',
        'employeeId': -3,
        'lane': 'NOPE',
        'vessel': 'TODAY',
        'customerIds': [5, 'x', 0, 6],
        'ports': [' WESTPORT ', ''],
        'groupBy': 'weird',
        'columns': ['actions', 'jobNo', 'customer', 'x:7'],
        'density': 'normal',
      }));
      expect(odd.scope, 'me');
      expect(odd.employeeId, isNull);
      expect(odd.lane, isNull);
      expect(odd.vessel, 'TODAY');
      expect(odd.customerIds, [5, 6]);
      expect(odd.ports, ['WESTPORT']);
      expect(odd.groupBy, CsGroupBy.vesselDate);
      expect(odd.columns, ['customer', 'x:7']);
      expect(odd.density, 'normal');
    });

    test('writes the web shape and reads it back', () {
      const config = CsViewConfig(
        scope: 'all',
        employeeId: 21,
        lane: 'TODAY',
        search: ' fuji ',
        customerIds: [5],
        groupBy: CsGroupBy.vesselDate,
        columns: ['customer', 'x:7'],
      );
      final json = jsonDecode(config.serialize()) as Map<String, dynamic>;
      expect(
          json.keys,
          containsAll([
            'scope',
            'employeeId',
            'lane',
            'vessel',
            'search',
            'customerIds',
            'jobTypeIds',
            'ports',
            'groupBy',
            'columns',
            'density'
          ]));
      expect(json['search'], 'fuji');
      expect(json['columns'], ['jobNo', 'customer', 'x:7']);
      expect(json['groupBy'], 'vesselDate');
      final back = CsViewConfig.parse(config.serialize());
      expect(back.scope, 'all');
      expect(back.employeeId, 21);
      expect(back.lane, 'TODAY');
      expect(back.columns, ['customer', 'x:7']);
      expect(jsonDecode(const CsViewConfig().serialize())['columns'], isNull);
    });

    test('extra fields on the card follow the view columns', () {
      const fields = [CsField(id: 7, name: 'DG'), CsField(id: 8, name: 'Files')];
      expect(const CsViewConfig().extraFields(fields).map((f) => f.id), [7, 8]);
      expect(const CsViewConfig(columns: ['x:8', 'customer', 'x:99']).extraFields(fields).map((f) => f.id), [8]);
    });
  });

  group('actions and display', () {
    test('no Billed action; actions hide when done', () {
      expect(csJobActions.map((a) => a.type), isNot(contains('BILLED')));
      expect(csJobActions.last.label, 'POD sent (to billing)');
      final done = CsRow.fromJava(rowJson(collected: true, filesSent: true, podSent: true, lane: 'AT_WAREHOUSE'));
      expect(csJobActions.where((a) => a.show(done)).map((a) => a.type), ['ONBOARD_DONE']);
    });

    test('a customer field applies only to its customer', () {
      const field = CsField(id: 8, name: 'Files', customerId: 6);
      expect(field.appliesTo(row(customerId: 6)), isTrue);
      expect(field.appliesTo(row(customerId: 5)), isFalse);
      expect(const CsField(id: 7, name: 'DG').appliesTo(row()), isTrue);
    });

    test('extra values and dates as shown', () {
      expect(extraDisplay(const CsField(id: 1, name: 'DG', type: 'TICK'), '1'), 'Yes');
      expect(extraDisplay(const CsField(id: 1, name: 'DG', type: 'TICK'), ''), '');
      expect(extraDisplay(const CsField(id: 1, name: 'AWB ETA', type: 'DATE'), '2026-11-20'), '20 Nov');
      expect(csFieldDateTime(DateTime(2026, 11, 20, 7, 5)), '2026-11-20 07:05');
      expect(csShortDateTime(DateTime(2026, 11, 20)), '20/11');
      expect(csShortDateTime(DateTime(2026, 11, 20, 7)), '20/11 07:00');
      expect(csHexColor('EA9999'), isNotNull);
      expect(csHexColor('nope'), isNull);
    });

    test('to-dos: open first by due date, then done', () {
      final sorted = sortTodos(const [
        CsTodo(id: 1, text: 'a', done: true),
        CsTodo(id: 2, text: 'b'),
        CsTodo(id: 3, text: 'c', dueDate: '2026-11-19'),
      ]);
      expect(sorted.map((t) => t.id), [3, 2, 1]);
    });
  });

  test('status list keeps the server step order and reads both shapes (owner 2026-11-20)', () {
    final options = csStatusOptions([
      {'id': 5, 'name': 'PENDING'},
      {'Id': 2, 'statusName': 'AT WAREHOUSE'},
      {'id': 0, 'name': 'X'},
      {'id': 7, 'name': ' '},
    ]);
    expect([for (final o in options) (o.id, o.name)], [(5, 'PENDING'), (2, 'AT WAREHOUSE')]);
  });

  test('vessel days: today first, then the days ahead, then the past (latest first), no date last (owner 2026-11-20)', () {
    CsRow day(int id, String? eta) => CsRow.fromJava({'kind': 'JOB', 'id': id, 'jobNo': 'MY$id', 'eta': eta});
    final sections = groupRows([
      day(1, '2024-07-05T11:35:00'), day(2, '2026-11-22T08:00:00'), day(3, null), day(4, '2026-11-20T09:00:00'),
      day(5, '2026-11-21T10:00:00'), day(6, '2026-11-19T07:00:00'),
    ], CsGroupBy.vesselDate, '2026-11-20');
    expect([for (final s in sections) s.key], [
      'vesselDate:2026-11-20', 'vesselDate:2026-11-21', 'vesselDate:2026-11-22',
      'vesselDate:2026-11-19', 'vesselDate:2024-07-05', 'vesselDate:none',
    ]);
  });

  test('an off-land job is grouped by its off-vessel time (owner 2026-11-25)', () {
    final offLand = CsRow.fromJava(
        {'kind': 'JOB', 'id': 9, 'jobNo': 'MY002607012', 'offVessel': 'CELESTE', 'offEtb': '2026-11-25T12:07:00'});
    expect(csOffVesselTimes(offLand), isTrue);
    expect(groupRows([offLand], CsGroupBy.vesselDate, '2026-11-25').single.key, 'vesselDate:2026-11-25');
  });

  test('every status has its own colour, the same as the web board (owner 2026-11-27)', () {
    const names = ['ASSIGNED', 'WAITING FOR FLIGHT', 'WAITING FOR L-VESSEL', 'WAITING FOR O-VESSEL', 'AT AIRPORT',
      'AT WAREHOUSE', 'DELIVERY DONE', 'WAITING FOR BILLING', 'WAITING CUS INSTRUCTION', 'JOB COMPLET', 'Z-CANCEL'];
    final colours = names.map((n) => csStatusToneOf(n).background.toARGB32()).toSet();
    expect(colours.length, names.length);
    expect(csStatusToneOf('ASSIGNED').background, const Color(0xFFDBEAFE)); // blue
    expect(csStatusToneOf('DELIVERY DONE').background, const Color(0xFFDCFCE7)); // green
    expect(csStatusToneOf('waiting for l vessel').background, csStatusToneOf('WAITING FOR L-VESSEL').background);
    expect(csStatusToneOf('SOMETHING NEW').background, csStatusToneOf('something new').background);
    expect(csStatusToneOf(null).background, const Color(0xFFF1F5F9)); // grey
  });

  test("Today's clearance counts and keeps only the jobs whose clearance date is today (owner 2026-11-27)", () {
    CsRow row(int id, String? day) => CsRow.fromJava({'kind': 'JOB', 'id': id, 'jobNo': 'MY$id', 'clearanceDate': day});
    final rows = [row(1, '2026-11-27'), row(2, '2026-11-30'), row(3, null)];
    expect(countClearanceToday(rows, '2026-11-27'), 1);
    expect(filterRows(rows, const CsRowFilter(clearanceToday: true), '2026-11-27').map((r) => r.id), [1]);
    expect(filterRows(rows, const CsRowFilter(), '2026-11-27').length, 3);
    expect(const CsRowFilter().withClearanceToday(true).active, isTrue);
  });

  test('the card reads in the team Excel order: ETA, ETB, vessel, ETD; off-land shows the off vessel (owner 2026-11-28)',
      () {
    final loading = CsRow.fromJava({
      'kind': 'JOB', 'id': 1, 'jobNo': 'MY1', 'eta': '2026-11-20T08:00:00', 'etb': '2026-11-20T10:00:00',
      'etd': '2026-11-21T06:00:00', 'vessel': 'EVER VIM', 'pickupDate': '2026-11-19T09:00:00', 'awbNo': '176-123',
      'planTruck': 'VIPS 7151', 'port': 'WESTPORT-B18', 'quantity': '2 PLT',
    });
    expect(csVesselLine(loading),
        'ETA ${csShortDateTime(DateTime(2026, 11, 20, 8))}  ·  ETB ${csShortDateTime(DateTime(2026, 11, 20, 10))}  ·  EVER VIM  ·  ETD ${csShortDateTime(DateTime(2026, 11, 21, 6))}');
    expect(csCollectLine(loading), 'Collect ${csShortDateTime(DateTime(2026, 11, 19, 9))}  ·  AWB 176-123  ·  Truck VIPS 7151 (plan)');
    expect(csPortCargoLine(loading), 'WESTPORT-B18  ·  2 PLT');

    final offLand = CsRow.fromJava({
      'kind': 'JOB', 'id': 2, 'jobNo': 'MY2', 'offVessel': 'CELESTE', 'offEtb': '2026-11-25T12:07:00',
      'offPort': 'WESTPORT-B18',
    });
    expect(csVesselLine(offLand), 'ETB ${csShortDateTime(DateTime(2026, 11, 25, 12, 7))}  ·  CELESTE (OFF)');
    expect(csPortCargoLine(offLand), 'WESTPORT-B18');
  });

  group('vessel to vessel: the off vessel first (owner 2026-12-09, MY002607360)', () {
    CsRow v2v({String offDay = '2026-12-10'}) => CsRow.fromJava({
          'kind': 'JOB', 'id': 7, 'jobNo': 'MY002607360',
          'vessel': 'EVER LAMBENT', 'eta': '2026-12-29T10:00:00', 'etb': '2026-12-29T10:00:00',
          'offVessel': 'EVER BLOOM', 'offEta': '${offDay}T08:00:00', 'offEtb': '${offDay}T08:00:00',
        });

    test('shows the off vessel until its off-land day has passed, then the loading vessel', () {
      expect(csShowsOffVessel(v2v(), '2026-12-09'), isTrue);
      expect(csShowsOffVessel(v2v(), '2026-12-10'), isTrue);
      expect(csShowsOffVessel(v2v(), '2026-12-11'), isFalse);
      expect(csShowsOffVessel(v2v(offDay: '2027-01-05'), '2026-12-09'), isFalse, reason: 'loading comes first');
    });

    test('the card line, vessel and vessel day follow the off vessel today', () {
      final day = dayOf(DateTime.now())!;
      final r = v2v(offDay: day);
      expect(csShownVessel(r), 'EVER BLOOM');
      expect(csVesselLine(r), contains('EVER BLOOM (OFF)'));
      expect(dayOf(vesselDateOf(r)), day);
    });
  });

  test('the Off Vessel times can be edited on the board, any job (owner 2026-12-09)', () {
    final fields = csEditableFields.map((f) => f.field).toList();
    expect(fields, containsAll(['eta', 'etb', 'etd', 'oeta', 'oetb', 'oetd']));
    final r = CsRow.fromJava({'kind': 'JOB', 'id': 7, 'jobNo': 'MY7', 'offEtb': '2026-12-10T08:00:00'});
    expect(dateTimeOf(r, 'oetb'), DateTime(2026, 12, 10, 8));
  });
}
