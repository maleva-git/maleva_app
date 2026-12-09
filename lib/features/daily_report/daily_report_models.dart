import 'package:maleva/core/utils/json_read.dart';

/// CS daily report (rp1): the shapes of the shared Java `/api/daily-reports` (`DailyReportDtos`), read as Java
/// sends them. Every time is a Malaysia-time ISO string (`2026-11-16T20:00:00`), every day `2026-11-16`.

bool? _boolOrNull(dynamic v) => v == null ? null : JsonRead.boolean(v);

/// One job behind a report line (`JobRef`). [state] DONE / DONE_OTHER (a colleague) / PENDING on onboarding and collection, else null.
class DrJob {
  const DrJob({
    required this.saleOrderId,
    required this.jobNo,
    this.vessel,
    this.port,
    this.status,
    this.state,
    this.days,
    this.time,
    this.note,
    this.added = false,
  });

  factory DrJob.fromJava(Map<String, dynamic> m) => DrJob(
        saleOrderId: JsonRead.integer(m['saleOrderId']),
        jobNo: JsonRead.string(m['jobNo']),
        vessel: JsonRead.stringOrNull(m['vessel']),
        port: JsonRead.stringOrNull(m['port']),
        status: JsonRead.stringOrNull(m['status']),
        state: JsonRead.stringOrNull(m['state']),
        days: JsonRead.intOrNull(m['days']),
        time: JsonRead.stringOrNull(m['time']),
        note: JsonRead.stringOrNull(m['note']),
        added: JsonRead.boolean(m['added']),
      );

  final int saleOrderId;
  final String jobNo;
  final String? vessel;
  final String? port;
  final String? status;
  final String? state;
  final int? days;
  final String? time;
  final String? note;

  /// Added to the line by the member ("added by me").
  final bool added;
}

List<DrJob> _jobs(dynamic v) => JsonRead.listOfMaps(v).map(DrJob.fromJava).toList();

/// `CountJobs` {count, jobs}.
class DrCountJobs {
  const DrCountJobs(this.count, this.jobs);
  factory DrCountJobs.fromJava(dynamic v) {
    final m = JsonRead.map(v);
    return DrCountJobs(JsonRead.integer(m['count']), _jobs(m['jobs']));
  }
  static const empty = DrCountJobs(0, []);
  static DrCountJobs? orNull(dynamic v) => v is Map ? DrCountJobs.fromJava(v) : null;

  final int count;
  final List<DrJob> jobs;
}

/// `PlanJobs` {planned, done, doneByOthers, pending, jobs}.
class DrPlanJobs {
  const DrPlanJobs(this.planned, this.done, this.pending, this.jobs, {this.doneByOthers});
  factory DrPlanJobs.fromJava(dynamic v) {
    final m = JsonRead.map(v);
    return DrPlanJobs(
        JsonRead.integer(m['planned']), JsonRead.integer(m['done']), JsonRead.integer(m['pending']), _jobs(m['jobs']),
        doneByOthers: JsonRead.intOrNull(m['doneByOthers']));
  }

  final int planned;

  /// Done by the member (own status change today, or the boarding time; owner 2026-11-18).
  final int done;

  /// Owner 2026-11-18: done by a colleague (job state DONE_OTHER); null on reports saved before.
  final int? doneByOthers;
  final int pending;
  final List<DrJob> jobs;
}

/// One customer mail (`MailRef`): sender domain and subject only.
class DrMail {
  const DrMail({
    required this.key,
    this.domain,
    this.subject,
    this.mailbox,
    this.receivedAt,
    this.state,
    this.repliedAt,
    this.minutes,
    this.onTime,
    this.phrase,
    this.promisedAt,
    this.hoursSince,
    this.targetMinutes,
    this.handledBy,
    this.customer,
  });

  factory DrMail.fromJava(Map<String, dynamic> m) => DrMail(
        key: JsonRead.string(m['key']),
        domain: JsonRead.stringOrNull(m['domain']),
        subject: JsonRead.stringOrNull(m['subject']),
        mailbox: JsonRead.stringOrNull(m['mailbox']),
        receivedAt: JsonRead.stringOrNull(m['receivedAt']),
        state: JsonRead.stringOrNull(m['state']),
        repliedAt: JsonRead.stringOrNull(m['repliedAt']),
        minutes: JsonRead.intOrNull(m['minutes']),
        onTime: _boolOrNull(m['onTime']),
        phrase: JsonRead.stringOrNull(m['phrase']),
        promisedAt: JsonRead.stringOrNull(m['promisedAt']),
        hoursSince: JsonRead.intOrNull(m['hoursSince']),
        targetMinutes: JsonRead.intOrNull(m['targetMinutes']),
        handledBy: JsonRead.stringOrNull(m['handledBy']),
        customer: JsonRead.stringOrNull(m['customer']),
      );

