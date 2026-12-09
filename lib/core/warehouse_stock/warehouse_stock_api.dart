import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:maleva/core/network/api_failure.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

import 'warehouse_stock_entry.dart';

export 'warehouse_stock_entry.dart';

/// Who may open Warehouse Stock In: the backend's `warehouse-stock.role-ids` (100, 200, 300 CS; 400 operations;
/// 500, 600 port team / boarding; 700 warehouse; 2000 GM, owner 2026-12-09) and Super Admin (100); never a driver.
/// The server checks the same.
const Set<int> warehouseStockRoleIds = {100, 200, 300, 400, 500, 600, 700, 2000};

/// Photos per WR: the main one (printed on the label) and up to 9 more (owner 2026-11-27, ws1-06).
const int warehouseMaxPhotos = 10;

bool canOpenWarehouseStock({required int roleId, required bool isDriver}) =>
    !isDriver && warehouseStockRoleIds.contains(roleId);

/// A job to pick (Java `WarehouseStockRepository.JobOption`).
class WarehouseJob {
  const WarehouseJob({
    required this.saleOrderId,
    required this.jobNo,
    required this.customerName,
    required this.jobType,
    required this.portName,
    required this.berth,
    required this.fromShip,
    required this.forShip,
    required this.quantity,
    required this.weight,
    this.awbNo = '',
    this.blNo = '',
  });

  factory WarehouseJob.fromJava(Map<String, dynamic> m) => WarehouseJob(
        saleOrderId: JsonRead.integer(m['saleOrderId']),
        jobNo: JsonRead.string(m['jobNo']),
        customerName: JsonRead.string(m['customerName']),
        jobType: JsonRead.string(m['jobType']),
        portName: JsonRead.string(m['portName']),
        berth: JsonRead.string(m['berth']),
        fromShip: JsonRead.string(m['fromShip']),
        forShip: JsonRead.string(m['forShip']),
        quantity: JsonRead.string(m['quantity']),
        weight: JsonRead.string(m['weight']),
        awbNo: JsonRead.string(m['awbNo']),
        blNo: JsonRead.string(m['blNo']),
      );

  final int saleOrderId;
  final String jobNo;
  final String customerName;
  final String jobType;
  final String portName;
  final String berth;
  final String fromShip;
  final String forShip;
  final String quantity;
  final String weight;

  /// The job's air waybill no (SaleOrderMaster.AWBNo), owner 2026-11-26; empty when none.
  final String awbNo;

  /// The job's BL copy no (SaleOrderMaster.BLCopy), owner 2026-11-26; empty when none.
  final String blNo;
}

/// One stored item (Java `WarehouseStockService.Item`).
class WarehouseStockItem {
  const WarehouseStockItem({
    required this.id,
    required this.runningNo,
    required this.saleOrderId,
    required this.jobNo,
    required this.customerName,
    required this.jobType,
    required this.portName,
    required this.berth,
    required this.fromShip,
    required this.forShip,
    required this.jobQuantity,
    required this.weight,
    required this.pieces,
    required this.whereStored,
    required this.hasPhoto,
    required this.dateIn,
    required this.createdBy,
    required this.qrText,
    this.status = 'IN',
    this.piecesTotal = 1,
    this.piecesLeft = 1,
    this.outs = const [],
    this.inCharge = '',
    this.stockInBy = '',
    this.awbNo = '',
    this.blNo = '',
    this.photos = const [],
    this.receipt,
    this.cargo,
  });

  factory WarehouseStockItem.fromJava(Map<String, dynamic> m) => WarehouseStockItem(
        id: JsonRead.integer(m['id']),
        runningNo: JsonRead.string(m['runningNo']),
        saleOrderId: JsonRead.integer(m['saleOrderId']),
        jobNo: JsonRead.string(m['jobNo']),
        customerName: JsonRead.string(m['customerName']),
        jobType: JsonRead.string(m['jobType']),
        portName: JsonRead.string(m['portName']),
        berth: JsonRead.string(m['berth']),
        fromShip: JsonRead.string(m['fromShip']),
        forShip: JsonRead.string(m['forShip']),
        jobQuantity: JsonRead.string(m['jobQuantity']),
        weight: JsonRead.string(m['weight']),
        pieces: JsonRead.string(m['pieces']),
        whereStored: JsonRead.string(m['whereStored']),
        hasPhoto: JsonRead.boolean(m['hasPhoto']),
        dateIn: JsonRead.string(m['dateIn']),
        createdBy: JsonRead.string(m['createdBy']),
        qrText: JsonRead.string(m['qrText']),
        status: JsonRead.stringOrNull(m['status'])?.toUpperCase() ?? 'IN',
        piecesTotal: JsonRead.integer(m['piecesTotal'], fallback: 1),
        piecesLeft: JsonRead.integer(m['piecesLeft'], fallback: JsonRead.integer(m['piecesTotal'], fallback: 1)),
        outs: JsonRead.listOfMaps(m['outs']).map(WarehouseStockOut.fromJava).toList(),
        inCharge: JsonRead.string(m['inCharge']),
        stockInBy: JsonRead.string(m['stockInBy']),
        awbNo: JsonRead.string(m['awbNo']),
        blNo: JsonRead.string(m['blNo']),
        photos: m['photos'] is List
            ? [for (final p in m['photos'] as List) JsonRead.integer(p)].where((p) => p > 0).toList()
            : const [],
        receipt: WarehouseReceipt.fromJava(m['receipt']),
        cargo: WarehouseCargoRef.fromJava(m['cargo']),
      );

  final int id;

  /// `WR-2026-0001`, given by the server when saved.
  final String runningNo;
  final int saleOrderId;
  final String jobNo;
  final String customerName;
  final String jobType;
  final String portName;
  final String berth;
  final String fromShip;
  final String forShip;
  final String jobQuantity;
  final String weight;
  final String pieces;
  final String whereStored;
  final bool hasPhoto;

  /// yyyy-MM-dd (Malaysia date).
  final String dateIn;
  final String createdBy;
  final String qrText;

  /// `IN` | `PART_OUT` | `OUT` (stock out, ws1-02).
  final String status;
  final int piecesTotal;
  final int piecesLeft;

  /// Newest first. Only the detail, save, out and undo answers carry them; the list never does.
  final List<WarehouseStockOut> outs;

  /// The job's CS (Handled by), saved on the WR at stock in (ws1-05, owner 2026-11-26); empty on older WRs.
  final String inCharge;

