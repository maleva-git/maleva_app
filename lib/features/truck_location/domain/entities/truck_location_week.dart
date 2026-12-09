import 'package:equatable/equatable.dart';

/// One clear answer for one truck on one day (server rule TruckDayStatus).
class TruckDayCell extends Equatable {
  const TruckDayCell({
    this.kind = none,
    this.place = '',
    this.planNo = '',
    this.route = '',
  });

  static const working = 'WORKING';
  static const fromPlan = 'FROM_PLAN';
  static const hand = 'HAND';
  static const placeOnly = 'PLACE';
  static const carried = 'CARRIED';
  static const none = 'NONE';

  /// WORKING, FROM_PLAN, HAND, PLACE, CARRIED or NONE.
  final String kind;

  /// Where it is; WORKING: where the day's plan ends. Empty for NONE.
  final String place;

  /// The plan number for WORKING and FROM_PLAN.
  final String planNo;

  /// WORKING only: "PTP → SINGAPORE (+1 job)".
  final String route;

  bool get isWorking => kind == working;

  @override
  List<Object?> get props => [kind, place, planNo, route];
}

/// Free trucks at one place on one day.
class TruckPlaceCount extends Equatable {
  const TruckPlaceCount(
      {required this.place, required this.count, this.notSure = 0});

  final String place;
  final int count;

  /// Of [count], trucks only "still there" (nothing planned or typed that day).
  final int notSure;

  @override
  List<Object?> get props => [place, count, notSure];
}

/// One day's trucks: free per place, and how many are working, in the
/// workshop or not known.
class TruckDayPlaces extends Equatable {
  const TruckDayPlaces({
    required this.date,
    this.places = const [],
    this.working = 0,
    this.workshop = 0,
    this.unknown = 0,
  });

  final String date;
  final List<TruckPlaceCount> places;
  final int working;
  final int workshop;
  final int unknown;

  /// [places] without guesses (owner, 2026-11-24): trucks only "still there from
  /// before" are not counted at the place, most first.
  List<TruckPlaceCount> get confirmedPlaces => places
      .map((p) => TruckPlaceCount(place: p.place, count: p.count - p.notSure))
      .where((p) => p.count > 0)
      .toList()
    ..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : a.place.compareTo(b.place);
    });

  @override
  List<Object?> get props => [date, places, working, workshop, unknown];
}

/// One truck's row on the board: the seven cells, the grey-hint fallback, the
/// per-day Done ticks and the days Planning has the truck, as the server sent
/// them.
class TruckLocationRow extends Equatable {
  const TruckLocationRow({
    required this.truckRefId,
    required this.truckName,
    required this.truckNumber,
    required this.truckType,
    required this.truckStatus,
    required this.locations,
    required this.lastKnownLocation,
    required this.doneDays,
    required this.plannedDays,
    this.cells = const [],
  });

  final int truckRefId;
  final String truckName;
  final String truckNumber;
  final String truckType;

  /// ACTIVE, WORKSHOP or SOLD, as TruckMaster holds it.
  final String truckStatus;

  /// Seven entries, Sunday first. Empty string where nothing is typed.
  final List<String> locations;

  /// The newest location typed in the fortnight before this week, or empty.
  final String lastKnownLocation;

  /// Seven entries, Sunday first: the cell's own Done tick for that day.
  final List<bool> doneDays;

  /// Seven entries, Sunday first: the truck is on a saved plan covering that
  /// day. Read live from Planning by the server; shown Done and locked here.
  final List<bool> plannedDays;

  /// Seven entries, Sunday first: the one clear answer for each day.
  final List<TruckDayCell> cells;

  TruckDayCell cellOn(int dayIndex) => dayIndex >= 0 && dayIndex < cells.length
      ? cells[dayIndex]
      : const TruckDayCell();

  bool doneOn(int dayIndex) =>
      dayIndex >= 0 && dayIndex < doneDays.length && doneDays[dayIndex];

  bool plannedOn(int dayIndex) =>
      dayIndex >= 0 && dayIndex < plannedDays.length && plannedDays[dayIndex];

  TruckLocationRow copyWith({List<String>? locations, List<bool>? doneDays}) =>
      TruckLocationRow(
        truckRefId: truckRefId,
        truckName: truckName,
        truckNumber: truckNumber,
        truckType: truckType,
        truckStatus: truckStatus,
        locations: locations ?? this.locations,
        lastKnownLocation: lastKnownLocation,
        doneDays: doneDays ?? this.doneDays,
        plannedDays: plannedDays,
        cells: cells,
      );

  @override
  List<Object?> get props => [
        truckRefId,
        truckName,
        truckNumber,
        truckType,
        truckStatus,
        locations,
        lastKnownLocation,
        doneDays,
        plannedDays,
        cells,
      ];
}

/// One week of the board, rows already in the shared order.
class TruckLocationWeek extends Equatable {
  const TruckLocationWeek({
    required this.weekStart,
    required this.days,
    required this.rows,
    this.dayPlaces = const [],
  });

  /// The Sunday the week starts on (yyyy-MM-dd), whatever day was asked for.
  final String weekStart;

  /// The seven dates, Sunday first. [TruckLocationRow.locations] lines up.
  final List<String> days;

  final List<TruckLocationRow> rows;

  /// Per day (lines up with [days]): free trucks per place, and the rest.
  final List<TruckDayPlaces> dayPlaces;

  TruckDayPlaces? placesOn(String date) {
    for (final day in dayPlaces) {
      if (day.date == date) return day;
    }
    return null;
  }

  TruckLocationWeek copyWith({List<TruckLocationRow>? rows}) =>
      TruckLocationWeek(
          weekStart: weekStart,
          days: days,
          rows: rows ?? this.rows,
          dayPlaces: dayPlaces);

  @override
  List<Object?> get props => [weekStart, days, rows, dayPlaces];
}

/// One changed cell of Save All.
class TruckLocationCellChange extends Equatable {
  const TruckLocationCellChange({
    required this.truckRefId,
    required this.planDate,
    required this.location,
  });

  final int truckRefId;
  final String planDate;
  final String location;

  @override
  List<Object?> get props => [truckRefId, planDate, location];
}

/// One changed Done tick of Save All: this truck, this day.
class TruckLocationDayDoneTick extends Equatable {
  const TruckLocationDayDoneTick({
    required this.truckRefId,
    required this.planDate,
    required this.done,
  });

  final int truckRefId;
  final String planDate;
  final bool done;

  @override
  List<Object?> get props => [truckRefId, planDate, done];
}