  /// Owner 2026-11-18: the customer name of the sender domain in Maleva; null when unknown or on older reports.
  final String? customer;

  /// Owner 2026-11-18: the Maleva address that answered it when it was not this mailbox (a colleague).
  final String? handledBy;

  /// The mailbox's reply target in minutes (for "late, target 15").
  final int? targetMinutes;

  final String key;
  final String? domain;
  final String? subject;
  final String? mailbox;
  final String? receivedAt;

  /// REPLIED / WAITING.
  final String? state;
  final String? repliedAt;
  final int? minutes;
  final bool? onTime;
  final String? phrase;
  final String? promisedAt;
  final int? hoursSince;
}

class DrCountMails {
  const DrCountMails(this.count, this.mails);
  factory DrCountMails.fromJava(dynamic v) {
    final m = JsonRead.map(v);
    return DrCountMails(JsonRead.integer(m['count']), JsonRead.listOfMaps(m['mails']).map(DrMail.fromJava).toList());
  }

  final int count;
  final List<DrMail> mails;
}

/// The Mail section (`MailFigures`): the member's own mailboxes, customer mails received 06:00-20:00.
class DrMailFigures {
  const DrMailFigures({
    required this.ready,
    required this.windowFrom,
    required this.windowTo,
    required this.mailboxes,
    required this.received,
    required this.replied,
    required this.onTime,
    required this.late,
    required this.medianMinutes,
    required this.mails,
    required this.pending,
    required this.followUp,
    required this.promised,
    required this.note,
    this.inMailbox,
    this.notYours,
    this.autoOrInternal,
    this.internal,
    this.auto,
    this.overnight,
    this.overnightAnswered,
  });

  factory DrMailFigures.fromJava(Map<String, dynamic> m) => DrMailFigures(
        ready: JsonRead.boolean(m['ready']),
        windowFrom: JsonRead.string(m['windowFrom']),
        windowTo: JsonRead.string(m['windowTo']),
        mailboxes: (m['mailboxes'] is List ? m['mailboxes'] as List : const []).map((e) => '$e').toList(),
        received: JsonRead.integer(m['received']),
        replied: JsonRead.integer(m['replied']),
        onTime: JsonRead.integer(m['onTime']),
        late: JsonRead.integer(m['late']),
        medianMinutes: m['medianMinutes'] == null ? null : JsonRead.number(m['medianMinutes']),
        mails: JsonRead.listOfMaps(m['mails']).map(DrMail.fromJava).toList(),
        pending: DrCountMails.fromJava(m['pending']),
        followUp: DrCountMails.fromJava(m['followUp']),
        promised: DrCountMails.fromJava(m['promised']),
        note: JsonRead.stringOrNull(m['note']),
        inMailbox: JsonRead.intOrNull(m['inMailbox']),
        notYours: m['notYours'] == null ? null : DrCountMails.fromJava(m['notYours']),
        autoOrInternal: JsonRead.intOrNull(m['autoOrInternal']),
        internal: JsonRead.intOrNull(m['internal']),
        auto: JsonRead.intOrNull(m['auto']),
        overnight: m['overnight'] is Map ? DrCountMails.fromJava(m['overnight']) : null,
        overnightAnswered: JsonRead.intOrNull(m['overnightAnswered']),
      );

  /// Owner 2026-11-18: customer mails that needed the member's reply and came 20:00 the evening before to 06:00;
  /// null on reports saved before.
  final DrCountMails? overnight;

  /// How many of [overnight] were answered on the report day.
  final int? overnightAnswered;

  /// Of the not-counted mails: from Maleva staff.
  final int? internal;

  /// Of the not-counted mails: system, newsletter, auto-reply.
  final int? auto;

  /// Owner 2026-11-18 ("only 6 mails?"): every mail in the mailbox in the window; null on reports saved before.
  final int? inMailbox;

  /// For a colleague, only copied, or answered by a colleague (not counted for the member).
  final DrCountMails? notYours;

  /// Internal, system, newsletter and auto mail (not counted).
  final int? autoOrInternal;

  final bool ready;
  final String windowFrom;
  final String windowTo;
  final List<String> mailboxes;
  final int received;
  final int replied;
  final int onTime;
  final int late;
  final double? medianMinutes;
  final List<DrMail> mails;
  final DrCountMails pending;
  final DrCountMails followUp;
  final DrCountMails promised;
  final String? note;
}

/// An enquiry (`Enquiry`): suggested by Maleva (manual false) or typed by the member (manual true).
class DrEnquiry {
  const DrEnquiry({
    required this.key,
    required this.customer,
    required this.subject,
    this.receivedAt,
    this.mailbox,
    required this.kept,
    required this.manual,
  });

  factory DrEnquiry.fromJava(Map<String, dynamic> m) => DrEnquiry(
        key: JsonRead.string(m['key']),
        customer: JsonRead.string(m['customer']),
        subject: JsonRead.string(m['subject']),
        receivedAt: JsonRead.stringOrNull(m['receivedAt']),
        mailbox: JsonRead.stringOrNull(m['mailbox']),
        kept: JsonRead.boolean(m['kept']),
        manual: JsonRead.boolean(m['manual']),
      );