  /// Full name of who did the stock in (ws1-05); empty before it.
  final String stockInBy;

  /// The job's AWB no and BL copy no, read live from the job (owner 2026-11-26); empty when none.
  final String awbNo;
  final String blNo;

  /// The extra photos' ids (ws1-06, owner 2026-11-27), oldest first; only in the detail. The main photo is [hasPhoto].
  final List<int> photos;

  /// How it came / what arrived, typed at stock in (ws1-08); only in the detail, null when nothing was typed.
  final WarehouseReceipt? receipt;

  /// Tracking no / shipper / marks and who linked the job (ws1-09); null when none.
  final WarehouseCargoRef? cargo;

  /// Saved before Customer Service knew whose cargo it is (ws1-09): no job yet, cannot go out until linked.
  bool get noJob => saleOrderId <= 0 && jobNo.trim().isEmpty;

  /// The job number, or "NO JOB YET" (as the server's label and QR say it).
  String get jobNoText => noJob ? 'NO JOB YET' : jobNo;

  /// All photos of the WR: the main one (when there is one) and the extra ones.
  int get photoCount => (hasPhoto ? 1 : 0) + photos.length;

  /// Who did the stock in, for the label: the full name, else the saved login.
  String get stockInByLabel => stockInBy.trim().isNotEmpty ? stockInBy.trim() : createdBy.trim();

  bool get isOut => status == warehouseStatusOut;
}

const String warehouseStatusIn = 'IN';
const String warehouseStatusPartOut = 'PART_OUT';
const String warehouseStatusOut = 'OUT';
const String warehouseStatusCancelled = 'CANCELLED';

/// One stock out of an item (Java `WarehouseStockService.Out`). Times are Malaysia local `yyyy-MM-ddTHH:mm:ss`.
class WarehouseStockOut {
  const WarehouseStockOut({
    required this.id,
    required this.outAt,
    required this.pieces,
    required this.reason,
    required this.shipOrTruck,
    required this.note,
    required this.hasPhoto,
    required this.byName,
    required this.undone,
    required this.undoneAt,
    required this.undoReason,
    required this.canUndo,
    this.deliveredTo = '',
  });

  factory WarehouseStockOut.fromJava(Map<String, dynamic> m) => WarehouseStockOut(
        id: JsonRead.integer(m['id']),
        outAt: JsonRead.string(m['outAt']),
        pieces: JsonRead.integer(m['pieces']),
        reason: JsonRead.string(m['reason']),
        shipOrTruck: JsonRead.string(m['shipOrTruck']),
        note: JsonRead.string(m['note']),
        hasPhoto: JsonRead.boolean(m['hasPhoto']),
        byName: JsonRead.string(m['byName']),
        undone: JsonRead.boolean(m['undone']),
        undoneAt: JsonRead.string(m['undoneAt']),
        undoReason: JsonRead.string(m['undoReason']),
        canUndo: JsonRead.boolean(m['canUndo']),
        deliveredTo: JsonRead.string(m['deliveredTo']),
      );

  final int id;
  final String outAt;
  final int pieces;

  /// The code: LOADED_SHIP | DELIVERED_TRUCK | RETURNED | DISPOSED.
  final String reason;
  final String shipOrTruck;
  final String note;
  final bool hasPhoto;
  final String byName;
  final bool undone;
  final String undoneAt;
  final String undoReason;

  /// The server's answer to "would Undo be accepted now" (latest open out, saved today in Malaysia).
  final bool canUndo;

  /// Delivered by truck: where it was delivered (the place list name; '' when none, ws1-04).
  final String deliveredTo;
}

/// An item answer plus the server's Message ("Stock out saved. WR-2026-0001: 2 of 5 left.").
class WarehouseStockResult {
  const WarehouseStockResult(this.item, this.message);

  final WarehouseStockItem item;
  final String message;
}

/// The Stored tab filter, sent as `status` (the server's default is IN_STORE = IN + PART_OUT).
enum WarehouseStockFilter {
  inStore('IN_STORE', 'In store'),
  partOut('PART_OUT', 'Part out'),
  out('OUT', 'Out'),
  all('ALL', 'All');

  const WarehouseStockFilter(this.query, this.label);

  final String query;
  final String label;
}

/// The list's query parameters for a search and a filter.
Map<String, dynamic> warehouseListQuery({String q = '', WarehouseStockFilter status = WarehouseStockFilter.inStore}) =>
    {if (q.trim().isNotEmpty) 'q': q.trim(), 'status': status.query};

/// The four reasons (`reason` codes), in the form's order, with the words the screen shows.
const List<(String, String)> warehouseOutReasons = [
  ('LOADED_SHIP', 'Loaded on ship'),
  ('DELIVERED_TRUCK', 'Delivered by truck'),
  ('RETURNED', 'Returned to customer'),
  ('DISPOSED', 'Disposed'),
];

String warehouseReasonLabel(String code) =>
    warehouseOutReasons.where((r) => r.$1 == code).map((r) => r.$2).firstOrNull ?? code;

/// The status chip's words: In store / Part out "2 of 5 left" / Out.
String warehouseStatusText(WarehouseStockItem item) => switch (item.status) {
      warehouseStatusCancelled => 'Cancelled',
      warehouseStatusOut => 'Out',
      warehouseStatusPartOut => 'Part out · ${item.piecesLeft} of ${item.piecesTotal} left',
      _ => 'In store',
    };

/// The warehouse home job search (owner 2026-11-17): the typed job number, trimmed, upper-case, at most 50 letters.
String warehouseCleanJobNo(String text) {
  final t = text.trim().toUpperCase();
  return t.length > 50 ? t.substring(0, 50) : t;
}

/// The job the picker takes by itself after Search / Enter (owner 2026-11-17): the one whose job number is exactly
/// what was typed, else the only job found; null when there is a choice to make.
WarehouseJob? warehouseJobToPick(List<WarehouseJob> found, String typed) {
  final t = warehouseCleanJobNo(typed);
  for (final j in found) {
    if (j.jobNo.trim().toUpperCase() == t) return j;
  }
  return found.length == 1 ? found.single : null;
}

/// The port list entry for the job's own port (its berth, else its port), ignoring case; '' when it is not listed.
String warehouseJobPortInList(WarehouseJob? job, List<String> ports) {
  if (job == null) return '';
  for (final wanted in [job.berth, job.portName]) {
    final w = wanted.trim().toUpperCase();
    if (w.isEmpty) continue;
    for (final p in ports) {
      if (p.trim().toUpperCase() == w) return p;
    }
  }
  return '';
}

