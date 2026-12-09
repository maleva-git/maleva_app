import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/rti/rti_api.dart';
import '../models/rti_route_activity.dart';
import '../models/stop_steps.dart';
import 'seal_no_sheet.dart';
import 'stop_colors.dart';
import 'stop_jobs_block.dart';

/// One stop on the agent's RTI activities (owner 2026-11-03). Top to bottom:
/// - a band in the stop's colour: the activity and the step chip (its menu goes back a step);
/// - the time big with the day, the lorry as a number plate; the place big with the route; Marqis when needed;
/// - the stop's steps as a line (seal: PENDING → SEALED; break seal: PENDING → SEAL BROKEN → COMPLETED);
/// - the jobs with their SMK nos (Release no for the break-seal / K agent) and the remarks;
/// - Check seal no (break seal only) and one big button for the next step;
/// - the driver with a call button.
/// [onStep] saves a step; the tab checks the release nos before COMPLETED.
class StopCard extends StatelessWidget {
  const StopCard({super.key, required this.activity, required this.onStep});

  final RtiRouteActivity activity;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final a = activity;
    final accent = stopAccent(a.activityType);
    final next = nextStep(a.activityType, a.status);
    final title = a.rtiNumber.isNotEmpty ? a.rtiNumber : a.locationName;
    final checksSeal = isSealStop(a.activityType) && stopKind(a.activityType) != StopKind.seal;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: StopColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StopColors.border),
        boxShadow: const [
          BoxShadow(color: StopColors.shadow, blurRadius: 14, offset: Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _band(accent),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _timeAndLorry(),
                  const SizedBox(height: 12),
                  _place(),
                  if (a.marqisStatus == 1) _marqis(),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    decoration: BoxDecoration(color: StopColors.page, borderRadius: BorderRadius.circular(12)),
                    child: StepLine(activityType: a.activityType, status: a.status, steps: stopSteps(a.activityType)),
                  ),
                  if (isForwardingStop(a.activityType))
                    StopJobsBlock(
                      key: ValueKey('jobs-${a.id}-${a.status}'),
                      stopId: a.id,
                      title: title,
                      withRelease: givesRelease(a.activityType),
                    ),
                  if (a.remarks.trim().isNotEmpty) _remarks(),
                  if (checksSeal || next != null) const SizedBox(height: 14),
                  // the break-seal agent may check the seal no; the seal agent types none (owner 2026-11-03)
                  if (checksSeal)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: StopColors.brand,
                            side: const BorderSide(color: StopColors.brand),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => showSealNoSheet(context, stopId: a.id, title: title),
                          icon: const Icon(Icons.lock_outline, size: 18),
                          label: const Text('Check seal no'),
                        ),
                      ),
                    ),
                  if (next != null)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: stepColor(next),
                          foregroundColor: StopColors.onDark,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => onStep(next),
                        icon: Icon(next == stepDone ? Icons.check_circle_rounded : Icons.arrow_forward_rounded),
                        label: Text('Mark ${stepLabel(a.activityType, next)}',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 0.4)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _driver(),
          ],
        ),
      ),
    );
  }

  /// Coloured band: the activity on the left, the step chip (menu = go back a step) on the right.
  Widget _band(Color accent) {
    final a = activity;
    final color = stepColor(a.status);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      color: stopAccentBg(activity.activityType),
      child: Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(activityText(a.activityType),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: accent, letterSpacing: 0.8)),
          ),
          PopupMenuButton<int>(
            tooltip: 'Change step',
            initialValue: a.status,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (v) {
              if (v != a.status) onStep(v);
            },
            itemBuilder: (_) => [
              for (final step in stopSteps(a.activityType))
                PopupMenuItem(
                  value: step,
                  child: Text(stepLabel(a.activityType, step),
                      style: TextStyle(fontWeight: FontWeight.bold, color: stepColor(step))),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: StopColors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: tint(color, 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(a.status == stepDone ? Icons.check_circle_rounded : Icons.timelapse_rounded,
                      size: 14, color: color),
                  const SizedBox(width: 4),
                  Text(stepLabel(a.activityType, a.status),
                      style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 0.4)),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: color),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The time big (what the agent plans by), the day under it; the lorry as a number plate on the right.
  Widget _timeAndLorry() {
    final a = activity;
    final eta = DateTime.tryParse(a.eta ?? '');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eta == null ? 'No time' : DateFormat('hh:mm a').format(eta),
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.1)),
              Text(eta == null ? (a.eta ?? '') : DateFormat('EEE, dd MMM yyyy').format(eta),
                  style: const TextStyle(fontSize: 12.5, color: StopColors.textMuted, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        Container(
          constraints: const BoxConstraints(maxWidth: 170),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: StopColors.plate,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_shipping_rounded, size: 16, color: tint(StopColors.onDark, 0.75)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(a.rtiNumber.isNotEmpty ? a.rtiNumber : 'NO LORRY',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: StopColors.onDark, fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: 1.2)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Where to go, big; the whole route under it.
  Widget _place() {
    final a = activity;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.location_on_rounded, size: 20, color: StopColors.danger),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(a.locationName.trim().isEmpty ? 'No place' : a.locationName.trim(),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              if (a.fullRoute.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(a.fullRoute.trim(),
                      style: const TextStyle(fontSize: 12.5, color: StopColors.textMuted, height: 1.3)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _marqis() => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: tint(StopColors.danger), borderRadius: BorderRadius.circular(8)),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_rounded, color: StopColors.danger, size: 18),
            SizedBox(width: 6),
            Flexible(
              child: Text('Marqis needed for this truck',
                  style: TextStyle(color: StopColors.danger, fontWeight: FontWeight.bold, fontSize: 12.5)),
            ),
          ],
        ),
      );

  /// The driver at the foot of the card, with a call button.
  Widget _driver() {
    final a = activity;
    final phone = a.driverNumber.trim();
    final name = a.employeeName.trim();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: const BoxDecoration(
        color: StopColors.page,
        border: Border(top: BorderSide(color: StopColors.border)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: StopColors.chip,
            child: Text(name.isEmpty ? '?' : name[0],
                style: const TextStyle(fontWeight: FontWeight.w800, color: StopColors.brand)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name.isEmpty ? 'No driver' : name,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                Text(phone.isEmpty ? 'Driver' : 'Driver · $phone',
                    style: const TextStyle(fontSize: 12, color: StopColors.textMuted)),
              ],
            ),
          ),
          if (phone.isNotEmpty)
            IconButton.filledTonal(
              tooltip: 'Call the driver',
              style: IconButton.styleFrom(backgroundColor: tint(StopColors.done)),
              icon: const Icon(Icons.call_rounded, color: StopColors.done),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
            ),
        ],
      ),
    );
  }

  Widget _remarks() => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.sticky_note_2_outlined, size: 16, color: StopColors.textDim),
            const SizedBox(width: 6),
            Expanded(
              child: Text(activity.remarks.trim(),
                  style:
                      const TextStyle(fontSize: 13, height: 1.35, fontStyle: FontStyle.italic, color: StopColors.text)),
            ),
          ],
        ),
      );
}