  DrEnquiry withKept(bool value) => DrEnquiry(
      key: key,
      customer: customer,
      subject: subject,
      receivedAt: receivedAt,
      mailbox: mailbox,
      kept: value,
      manual: manual);

  final String key;
  final String customer;
  final String subject;
  final String? receivedAt;
  final String? mailbox;
  final bool kept;
  final bool manual;
}

/// A job the member added to a line (`AddedJob`); [line] is the figures field name, e.g. `podPending`.
class DrAddedJob {
  const DrAddedJob(this.line, this.saleOrderId, this.jobNo);
  factory DrAddedJob.fromJava(Map<String, dynamic> m) =>
      DrAddedJob(JsonRead.string(m['line']), JsonRead.integer(m['saleOrderId']), JsonRead.stringOrNull(m['jobNo']));

  final String line;
  final int saleOrderId;
  final String? jobNo;
}

/// One POD proof (`PodProofRef`): kind MAIL / PICTURE / POD.
class DrPodProof {
  const DrPodProof({this.id, required this.kind, this.at, this.fileName, this.path, this.employeeName});
  factory DrPodProof.fromJava(Map<String, dynamic> m) => DrPodProof(
        id: JsonRead.intOrNull(m['id']),
        kind: JsonRead.string(m['kind']),
        at: JsonRead.stringOrNull(m['at']),
        fileName: JsonRead.stringOrNull(m['fileName']),
        path: JsonRead.stringOrNull(m['path']),
        employeeName: JsonRead.stringOrNull(m['employeeName']),
      );

  final int? id;
  final String kind;
  final String? at;
  final String? fileName;
  final String? path;
  final String? employeeName;
}

/// One of my jobs in WAITING FOR POD (`PodChaseRow`). Only [needsProof] rows (moved there today) block Submit.
class DrPodRow {
  const DrPodRow({
    required this.saleOrderId,
    required this.jobNo,
    this.vessel,
    this.customer,
    this.days,
    this.proof,
    this.mailAt,
    this.proofs = const [],
    this.askedTimes = 0,
    this.overdue = false,
    this.needsProof = false,
    this.movedAt,
  });

  factory DrPodRow.fromJava(Map<String, dynamic> m) => DrPodRow(
        saleOrderId: JsonRead.integer(m['saleOrderId']),
        jobNo: JsonRead.string(m['jobNo']),
        vessel: JsonRead.stringOrNull(m['vessel']),
        customer: JsonRead.stringOrNull(m['customer']),
        days: JsonRead.intOrNull(m['days']),
        proof: JsonRead.stringOrNull(m['proof']),
        mailAt: JsonRead.stringOrNull(m['mailAt']),
        proofs: JsonRead.listOfMaps(m['proofs']).map(DrPodProof.fromJava).toList(),
        askedTimes: JsonRead.integer(m['askedTimes']),
        overdue: JsonRead.boolean(m['overdue']),
        needsProof: JsonRead.boolean(m['needsProof']),
        movedAt: JsonRead.stringOrNull(m['movedAt']),
      );

  final int saleOrderId;
  final String jobNo;
  final String? vessel;
  final String? customer;
  final int? days;

  /// MAIL / PICTURE / POD; null = no proof yet.
  final String? proof;
  final String? mailAt;
  final List<DrPodProof> proofs;
  final int askedTimes;
  final bool overdue;
  final bool needsProof;
  final String? movedAt;
}

/// The POD chase (`PodChase`). [ready] false = rp1-03 not run (a notice, Submit not blocked).
class DrPodChase {
  const DrPodChase({
    required this.ready,
    this.note,
    required this.count,
    this.today,
    required this.asked,
    required this.missing,
    required this.mailComplete,
    this.mailNote,
    this.billingStatusId,
    required this.jobs,
  });

  factory DrPodChase.fromJava(Map<String, dynamic> m) => DrPodChase(
        ready: JsonRead.boolean(m['ready']),
        note: JsonRead.stringOrNull(m['note']),
        count: JsonRead.integer(m['count']),
        today: JsonRead.intOrNull(m['today']),
        asked: JsonRead.integer(m['asked']),
        missing: JsonRead.integer(m['missing']),
        mailComplete: JsonRead.boolean(m['mailComplete']),
        mailNote: JsonRead.stringOrNull(m['mailNote']),
        billingStatusId: JsonRead.intOrNull(m['billingStatusId']),
        jobs: JsonRead.listOfMaps(m['jobs']).map(DrPodRow.fromJava).toList(),
      );

  final bool ready;
  final String? note;
  final int count;
  final int? today;
  final int asked;
  final int missing;
  final bool mailComplete;
  final String? mailNote;
  final int? billingStatusId;
  final List<DrPodRow> jobs;
}