/// The short port name on the label, as the server makes it: the text before the first '-' ("NORTHPORT- B10" → NORTHPORT).
String warehousePortLabel(String port) {
  final p = port.trim();
  final dash = p.indexOf('-');
  final short = dash > 0 ? p.substring(0, dash).trim() : p;
  return short.isEmpty ? p : short;
}

/// Only an item with pieces left can go out.
/// Cargo with no job yet cannot go out until Customer Service links the job (ws1-09; the server refuses it too).
bool warehouseCanStockOut(WarehouseStockItem item) =>
    !item.isOut && item.status != warehouseStatusCancelled && item.piecesLeft > 0 && !item.noJob;

// ------------------------------------------------------------------ edit + change log (ws1-03, owner 2026-11-17)

/// The warehouse home (Java `WarehouseDashboard.Board`, owner 2026-11-17).
class WarehouseBoard {
  const WarehouseBoard({
    required this.today,
    required this.ports,
    required this.inStoreItems,
    required this.inStorePieces,
    required this.cameInToday,
    required this.wentOutToday,
    required this.wentOutPiecesToday,
    required this.waitingLong,
    required this.missingStockIn,
    required this.shipsComing,
    required this.oldest,
    required this.activity,
    required this.missing,
    this.week = const [],
    this.agesFresh = 0,
    this.agesMiddle = 0,
    this.agesOld = 0,
    this.stored = const [],
  });

  factory WarehouseBoard.fromJava(Map<String, dynamic> m) {
    final n = JsonRead.map(m['numbers']);
    return WarehouseBoard(
      today: JsonRead.string(m['today']),
      ports: m['ports'] is List ? (m['ports'] as List).map((e) => '$e').toList() : const [],
      inStoreItems: JsonRead.integer(n['inStoreItems']),
      inStorePieces: JsonRead.integer(n['inStorePieces']),
      cameInToday: JsonRead.integer(n['cameInToday']),
      wentOutToday: JsonRead.integer(n['wentOutToday']),
      wentOutPiecesToday: JsonRead.integer(n['wentOutPiecesToday']),
      waitingLong: JsonRead.integer(n['waitingLong']),
      missingStockIn: JsonRead.integer(n['missingStockIn']),
      shipsComing: JsonRead.listOfMaps(m['shipsComing']).map(WarehouseBoardItem.fromJava).toList(),
      oldest: JsonRead.listOfMaps(m['oldest']).map(WarehouseBoardItem.fromJava).toList(),
      activity: JsonRead.listOfMaps(m['activity']).map(WarehouseBoardActivity.fromJava).toList(),
      missing: JsonRead.listOfMaps(m['missing']).map(WarehouseBoardMissing.fromJava).toList(),
      week: JsonRead.listOfMaps(m['week']).map(WarehouseBoardDay.fromJava).toList(),
      agesFresh: JsonRead.integer(JsonRead.map(m['ages'])['fresh']),
      agesMiddle: JsonRead.integer(JsonRead.map(m['ages'])['middle']),
      agesOld: JsonRead.integer(JsonRead.map(m['ages'])['old']),
      stored: JsonRead.listOfMaps(m['stored']).map(WarehouseBoardItem.fromJava).toList(),
    );
  }

  final String today;

  /// The person's ports (empty = all ports).
  final List<String> ports;
  final int inStoreItems;
  final int inStorePieces;
  final int cameInToday;
  final int wentOutToday;
  final int wentOutPiecesToday;
  final int waitingLong;
  final int missingStockIn;
  final List<WarehouseBoardItem> shipsComing;
  final List<WarehouseBoardItem> oldest;
  final List<WarehouseBoardActivity> activity;
  final List<WarehouseBoardMissing> missing;

  /// Version 2 (owner 2026-11-17): the last 7 days, oldest first (empty on an older backend).
  final List<WarehouseBoardDay> week;

  /// Cargo in store by age: up to 7 days, 8 to 30 days, over 30 days.
  final int agesFresh;
  final int agesMiddle;
  final int agesOld;

  /// Cargo in store, longest waiting first (50 at most).
  final List<WarehouseBoardItem> stored;
}

/// A port that has warehouse staff ("WESTPORT", 2 people).
class WarehouseTeamPort {
  const WarehouseTeamPort({required this.port, required this.people});

  factory WarehouseTeamPort.fromJava(Map<String, dynamic> m) =>
      WarehouseTeamPort(port: JsonRead.string(m['port']), people: JsonRead.integer(m['people']));

  final String port;
  final int people;
}

/// One day of the 7-day chart: stock ins and stock outs.
class WarehouseBoardDay {
  const WarehouseBoardDay({required this.day, required this.ins, required this.outs});

  factory WarehouseBoardDay.fromJava(Map<String, dynamic> m) => WarehouseBoardDay(
      day: JsonRead.string(m['day']), ins: JsonRead.integer(m['ins']), outs: JsonRead.integer(m['outs']));

  /// yyyy-MM-dd.
  final String day;
  final int ins;
  final int outs;
}

/// "Mon" for a yyyy-MM-dd day ('' when it cannot be read).
String warehouseWeekday(String day) {
  final d = DateTime.tryParse(day);
  if (d == null) return '';
  return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1];
}

/// Whole per cent of a part (0 when the whole is 0).
int warehousePercent(int part, int whole) => whole > 0 ? (part * 100 / whole).round() : 0;

class WarehouseBoardItem {
  const WarehouseBoardItem(
      {required this.id,
      required this.runningNo,
      required this.jobNo,
      required this.customerName,
      required this.whereStored,
      required this.days,
      required this.piecesLeft,
      required this.piecesTotal,
      required this.forShip,
      required this.shipDate,
      this.shipTime = ''});

  factory WarehouseBoardItem.fromJava(Map<String, dynamic> m) => WarehouseBoardItem(
        id: JsonRead.integer(m['id']),
        runningNo: JsonRead.string(m['runningNo']),
        jobNo: JsonRead.string(m['jobNo']),
        customerName: JsonRead.string(m['customerName']),
        whereStored: JsonRead.string(m['whereStored']),
        days: JsonRead.integer(m['days']),
        piecesLeft: JsonRead.integer(m['piecesLeft']),
        piecesTotal: JsonRead.integer(m['piecesTotal']),
        forShip: JsonRead.string(m['forShip']),
        shipDate: JsonRead.string(m['shipDate']),
        shipTime: JsonRead.string(m['shipTime']),
      );

