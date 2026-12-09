import 'package:equatable/equatable.dart';

abstract class RtiActivitiesEvent extends Equatable {
  const RtiActivitiesEvent();
  @override
  List<Object?> get props => [];
}

class FetchRtiActivities extends RtiActivitiesEvent {
  final DateTime fromDate;
  final DateTime toDate;

  const FetchRtiActivities(this.fromDate, this.toDate);

  @override
  List<Object?> get props => [fromDate, toDate];
}

class UpdateRtiStatus extends RtiActivitiesEvent {
  final int id;
  final int newStatus;
  /// sa4: the work time a staff agent picked (null = not a staff agent / not asked).
  final DateTime? workTime;

  const UpdateRtiStatus(this.id, this.newStatus, {this.workTime});

  @override
  List<Object?> get props => [id, newStatus, workTime];
}
