import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// One request (Java `PurchaseRequestRepository.Header`): the list row and the top of the detail.
class PurchaseRequest {
  const PurchaseRequest({
    required this.id,
    required this.number,
    required this.requesterRefId,
    required this.requesterName,
    required this.department,
    required this.requestFor,
    required this.jobOrderNo,
    required this.category,
    required this.urgent,
    required this.estimatedAmount,
    required this.reason,
    required this.status,
    required this.requestedAt,
    required this.reviewedBy,
    required this.reviewedAt,
    required this.reviewNote,
    required this.approvedAmount,
    required this.actualAmount,
    required this.supplierName,
    required this.billNo,
    required this.boughtNote,
    required this.selectedSupplier,
    required this.finalAmount,
    required this.poNo,
    required this.closedBy,
    required this.closedAt,
    required this.closeNote,
    required this.over,
    required this.lineCount,
    required this.firstItem,
  });

  factory PurchaseRequest.fromJava(Map<String, dynamic> m) => PurchaseRequest(
        id: JsonRead.integer(m['id']),
        number: JsonRead.string(m['number']),
        requesterRefId: JsonRead.integer(m['requesterRefId']),
        requesterName: JsonRead.stringOrNull(m['requesterName']) ?? 'Employee ${JsonRead.integer(m['requesterRefId'])}',
        department: JsonRead.stringOrNull(m['department']),
        requestFor: JsonRead.stringOrNull(m['requestFor']),
        jobOrderNo: JsonRead.stringOrNull(m['jobOrderNo']),
        category: JsonRead.string(m['category']),
        urgent: JsonRead.boolean(m['urgent']),
        estimatedAmount: JsonRead.number(m['estimatedAmount']),
        reason: JsonRead.string(m['reason']),
        status: JsonRead.string(m['status']),
        requestedAt: JsonRead.date(m['requestedAt']),
        reviewedBy: JsonRead.stringOrNull(m['reviewedBy']),
        reviewedAt: JsonRead.date(m['reviewedAt']),
        reviewNote: JsonRead.stringOrNull(m['reviewNote']),
        approvedAmount: _money(m['approvedAmount']),
        actualAmount: _money(m['actualAmount']),
        supplierName: JsonRead.stringOrNull(m['supplierName']),
        billNo: JsonRead.stringOrNull(m['billNo']),
        boughtNote: JsonRead.stringOrNull(m['boughtNote']),
        selectedSupplier: JsonRead.stringOrNull(m['selectedSupplier']),
        finalAmount: _money(m['finalAmount']),
        poNo: JsonRead.stringOrNull(m['poNo']),
        closedBy: JsonRead.stringOrNull(m['closedBy']),
        closedAt: JsonRead.date(m['closedAt']),
        closeNote: JsonRead.stringOrNull(m['closeNote']),
        over: JsonRead.boolean(m['over']),
        lineCount: JsonRead.integer(m['lineCount']),
        firstItem: JsonRead.stringOrNull(m['firstItem']),
      );

  static double? _money(dynamic v) => v == null ? null : JsonRead.number(v);

  final int id;
  final String number;
  final int requesterRefId;
  final String requesterName;
  final String? department;
  final String? requestFor;
  final String? jobOrderNo;
  final String category;
  final bool urgent;
  final double estimatedAmount;
  final String reason;

  /// REQUESTED, APPROVED, REJECTED, BOUGHT, CLOSED or CANCELLED.
  final String status;
  final DateTime? requestedAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? reviewNote;
  final double? approvedAmount;
  final double? actualAmount;
  final String? supplierName;
  final String? billNo;
  final String? boughtNote;
  final String? selectedSupplier;
  final double? finalAmount;
  final String? poNo;
  final String? closedBy;
  final DateTime? closedAt;
  final String? closeNote;

  /// The bill is more than what was approved.
  final bool over;
  final int lineCount;
  final String? firstItem;
}

/// One item row of a request (Java `PurchaseRequestRepository.Line`).
class PurchaseRequestLine {
  const PurchaseRequestLine({
    required this.rowNo,
    required this.description,
    required this.quantity,
    required this.unit,
    required this.vendor,
    required this.unitPrice,
    required this.total,
  });

  factory PurchaseRequestLine.fromJava(Map<String, dynamic> m) => PurchaseRequestLine(
        rowNo: JsonRead.integer(m['rowNo']),
        description: JsonRead.string(m['description']),
        quantity: JsonRead.number(m['quantity']),
        unit: JsonRead.stringOrNull(m['unit']),
        vendor: JsonRead.stringOrNull(m['vendor']),
        unitPrice: JsonRead.number(m['unitPrice']),
        total: JsonRead.number(m['total']),
      );

  final int rowNo;
  final String description;
  final double quantity;
  final String? unit;
  final String? vendor;
  final double unitPrice;
  final double total;
}

/// A document of a request (Java `PurchaseRequestRepository.FileRow`); `kind` BILL is the bill added after buying.
class PurchaseRequestFile {
  const PurchaseRequestFile({required this.kind, required this.filePath, required this.fileName});