  final int id;
  final String runningNo;
  final String jobNo;
  final String customerName;
  final String whereStored;
  final int days;
  final int piecesLeft;
  final int piecesTotal;
  final String forShip;
  final String shipDate;

  /// Berthing time HH:mm (Malaysia); '' when the job has none.
  final String shipTime;
}

class WarehouseBoardActivity {
  const WarehouseBoardActivity(
      {required this.kind,
      required this.time,
      required this.runningNo,
      required this.jobNo,
      required this.pieces,
      required this.text,
      required this.byName});

  factory WarehouseBoardActivity.fromJava(Map<String, dynamic> m) => WarehouseBoardActivity(
        kind: JsonRead.string(m['kind']),
        time: JsonRead.string(m['time']),
        runningNo: JsonRead.string(m['runningNo']),
        jobNo: JsonRead.string(m['jobNo']),
        pieces: JsonRead.integer(m['pieces']),
        text: JsonRead.string(m['text']),
        byName: JsonRead.string(m['byName']),
      );

  /// `IN` | `OUT`.
  final String kind;
  final String time;
  final String runningNo;
  final String jobNo;
  final int pieces;
  final String text;
  final String byName;
}

class WarehouseBoardMissing {
  const WarehouseBoardMissing(
      {required this.jobNo, required this.customerName, required this.portName, required this.vessel, required this.since});

  factory WarehouseBoardMissing.fromJava(Map<String, dynamic> m) => WarehouseBoardMissing(
        jobNo: JsonRead.string(m['jobNo']),
        customerName: JsonRead.string(m['customerName']),
        portName: JsonRead.string(m['portName']),
        vessel: JsonRead.string(m['vessel']),
        since: JsonRead.string(m['since']),
      );

  final String jobNo;
  final String customerName;
  final String portName;
  final String vessel;
  final String since;
}

/// "Westport" / "Westport, PTP" / "All ports".
String warehousePortsLabel(List<String> ports) => ports.isEmpty
    ? 'All ports'
    : ports.map((p) => p.isEmpty ? p : p[0] + p.substring(1).toLowerCase()).join(', ');

/// "Today", "Tomorrow", else "In 2 days" for a ship date relative to today (both yyyy-MM-dd).
String warehouseShipDayText(String date, String today) {
  final d = DateTime.tryParse(date);
  final t = DateTime.tryParse(today);
  if (d == null || t == null) return date;
  final diff = d.difference(t).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  return 'In $diff days';
}

/// The picked job's status on Stock In (Java `WarehouseJobStatus.JobStatus`, owner 2026-11-17).
class WarehouseJobStatus {
  const WarehouseJobStatus(
      {required this.statusName, required this.atWarehouse, required this.suggest, required this.canChange});

  factory WarehouseJobStatus.fromJava(Map<String, dynamic> m) => WarehouseJobStatus(
        statusName: JsonRead.string(m['statusName']),
        atWarehouse: JsonRead.boolean(m['atWarehouse']),
        suggest: JsonRead.boolean(m['suggest']),
        canChange: JsonRead.boolean(m['canChange']),
      );

  final String statusName;

  /// Already AT WAREHOUSE: nothing to change.
  final bool atWarehouse;

  /// Tick "change to AT WAREHOUSE" by itself (not there yet, not at a later step).
  final bool suggest;
  final bool canChange;
}

/// The job status part of the server's save message ("Job status changed to AT WAREHOUSE." or "The job status was NOT
/// changed: …"), or ''.
String warehouseStatusLine(String message) {
  final i = message.indexOf('Job status changed');
  if (i >= 0) return message.substring(i).trim();
  final j = message.indexOf('The job status was NOT');
  return j >= 0 ? message.substring(j).trim() : '';
}

/// Whether "change to AT WAREHOUSE" is ticked: the person's choice, else the server's suggestion.
bool warehouseMoveTicked(bool? choice, WarehouseJobStatus? status) =>
    status != null && status.canChange && (choice ?? status.suggest);

/// One logged change (Java `WarehouseStockEditService.Change`). A photo change carries no text values: [oldPhoto] /
/// [newPhoto] say a picture can be opened. Times are Malaysia local `yyyy-MM-ddTHH:mm:ss`.
class WarehouseStockChange {
  const WarehouseStockChange({
    required this.id,
    required this.stockId,
    required this.runningNo,
    required this.jobNo,
    required this.editNo,
    required this.action,
    required this.field,
    required this.fieldLabel,
    required this.oldValue,
    required this.newValue,
    required this.oldPhoto,
    required this.newPhoto,
    required this.reason,
    required this.changedAt,
    required this.byName,
  });

  factory WarehouseStockChange.fromJava(Map<String, dynamic> m) => WarehouseStockChange(
        id: JsonRead.integer(m['id']),
        stockId: JsonRead.integer(m['stockId']),
        runningNo: JsonRead.string(m['runningNo']),
        jobNo: JsonRead.string(m['jobNo']),
        editNo: JsonRead.integer(m['editNo']),
        action: JsonRead.string(m['action']),
        field: JsonRead.string(m['field']),
        fieldLabel: JsonRead.string(m['fieldLabel']),
        oldValue: JsonRead.string(m['oldValue']),
        newValue: JsonRead.string(m['newValue']),
        oldPhoto: JsonRead.boolean(m['oldPhoto']),
        newPhoto: JsonRead.boolean(m['newPhoto']),
        reason: JsonRead.string(m['reason']),
        changedAt: JsonRead.string(m['changedAt']),
        byName: JsonRead.string(m['byName']),
      );

  final int id;
  final int stockId;
  final String runningNo;
  final String jobNo;
  final int editNo;

  /// `EDIT` | `CANCEL`.
  final String action;

  /// `WHERE_STORED` | `PORT` | `PIECES` | `PIECES_COUNT` | `PHOTO` | `STATUS`.
  final String field;
  final String fieldLabel;
  final String oldValue;
  final String newValue;
  final bool oldPhoto;
  final bool newPhoto;
  final String reason;
  final String changedAt;
  final String byName;

  bool get isPhoto => field == 'PHOTO';
}

const String warehouseEditReasonNeeded = 'Type why you are changing it.';
const String warehouseCancelReasonNeeded = 'Type why this stock in is cancelled.';
const String warehouseNothingChanged = 'Nothing was changed.';
const String warehousePrintAgain = 'Print the label again: the QR holds the details.';

