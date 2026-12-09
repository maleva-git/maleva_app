import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart';
import '../bloc/rti_activities/rti_activities_bloc.dart';
import '../bloc/rti_activities/rti_activities_event.dart';
import '../bloc/rti_activities/rti_activities_state.dart';
import 'fw_clearance_strip.dart';
import '../models/rti_route_activity.dart';
import '../models/stop_steps.dart';
import 'morning_alarm_banner.dart';
import 'release_no_sheet.dart';
import 'stop_card.dart';
import 'work_time_picker.dart';
import '../../../../core/rti/rti_api.dart';
import '../../../../core/colors/colors.dart';

class RtiRouteActivitiesTab extends StatefulWidget {
  const RtiRouteActivitiesTab({super.key});

  @override
  State<RtiRouteActivitiesTab> createState() => _RtiRouteActivitiesTabState();
}

class _RtiRouteActivitiesTabState extends State<RtiRouteActivitiesTab> {
  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now();
  /// sa4: this employee is a staff agent, so he picks the work time when he marks a stop (the server says).
  bool _askWorkTime = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
    GetIt.instance<RtiApi>().askWorkTime().then((ask) {
      if (mounted) setState(() => _askWorkTime = ask);
    });
  }

  /// sa4: the step with the picked work time for a staff agent; false = he cancelled the picker (nothing saved).
  Future<bool> _send(RtiActivitiesBloc bloc, int id, int step) async {
    DateTime? workTime;
    if (_askWorkTime && step != 0) {
      workTime = await pickWorkTime(context);
      if (workTime == null) return false;
    }
    bloc.add(UpdateRtiStatus(id, step, workTime: workTime));
    return true;
  }

  /// Owner 2026-11-02: COMPLETED waits for the release nos at the last customs step — the K clearance stop, or the break
  /// seal when the RTI has no K clearance stop. The server says whether this stop waits and what is missing; the sheet
  /// opens to fill them, and the stop is marked done only when none is missing (the server refuses it otherwise).
  Future<void> _complete(RtiRouteActivity activity) async {
    final bloc = context.read<RtiActivitiesBloc>();
    // owner 2026-11-03: the seal agent only seals (no release no); the server says if this stop waits for release nos
    if (!givesRelease(activity.activityType)) {
      await _send(bloc, activity.id, stepDone);
      return;
    }
    final api = GetIt.instance<RtiApi>();
    final messenger = ScaffoldMessenger.of(context);
    final title = activity.rtiNumber.isNotEmpty ? activity.rtiNumber : activity.locationName;
    try {
      var check = await api.releaseCheck(activity.id);
      if (check.needed && check.missing.isNotEmpty && mounted) {
        messenger.showSnackBar(const SnackBar(content: Text('Give the release no of every job, then it is marked done')));
        await showReleaseNoSheet(context, stopId: activity.id, title: title);
        check = await api.releaseCheck(activity.id);
      }
      if (check.needed && check.missing.isNotEmpty) {
        messenger.showSnackBar(SnackBar(content: Text('Not done yet: no release no for ${check.missing.join(', ')}')));
        return;
      }
      if (!mounted) return;
      await _send(bloc, activity.id, 1);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not check the release nos. Try again.')));
    }
  }

  /// Saves a step; COMPLETED goes through the release no check (owner 2026-11-03).
  void _onStep(RtiRouteActivity activity, int step) {
    if (step == stepDone) {
      _complete(activity);
    } else {
      _send(context.read<RtiActivitiesBloc>(), activity.id, step);
    }
  }

  void _fetchData() {
    context.read<RtiActivitiesBloc>().add(FetchRtiActivities(_fromDate, _toDate));
  }

  Future<void> _selectDate(BuildContext context, bool isFromDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isFromDate ? _fromDate : _toDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.appBarColor,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isFromDate) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // today's 06:00 alarm: "Got it" (rti-morning-briefing follow-up)
        const MorningAlarmBanner(),
        // fw2: K1 / K2 clearance FW jobs typed by hand (no RTI stop card) — the release no is given here
        FwClearanceStrip(key: ValueKey('${_fromDate.toIso8601String()}|${_toDate.toIso8601String()}'), from: _fromDate, to: _toDate),
        // Date Filters
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _selectDate(context, true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 16, color: AppColors.appBarColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: Text(
                              DateFormat('dd/MM/yyyy').format(_fromDate),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _selectDate(context, false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 16, color: AppColors.appBarColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: Text(
                              DateFormat('dd/MM/yyyy').format(_toDate),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: _fetchData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.appBarColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                child: const Text('Search', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        
        // List View
        Expanded(
          child: BlocConsumer<RtiActivitiesBloc, RtiActivitiesState>(
            listener: (context, state) {
              if (state is RtiActivitiesActionSuccess) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.check_circle_outline, color: Colors.white),
                        const SizedBox(width: 12),
                        Expanded(child: Text(state.actionMessage, style: const TextStyle(fontWeight: FontWeight.bold))),
                      ],
                    ),
                    backgroundColor: Colors.green.shade600,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    margin: const EdgeInsets.all(16),
                  ),
                );
              } else if (state is RtiActivitiesActionFailure) {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.white),
                        const SizedBox(width: 12),
                        Expanded(child: Text(state.errorMessage, style: const TextStyle(fontWeight: FontWeight.bold))),
                      ],
                    ),
                    backgroundColor: Colors.red.shade700,
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    margin: const EdgeInsets.all(16),
                  ),
                );
              }
            },
            builder: (context, state) {
              if (state is RtiActivitiesLoading) {
                return const Center(child: CircularProgressIndicator(color: AppColors.appBarColor));
              } else if (state is RtiActivitiesError) {
                return Center(child: Text(state.message, style: const TextStyle(color: Colors.red)));
              } else if (state is RtiActivitiesLoaded) {
                if (state.activities.isEmpty) {
                  return const Center(child: Text("No Data Found", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.grey)));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: state.activities.length,
                  itemBuilder: (context, index) {
                    final activity = state.activities[index];
                    
                    return StopCard(
                      key: ValueKey('stop-${activity.id}'),
                      activity: activity,
                      onStep: (step) => _onStep(activity, step),
                    );
                  },
                );
              }
              return const SizedBox();
            },
          ),
        ),
      ],
    );
  }
}