/// Tomorrow's follow-up (`Tomorrow`, owner 2026-11-18): my jobs with onboarding, pickup or delivery the next day. Each
/// job's [DrJob.note] is ready text; its state is PLANNED, NO_TRUCK (pickup / delivery without a truck) or null.
class DrTomorrow {
  const DrTomorrow({
    required this.day,
    required this.onboarding,
    required this.pickup,
    required this.delivery,
    required this.noTruck,
  });

  factory DrTomorrow.fromJava(Map<String, dynamic> m) => DrTomorrow(
        day: JsonRead.string(m['day']),
        onboarding: DrCountJobs.orNull(m['onboarding']) ?? DrCountJobs.empty,
        pickup: DrCountJobs.orNull(m['pickup']) ?? DrCountJobs.empty,
        delivery: DrCountJobs.orNull(m['delivery']) ?? DrCountJobs.empty,
        noTruck: JsonRead.integer(m['noTruck']),
      );

  final String day;
  final DrCountJobs onboarding;
  final DrCountJobs pickup;
  final DrCountJobs delivery;

  /// Pickups and deliveries with no truck in Planning yet.
  final int noTruck;

  int get total => onboarding.count + pickup.count + delivery.count;
}

/// The report's figures (`Figures`), the report day only. Lines added later are null on older frozen reports.
class DrFigures {
  const DrFigures({
    required this.enquiries,
    required this.jobsCreated,
    required this.onboardingToday,
    required this.collectionToday,
    required this.pendingBilling,
    required this.podPending,
    required this.stuck,
    required this.eodStatus,
    this.mail,
    this.jobsCompleted,
    this.lateToBilling,
    this.statusChanges,
    this.notChanged,
    this.addedJobs = const [],
    this.podChase,
    this.tomorrow,
    this.sentToBilling,
    this.workLog,
  });

  factory DrFigures.fromJava(Map<String, dynamic> m) => DrFigures(
        enquiries: JsonRead.listOfMaps(m['enquiries']).map(DrEnquiry.fromJava).toList(),
        jobsCreated: DrCountJobs.fromJava(m['jobsCreated']),
        onboardingToday: DrPlanJobs.fromJava(m['onboardingToday']),
        collectionToday: DrPlanJobs.fromJava(m['collectionToday']),
        pendingBilling: DrCountJobs.fromJava(m['pendingBilling']),
        podPending: DrCountJobs.fromJava(m['podPending']),
        stuck: DrCountJobs.fromJava(m['stuck']),
        eodStatus: JsonRead.string(m['eodStatus']),
        mail: m['mail'] is Map ? DrMailFigures.fromJava(JsonRead.map(m['mail'])) : null,
        jobsCompleted: DrCountJobs.orNull(m['jobsCompleted']),
        lateToBilling: DrCountJobs.orNull(m['lateToBilling']),
        statusChanges: DrCountJobs.orNull(m['statusChanges']),
        notChanged: DrCountJobs.orNull(m['notChanged']),
        addedJobs: JsonRead.listOfMaps(m['addedJobs']).map(DrAddedJob.fromJava).toList(),
        podChase: m['podChase'] is Map ? DrPodChase.fromJava(JsonRead.map(m['podChase'])) : null,
        tomorrow: m['tomorrow'] is Map ? DrTomorrow.fromJava(JsonRead.map(m['tomorrow'])) : null,
        sentToBilling: DrCountJobs.orNull(m['sentToBilling']),
        workLog: m['workLog'] is List ? JsonRead.listOfMaps(m['workLog']).map(DrWorkLogEntry.fromJava).toList() : null,
      );

  /// Null on reports saved before 2026-11-18.
  final DrTomorrow? tomorrow;

  /// Jobs the member moved to WAITING FOR BILLING that day (owner 2026-11-18: the CS team's last step); null on older
  /// reports, which keep "Jobs completed".
  final DrCountJobs? sentToBilling;

  /// The member's whole day in time order (owner 2026-11-18); null on older reports.
  final List<DrWorkLogEntry>? workLog;

  final List<DrEnquiry> enquiries;
  final DrCountJobs jobsCreated;
  final DrPlanJobs onboardingToday;
  final DrPlanJobs collectionToday;
  final DrCountJobs pendingBilling;
  final DrCountJobs podPending;
  final DrCountJobs stuck;
  final String eodStatus;
  final DrMailFigures? mail;
  final DrCountJobs? jobsCompleted;
  final DrCountJobs? lateToBilling;
  final DrCountJobs? statusChanges;
  final DrCountJobs? notChanged;
  final List<DrAddedJob> addedJobs;
  final DrPodChase? podChase;
}