/// Edit is shown while the item is In store or Part out.
bool warehouseCanEdit(WarehouseStockItem item) =>
    item.status == warehouseStatusIn || item.status == warehouseStatusPartOut;

/// Pieces change only before any stock out (an In store item has no out that counts).
bool warehouseCanEditPieces(WarehouseStockItem item) =>
    item.status == warehouseStatusIn && !item.outs.any((o) => !o.undone);

/// Cancel (wrong job): In store, nothing went out, saved today in Malaysia ([today] yyyy-MM-dd).
bool warehouseCanCancel(WarehouseStockItem item, String today) => warehouseCanEditPieces(item) && item.dateIn == today;

/// Today in Malaysia (UTC+8) as yyyy-MM-dd.
String warehouseMalaysiaToday([DateTime? now]) {
  final t = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 8));
  return '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
}

bool _sameText(String a, String b) => a.trim().toUpperCase() == b.trim().toUpperCase();

/// What an edit would change, as the log will show it ("Where stored: Rack 3 → Area B, Rack 7"); empty = nothing.
List<String> warehouseEditChanges(WarehouseStockItem item,
    {required String whereStored,
    required String port,
    required String pieces,
    required String piecesCount,
    required bool newPhoto}) {
  final out = <String>[];
  final piecesOpen = warehouseCanEditPieces(item);
  final oldPort = item.berth.isNotEmpty ? item.berth : item.portName;
  if (!_sameText(item.whereStored, whereStored)) {
    out.add('Where stored: ${item.whereStored.isEmpty ? '—' : item.whereStored} → ${whereStored.trim()}');
  }
  if (port.isNotEmpty && !_sameText(oldPort, port)) out.add('Port: ${oldPort.isEmpty ? '—' : oldPort} → $port');
  if (piecesOpen && !_sameText(item.pieces, pieces)) {
    out.add('Pieces: ${item.pieces.isEmpty ? '—' : item.pieces} → ${pieces.trim().isEmpty ? '—' : pieces.trim()}');
  }
  if (piecesOpen && piecesCount.trim().isNotEmpty && int.tryParse(piecesCount.trim()) != item.piecesTotal) {
    out.add('Number of pieces: ${item.piecesTotal} → ${piecesCount.trim()}');
  }
  if (newPhoto) out.add('Photo: replaced');
  return out;
}

/// "Rack 3 → Rack 7" for a text change; a cancel reads "In store → Cancelled".
String warehouseChangeText(WarehouseStockChange c) {
  if (c.field == 'STATUS') return '${c.oldValue == warehouseStatusIn ? 'In store' : c.oldValue} → Cancelled';
  return '${c.oldValue.isEmpty ? '—' : c.oldValue} → ${c.newValue.isEmpty ? '—' : c.newValue}';
}

/// The changes of one item grouped per save (they share the edit number), newest first.
List<List<WarehouseStockChange>> warehouseChangeSaves(List<WarehouseStockChange> changes) {
  final groups = <List<WarehouseStockChange>>[];
  for (final c in changes) {
    if (groups.isNotEmpty && groups.last.first.stockId == c.stockId && groups.last.first.editNo == c.editNo) {
      groups.last.add(c);
    } else {
      groups.add([c]);
    }
  }
  return groups;
}

const String warehousePickReason =
    'Pick a reason: Loaded on ship, Delivered by truck, Returned to customer or Disposed.';
const String warehouseBadPieces = 'Pieces going out must be a whole number, 1 or more.';
const String warehouseUndoReasonNeeded = 'Type why this stock out is undone.';

/// Owner 2026-11-17: a photo is required for stock out too, like stock in (the server's words).
const String warehouseOutPhotoRequired = 'A photo of the cargo going out is required.';
const String warehouseBadPiecesCount = 'Number of pieces must be a whole number, 1 or more.';

/// What is wrong with the Stock out form before it is sent (the server's words), or null. [part] false = all left.
String? warehouseStockOutProblem(
    {required WarehouseStockItem item,
    required bool part,
    required String pieces,
    required String? reason,
    required bool hasPhoto,
    int? placeId}) {
  if (!warehouseCanStockOut(item)) return '${item.runningNo} is already out. Nothing is left to take out.';
  if (part) {
    final text = pieces.trim();
    final n = RegExp(r'^\d{1,9}$').hasMatch(text) ? int.parse(text) : 0;
    if (n < 1) return warehouseBadPieces;
    if (n > item.piecesLeft) {
      return 'Only ${item.piecesLeft} of ${item.piecesTotal} pieces are left. You cannot take out $n.';
    }
  }
  if (reason == null || reason.isEmpty) return warehousePickReason;
  if (warehouseNeedsPlace(reason) && placeId == null) return warehousePickPlace;
  if (!hasPhoto) return warehouseOutPhotoRequired;
  return null;
}

/// Owner 2026-11-17: Delivered by truck needs where it was delivered, from the place list.
bool warehouseNeedsPlace(String? reason) => reason == 'DELIVERED_TRUCK';
const warehousePickPlace = 'Delivered by truck: choose where it was delivered (Delivered to).';

/// One place of the place list (the sale order Origin / Destination list); [spellings] help the search.
class WarehousePlace {
  const WarehousePlace({required this.id, required this.name, this.spellings = const []});

  factory WarehousePlace.fromJava(Map<String, dynamic> m) => WarehousePlace(
        id: JsonRead.integer(m['id']),
        name: JsonRead.string(m['name']),
        spellings: JsonRead.listOfMaps(m['aliases']).map((a) => JsonRead.string(a['alias'])).where((s) => s.isNotEmpty).toList(),
      );

  final int id;
  final String name;
  final List<String> spellings;

  /// True when the typed text is in the name or one of its other spellings (case does not matter).
  bool matches(String text) {
    final t = text.trim().toLowerCase();
    return t.isEmpty || name.toLowerCase().contains(t) || spellings.any((s) => s.toLowerCase().contains(t));
  }
}

/// The stock-in "Number of pieces": empty is fine (the server works it out); else a whole number 1–100000.
String? warehousePiecesCountProblem(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  final n = RegExp(r'^\d{1,6}$').hasMatch(t) ? int.parse(t) : 0;
  return n >= 1 && n <= 100000 ? null : warehouseBadPiecesCount;
}

