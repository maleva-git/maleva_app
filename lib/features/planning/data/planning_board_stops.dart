import 'package:maleva/core/utils/json_read.dart';
import 'package:maleva/features/planning/models/plan_header.dart';
import 'package:maleva/features/planning/models/plan_line.dart';

/// The Truck Location Board places a plan save sends, the same as the web's
/// `collectPlanningStops` (`features/Planning/utils/planningStops.ts`).
///
/// DEST is automatic (owner, 2026-11-23): every row with a truck and a job DEST
/// sends that DEST, and the server writes it on the day after the plan's TO
/// date (`PlanningStopDays`). A plan for Mon 23 with DEST WESTPORTS puts the
/// truck at WESTPORTS on Tue 24. When one truck carries several jobs, the rows
/// go in grid order and the server keeps the last one.
///
/// The app has no typed ORIGIN / DEST pins (the web's long-press), so only the
/// job's DEST is sent. Trucks not on the board are skipped by the server.
class PlanningBoardStops {
  PlanningBoardStops._();

  /// Placeholder text that means "no place" in the job's DEST.
  static const _emptyPlace = {'', '-', '--', 'N/A', 'NA', 'NIL'};

  /// `yyyy-MM-dd` from date text (`2026-09-04`, `2026-09-04 08:00`, `2026/09/04`), or null.
  static String? isoDay(String value) {
    final match =
        RegExp(r'^(\d{4})[-/](\d{2})[-/](\d{2})').firstMatch(value.trim());
    return match == null ? null : '${match[1]}-${match[2]}-${match[3]}';
  }

  /// The job's own DEST, or '' when it has none.
  static String jobDestination(PlanLine row) {
    final place = row.destination.trim();
    return _emptyPlace.contains(place.toUpperCase()) ? '' : place;
  }

  /// The `stops` of `POST /api/truck-locations/planning-stops`; empty when the
  /// plan has no FROM date or no row has both a truck and a DEST.
  static List<Map<String, dynamic>> collect(
      PlanHeader header, List<PlanLine> rows) {
    final fromDate = isoDay(header.pickupFromDate);
    if (fromDate == null) return const [];
    final toDate = isoDay(header.pickupToDate);
    return [
      for (final row in rows)
        if (row.truckRefid > 0 && jobDestination(row).isNotEmpty)
          {
            'truckRefId': row.truckRefid,
            'kind': 'DESTINATION',
            'location': jobDestination(row),
            'fromDate': fromDate,
            'toDate': toDate,
          },
    ];
  }
}

/// The server's answer: how many board cells were written, and which trucks
/// were skipped because they are not on the board (outside or hired trucks).
class BoardStopsResult {
  const BoardStopsResult({
    this.cellsWritten = 0,
    this.skippedTruckRefIds = const [],
    this.cellsCleared = 0,
    this.handKept = 0,
  });

  final int cellsWritten;
  final List<int> skippedTruckRefIds;

  /// Places this plan wrote before and no longer wants (truck changed, job
  /// removed, dates moved), now cleared by the server.
  final int cellsCleared;

  /// Cells kept as they are because the place was typed on the board by hand.
  final int handKept;
}

/// Where a truck starts the plan: the DEST of the plan it worked on the day
/// before FROM (owner, 2026-11-24: yesterday's plan DEST is today's ORIGIN).
/// Shown on ORIGIN only; the plan still saves the job's own origin.
class PlanStartPlace {
  const PlanStartPlace({required this.place, this.planNo = ''});

  final String place;
  final String planNo;

  @override
  bool operator ==(Object other) =>
      other is PlanStartPlace && other.place == place && other.planNo == planNo;

  @override
  int get hashCode => Object.hash(place, planNo);

  /// The day before the plan's FROM (`yyyy-MM-dd`), or null with no FROM.
  static String? dayBefore(String fromDate) {
    final day = PlanningBoardStops.isoDay(fromDate);
    if (day == null) return null;
    final parts = day.split('-').map(int.parse).toList();
    final before = DateTime.utc(parts[0], parts[1], parts[2] - 1);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${before.year}-${two(before.month)}-${two(before.day)}';
  }

  /// truck id -> start place, from the board week (`GET /api/truck-locations/week`)
  /// holding [day]: trucks WORKING on a plan that day, at that plan's DEST (the
  /// web's `startPlaceIn`).
  static Map<int, PlanStartPlace> fromWeek(
      Map<String, dynamic> week, String day) {
    final days = week['days'] is List
        ? [for (final d in week['days'] as List) '$d']
        : const <String>[];
    final index = days.indexOf(day);
    final rows = week['rows'];
    if (index < 0 || rows is! List) return const {};
    final places = <int, PlanStartPlace>{};
    for (final raw in rows) {
      final row = JsonRead.map(raw);
      final cells = row['cells'];
      if (cells is! List || index >= cells.length) continue;
      final cell = JsonRead.map(cells[index]);
      final place = '${cell['place'] ?? ''}'.trim();
      final truckRefId = JsonRead.integer(row['truckRefId']);
      if (cell['kind'] == 'WORKING' && place.isNotEmpty && truckRefId > 0) {
        places[truckRefId] = PlanStartPlace(
            place: place, planNo: '${cell['planNo'] ?? ''}'.trim());
      }
    }
    return places;
  }
}