/// One row of the day's work log (`WorkLogEntry`, owner 2026-11-18): [kind] JOB_CREATED / STATUS / MAIL_REPLY / QUOTE /
/// FORWARDING / POD_PROOF, [time] a Malaysia ISO time or null.
class DrWorkLogEntry {
  const DrWorkLogEntry({this.time, required this.kind, required this.text, this.saleOrderId, this.jobNo});
  factory DrWorkLogEntry.fromJava(Map<String, dynamic> m) => DrWorkLogEntry(
        time: JsonRead.stringOrNull(m['time']),
        kind: JsonRead.stringOrNull(m['kind'])?.toUpperCase() ?? '',
        text: JsonRead.string(m['text']),
        saleOrderId: JsonRead.intOrNull(m['saleOrderId']),
        jobNo: JsonRead.stringOrNull(m['jobNo']),
      );

  final String? time;
  final String kind;
  final String text;
  final int? saleOrderId;
  final String? jobNo;
}

/// A "Follow-up for tomorrow" item (`FollowUpItem`); [done] is today's tick on yesterday's list.
class DrFollowUpItem {
  const DrFollowUpItem({required this.key, required this.text, this.saleOrderId, this.jobNo, this.done});
  factory DrFollowUpItem.fromJava(Map<String, dynamic> m) => DrFollowUpItem(
        key: JsonRead.string(m['key']),
        text: JsonRead.string(m['text']),
        saleOrderId: JsonRead.intOrNull(m['saleOrderId']),
        jobNo: JsonRead.stringOrNull(m['jobNo']),
        done: _boolOrNull(m['done']),
      );

  final String key;
  final String text;
  final int? saleOrderId;
  final String? jobNo;
  final bool? done;
}

/// Yesterday's follow-up on today's report (`YesterdayFollowUp`).
class DrYesterday {
  const DrYesterday({required this.text, this.done, this.items});
  factory DrYesterday.fromJava(Map<String, dynamic> m) => DrYesterday(
        text: JsonRead.string(m['text']),
        done: _boolOrNull(m['done']),
        items: m['items'] is List ? JsonRead.listOfMaps(m['items']).map(DrFollowUpItem.fromJava).toList() : null,
      );

  final String text;
  final bool? done;
  final List<DrFollowUpItem>? items;
}

/// A problem faced today (`Problem`, owner 2026-11-18): [kind] DRIVER / TRUCK / CUSTOMER / AGENT / PORT / COLLEAGUE /
/// SYSTEM / OTHER, [about] who or what, the optional job, what happened ([text]) and the leader's reply.
class DrProblem {
  const DrProblem({
    required this.key,
    required this.kind,
    this.about,
    this.refId,
    this.saleOrderId,
    this.jobNo,
    required this.text,
    this.reply,
    this.repliedBy,
    this.repliedAt,
  });

  factory DrProblem.fromJava(Map<String, dynamic> m) => DrProblem(
        key: JsonRead.string(m['key']),
        kind: JsonRead.stringOrNull(m['kind'])?.toUpperCase() ?? 'OTHER',
        about: JsonRead.stringOrNull(m['about']),
        refId: JsonRead.intOrNull(m['refId']),
        saleOrderId: JsonRead.intOrNull(m['saleOrderId']),
        jobNo: JsonRead.stringOrNull(m['jobNo']),
        text: JsonRead.string(m['text']),
        reply: JsonRead.stringOrNull(m['reply']),
        repliedBy: JsonRead.stringOrNull(m['repliedBy']),
        repliedAt: JsonRead.stringOrNull(m['repliedAt']),
      );

  final String key;
  final String kind;
  final String? about;

  /// The driver / truck picked from Maleva's list (DRIVER / TRUCK only); null = typed by hand.
  final int? refId;
  final int? saleOrderId;
  final String? jobNo;
  final String text;
  final String? reply;
  final String? repliedBy;
  final String? repliedAt;
}

/// One driver or truck from `GET /api/daily-reports/problem-pick` ({id, name}).
class DrPick {
  const DrPick({required this.id, required this.name});

  factory DrPick.fromJava(Map<String, dynamic> m) =>
      DrPick(id: JsonRead.integer(m['id']), name: JsonRead.string(m['name']));

  final int id;
  final String name;
}

/// The report (`DailyReportView`). [status] DRAFT / SUBMITTED / SEEN.
class DailyReport {
  const DailyReport({
    this.id,
    required this.employeeId,
    required this.employeeName,
    required this.reportDate,
    required this.status,
    required this.dueAt,
    this.late = false,
    this.submittedAt,
    this.seenAt,
    this.seenByName,
    this.leaderComment,
    this.editable = false,
    this.sqlReady = true,
    this.figures,
    this.followUpText = '',
    this.remarksText = '',
    this.yesterdayFollowUp,
    this.copyText = '',
    this.addedJobsReady = false,
    this.followUpItems,
    this.problemsReady = false,
    this.problems = const [],
    this.noProblems = false,
    this.canReply = false,
    this.workSummary,
    this.leaderRating,
    this.ratingReady = false,
    this.summaryText = '',
    this.summaryReady = false,
  });

