import 'package:flutter/material.dart';

/// sa4 (owner 2026-11-18): a staff agent picks the time he did the work when he marks a stop (only staff agents are
/// asked). The planned time still decides 9 AM–6 PM / after office hours / Sunday; the picked time checks it, so a late
/// tap no longer holds the pay. Same limits as the server: not later than now, not older than 3 days.
const Duration workTimeBack = Duration(days: 3);
const Duration workTimeAhead = Duration(minutes: 10);

/// What is wrong with a picked time, or null when it can be sent.
String? workTimeProblem(DateTime picked, DateTime now) {
  if (picked.isAfter(now.add(workTimeAhead))) return 'The work time cannot be later than now.';
  if (picked.isBefore(now.subtract(workTimeBack))) {
    return 'Pick a time in the last 3 days. For older work, ask the leader on FW Agent Salary.';
  }
  return null;
}

/// Asks the day (today or up to 3 days back) and the time; null = cancelled (nothing is saved then).
Future<DateTime?> pickWorkTime(BuildContext context, {DateTime? now}) async {
  final at = now ?? DateTime.now();
  final today = DateTime(at.year, at.month, at.day);
  final day = await showDatePicker(
    context: context,
    helpText: 'WHICH DAY DID YOU DO THE WORK?',
    initialDate: today,
    firstDate: today.subtract(workTimeBack),
    lastDate: today,
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    helpText: 'WHAT TIME DID YOU DO THE WORK?',
    initialTime: TimeOfDay.fromDateTime(at),
  );
  if (time == null || !context.mounted) return null;
  final picked = DateTime(day.year, day.month, day.day, time.hour, time.minute);
  final problem = workTimeProblem(picked, DateTime.now());
  if (problem != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
    return null;
  }
  return picked;
}