  factory PurchaseRequestFile.fromJava(Map<String, dynamic> m) => PurchaseRequestFile(
        kind: JsonRead.string(m['kind']),
        filePath: JsonRead.string(m['filePath']),
        fileName: JsonRead.stringOrNull(m['fileName']),
      );

  final String kind;
  final String filePath;
  final String? fileName;
}

/// One history line (Java `PurchaseRequestRepository.LogRow`).
class PurchaseRequestLog {
  const PurchaseRequestLog({required this.action, required this.byName, required this.at, required this.note});

  factory PurchaseRequestLog.fromJava(Map<String, dynamic> m) => PurchaseRequestLog(
        action: JsonRead.string(m['action']),
        byName: JsonRead.stringOrNull(m['byName']),
        at: JsonRead.date(m['at']),
        note: JsonRead.stringOrNull(m['note']),
      );

  final String action;
  final String? byName;
  final DateTime? at;
  final String? note;
}

/// One request with everything on it and what the signed-in person may do next (Java `PurchaseRequestService.Detail`).
class PurchaseRequestDetail {
  const PurchaseRequestDetail({
    required this.header,
    required this.lines,
    required this.files,
    required this.history,
    required this.mine,
    required this.canReview,
    required this.canCancel,
    required this.canAddBill,
    required this.canClose,
  });

  factory PurchaseRequestDetail.fromJava(Map<String, dynamic> m) => PurchaseRequestDetail(
        header: PurchaseRequest.fromJava(JsonRead.map(m['header'])),
        lines: JsonRead.listOfMaps(m['lines']).map(PurchaseRequestLine.fromJava).toList(),
        files: JsonRead.listOfMaps(m['files']).map(PurchaseRequestFile.fromJava).toList(),
        history: JsonRead.listOfMaps(m['history']).map(PurchaseRequestLog.fromJava).toList(),
        mine: JsonRead.boolean(m['mine']),
        canReview: JsonRead.boolean(m['canReview']),
        canCancel: JsonRead.boolean(m['canCancel']),
        canAddBill: JsonRead.boolean(m['canAddBill']),
        canClose: JsonRead.boolean(m['canClose']),
      );

  final PurchaseRequest header;
  final List<PurchaseRequestLine> lines;
  final List<PurchaseRequestFile> files;
  final List<PurchaseRequestLog> history;
  final bool mine;
  final bool canReview;
  final bool canCancel;
  final bool canAddBill;
  final bool canClose;
}

/// The list and the count per status (Java `PurchaseRequestService.Listing`).
class PurchaseRequestListing {
  const PurchaseRequestListing({required this.requests, required this.counts});

  final List<PurchaseRequest> requests;
  final Map<String, int> counts;
}

/// Who the signed-in person is on this page (Java `PurchaseRequestService.Me`).
class PurchaseRequestMe {
  const PurchaseRequestMe({
    required this.employeeName,
    required this.canSeeAll,
    required this.categories,
    this.departments = const [],
    this.myDepartment = '',
  });

  final String employeeName;

  /// A procurement person or the Super Admin: sees everyone's requests, approves and closes.
  final bool canSeeAll;
  final List<String> categories;

  /// The Department dropdown, and the one the person's main role works in (pre-selected on the form).
  final List<String> departments;
  final String myDepartment;
}

/// One item row while it is typed.
class PurchaseLineDraft {
  String description = '';
  String quantity = '1';
  String unit = 'pcs';
  String vendor = '';
  String unitPrice = '';
}

/// The form before it is sent (sections A to D of the paper form).
class PurchaseRequestDraft {
  String department = '';
  String requestFor = '';
  String jobOrderNo = '';
  String category = 'OTHER';
  bool urgent = false;
  String reason = '';
  final List<PurchaseLineDraft> lines = [PurchaseLineDraft()];

  /// The supporting documents: upload part name (quotation, specification, jobDocument, other) and the photo.
  final List<MapEntry<String, File>> files = [];
}

/// The procurement request form, from the shared Java `/api/purchase-requests` the web uses (openspec change
/// pr1-purchase-request). The server takes the company and the requester from the sign-in, keeps an employee to
/// their own requests, and lets only procurement people approve and close.
class PurchaseRequestApi {
  PurchaseRequestApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  static const _base = '/api/purchase-requests';
  static final _slow = Options(sendTimeout: const Duration(minutes: 3), receiveTimeout: const Duration(minutes: 3));

  final Dio _dio;
  final int Function() _companyId;

  Map<String, dynamic> get _company => {'companyRefId': _companyId()};

  Future<PurchaseRequestMe> me() async {
    final m = JsonRead.map(await _send(() => _dio.get<dynamic>('$_base/me')));
    final categories = m['categories'];
    final departments = m['departments'];
    return PurchaseRequestMe(
      employeeName: JsonRead.string(m['employeeName']),
      canSeeAll: JsonRead.boolean(m['canSeeAll']),
      categories: categories is List ? categories.map((c) => '$c').toList() : const ['OTHER'],
      departments: departments is List ? departments.map((d) => '$d').toList() : const [],
      myDepartment: JsonRead.string(m['myDepartment']),
    );
  }

