import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/safety/safety_equipment_api.dart';
import 'package:maleva/features/dashboard/common_tabs/safetyequipment/safety_text.dart';

void main() {
  const t = SafetyText(false);
  const cone = SafetyItem(id: 2, sortNo: 2, itemName: 'Kon Keselamatan (Safety Cone)', expectedQty: 5, expectedText: '5');
  const belt = SafetyItem(id: 12, sortNo: 12, itemName: 'Cargo Belt');

  List<SafetyAnswer> answers({int? cones, bool photo = true}) {
    final a = SafetyAnswer(cone)..units = cones;
    if (photo) a.photo = File('cone.jpg');
    final b = SafetyAnswer(belt)..units = 0;
    return [a, b];
  }

  test('a complete form can be sent', () {
    expect(safetyFormProblem(answers(cones: 5), declarations: true, t: t), isNull);
  });

  test('units are needed, 0 means none and needs no photo', () {
    expect(safetyFormProblem(answers(), declarations: true, t: t), 'Kon Keselamatan: type how many units (0 if none).');
    expect(safetyFormProblem(answers(cones: 0, photo: false), declarations: true, t: t), isNull);
  });

  test('a photo is needed when units are above 0', () {
    expect(safetyFormProblem(answers(cones: 3, photo: false), declarations: true, t: t), 'Kon Keselamatan: take a photo.');
  });

  test('declarations must be ticked', () {
    expect(safetyFormProblem(answers(cones: 5), declarations: false, t: t), t.tickDeclarations);
  });

  test('short when fewer than expected; no expected = never short', () {
    expect(safetyIsShort(cone, 3), isTrue);
    expect(safetyIsShort(cone, 5), isFalse);
    expect(safetyIsShort(belt, 0), isFalse);
  });

  test('form JSON from the server is read', () {
    final h = SafetyHandover.fromJava({
      'id': 12, 'number': 'SE-000012', 'truckName': 'APL', 'truckRefId': 3, 'status': 'REDO',
      'submittedAt': '2026-11-06T14:05:00', 'reviewNote': 'cone photo blurred', 'lines': 13, 'shortItems': 1,
    });
    expect(h.number, 'SE-000012');
    expect(h.truckName, 'APL');
    expect(h.status, 'REDO');
    expect(h.reviewNote, 'cone photo blurred');
  });
}