/// The number in the stock-in pieces text the server uses when "Number of pieces" is empty: the first number, else 1.
int warehousePiecesFromText(String text) {
  final match = RegExp(r'\d+').firstMatch(text);
  final n = match == null ? 0 : int.tryParse(match.group(0)!) ?? 0;
  return n >= 1 && n <= 2147483647 ? n : 1;
}

/// Now on the Malaysia clock (UTC+8, no daylight saving), as plain wall-clock fields.
DateTime warehouseMalaysiaNow([DateTime? now]) {
  final m = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 8));
  return DateTime(m.year, m.month, m.day, m.hour, m.minute);
}

/// A Malaysia wall-clock time as the server reads it: `2026-11-17T14:30`.
String warehouseOutAtText(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)}T${two(t.hour)}:${two(t.minute)}';
}

/// `2026-11-17T14:30:00` → `2026-11-17 14:30`.
String warehouseTimeText(String value) {
  final t = value.replaceFirst('T', ' ');
  return t.isEmpty ? '-' : (t.length > 16 ? t.substring(0, 16) : t);
}

/// "2 PKG / 45 KG": pieces (or the job's quantity) and weight, as the label shows them.
String warehouseCargoText(String pieces, String weight) {
  final p = pieces.trim();
  final w = weight.trim();
  if (p.isEmpty && w.isEmpty) return '';
  if (w.isEmpty) return p;
  if (p.isEmpty) return w;
  return '$p / $w';
}

/// Save is allowed only with a job, a port, where stored and a photo (owner 2026-11-17: no photo, no save; the port is
/// picked from the port list).
bool warehouseStockCanSave(
        {required WarehouseJob? job, required String port, required String whereStored, required bool hasPhoto}) =>
    warehouseStockMissing(job: job, port: port, whereStored: whereStored, hasPhoto: hasPhoto) == null;

const String warehousePickPort = 'Pick the port from the list.';

/// What is still missing before Save, in the order the form shows it; null when ready.
String? warehouseStockMissing(
    {required WarehouseJob? job, required String port, required String whereStored, required bool hasPhoto}) {
  if (job == null) return 'Pick a job number.';
  if (port.trim().isEmpty) return warehousePickPort;
  if (whereStored.trim().isEmpty) return 'Type where the cargo is stored.';
  if (!hasPhoto) return 'Take a photo of the cargo.';
  return null;
}

/// The server's set-up answers, put in plain words for the screen.
enum WarehouseStockSetup { ready, sqlNotRun, outSqlNotRun, switchedOff }

WarehouseStockSetup warehouseStockSetupOf(Object error) {
  final text = error.toString().toLowerCase();
  if (text.contains('ws1-02') || text.contains('stock out is not set up')) return WarehouseStockSetup.outSqlNotRun;
  if (text.contains('ws1-01') || text.contains('not set up yet')) return WarehouseStockSetup.sqlNotRun;
  if (text.contains('switched off')) return WarehouseStockSetup.switchedOff;
  return WarehouseStockSetup.ready;
}

/// The message a screen shows for a failed call: a set-up problem in plain words, else the server's own reason.
String warehouseStockErrorText(Object error) => switch (warehouseStockSetupOf(error)) {
      WarehouseStockSetup.sqlNotRun =>
        'Warehouse Stock In is not set up on the server yet. The SQL ws1-01 must be run first (db/warehouse/ws1-01-warehouse-stock.sql).',
      WarehouseStockSetup.outSqlNotRun =>
        'Stock out is not set up on the server yet. The SQL ws1-02 must be run first (db/warehouse/ws1-02-stock-out.sql).',
      WarehouseStockSetup.switchedOff => 'Warehouse Stock In is switched off on the server.',
      WarehouseStockSetup.ready => error.toString(),
    };

/// The photo's content type for the upload; the server takes only `image/*`.
DioMediaType warehousePhotoType(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.png')) return DioMediaType('image', 'png');
  if (lower.endsWith('.webp')) return DioMediaType('image', 'webp');
  if (lower.endsWith('.heic') || lower.endsWith('.heif')) return DioMediaType('image', 'heic');
  return DioMediaType('image', 'jpeg');
}

/// Warehouse Stock In on the shared Java `/api/warehouse-stock` the web page uses (backend change
/// `ws1-warehouse-stock-in`). The company comes from the sign-in; `companyRefId` is only a cross-check.
class WarehouseStockApi {
  WarehouseStockApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  static const _base = '/api/warehouse-stock';

  final Dio _dio;
  final int Function() _companyId;

  /// Photos and QR codes already fetched this session, by item id (both are fixed once saved).
  final Map<int, Uint8List> _photos = {};
  final Map<int, Uint8List> _extraPhotos = {};
  final Map<int, Uint8List> _qrs = {};
  final Map<int, Uint8List> _outPhotos = {};

  Map<String, dynamic> get _company => {'companyRefId': _companyId()};

  /// Jobs whose number, customer or ship contains [q] (2+ letters; 20 at most).
  Future<List<WarehouseJob>> jobs(String q) async => JsonRead.listOfMaps(
          await _send(() => _dio.get<dynamic>('$_base/jobs', queryParameters: {..._company, 'q': q.trim()})))
      .map(WarehouseJob.fromJava)
      .toList();

  /// The company's ports (Port Master names, e.g. "NORTHPORT- B10") for the Stock in port list (owner 2026-11-17).
  Future<List<String>> ports() async {
    final data = await _send(() => _dio.get<dynamic>('$_base/ports', queryParameters: _company));
    return (data is List ? data : const []).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();
  }

  /// Stored items, newest first (500 at most); [q] and [status] filter on the server. No `outs` in the list.
  Future<List<WarehouseStockItem>> list(
          {String q = '', WarehouseStockFilter status = WarehouseStockFilter.inStore}) async =>
      JsonRead.listOfMaps(await _send(() =>
              _dio.get<dynamic>(_base, queryParameters: {..._company, ...warehouseListQuery(q: q, status: status)})))
          .map(WarehouseStockItem.fromJava)
          .toList();

  Future<WarehouseStockItem> get(int id) async => WarehouseStockItem.fromJava(
      JsonRead.map(await _send(() => _dio.get<dynamic>('$_base/$id', queryParameters: _company))));

  /// The server's words of the last [save] ("Saved WR-… Job status changed to AT WAREHOUSE."), for the saved dialog.
  String lastSaveMessage = '';

