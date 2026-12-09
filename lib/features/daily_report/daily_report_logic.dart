import 'package:maleva/core/theme/status_tone.dart';

import 'daily_report_models.dart';

/// CS daily report (rp1): the pure rules the screens use, the same as the web's `model/dailyReport.ts`.

const int followUpItemMax = 300;
const int followUpItemsMax = 20;
const int remarksMax = 1000;
const int summaryMax = 2000;

/// Hour (Malaysia) before which the screens still open yesterday's report (owner 2026-11-17).
const int newDayHour = 6;

String _two(int n) => n.toString().padLeft(2, '0');
String isoDay(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// Today's date in Malaysia (UTC+8), "2026-11-16".
String malaysiaToday([DateTime? now]) => isoDay((now ?? DateTime.now()).toUtc().add(const Duration(hours: 8)));

/// The report day the screens open: today from 06:00 Malaysia time, yesterday before that.
String reportDay([DateTime? now]) =>
    malaysiaToday((now ?? DateTime.now()).toUtc().subtract(const Duration(hours: newDayHour)));

/// "2026-11-16T19:05:00" -> "19:05"; empty when there is no time.
String timeOf(String? iso) => iso != null && iso.length >= 16 ? iso.substring(11, 16) : '';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-11-16" -> "16 Nov 2026".
String dateLabel(String? iso) {
  if (iso == null || iso.length < 10) return '';
  final month = int.tryParse(iso.substring(5, 7)) ?? 0;
  final day = int.tryParse(iso.substring(8, 10)) ?? 0;
  return '$day ${month >= 1 && month <= 12 ? _months[month - 1] : ''} ${iso.substring(0, 4)}';
}

/// A Malaysia-time ISO string without an offset as an instant.
DateTime? _malaysiaInstant(String iso) {
  final hasOffset = RegExp(r'([zZ]|[+-]\d\d:?\d\d)$').hasMatch(iso);
  final parsed = DateTime.tryParse(hasOffset ? iso : '${iso}Z');
  if (parsed == null) return null;
  return hasOffset ? parsed : parsed.subtract(const Duration(hours: 8));
}

/// Late when the server says so, or when a draft is still not submitted after the due time.
bool isLate(DailyReport r, [DateTime? now]) {
  if (r.late) return true;
  if (r.status != 'DRAFT' || r.dueAt.isEmpty) return false;
  final due = _malaysiaInstant(r.dueAt);
  return due != null && (now ?? DateTime.now()).toUtc().isAfter(due);
}

/// Yesterday's items: the list, or the old single text as one item.
List<DrFollowUpItem> yesterdayItems(DrYesterday? y) {
  if (y == null) return const [];
  if (y.items != null && y.items!.isNotEmpty) return y.items!;
  return y.text.isNotEmpty ? [DrFollowUpItem(key: 'y1', text: y.text, done: y.done)] : const [];
}

/// Today's follow-up items: the list, or the old text one item per line.
List<DrFollowUpItem> followUpItemsOf(DailyReport r) {
  if (r.followUpItems != null) return r.followUpItems!;
  final lines = r.followUpText.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  return [for (var i = 0; i < lines.length; i++) DrFollowUpItem(key: 't${i + 1}', text: lines[i])];
}

/// What the member types: the body of PUT /me and POST /me/submit.
class ReportDraft {
  const ReportDraft({
    this.enquiries = const [],
    this.followUpItems = const [],
    this.remarksText = '',
    this.yesterdayDone = const {},
    this.addedJobs = const [],
    this.problemsOn = false,
    this.problems = const [],
    this.noProblems = false,
    this.summaryOn = false,
    this.summaryText = '',
  });

  /// The report has the Summary of the day box (rp1-07 run); off = the summary is not sent.
  final bool summaryOn;

  /// Summary of the day (owner 2026-11-29, optional).
  final String summaryText;

  final List<DrEnquiry> enquiries;
  final List<DrFollowUpItem> followUpItems;
  final String remarksText;

  /// Today's tick on each of yesterday's items, by key.
  final Map<String, bool> yesterdayDone;
  final List<DrAddedJob> addedJobs;

  /// The report has the Problems part (rp1-05 run); off = problems are not sent.
  final bool problemsOn;
  final List<DrProblem> problems;

  /// "No problems today" ticked (counts only while no problem is written).
  final bool noProblems;

  ReportDraft copyWith({
    List<DrEnquiry>? enquiries,
    List<DrFollowUpItem>? followUpItems,
    String? remarksText,
    Map<String, bool>? yesterdayDone,
    List<DrAddedJob>? addedJobs,
    List<DrProblem>? problems,
    bool? noProblems,
    String? summaryText,
  }) =>
      ReportDraft(
        enquiries: enquiries ?? this.enquiries,
        followUpItems: followUpItems ?? this.followUpItems,
        remarksText: remarksText ?? this.remarksText,
        yesterdayDone: yesterdayDone ?? this.yesterdayDone,
        addedJobs: addedJobs ?? this.addedJobs,
        problemsOn: problemsOn,
        problems: problems ?? this.problems,
        noProblems: noProblems ?? this.noProblems,
        summaryOn: summaryOn,
        summaryText: summaryText ?? this.summaryText,
      );
}

ReportDraft draftFrom(DailyReport r) => ReportDraft(
      enquiries: r.figures?.enquiries ?? const [],
      followUpItems: followUpItemsOf(r),
      remarksText: r.remarksText,
      yesterdayDone: {
        for (final item in yesterdayItems(r.yesterdayFollowUp))
          if (item.done != null) item.key: item.done!,
      },
      addedJobs: r.figures?.addedJobs ?? const [],
      problemsOn: r.problemsReady,
      problems: r.problems,
      noProblems: r.noProblems,
      summaryOn: r.summaryReady,
      summaryText: r.summaryText,
    );

int _keySeq = 0;

/// A new key for an item typed on this screen.
String newFollowUpKey() =>
    'n${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${(_keySeq++).toRadixString(36)}';

/// "Chase FUJI for landing note - MY002606603" (the job number added when the text does not have it).
String followUpLabel(DrFollowUpItem item) =>
    item.jobNo != null && !item.text.toUpperCase().contains(item.jobNo!.toUpperCase())
        ? '${item.text} - ${item.jobNo}'
        : item.text;

/// The draft with a new follow-up item at the end (blank text ignored; at most 20).
ReportDraft withFollowUp(ReportDraft d, String text, {int? saleOrderId, String? jobNo}) {
  var t = text.trim();
  if (t.length > followUpItemMax) t = t.substring(0, followUpItemMax);
  if (t.isEmpty || d.followUpItems.length >= followUpItemsMax) return d;
  return d.copyWith(followUpItems: [
    ...d.followUpItems,
    DrFollowUpItem(key: newFollowUpKey(), text: t, saleOrderId: saleOrderId, jobNo: jobNo),
  ]);
}

/// "Carry over": a not-done item of yesterday copied into today's follow-up (once).
ReportDraft carryOver(ReportDraft d, DrFollowUpItem item) =>
    d.followUpItems.any((i) => i.text == item.text && i.saleOrderId == item.saleOrderId)
        ? d
        : withFollowUp(d, item.text, saleOrderId: item.saleOrderId, jobNo: item.jobNo);

/// "1 of 2 done" for yesterday's list with today's ticks.
String yesterdaySummary(List<DrFollowUpItem> items, Map<String, bool> done) =>
    '${items.where((i) => done[i.key] == true).length} of ${items.length} done';

/// The draft with one job added to a line (once per line).
ReportDraft withAddedJob(ReportDraft d, String line, DrJob job) =>
    d.addedJobs.any((a) => a.line == line && a.saleOrderId == job.saleOrderId)
        ? d
        : d.copyWith(addedJobs: [...d.addedJobs, DrAddedJob(line, job.saleOrderId, job.jobNo)]);

ReportDraft withoutAddedJob(ReportDraft d, String line, int saleOrderId) =>
    d.copyWith(addedJobs: d.addedJobs.where((a) => !(a.line == line && a.saleOrderId == saleOrderId)).toList());

/// After Refresh: ticks on enquiries still suggested and hand-added ones are kept; typed boxes are not touched.
ReportDraft mergeRefreshed(ReportDraft d, DailyReport fresh) {
  final ticks = {for (final e in d.enquiries) e.key: e.kept};
  final suggested = (fresh.figures?.enquiries ?? const <DrEnquiry>[])
      .map((e) => ticks.containsKey(e.key) ? e.withKept(ticks[e.key]!) : e)
      .toList();
  final freshKeys = suggested.map((e) => e.key).toSet();
  final manual = d.enquiries.where((e) => e.manual && !freshKeys.contains(e.key));
  return d.copyWith(enquiries: [...suggested, ...manual]);
}

/// The JSON body of PUT /me and POST /me/submit (`SaveRequest`), as the web sends it.
Map<String, dynamic> saveBody(String date, ReportDraft d) => {
      'date': date,
      'enquiries': [
        for (final e in d.enquiries)
          {'key': e.key, 'customer': e.customer, 'subject': e.subject, 'kept': e.kept, 'manual': e.manual}
      ],
      'followUpText': d.followUpItems.map(followUpLabel).join('\n'),
      'remarksText': d.remarksText.length > remarksMax ? d.remarksText.substring(0, remarksMax) : d.remarksText,
      'yesterdayFollowUpDone': null,
      'addedJobs': [
        for (final a in d.addedJobs) {'line': a.line, 'saleOrderId': a.saleOrderId}
      ],
      'followUpItems': [
        for (final i in d.followUpItems) {'key': i.key, 'text': i.text, 'saleOrderId': i.saleOrderId}
      ],
      'yesterdayDone': [
        for (final e in d.yesterdayDone.entries) {'key': e.key, 'done': e.value}
      ],
      // owner 2026-11-18: the full list every time (null = leave as saved, before rp1-05)
      'problems': d.problemsOn
          ? [
              for (final p in d.problems)
                {
                  'key': p.key,
                  'kind': p.kind,
                  'about': p.about,
                  'refId': p.refId,
                  'saleOrderId': p.saleOrderId,
                  'text': p.text
                }
            ]
          : null,
      'noProblems': d.problemsOn ? d.noProblems && d.problems.isEmpty : null,
      // owner 2026-11-29: null = leave as saved (before rp1-07)
      'summaryText': d.summaryOn
          ? (d.summaryText.length > summaryMax ? d.summaryText.substring(0, summaryMax) : d.summaryText)
          : null,
    };

// ---- Problems faced today (owner 2026-11-18, the same rules as the server's `Problems`) ----

const int problemTextMax = 500;
const int problemAboutMax = 100;
const int problemsMax = 10;
const int problemReplyMax = 300;

/// The kinds a problem can be, with the words shown.
const Map<String, String> problemKinds = {
  'DRIVER': 'Driver',
  'TRUCK': 'Truck',
  'CUSTOMER': 'Customer',
  'AGENT': 'Agent / vendor',
  'PORT': 'Port / customs',
  'COLLEAGUE': 'Colleague',
  'SYSTEM': 'System / Maleva',
  'OTHER': 'Other',
};

/// The kinds whose "Who / what" is picked from Maleva's driver / truck list (owner 2026-11-18; typing is still allowed).
const Set<String> problemPickKinds = {'DRIVER', 'TRUCK'};

bool problemKindPicks(String kind) => problemPickKinds.contains(kind);

String problemKindLabel(String kind) => problemKinds[kind] ?? problemKinds['OTHER']!;

/// The server's Submit refusal, also shown before Submit is sent.
const String problemsAnswerNeeded = 'Problems today: add the problem you faced, or tick "No problems today".';

/// True when Submit must wait: the report has the Problems part and neither a problem nor the tick is given.
bool problemsUnanswered(ReportDraft d) => d.problemsOn && d.problems.isEmpty && !d.noProblems;

String _cut(String s, int max) {
  final t = s.trim();
  return t.length > max ? t.substring(0, max) : t;
}

/// The draft with a new problem at the end (blank text ignored; at most 10); the "No problems today" tick goes off.
ReportDraft withProblem(ReportDraft d,
    {required String kind, String about = '', int? refId, required String text, int? saleOrderId, String? jobNo}) {
  final t = _cut(text, problemTextMax);
  if (t.isEmpty || d.problems.length >= problemsMax) return d;
  final a = _cut(about, problemAboutMax);
  final k = problemKinds.containsKey(kind) ? kind : 'OTHER';
  return d.copyWith(noProblems: false, problems: [
    ...d.problems,
    DrProblem(
      key: newFollowUpKey(),
      kind: k,
      about: a.isEmpty ? null : a,
      // a picked id only for a driver / truck with a name; the server puts Maleva's name in [about]
      refId: problemKindPicks(k) && a.isNotEmpty ? refId : null,
      saleOrderId: saleOrderId,
      jobNo: jobNo,
      text: t,
    ),
  ]);
}

ReportDraft withoutProblem(ReportDraft d, String key) =>
    d.copyWith(problems: d.problems.where((p) => p.key != key).toList());

/// Problems with no leader reply yet.
int problemsOpen(List<DrProblem> problems) => problems.where((p) => p.reply == null || p.reply!.trim().isEmpty).length;

/// "Leader: Noted, spoke to transport — PUVIYARASU, 20:15".
String problemReplyLine(DrProblem p) {
  final who =
      [if (p.repliedBy != null) p.repliedBy!, if (timeOf(p.repliedAt).isNotEmpty) timeOf(p.repliedAt)].join(', ');
  return 'Leader: ${p.reply}${who.isEmpty ? '' : ' — $who'}';
}

bool sameDraft(ReportDraft a, ReportDraft b) => saveBody('', a).toString() == saveBody('', b).toString();

/// "3 · done 1 · by colleague 1 · pending 1", or "0" for a plan line with no job ("by colleague" only when above 0).
String planValue(DrPlanJobs line) {
  if (line.planned == 0) return '0';
  final others = line.doneByOthers ?? 0;
  return '${line.planned} · done ${line.done}${others > 0 ? ' · by colleague $others' : ''} · pending ${line.pending}';
}

/// Today's moves to WAITING FOR POD (they need a proof).
int podMovedToday(DrPodChase chase) => chase.today ?? chase.jobs.where((r) => r.needsProof).length;

/// The POD chase rows that still need a proof today (none before rp1-03).
List<DrPodRow> podProofMissing(DrFigures? f) {
  final chase = f?.podChase;
  if (chase == null || !chase.ready) return const [];
  return chase.jobs.where((r) => r.needsProof && r.proof == null).toList();
}

String podBlockedMessage(int missing) => missing == 1
    ? '1 job moved to WAITING FOR POD today needs POD proof'
    : '$missing jobs moved to WAITING FOR POD today need POD proof';

String proofLabel(DrPodRow row) => switch (row.proof) {
      'POD' => 'POD received',
      'PICTURE' => 'Picture of the request',
      'MAIL' => 'Asked by mail at ${timeOf(row.mailAt)}',
      _ => 'No proof yet',
    };

String overdueLabel(DrPodRow row) {
  final d = row.days ?? 0;
  return 'POD overdue: $d ${d == 1 ? 'day' : 'days'}, asked ${row.askedTimes} ${row.askedTimes == 1 ? 'time' : 'times'}';
}

/// Mails that needed the member's reply and still have none; 0 when Mail is not ready.
int mailNotReplied(DrFigures f) {
  final mail = f.mail;
  if (mail == null || !mail.ready) return 0;
  final n = mail.received - mail.replied;
  return n > 0 ? n : 0;
}

/// Last night's mails (20:00-06:00) that still have no reply; 0 when Mail is not ready or on older reports.
int overnightNotReplied(DrFigures f) {
  final mail = f.mail;
  if (mail == null || !mail.ready || mail.overnight == null) return 0;
  return mail.overnight!.mails.where((m) => m.state != 'REPLIED').length;
}

/// "Last night (20:00–06:00): 4 · 3 answered today".
String overnightLine(DrMailFigures m) {
  final n = m.overnight?.count ?? 0;
  return '$n · ${m.overnightAnswered ?? 0} answered today';
}

/// One row of the "Needs attention" box; [section] names the part of the report it scrolls to.
typedef DrAttention = ({String key, String label, int value, String section});

/// Owner 2026-11-18: what needs attention today, only the numbers above 0 (empty = all clear). [yesterdayDone] is the
/// current tick on each of yesterday's follow-up items.
/// [draft] (the member's screen) gives the problems as typed; without it the saved ones count.
List<DrAttention> attentionItems(DailyReport r, [Map<String, bool>? yesterdayDone, ReportDraft? draft]) {
  final f = r.figures;
  final done = yesterdayDone ??
      {
        for (final i in yesterdayItems(r.yesterdayFollowUp))
          if (i.done != null) i.key: i.done!
      };
  final notDone = yesterdayItems(r.yesterdayFollowUp).where((i) => done[i.key] != true).length;
  final chase = f?.podChase;
  final all = <DrAttention>[
    if (f != null) ...[
      (key: 'notReplied', label: 'Mails not replied yet', value: mailNotReplied(f), section: 'mail'),
      (
        key: 'overnightNotReplied',
        label: "Last night's mails not replied",
        value: overnightNotReplied(f),
        section: 'mail'
      ),
      (
        key: 'podMissing',
        label: 'POD proof missing',
        value: chase != null && chase.ready ? chase.missing : 0,
        section: 'pod'
      ),
      (
        key: 'promised',
        label: 'Promised, no update',
        value: f.mail != null && f.mail!.ready ? f.mail!.promised.count : 0,
        section: 'mail'
      ),
      (key: 'lateToBilling', label: 'Late to billing', value: f.lateToBilling?.count ?? 0, section: 'pod'),
      (key: 'notChanged', label: 'Status not changed', value: (f.notChanged ?? f.stuck).count, section: 'notChanged'),
      (key: 'noTruck', label: 'Tomorrow: no truck yet', value: f.tomorrow?.noTruck ?? 0, section: 'tomorrow'),
    ],
    if (r.problemsReady && r.canReply)
      (key: 'problemsOpen', label: 'Problems reported', value: problemsOpen(r.problems), section: 'problems'),
    if (r.problemsReady && !r.canReply)
      (
        key: 'problemsUnanswered',
        label: 'Problems today not answered',
        value: (draft?.problems ?? r.problems).isEmpty && !(draft?.noProblems ?? r.noProblems) ? 1 : 0,
        section: 'problems'
      ),
    (key: 'yesterday', label: "Yesterday's follow-ups not done", value: notDone, section: 'followUp'),
  ];
  return all.where((a) => a.value > 0).toList();
}

/// "2026-11-19" -> "19/11".
String dayShort(String? iso) => iso == null || iso.length < 10 ? '' : '${iso.substring(8, 10)}/${iso.substring(5, 7)}';

/// "2 pickups/deliveries have no truck in Planning yet".
String noTruckLine(int n) =>
    n == 1 ? '1 pickup/delivery has no truck in Planning yet' : '$n pickups/deliveries have no truck in Planning yet';

/// The red numbers of a member on the Team page: not replied, POD missing, promised, tomorrow no truck.
int teamProblems(DrTeamNumbers? n) =>
    n == null ? 0 : (n.notReplied ?? 0) + (n.podMissing ?? 0) + (n.promised ?? 0) + (n.tomorrowNoTruck ?? 0);

/// A member's red numbers plus the problems faced today with no leader reply yet.
int memberProblems(DrTeamMember m) => teamProblems(m.numbers) + (m.problemsOpen ?? 0);

/// Team page order (owner 2026-11-18): most problems first, then by name. On leave (and missing) adds nothing: only
/// the saved numbers and open problems count.
List<DrTeamMember> sortTeam(List<DrTeamMember> members) => [...members]..sort((a, b) {
    final p = memberProblems(b).compareTo(memberProblems(a));
    return p != 0 ? p : a.employeeName.toLowerCase().compareTo(b.employeeName.toLowerCase());
  });

/// "Done · 2 days · ETB 16/11 10:00" for a job row.
String jobNote(DrJob job) {
  var note = job.note;
  if (job.state == 'DONE_OTHER' && note != null) {
    // The server's note ends with "done by a colleague"; the label already says it.
    note = note.replaceFirst(RegExp(r'[\s·,;-]*done by a colleague\s*$', caseSensitive: false), '').trim();
    if (note.isEmpty) note = null;
  }
  final parts = <String>[
    if (job.state == 'DONE')
      'Done'
    else if (job.state == 'DONE_OTHER')
      'Done by colleague'
    else if (job.state == 'PENDING')
      'Pending',
    if (job.days != null) '${job.days} ${job.days == 1 ? 'day' : 'days'}',
    if (note != null) note else if (job.time != null) (timeOf(job.time).isEmpty ? job.time! : timeOf(job.time)),
  ];
  return parts.isEmpty ? '-' : parts.join(' · ');
}

/// Reports a leader still has to read: submitted (on time or late) and not yet Seen.
int toRead(List<DrTeamMember> members) =>
    members.where((m) => m.reportId != null && (m.status == 'SUBMITTED' || m.status == 'LATE')).length;

const Map<String, String> statusLabel = {
  'DRAFT': 'Draft',
  'SUBMITTED': 'Submitted',
  'SEEN': 'Seen',
  'LATE': 'Late',
  'MISSING': 'Missing',
  'ON_LEAVE': 'On leave',
};

// ---- Leader rating on Seen (owner 2026-11-18, the server's `DailyReportRules.RATINGS`) ----

/// The ratings a leader can give, in the order shown, with the words.
const Map<String, String> ratingLabels = {'GOOD': 'Good', 'OK': 'OK', 'NEEDS_WORK': 'Needs work'};

String ratingLabel(String rating) => ratingLabels[rating] ?? rating;

/// Good green, OK grey, Needs work amber.
StatusTone ratingTone(String rating) => switch (rating) {
      'GOOD' => StatusTone.success,
      'NEEDS_WORK' => StatusTone.warning,
      _ => StatusTone.neutral,
    };

/// The lines a member can add a job to (figures field names) and their labels.
const Map<String, String> addableLines = {
  'onboardingToday': 'Onboarding planned today',
  'collectionToday': 'Truck collection planned today',
  'jobsCompleted': 'Jobs completed',
  'pendingBilling': 'Pending billing',
  'lateToBilling': 'Late to billing',
};

/// One simple sentence per line, shown on its (i).
const Map<String, String> lineInfo = {
  'jobsCreated': 'Job numbers you created today.',
  'onboardingToday':
      'Your jobs (created by you) with ETB today, or ETA when there is no ETB; done = you changed the status to DELIVERY DONE / ONBOARD DONE or later today, or boarding finished. Jobs a colleague finished show as "Done by colleague" and are not counted as yours.',
  'collectionToday':
      'Your jobs (created by you) with pickup date today; done = you changed the status to PICK UP DONE or later today. Jobs a colleague finished show as "Done by colleague" and are not counted as yours.',
  'pendingBilling': 'Your jobs (created by you) now in WAITING FOR BILLING.',
  'waitingPod':
      'All your jobs (created by you) now in WAITING FOR POD, old and new. Only the ones moved there today need a proof.',
  'jobsCompleted': 'Your jobs (created by you) whose status changed to JOB COMPLET today.',
  'sentToBilling':
      "Jobs you moved to WAITING FOR BILLING today - the CS team's last step. The invoice and JOB COMPLET are the invoice team's work.",
  'workLog': 'Everything you did in Maleva today, in time order.',
  'lateToBilling':
      'Your jobs (created by you) in DELIVERY DONE / ONBOARD DONE or WAITING FOR POD for more than 24 hours, not yet WAITING FOR BILLING.',
  'statusChanges': 'Job status changes you made today, on any job. Shown for information, not counted for performance.',
  'notChanged':
      'Your jobs (created by you) whose status has not changed within the CS Workload limit (late to billing jobs are listed above, not here).',
  'mailReceived': 'Customer mails received 06:00-20:00 in the mailboxes you own in Mail Monitor.',
  'mailReplied': 'Those mails answered, by you or a colleague, as Mail Monitor counts them.',
  'mailOnTime': 'Replied within the mailbox\'s reply target (office minutes, as in Mail Monitor).',
  'mailPending': 'Customer mails received 06:00-20:00 that still have no reply.',
  'mailNeeded':
      'Customer mails 06:00-20:00 in your own mailboxes that needed YOUR reply (as Mail Monitor counts them). Each mail is listed once with how it was answered.',
  'mailOvernight':
      'Customer mails that needed your reply and came last night, 20:00 to 06:00; answered = replied on the report day.',
  'mailNotYours':
      'Mails in your mailbox that were for a colleague (your name not on it), where you were only copied, or that a colleague answered. Not counted against you; check none of them was really yours.',
  'mailTotal':
      'Every mail that came into your mailbox 06:00-20:00. Internal, system, newsletter, auto and spam mails, "well noted / thank you" replies and document notices (like a shipping instruction with files) are not counted: they need no reply.',
  'mailPromised':
      'Our mail promised something (will share, will check and revert, by tomorrow...) and nothing was sent in that thread since.',
  'podChase':
      'Your jobs moved to WAITING FOR POD today and still waiting. Each needs a proof today before Submit: a mail to the customer naming the job no or POD (found by Maleva), a picture of the request, or the POD itself.',
  'podEarlier': 'Your jobs that were already waiting for POD before today. No proof is needed; days waiting are shown.',
  'tomorrow':
      'Your jobs (created by you) with onboarding (ETB, else ETA), pickup or delivery tomorrow, with the truck from Planning.',
  'followUp': 'What you must do tomorrow: one line each. Tomorrow\'s report shows them with a Done / Not done tick.',
};

/// One line of the Mail count table: [level] 0-3 is the indent; [alert] = needs attention.
typedef DrMailCount = ({String key, String label, int value, int level, String? note, bool alert});

/// Owner 2026-11-18: how many mails of each kind - the whole mailbox, customer mails (yours / a colleague's), replied and
/// not, internal and auto. Null on a report saved before the counts existed.
List<DrMailCount>? drMailCounts(DrMailFigures m) {
  final total = m.inMailbox, others = m.notYours, notCounted = m.autoOrInternal;
  if (total == null || others == null || notCounted == null) return null;
  final waiting = m.received - m.replied;
  final median = m.medianMinutes == null ? '' : ' · median ${m.medianMinutes!.round()} min';
  return [
    (key: 'all', label: 'Mails in your mailbox', value: total, level: 0, note: null, alert: false),
    (key: 'customer', label: 'Customer mails', value: m.received + others.count, level: 1, note: null, alert: false),
    (key: 'yours', label: 'Needed your reply', value: m.received, level: 2, note: null, alert: false),
    (
      key: 'replied',
      label: 'Replied',
      value: m.replied,
      level: 3,
      note: m.replied > 0 ? '${m.onTime} on time · ${m.late} late$median' : null,
      alert: false
    ),
    (key: 'waiting', label: 'Not replied yet', value: waiting, level: 3, note: null, alert: waiting > 0),
    (
      key: 'answered',
      label: 'Answered by a colleague',
      value: others.mails.where((x) => x.handledBy != null).length,
      level: 2,
      note: 'handled, not counted for you',
      alert: false
    ),
    (
      key: 'colleague',
      label: 'For a colleague / only copied',
      value: others.count - others.mails.where((x) => x.handledBy != null).length,
      level: 2,
      note: 'not counted for you',
      alert: false
    ),
    if (m.internal != null && m.auto != null) ...[
      (
        key: 'internal',
        label: 'Internal (Maleva staff)',
        value: m.internal!,
        level: 1,
        note: 'not counted',
        alert: false
      ),
      (key: 'auto', label: 'Auto / spam / no reply needed', value: m.auto!, level: 1, note: 'not counted', alert: false),
    ] else
      (key: 'internal', label: 'Internal / auto', value: notCounted, level: 1, note: 'not counted', alert: false),
  ];
}

/// "3 replied (0 on time, 3 late, median 34 min) · 3 not replied yet".
String drNeededLine(DrMailFigures m) {
  final waiting = m.received - m.replied;
  final median = m.medianMinutes == null ? '' : ', median ${m.medianMinutes!.round()} min';
  final replied = m.replied == 0 ? '0 replied' : '${m.replied} replied (${m.onTime} on time, ${m.late} late$median)';
  return '$replied · $waiting not replied yet';
}

/// One status per mail that needed the member's reply: (text, tone) - on time, late with the target, or not yet.
(String, StatusTone) drMailStatus(DrMail m) {
  if (m.state == 'REPLIED' && m.minutes != null) {
    return m.onTime == false
        ? ('Replied late · ${m.minutes} min (target ${m.targetMinutes ?? 15})', StatusTone.warning)
        : ('Replied on time · ${m.minutes} min', StatusTone.success);
  }
  if (m.state == 'REPLIED') return ('Replied', StatusTone.success);
  return ('Not replied yet', StatusTone.danger);
}

/// "answered by puvi@maleva.com.my at 10:12" (owner 2026-11-18).
String drHandledText(DrMail m) =>
    'answered by ${m.handledBy}${m.repliedAt != null && m.repliedAt!.length >= 16 ? ' at ${m.repliedAt!.substring(11, 16)}' : ''}';

// ---- Trend (owner 2026-11-18: performance is the trend over a week or month, from saved reports) ----

/// "This week": Monday to [today] (a Malaysia day, "2026-11-18").
({String from, String to}) weekRange(String today) {
  final d = DateTime.parse(today);
  return (from: isoDay(d.subtract(Duration(days: d.weekday - DateTime.monday))), to: today);
}

/// "This month": the 1st to [today].
({String from, String to}) monthRange(String today) => (from: '${today.substring(0, 8)}01', to: today);

String _n(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// The totals card in plain words, one line each.
List<String> trendTotalLines(DrTrendTotals t) {
  final days = [
    'Sent ${t.daysSent} of ${_n(t.daysExpected, 'working day')}',
    if (t.daysLate > 0) '${t.daysLate} late',
    if (t.daysOnLeave > 0) '${t.daysOnLeave} on leave',
    if (t.daysMissing > 0) '${t.daysMissing} missing',
  ].join(' · ');
  return [
    days,
    t.sentToBilling != null
        ? 'Jobs: ${t.jobsCreated} created, ${t.sentToBilling} sent to billing'
        : 'Jobs: ${t.jobsCreated} created, ${t.jobsCompleted} completed',
    'Customer mails: ${t.mailNeeded} needed reply, ${t.mailReplied} replied (${t.mailOnTime} on time), '
        '${t.notReplied} not replied',
    'POD proof missing: ${t.podMissing} · Late to billing: ${t.lateToBilling}',
    'Problems: ${t.problems}',
  ];
}

/// The day square's colour: sent green, late amber, draft / missing red, on leave blue, off / upcoming grey.
StatusTone trendDayTone(String status) => switch (status) {
      'SENT' || 'SEEN' => StatusTone.success,
      'LATE' => StatusTone.warning,
      'DRAFT' || 'MISSING' => StatusTone.danger,
      'ON_LEAVE' => StatusTone.info,
      _ => StatusTone.neutral,
    };

const Map<String, String> trendDayLabels = {
  'SENT': 'Sent',
  'SEEN': 'Sent, seen by leader',
  'LATE': 'Sent late',
  'DRAFT': 'Draft, not sent',
  'MISSING': 'Missing',
  'ON_LEAVE': 'On leave',
  'OFF': 'Not a working day',
  'UPCOMING': 'Upcoming',
};

/// The numbers of one day, only those the day has ("Jobs created 3", ...).
List<String> trendDayLines(DrTrendDay d) => [
      if (d.jobsCreated != null) 'Jobs created ${d.jobsCreated}',
      if (d.sentToBilling != null)
        '${d.sentToBilling} sent to billing'
      else if (d.jobsCompleted != null)
        'Jobs completed ${d.jobsCompleted}',
      if (d.mailNeeded != null) 'Mails needed reply ${d.mailNeeded}',
      if (d.notReplied != null) 'Not replied ${d.notReplied}',
      if (d.podMissing != null) 'POD proof missing ${d.podMissing}',
      if (d.lateToBilling != null) 'Late to billing ${d.lateToBilling}',
      if (d.problems != null) 'Problems ${d.problems}',
      if (d.rating != null) "Leader's rating: ${ratingLabel(d.rating!)}",
    ];

/// Problems by kind with the words, only the kinds above 0, most first.
List<(String, int)> trendProblemKinds(Map<String, int> kinds) {
  final list = [
    for (final e in kinds.entries)
      if (e.value > 0) (problemKindLabel(e.key), e.value)
  ];
  list.sort((a, b) => b.$2.compareTo(a.$2));
  return list;
}

// ---- Work log (owner 2026-11-18: the member's whole day, "not miss any work, not add extra work") ----

/// The short label of a work log kind.
const Map<String, String> workLogKindLabels = {
  'JOB_CREATED': 'Job',
  'STATUS': 'Status',
  'MAIL_REPLY': 'Mail',
  'QUOTE': 'Quote',
  'FORWARDING': 'Forwarding',
  'POD_PROOF': 'POD',
};

String workLogKindLabel(String kind) => workLogKindLabels[kind] ?? (kind.isEmpty ? 'Other' : kind);

/// "HH:mm" of a work log time, or "--:--" when there is none.
String workLogTime(String? iso) {
  final t = timeOf(iso);
  return t.isEmpty ? '--:--' : t;
}

/// How many work log rows show before "Show all N".
const int workLogFolded = 8;