  factory DailyReport.fromJava(Map<String, dynamic> m) => DailyReport(
        id: JsonRead.intOrNull(m['id']),
        employeeId: JsonRead.integer(m['employeeId']),
        employeeName: JsonRead.string(m['employeeName']),
        reportDate: JsonRead.string(m['reportDate']),
        status: JsonRead.stringOrNull(m['status'])?.toUpperCase() ?? 'DRAFT',
        dueAt: JsonRead.string(m['dueAt']),
        late: JsonRead.boolean(m['late']),
        submittedAt: JsonRead.stringOrNull(m['submittedAt']),
        seenAt: JsonRead.stringOrNull(m['seenAt']),
        seenByName: JsonRead.stringOrNull(m['seenByName']),
        leaderComment: JsonRead.stringOrNull(m['leaderComment']),
        editable: JsonRead.boolean(m['editable']),
        sqlReady: JsonRead.boolean(m['sqlReady']),
        figures: m['figures'] is Map ? DrFigures.fromJava(JsonRead.map(m['figures'])) : null,
        followUpText: JsonRead.string(m['followUpText']),
        remarksText: JsonRead.string(m['remarksText']),
        yesterdayFollowUp:
            m['yesterdayFollowUp'] is Map ? DrYesterday.fromJava(JsonRead.map(m['yesterdayFollowUp'])) : null,
        copyText: JsonRead.string(m['copyText']),
        addedJobsReady: JsonRead.boolean(m['addedJobsReady']),
        followUpItems: m['followUpItems'] is List
            ? JsonRead.listOfMaps(m['followUpItems']).map(DrFollowUpItem.fromJava).toList()
            : null,
        problemsReady: JsonRead.boolean(m['problemsReady']),
        problems: JsonRead.listOfMaps(m['problems']).map(DrProblem.fromJava).toList(),
        noProblems: JsonRead.boolean(m['noProblems']),
        canReply: JsonRead.boolean(m['canReply']),
        workSummary: JsonRead.stringOrNull(m['workSummary']),
        leaderRating: JsonRead.stringOrNull(m['leaderRating'])?.toUpperCase(),
        ratingReady: JsonRead.boolean(m['ratingReady']),
        summaryText: JsonRead.string(m['summaryText']),
        summaryReady: JsonRead.boolean(m['summaryReady']),
      );

  /// Owner 2026-11-29: the member's own few lines about the day (optional).
  final String summaryText;

  /// False until rp1-07 is run (or on an older server): the Summary of the day box is hidden.
  final bool summaryReady;

  /// The leader's rating given with Seen (owner 2026-11-18): GOOD / OK / NEEDS_WORK, or null.
  final String? leaderRating;

  /// False = the server cannot store a rating yet: the rating choice is hidden.
  final bool ratingReady;

  /// False until rp1-05 is run (or on a server before problems): the Problems part is hidden.
  final bool problemsReady;
  final List<DrProblem> problems;
  final bool noProblems;

  /// The viewer is the member's leader and may answer the problems.
  final bool canReply;

  /// One plain sentence of the day ("Today in short"); null on older servers.
  final String? workSummary;

  final int? id;
  final int employeeId;
  final String employeeName;
  final String reportDate;
  final String status;
  final String dueAt;
  final bool late;
  final String? submittedAt;
  final String? seenAt;
  final String? seenByName;
  final String? leaderComment;
  final bool editable;
  final bool sqlReady;
  final DrFigures? figures;
  final String followUpText;
  final String remarksText;
  final DrYesterday? yesterdayFollowUp;
  final String copyText;
  final bool addedJobsReady;
  final List<DrFollowUpItem>? followUpItems;
}

/// The key numbers of a member's saved report (`TeamNumbers`, owner 2026-11-18); fields marked nullable are null when
/// the saved figures do not have that part.
class DrTeamNumbers {
  const DrTeamNumbers({
    this.jobsCreated = 0,
    this.jobsCompleted = 0,
    this.mailNeeded,
    this.notReplied,
    this.promised,
    this.podMissing,
    this.lateToBilling = 0,
    this.notChanged = 0,
    this.tomorrowJobs,
    this.tomorrowNoTruck,
    this.sentToBilling,
  });

  factory DrTeamNumbers.fromJava(Map<String, dynamic> m) => DrTeamNumbers(
        jobsCreated: JsonRead.integer(m['jobsCreated']),
        jobsCompleted: JsonRead.integer(m['jobsCompleted']),
        mailNeeded: JsonRead.intOrNull(m['mailNeeded']),
        notReplied: JsonRead.intOrNull(m['notReplied']),
        promised: JsonRead.intOrNull(m['promised']),
        podMissing: JsonRead.intOrNull(m['podMissing']),
        lateToBilling: JsonRead.integer(m['lateToBilling']),
        notChanged: JsonRead.integer(m['notChanged']),
        tomorrowJobs: JsonRead.intOrNull(m['tomorrowJobs']),
        tomorrowNoTruck: JsonRead.intOrNull(m['tomorrowNoTruck']),
        sentToBilling: JsonRead.intOrNull(m['sentToBilling']),
      );