  /// Saves one item with its photo (required); answers the saved item with its running number. [atWarehouse]: also
  /// move the job to AT WAREHOUSE (the sale order shows it; the server says in [lastSaveMessage] if it did).
  Future<WarehouseStockItem> save({
    required int saleOrderId,
    required String whereStored,
    String? pieces,
    String? piecesCount,
    String? port,
    bool atWarehouse = false,
    required File photo,
    List<File> extraPhotos = const [],
    Map<String, String> more = const {},
    Uint8List? signature,
  }) async {
    final form = FormData.fromMap({
      // saleOrderId 0 = no job yet (ws1-09, the draft sends noJob in [more])
      if (saleOrderId > 0) 'saleOrderId': '$saleOrderId',
      'whereStored': whereStored.trim(),
      if (atWarehouse) 'atWarehouse': 'true',
      if (port != null && port.trim().isNotEmpty) 'port': port.trim(),
      if (pieces != null && pieces.trim().isNotEmpty) 'pieces': pieces.trim(),
      if (piecesCount != null && piecesCount.trim().isNotEmpty) 'piecesCount': piecesCount.trim(),
      // the rest of the web form (how it came, what arrived, received, place, no-job clues; owner 2026-12-09)
      for (final e in more.entries)
        if (!const {'saleOrderId', 'whereStored', 'port', 'pieces', 'piecesCount'}.contains(e.key)) e.key: e.value,
      if (signature != null)
        'signature': MultipartFile.fromBytes(signature, filename: 'signature.png', contentType: DioMediaType('image', 'png')),
      'photo': await MultipartFile.fromFile(photo.path,
          filename: 'cargo${_extensionOf(photo.path)}', contentType: warehousePhotoType(photo.path)),
    });
    // more photos (ws1-06, owner 2026-11-27): one "photos" part each, after the main one
    for (final (i, extra) in extraPhotos.indexed) {
      form.files.add(MapEntry('photos', await MultipartFile.fromFile(extra.path,
          filename: 'cargo-${i + 2}${_extensionOf(extra.path)}', contentType: warehousePhotoType(extra.path))));
    }
    final result = await _result(() => _dio.post<dynamic>(_base,
        queryParameters: _company,
        data: form,
        options: Options(sendTimeout: const Duration(minutes: 2), receiveTimeout: const Duration(minutes: 2))));
    lastSaveMessage = result.message;
    return result.item;
  }

  /// The warehouse home (owner 2026-11-17): numbers and lists for the signed-in person's ports.
  /// [port] ("WESTPORT") shows one port (the admin's Warehouse tab); empty = the caller's own ports.
  Future<WarehouseBoard> dashboard({String port = ''}) async => WarehouseBoard.fromJava(JsonRead.map(await _send(() =>
      _dio.get<dynamic>('$_base/dashboard',
          queryParameters: {..._company, if (port.trim().isNotEmpty) 'port': port.trim().toUpperCase()}))));

