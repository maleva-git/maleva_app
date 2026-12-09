import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// One item of the safety equipment form (Java `SafetyEquipmentRules.Item`).
class SafetyItem {
  const SafetyItem({required this.id, required this.sortNo, required this.itemName, this.expectedQty, this.expectedText});

  factory SafetyItem.fromJava(Map<String, dynamic> m) => SafetyItem(
        id: JsonRead.integer(m['id']),
        sortNo: JsonRead.integer(m['sortNo']),
        itemName: JsonRead.string(m['itemName']),
        expectedQty: JsonRead.intOrNull(m['expectedQty']),
        expectedText: JsonRead.stringOrNull(m['expectedText']),
      );

  final int id;
  final int sortNo;
  final String itemName;
  final int? expectedQty;
  final String? expectedText;
}

/// One sent form, as the list shows it (Java `SafetyEquipmentRepository.Header`).
class SafetyHandover {
  const SafetyHandover({
    required this.id,
    required this.number,
    required this.truckName,
    required this.status,
    required this.submittedAt,
    required this.reviewNote,
    required this.lines,
    required this.shortItems,
  });

  factory SafetyHandover.fromJava(Map<String, dynamic> m) => SafetyHandover(
        id: JsonRead.integer(m['id']),
        number: JsonRead.string(m['number']),
        truckName: JsonRead.stringOrNull(m['truckName']) ?? 'Truck ${JsonRead.integer(m['truckRefId'])}',
        status: JsonRead.string(m['status']),
        submittedAt: JsonRead.date(m['submittedAt']),
        reviewNote: JsonRead.stringOrNull(m['reviewNote']),
        lines: JsonRead.integer(m['lines']),
        shortItems: JsonRead.integer(m['shortItems']),
      );

  final int id;
  final String number;
  final String truckName;

  /// SUBMITTED, CONFIRMED or REDO.
  final String status;
  final DateTime? submittedAt;
  final String? reviewNote;
  final int lines;
  final int shortItems;
}

/// One line of a sent form (Java `SafetyEquipmentRepository.Line`).
class SafetyLine {
  const SafetyLine({required this.itemName, required this.units, this.serialNo, this.photoPath, required this.belowExpected});

  factory SafetyLine.fromJava(Map<String, dynamic> m) => SafetyLine(
        itemName: JsonRead.string(m['itemName']),
        units: JsonRead.integer(m['units']),
        serialNo: JsonRead.stringOrNull(m['serialNo']),
        photoPath: JsonRead.stringOrNull(m['photoPath']),
        belowExpected: JsonRead.boolean(m['belowExpected']),
      );

  final String itemName;
  final int units;
  final String? serialNo;
  final String? photoPath;
  final bool belowExpected;
}

/// What the driver answered for one item before sending.
class SafetyAnswer {
  SafetyAnswer(this.item);

  final SafetyItem item;
  int? units;
  String serialNo = '';
  File? photo;
}

/// The safety equipment handover, from the shared Java `/api/safety-equipment` the web uses (openspec change
/// se1-safety-equipment-handover). The server takes the lorry from the driver's record and keeps a driver to their own
/// forms; a sent form cannot be changed.
class SafetyEquipmentApi {
  SafetyEquipmentApi(this._dio, {required int Function() companyId}) : _companyId = companyId;

  final Dio _dio;
  final int Function() _companyId;

  Future<List<SafetyItem>> items() async => JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>(
          '/api/safety-equipment/items',
          queryParameters: {'companyRefId': _companyId()})))
      .map(SafetyItem.fromJava)
      .toList();

  /// The driver's own forms, newest first.
  Future<List<SafetyHandover>> myForms() async => JsonRead.listOfMaps(await _send(() => _dio.get<dynamic>(
          '/api/safety-equipment/handovers',
          queryParameters: {'companyRefId': _companyId()})))
      .map(SafetyHandover.fromJava)
      .toList();

  Future<List<SafetyLine>> lines(int id) async {
    final data = JsonRead.map(await _send(() => _dio.get<dynamic>('/api/safety-equipment/handovers/$id',
        queryParameters: {'companyRefId': _companyId()})));
    return JsonRead.listOfMaps(data['lines']).map(SafetyLine.fromJava).toList();
  }

  /// Sends the whole form with one photo per item (`photo_<itemId>`) in one call: all saved, or nothing.
  Future<void> submit(List<SafetyAnswer> answers, {required bool declarationsAccepted}) async {
    final form = FormData();
    form.fields.add(MapEntry(
        'form',
        jsonEncode({
          'declarationsAccepted': declarationsAccepted,
          'lines': [
            for (final a in answers)
              {'itemId': a.item.id, 'units': a.units, 'serialNo': a.serialNo.trim().isEmpty ? null : a.serialNo.trim()}
          ],
        })));
    for (final a in answers) {
      final photo = a.photo;
      if (photo != null && (a.units ?? 0) > 0) {
        form.files.add(MapEntry('photo_${a.item.id}',
            await MultipartFile.fromFile(photo.path, filename: 'item${a.item.id}.jpg')));
      }
    }
    await _send(() => _dio.post<dynamic>('/api/safety-equipment/handovers',
        queryParameters: {'companyRefId': _companyId()},
        data: form,
        options: Options(sendTimeout: const Duration(minutes: 3), receiveTimeout: const Duration(minutes: 3))));
  }

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      return JavaResponse.data((await call()).data);
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