  /// Jobs moved to WAITING FOR BILLING that day; null on older saved figures.
  final int? sentToBilling;

  final int jobsCreated;
  final int jobsCompleted;
  final int? mailNeeded;
  final int? notReplied;
  final int? promised;
  final int? podMissing;
  final int lateToBilling;
  final int notChanged;
  final int? tomorrowJobs;
  final int? tomorrowNoTruck;
}

/// One member on the leader's list (`TeamMember`): SUBMITTED, SEEN, LATE, MISSING, DRAFT or ON_LEAVE (approved HR
/// leave, no report expected). [numbers] null = no saved
/// figures.
class DrTeamMember {
  const DrTeamMember(
      {required this.employeeId,
      required this.employeeName,
      required this.status,
      this.reportId,
      this.submittedAt,
      this.numbers,
      this.problems,
      this.problemsOpen,
      this.leaderRating});
  factory DrTeamMember.fromJava(Map<String, dynamic> m) => DrTeamMember(
        employeeId: JsonRead.integer(m['employeeId']),
        employeeName: JsonRead.string(m['employeeName']),
        status: JsonRead.stringOrNull(m['status'])?.toUpperCase() ?? 'MISSING',
        reportId: JsonRead.intOrNull(m['reportId']),
        submittedAt: JsonRead.stringOrNull(m['submittedAt']),
        numbers: m['numbers'] is Map ? DrTeamNumbers.fromJava(JsonRead.map(m['numbers'])) : null,
        problems: JsonRead.intOrNull(m['problems']),
        problemsOpen: JsonRead.intOrNull(m['problemsOpen']),
        leaderRating: JsonRead.stringOrNull(m['leaderRating'])?.toUpperCase(),
      );

  /// The leader's rating on the day's report (GOOD / OK / NEEDS_WORK), or null.
  final String? leaderRating;

  /// Problems written today; null = not answered (no problems, no tick) or no report.
  final int? problems;

  /// Of those, the ones with no leader reply yet.
  final int? problemsOpen;

  final DrTeamNumbers? numbers;
  final int employeeId;
  final String employeeName;
  final String status;
  final int? reportId;
  final String? submittedAt;
}

/// `TeamDay` {date, members, sqlReady}.
class DrTeamDay {
  const DrTeamDay({required this.date, required this.members, this.sqlReady = true});
  factory DrTeamDay.fromJava(Map<String, dynamic> m) => DrTeamDay(
        date: JsonRead.string(m['date']),
        members: JsonRead.listOfMaps(m['members']).map(DrTeamMember.fromJava).toList(),
        sqlReady: m['sqlReady'] == null ? true : JsonRead.boolean(m['sqlReady']),
      );

  final String date;
  final List<DrTeamMember> members;
  final bool sqlReady;
}

/// One past report (`HistoryRow`).
class DrHistoryRow {
  const DrHistoryRow(
      {required this.id, required this.reportDate, required this.status, this.late = false, this.eodStatus = ''});
  factory DrHistoryRow.fromJava(Map<String, dynamic> m) => DrHistoryRow(
        id: JsonRead.integer(m['id']),
        reportDate: JsonRead.string(m['reportDate']),
        status: JsonRead.stringOrNull(m['status'])?.toUpperCase() ?? 'DRAFT',
        late: JsonRead.boolean(m['late']),
        eodStatus: JsonRead.string(m['eodStatus']),
      );

  final int id;
  final String reportDate;
  final String status;
  final bool late;
  final String eodStatus;
}

/// A name with how many times it came up (`NameCount`), e.g. a driver named in problems.
class DrNameCount {
  const DrNameCount(this.name, this.count);
  factory DrNameCount.fromJava(Map<String, dynamic> m) =>
      DrNameCount(JsonRead.string(m['name']), JsonRead.integer(m['count']));

  final String name;
  final int count;
}

/// The totals of a trend period (`TrendTotals`); [daysExpected] = working days up to today, without leave.
class DrTrendTotals {
  const DrTrendTotals({
    this.daysExpected = 0,
    this.daysSent = 0,
    this.daysLate = 0,
    this.daysOnLeave = 0,
    this.daysMissing = 0,
    this.jobsCreated = 0,
    this.jobsCompleted = 0,
    this.mailNeeded = 0,
    this.mailReplied = 0,
    this.mailOnTime = 0,
    this.notReplied = 0,
    this.podMissing = 0,
    this.lateToBilling = 0,
    this.problems = 0,
    this.sentToBilling,
  });