  /// The ports that have warehouse staff, with how many people (owner 2026-11-17, the admin's Warehouse tab).
  Future<List<WarehouseTeamPort>> teamPorts() async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('$_base/team-ports', queryParameters: _company)))
          .map(WarehouseTeamPort.fromJava)
          .toList();

  /// One job's WR entries for the sale order (owner 2026-11-17); empty when none, or Warehouse Stock is off.
  Future<List<WarehouseStockItem>> byJob(int saleOrderId) async => JsonRead.listOfMaps(
          await _send(() => _dio.get<dynamic>('$_base/by-job/$saleOrderId', queryParameters: _company)))
      .map(WarehouseStockItem.fromJava)
      .toList();

  /// The picked job's status for Stock In (owner 2026-11-17).
  Future<WarehouseJobStatus> jobStatus(int saleOrderId) async => WarehouseJobStatus.fromJava(
      JsonRead.map(await _send(() => _dio.get<dynamic>('$_base/jobs/$saleOrderId/status', queryParameters: _company))));

  /// The form fields of a stock out, as sent (photo apart). Empty pieces = all left; empty outAt = now.
  static Map<String, String> outFields(
          {String pieces = '',
          required String reason,
          String shipOrTruck = '',
          String outAt = '',
          String note = '',
          int? placeId,
          String collectorName = '',
          String collectorIc = '',
          String collectorCompany = '',
          int? releaseOrderId}) =>
      {
        'pieces': pieces.trim(),
        'reason': reason,
        'shipOrTruck': shipOrTruck.trim(),
        'outAt': outAt.trim(),
        'note': note.trim(),
        if (placeId != null && warehouseNeedsPlace(reason)) 'placeId': '$placeId',
        // who collected it, for the Delivery Note (ws1-10): by truck or returned only
        if (warehouseNeedsCollector(reason) && collectorName.trim().isNotEmpty) 'collectorName': collectorName.trim(),
        if (warehouseNeedsCollector(reason) && collectorIc.trim().isNotEmpty) 'collectorIc': collectorIc.trim(),
        if (warehouseNeedsCollector(reason) && collectorCompany.trim().isNotEmpty)
          'collectorCompany': collectorCompany.trim(),
        if (releaseOrderId != null) 'releaseOrderId': '$releaseOrderId',
      };

  /// Our trucks' numbers for "How it came → Our truck" (GET trucks, owner 2026-12-07).
  Future<List<String>> trucks() async {
    final data = await _send(() => _dio.get<dynamic>('$_base/trucks', queryParameters: _company));
    return (data is List ? data : const []).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();
  }

  /// The storage places of the caller's ports (ws1-10); empty before ws1-10 or when none are set up.
  Future<List<WarehouseStoragePlace>> storagePlaces() async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('$_base/locations', queryParameters: _company)))
          .map(WarehouseStoragePlace.fromJava)
          .where((p) => p.id > 0 && p.code.isNotEmpty)
          .toList();

  /// The job's load-line pieces (sum of the sale order load quantities, ws1-10); null when it has none.
  Future<double?> expectedPieces(int saleOrderId) async {
    final m = JsonRead.map(await _send(() => _dio.get<dynamic>('$_base/expected',
        queryParameters: {..._company, 'saleOrderId': saleOrderId})));
    final e = m['expected'];
    return e == null ? null : JsonRead.number(e);
  }

  /// Customer Service's release orders for one WR (ws1-10), newest first.
  Future<List<WarehouseReleaseOrder>> releaseOrdersOf(int id) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('$_base/$id/release-orders', queryParameters: _company)))
          .map(WarehouseReleaseOrder.fromJava)
          .toList();

  /// The place list (GET /api/locations/options, the same list as the sale order Origin / Destination).
  Future<List<WarehousePlace>> places() async =>
      JsonRead.listOfMaps(JsonRead.map(await _send(() => _dio.get<dynamic>('/api/locations/options')))['places'])
          .map(WarehousePlace.fromJava)
          .where((p) => p.id > 0 && p.name.isNotEmpty)
          .toList();

  /// Takes pieces out of item [id] with its photo (required); answers the item with its outs and the server's message.
  /// [signature]: the collector's signature (PNG) for the Delivery Note (ws1-10).
  Future<WarehouseStockResult> stockOut(int id,
      {required Map<String, String> fields, required File photo, Uint8List? signature}) async {
    final form = FormData.fromMap({
      ...fields,
      'photo': await MultipartFile.fromFile(photo.path,
          filename: 'out${_extensionOf(photo.path)}', contentType: warehousePhotoType(photo.path)),
      if (signature != null && warehouseNeedsCollector(fields['reason']))
        'collectorSignature':
            MultipartFile.fromBytes(signature, filename: 'signature.png', contentType: DioMediaType('image', 'png')),
    });
    return _result(() => _dio.post<dynamic>('$_base/$id/out',
        queryParameters: _company,
        data: form,
        options: Options(sendTimeout: const Duration(minutes: 2), receiveTimeout: const Duration(minutes: 2))));
  }

  /// Undoes stock out [outId] (the server allows only the latest, the same Malaysia day); [reason] is required.
  Future<WarehouseStockResult> undoOut(int outId, String reason) => _result(
      () => _dio.post<dynamic>('$_base/outs/$outId/undo', queryParameters: _company, data: {'reason': reason.trim()}));

  Future<Uint8List> outPhoto(int outId) async => _outPhotos[outId] ??= await _bytes('$_base/outs/$outId/photo');

  Future<Uint8List> photo(int id) async => _photos[id] ??= await _bytes('$_base/$id/photo');

  /// One extra photo of WR [id] (ws1-06).
  Future<Uint8List> extraPhoto(int id, int photoId) async =>
      _extraPhotos[photoId] ??= await _bytes('$_base/$id/photos/$photoId');

  /// Adds more photos to a saved WR (ws1-06), 10 photos in all; answers the WR with its photo ids.
  Future<WarehouseStockResult> addPhotos(int id, List<File> files) async {
    final form = FormData();
    for (final (i, f) in files.indexed) {
      form.files.add(MapEntry('photos', await MultipartFile.fromFile(f.path,
          filename: 'cargo-more-${i + 1}${_extensionOf(f.path)}', contentType: warehousePhotoType(f.path))));
    }
    return _result(() => _dio.post<dynamic>('$_base/$id/photos',
        queryParameters: _company,
        data: form,
        options: Options(sendTimeout: const Duration(minutes: 2), receiveTimeout: const Duration(minutes: 2))));
  }

  Future<Uint8List> qr(int id) async => _qrs[id] ??= await _bytes('$_base/$id/qr');

  /// Edits item [id] (ws1-03): every field as now in the form, the reason (required) and a new photo if one was taken.
  /// [pieces] / [piecesCount] are sent only while pieces may change. The photo and QR are read again after it.
  Future<WarehouseStockResult> edit(int id,
      {required String whereStored,
      required String port,
      String? pieces,
      String? piecesCount,
      required String reason,
      File? photo}) async {
    final form = FormData.fromMap({
      'whereStored': whereStored.trim(),
      'port': port.trim(),
      if (pieces != null) 'pieces': pieces.trim(),
      if (piecesCount != null && piecesCount.trim().isNotEmpty) 'piecesCount': piecesCount.trim(),
      'reason': reason.trim(),
      if (photo != null)
        'photo': await MultipartFile.fromFile(photo.path,
            filename: 'cargo${_extensionOf(photo.path)}', contentType: warehousePhotoType(photo.path)),
    });
    final result = await _result(() => _dio.put<dynamic>('$_base/$id',
        queryParameters: _company,
        data: form,
        options: Options(sendTimeout: const Duration(minutes: 2), receiveTimeout: const Duration(minutes: 2))));
    _photos.remove(id);
    _qrs.remove(id);
    return result;
  }

  /// Cancels a stock in on the wrong job (the day it was saved, before any stock out); [reason] is required.
  Future<WarehouseStockResult> cancel(int id, String reason) => _result(
      () => _dio.post<dynamic>('$_base/$id/cancel', queryParameters: _company, data: {'reason': reason.trim()}));

  /// Item [id]'s change log, newest first.
  Future<List<WarehouseStockChange>> changes(int id) async =>
      JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>('$_base/$id/changes', queryParameters: _company)))
          .map(WarehouseStockChange.fromJava)
          .toList();

  /// The old or new photo of photo change [changeId].
  Future<Uint8List> changePhoto(int changeId, {required bool newOne}) =>
      _bytes('$_base/changes/$changeId/photo', extra: {'which': newOne ? 'new' : 'old'});

  static String _extensionOf(String path) {
    final dot = path.lastIndexOf('.');
    final ext = dot < 0 ? '' : path.substring(dot).toLowerCase();
    return ext.length > 1 && ext.length <= 5 ? ext : '.jpg';
  }

  Future<Uint8List> _bytes(String path, {Map<String, dynamic> extra = const {}}) async {
    try {
      final r = await _dio.get<List<int>>(path,
          queryParameters: {..._company, ...extra}, options: Options(responseType: ResponseType.bytes));
      final data = r.data;
      if (data == null || data.isEmpty) throw const ApiFailure('No picture');
      return Uint8List.fromList(data);
    } on DioException catch (e) {
      // a refusal comes as JSON: keep the server's message
      final body = e.response?.data;
      if (body is List<int>) {
        try {
          final decoded = jsonDecode(utf8.decode(body));
          throw JavaResponse.fromDio(DioException(
              requestOptions: e.requestOptions,
              response: Response(requestOptions: e.requestOptions, statusCode: e.response?.statusCode, data: decoded)));
        } on FormatException {
          // not JSON: the plain failure below
        }
      }
      throw JavaResponse.fromDio(e);
    }
  }

  Future<WarehouseStockResult> _result(Future<Response<dynamic>> Function() call) async {
    try {
      final body = (await call()).data;
      final data = JavaResponse.data(body);
      final message = body is Map ? JsonRead.string(body['Message']) : '';
      return WarehouseStockResult(WarehouseStockItem.fromJava(JsonRead.map(data)), message);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
