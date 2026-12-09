/// Owner 2026-11-03: the steps an agent moves a route stop through, by its activity — the same as Java
/// `StopStatusRules` (the server refuses a step the stop does not have). The value is the stop's status:
/// 0 PENDING, 1 done (SEALED on a seal stop, COMPLETED on the others), 2 SEAL BROKEN, 3 SEALED (seal-and-break stop).
///
/// Seal: PENDING → SEALED (no seal no, no release no). Break seal: PENDING → SEAL BROKEN → COMPLETED (release nos).
/// Seal and break: PENDING → SEALED → SEAL BROKEN → COMPLETED. K clearance: PENDING → COMPLETED (release nos).
/// Other stops: PENDING → COMPLETED.
library;

const int stepPending = 0;
const int stepDone = 1;
const int stepSealBroken = 2;
const int stepSealedFirst = 3;

enum StopKind { seal, breakSeal, sealAndBreak, kClearance, other }

StopKind stopKind(String activityType) {
  final t = activityType.trim().toUpperCase().replaceAll(RegExp(r'[\s\-]+'), '_');
  if (t == 'SEAL') return StopKind.seal;
  if (t == 'BREAK_SEAL') return StopKind.breakSeal;
  if (t == 'SEAL_AND_BREAK' || t == 'SEAL,BREAK_SEAL' || t == 'SEAL_AND_BREAK_SEAL') return StopKind.sealAndBreak;
  if (RegExp(r'^K\d').hasMatch(t) && t.contains('CLEARANCE')) return StopKind.kClearance;
  return StopKind.other;
}

/// The steps of the stop, in order.
List<int> stopSteps(String activityType) => switch (stopKind(activityType)) {
      StopKind.breakSeal => const [stepPending, stepSealBroken, stepDone],
      StopKind.sealAndBreak => const [stepPending, stepSealedFirst, stepSealBroken, stepDone],
      _ => const [stepPending, stepDone],
    };

/// The name the agent sees for a step of this stop.
String stepLabel(String activityType, int status) => switch (status) {
      stepDone => stopKind(activityType) == StopKind.seal ? 'SEALED' : 'COMPLETED',
      stepSealBroken => 'SEAL BROKEN',
      stepSealedFirst => 'SEALED',
      _ => 'PENDING',
    };

/// Who gives the release nos: the break-seal agent and the K clearance agent; the seal agent only seals.
bool givesRelease(String activityType) {
  final k = stopKind(activityType);
  return k == StopKind.breakSeal || k == StopKind.sealAndBreak || k == StopKind.kClearance;
}
