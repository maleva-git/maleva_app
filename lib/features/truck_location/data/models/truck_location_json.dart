import 'package:maleva/core/utils/json_read.dart';

import '../../domain/entities/truck_location_week.dart';

/// JSON in and out of the Java `/api/truck-locations` API, in one place
/// (camelCase, as `TruckLocationWeekResponse` and the request DTOs declare it).
class TruckLocationJson {
  TruckLocationJson._();

  /// `Data1` of the week calls.
  static TruckLocationWeek week(Map<String, dynamic> data) {
    final days = (data['days'] is List)
        ? (data['days'] as List).map(_dateOnly).toList()
        : const <String>[];
    return TruckLocationWeek(
      weekStart: _dateOnly(data['weekStart']),
      days: days,
      rows: JsonRead.listOfMaps(data['rows']).map(_row).toList(),
      dayPlaces:
          JsonRead.listOfMaps(data['dayPlaces']).map(_dayPlaces).toList(),
    );
  }

  static TruckDayCell _cell(Map<String, dynamic> data) {
    final kind = JsonRead.string(data['kind']);
    return TruckDayCell(
      kind: kind.isEmpty ? TruckDayCell.none : kind,
      place: JsonRead.string(data['place']),
      planNo: JsonRead.string(data['planNo']),
      route: JsonRead.string(data['route']),
    );
  }

  static int _count(dynamic list) => list is List ? list.length : 0;

  static TruckDayPlaces _dayPlaces(Map<String, dynamic> data) => TruckDayPlaces(
        date: _dateOnly(data['date']),
        places: [
          for (final place in JsonRead.listOfMaps(data['places']))
            TruckPlaceCount(
              place: JsonRead.string(place['place']),
              count: JsonRead.integer(place['count']),
              notSure: JsonRead.integer(place['notSure']),
            ),
        ],
        working: _count(data['working']),
        workshop: _count(data['workshop']),
        unknown: _count(data['unknown']),
      );

  static TruckLocationRow _row(Map<String, dynamic> data) {
    final locations = (data['locations'] is List)
        ? (data['locations'] as List).map(JsonRead.string).toList()
        : <String>[];
    while (locations.length < 7) {
      locations.add('');
    }
    final cells = JsonRead.listOfMaps(data['cells']);
    return TruckLocationRow(
      truckRefId: JsonRead.integer(data['truckRefId']),
      truckName: JsonRead.string(data['truckName']),
      truckNumber: JsonRead.string(data['truckNumber']),
      truckType: JsonRead.string(data['truckType']),
      truckStatus: JsonRead.string(data['truckStatus']),
      locations: locations,
      lastKnownLocation: JsonRead.string(data['lastKnownLocation']),
      doneDays: _sevenFlags(data['doneDays']),
      plannedDays: _sevenFlags(data['plannedDays']),
      cells: [
        for (var index = 0; index < 7; index++)
          index < cells.length ? _cell(cells[index]) : const TruckDayCell(),
      ],
    );
  }

  /// Seven booleans, Sunday first; missing entries are false.
  static List<bool> _sevenFlags(dynamic value) {
    final list = value is List ? value : const [];
    return [
      for (var index = 0; index < 7; index++)
        index < list.length && JsonRead.boolean(list[index]),
    ];
  }

  static Map<String, dynamic> weekQuery({
    required int companyId,
    required String date,
  }) =>
      {'companyRefId': companyId, if (date.isNotEmpty) 'date': date};

  /// The person saving is taken from the session token on the server. The
  /// API's week-level `doneTicks` is not sent: Done is per day, as on the web.
  static Map<String, dynamic> saveRequest({
    required int companyId,
    required String weekStart,
    required List<TruckLocationCellChange> cells,
    required List<TruckLocationDayDoneTick> dayDoneTicks,
  }) =>
      {
        'companyRefId': companyId,
        'weekStart': weekStart,
        'cells': [
          for (final cell in cells)
            {
              'truckRefId': cell.truckRefId,
              'planDate': cell.planDate,
              'location': cell.location,
            },
        ],
        'dayDoneTicks': [
          for (final tick in dayDoneTicks)
            {
              'truckRefId': tick.truckRefId,
              'planDate': tick.planDate,
              'done': tick.done,
            },
        ],
      };

  static Map<String, dynamic> orderRequest({
    required int companyId,
    required List<int> truckRefIds,
  }) =>
      {'companyRefId': companyId, 'truckRefIds': truckRefIds};

  /// "2026-09-20" whether the server sent a date or a date-time string.
  static String _dateOnly(dynamic value) {
    final text = JsonRead.string(value);
    return text.length > 10 ? text.substring(0, 10) : text;
  }
}