/// The stop's steps in a line; done steps filled, the current one bold.
class StepLine extends StatelessWidget {
  const StepLine({super.key, required this.activityType, required this.status, required this.steps});

  final String activityType;
  final int status;
  final List<int> steps;

  @override
  Widget build(BuildContext context) {
    final at = steps.contains(status) ? steps.indexOf(status) : 0;
    final children = <Widget>[];
    for (var i = 0; i < steps.length; i++) {
      final reached = i <= at;
      final color = reached ? stepColor(steps[at]) : StopColors.textDim;
      if (i > 0) {
        children.add(Expanded(child: Container(height: 2, margin: const EdgeInsets.only(bottom: 16), color: color)));
      }
      children.add(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(reached ? Icons.check_circle_rounded : Icons.radio_button_unchecked, size: 18, color: color),
          const SizedBox(height: 2),
          ConstrainedBox(
            // a label never pushes the line off a small phone: "SEAL BROKEN" wraps to two lines
            constraints: const BoxConstraints(maxWidth: 62),
            child: Text(stepLabel(activityType, steps[i]),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: i == at ? FontWeight.w800 : FontWeight.w500,
                    color: i == at ? StopColors.text : StopColors.textDim)),
          ),
        ],
      ));
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

/// The next step of the stop (null when done).
int? nextStep(String activityType, int status) {
  final steps = stopSteps(activityType);
  final i = steps.indexOf(status);
  if (i < 0) return steps.length > 1 ? steps[1] : null;
  return i + 1 < steps.length ? steps[i + 1] : null;
}

/// The activity as the agent reads it: SEAL, BREAK SEAL, SEAL + BREAK, K8 CLEARANCE.
String activityText(String activityType) => switch (stopKind(activityType)) {
      StopKind.seal => 'SEAL',
      StopKind.breakSeal => 'BREAK SEAL',
      StopKind.sealAndBreak => 'SEAL + BREAK SEAL',
      _ => activityType.trim().isEmpty ? 'STOP' : activityType.trim().toUpperCase().replaceAll('_', ' '),
    };

/// "05 Nov 2026, 10:00 AM"; the text as it came when it is not a date; "—" when none.
String etaText(String? eta) {
  if (eta == null || eta.trim().isEmpty) return '—';
  final dt = DateTime.tryParse(eta);
  return dt == null ? eta : DateFormat('dd MMM yyyy, hh:mm a').format(dt);
}