  /// The Supplier Master names for the item's "Vendor / supplier" (the shared `/api/suppliers/combo` the PO form
  /// uses), sorted, no doubles. The field is optional, so a list that cannot be read is simply empty.
  Future<List<String>> suppliers() async {
    try {
      final body = (await _dio.get<dynamic>('/api/suppliers/combo', queryParameters: {'comid': _companyId(), 'type': ''})).data;
      final rows = body is Map ? (body['Data1'] ?? body['data1'] ?? body['data']) : body;
      return supplierNames(JsonRead.listOfMaps(rows));
    } on DioException {
      return const [];
    }
  }

  /// The name of each supplier row (`AccountName`, else `SupplierName`), trimmed, sorted, each once. Pure (tested).
  static List<String> supplierNames(List<Map<String, dynamic>> rows) {
    final seen = <String>{};
    final names = <String>[];
    for (final m in rows) {
      final account = JsonRead.string(JsonRead.field(m, 'AccountName')).trim();
      final name = account.isNotEmpty ? account : JsonRead.string(JsonRead.field(m, 'SupplierName')).trim();
      if (name.isNotEmpty && seen.add(name.toLowerCase())) names.add(name);
    }
    names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  /// `all` is for procurement people; the server refuses it to anyone else. `status` empty = every status.
  Future<PurchaseRequestListing> list({required bool all, String status = '', String q = ''}) async {
    final m = JsonRead.map(await _send(() => _dio.get<dynamic>(_base, queryParameters: {
          ..._company,
          'scope': all ? 'all' : 'mine',
          if (status.isNotEmpty) 'status': status,
          if (q.trim().isNotEmpty) 'q': q.trim(),
        })));
    final counts = <String, int>{};
    final raw = m['counts'];
    if (raw is Map) {
      raw.forEach((k, v) => counts['$k'] = JsonRead.integer(v));
    }
    return PurchaseRequestListing(
      requests: JsonRead.listOfMaps(m['requests']).map(PurchaseRequest.fromJava).toList(),
      counts: counts,
    );
  }

  Future<PurchaseRequestDetail> detail(int id) async => PurchaseRequestDetail.fromJava(
      JsonRead.map(await _send(() => _dio.get<dynamic>('$_base/$id', queryParameters: _company))));

  /// Sends the form and its documents in one call: all saved, or nothing.
  Future<PurchaseRequestDetail> create(PurchaseRequestDraft d) async {
    final form = FormData();
    form.fields.add(MapEntry(
        'form',
        jsonEncode({
          'department': d.department.trim(),
          'requestFor': d.requestFor.trim(),
          'jobOrderNo': d.jobOrderNo.trim(),
          'category': d.category,
          'urgent': d.urgent,
          'reason': d.reason.trim(),
          'lines': [
            for (final l in d.lines)
              {
                'description': l.description.trim(),
                'quantity': double.tryParse(l.quantity.trim()) ?? 0,
                'unit': l.unit.trim(),
                'vendor': l.vendor.trim(),
                'unitPrice': double.tryParse(l.unitPrice.replaceAll(',', '').trim()) ?? 0,
              }
          ],
        })));
    for (final f in d.files) {
      form.files.add(MapEntry(f.key, await MultipartFile.fromFile(f.value.path)));
    }
    return PurchaseRequestDetail.fromJava(JsonRead.map(
        await _send(() => _dio.post<dynamic>(_base, queryParameters: _company, data: form, options: _slow))));
  }

  /// The requester, after buying: the real amount and the bill photos (at least one).
  Future<void> bought(int id,
      {required double actualAmount, required String supplierName, required String billNo, required String note, required List<File> bills}) async {
    final form = FormData();
    form.fields.add(MapEntry(
        'form',
        jsonEncode({
          'actualAmount': actualAmount,
          'supplierName': supplierName.trim(),
          'billNo': billNo.trim(),
          'note': note.trim(),
        })));
    for (final bill in bills) {
      form.files.add(MapEntry('bill', await MultipartFile.fromFile(bill.path)));
    }
    await _send(() => _dio.post<dynamic>('$_base/$id/bought', queryParameters: _company, data: form, options: _slow));
  }

  Future<void> cancel(int id) => _put(id, 'cancel', const {});

  /// No amount = the estimate.
  Future<void> approve(int id, {double? approvedAmount, String note = ''}) =>
      _put(id, 'approve', {'approvedAmount': approvedAmount, 'note': note.trim()});

  Future<void> reject(int id, String reason) => _put(id, 'reject', {'note': reason.trim()});

  Future<void> sendBack(int id, String reason) => _put(id, 'send-back', {'note': reason.trim()});

  Future<void> close(int id, {required String selectedSupplier, double? finalAmount, required String poNo, required String note}) =>
      _put(id, 'close', {
        'selectedSupplier': selectedSupplier.trim(),
        'finalAmount': finalAmount,
        'poNo': poNo.trim(),
        'note': note.trim(),
      });

  Future<void> _put(int id, String action, Map<String, dynamic> body) =>
      _send(() => _dio.put<dynamic>('$_base/$id/$action', queryParameters: _company, data: body));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