  factory DrTrendTotals.fromJava(Map<String, dynamic> m) => DrTrendTotals(
        daysExpected: JsonRead.integer(m['daysExpected']),
        daysSent: JsonRead.integer(m['daysSent']),
        daysLate: JsonRead.integer(m['daysLate']),
        daysOnLeave: JsonRead.integer(m['daysOnLeave']),
        daysMissing: JsonRead.integer(m['daysMissing']),
        jobsCreated: JsonRead.integer(m['jobsCreated']),
        jobsCompleted: JsonRead.integer(m['jobsCompleted']),
        mailNeeded: JsonRead.integer(m['mailNeeded']),
        mailReplied: JsonRead.integer(m['mailReplied']),
        mailOnTime: JsonRead.integer(m['mailOnTime']),
        notReplied: JsonRead.integer(m['notReplied']),
        podMissing: JsonRead.integer(m['podMissing']),
        lateToBilling: JsonRead.integer(m['lateToBilling']),
        problems: JsonRead.integer(m['problems']),
        sentToBilling: JsonRead.intOrNull(m['sentToBilling']),
      );

  /// Jobs moved to WAITING FOR BILLING in the period (owner 2026-11-18); null from an older server.
  final int? sentToBilling;
  final int daysExpected;
  final int daysSent;
  final int daysLate;
  final int daysOnLeave;
  final int daysMissing;
  final int jobsCreated;
  final int jobsCompleted;
  final int mailNeeded;
  final int mailReplied;
  final int mailOnTime;
  final int notReplied;
  final int podMissing;
  final int lateToBilling;
  final int problems;
}

/// One day of the trend (`TrendDay`): [status] SENT / LATE / SEEN / DRAFT / MISSING / ON_LEAVE / OFF / UPCOMING; the
/// numbers are null on a day with no sent report.
class DrTrendDay {
  const DrTrendDay({
    required this.date,
    required this.status,
    this.jobsCreated,
    this.jobsCompleted,
    this.mailNeeded,
    this.notReplied,
    this.podMissing,
    this.lateToBilling,
    this.problems,
    this.rating,
    this.sentToBilling,
  });

  factory DrTrendDay.fromJava(Map<String, dynamic> m) => DrTrendDay(
        date: JsonRead.string(m['date']),
        status: JsonRead.stringOrNull(m['status'])?.toUpperCase() ?? 'OFF',
        jobsCreated: JsonRead.intOrNull(m['jobsCreated']),
        jobsCompleted: JsonRead.intOrNull(m['jobsCompleted']),
        mailNeeded: JsonRead.intOrNull(m['mailNeeded']),
        notReplied: JsonRead.intOrNull(m['notReplied']),
        podMissing: JsonRead.intOrNull(m['podMissing']),
        lateToBilling: JsonRead.intOrNull(m['lateToBilling']),
        problems: JsonRead.intOrNull(m['problems']),
        rating: JsonRead.stringOrNull(m['rating'])?.toUpperCase(),
        sentToBilling: JsonRead.intOrNull(m['sentToBilling']),
      );

  /// Null on a day whose saved report has no "sent to billing".
  final int? sentToBilling;

  final String date;
  final String status;
  final int? jobsCreated;
  final int? jobsCompleted;
  final int? mailNeeded;
  final int? notReplied;
  final int? podMissing;
  final int? lateToBilling;
  final int? problems;
  final String? rating;
}

Map<String, int> _counts(dynamic v) => {
      for (final e in JsonRead.map(v).entries) e.key.toUpperCase(): JsonRead.integer(e.value),
    };

/// `GET /api/daily-reports/trend` (`Trend`, owner 2026-11-18): one member's days over a week or month, from the saved
/// reports only. [days] oldest first.
class DrTrend {
  const DrTrend({
    required this.employeeId,
    required this.employeeName,
    required this.from,
    required this.to,
    required this.totals,
    this.days = const [],
    this.problemKinds = const {},
    this.problemPeople = const [],
    this.ratings = const {},
  });

  factory DrTrend.fromJava(Map<String, dynamic> m) => DrTrend(
        employeeId: JsonRead.integer(m['employeeId']),
        employeeName: JsonRead.string(m['employeeName']),
        from: JsonRead.string(m['from']),
        to: JsonRead.string(m['to']),
        totals: DrTrendTotals.fromJava(JsonRead.map(m['totals'])),
        days: JsonRead.listOfMaps(m['days']).map(DrTrendDay.fromJava).toList(),
        problemKinds: _counts(m['problemKinds']),
        problemPeople: JsonRead.listOfMaps(m['problemPeople']).map(DrNameCount.fromJava).toList(),
        ratings: _counts(m['ratings']),
      );

  final int employeeId;
  final String employeeName;
  final String from;
  final String to;
  final DrTrendTotals totals;
  final List<DrTrendDay> days;
  final Map<String, int> problemKinds;
  final List<DrNameCount> problemPeople;
  final Map<String, int> ratings;
}
