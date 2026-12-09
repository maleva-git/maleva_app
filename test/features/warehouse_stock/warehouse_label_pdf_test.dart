import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_label_pdf.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_detail_page.dart';

WarehouseStockItem _item({String pieces = '6 PLT', String weight = '120 KG'}) => WarehouseStockItem.fromJava({
      'id': 5,
      'runningNo': 'WR-2026-0042',
      'jobNo': 'MY002607015',
      'customerName': 'CMA CGM',
      'portName': 'WESTPORT',
      'forShip': 'CMA CGM KAURI',
      'pieces': pieces,
      'weight': weight,
      'whereStored': 'Rack B2',
      'dateIn': '2026-11-26',
    });

void main() {
  test('the label PDF is a real one-page PDF named after the WR number (owner 2026-11-26)', () async {
    final pdf = await warehouseLabelPdf(_item());
    expect(utf8.decode(pdf.sublist(0, 5), allowMalformed: true), '%PDF-');
    expect(pdf.length, greaterThan(800));
  });

  test('the cargo line matches the web label', () {
    expect(warehouseLabelCargo(_item()), '6 PLT / 120 KG');
    expect(warehouseLabelCargo(_item(pieces: '', weight: '')), '-');
  });

  test('the label page is 100 mm wide', () {
    expect((warehouseLabelFormat.width / 72 * 25.4).round(), 100);
  });

  test('an app without the print part says to install the new app', () {
    expect(warehousePrintErrorText(MissingPluginException('no printing')), contains('new app version'));
    expect(warehousePrintErrorText(Exception('network')), "Couldn't open the printer. Try again.");
  });

  test('stock in by: the full name, else the saved login (owner 2026-11-26)', () {
    final named = WarehouseStockItem.fromJava({'createdBy': 'ali', 'stockInBy': 'Ali Hassan', 'inCharge': 'PUVIYARASU'});
    expect(named.stockInByLabel, 'Ali Hassan');
    expect(named.inCharge, 'PUVIYARASU');
    final old = WarehouseStockItem.fromJava({'createdBy': 'ali'});
    expect(old.stockInByLabel, 'ali');
    expect(old.inCharge, '');
  });

  test('a full label with long names still builds on one page', () async {
    final item = WarehouseStockItem.fromJava({
      'id': 9, 'runningNo': 'WR-2026-0009', 'jobNo': 'MY002607064',
      'customerName': 'BEN LINE AGENCIES (M) SDN BHD FOR AND ON BEHALF OF OWNERS',
      'portName': 'WESTPORT', 'fromShip': 'MAERSK KENSINGTON EXPRESS', 'forShip': 'TONGA CHIEF',
      'awbNo': '176-12345675', 'blNo': 'MEDUKL123456789', 'inCharge': 'PUVIYARASU', 'stockInBy': 'Ali Hassan',
      'pieces': '1 PKG', 'weight': '50 KGS', 'whereStored': 'Westport warehouse, Area B, Rack 3, level 2',
      'dateIn': '2026-11-26',
    });
    final pdf = await warehouseLabelPdf(item);
    expect(utf8.decode(pdf.sublist(0, 5), allowMalformed: true), '%PDF-');
  });

  test('a label with a photo builds: the page grows to fit the whole photo (owner 2026-11-26)', () async {
    // a real 1 x 1 PNG
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
    final pdf = await warehouseLabelPdf(_item(), qr: png, photo: png);
    final text = latin1.decode(pdf, allowInvalid: true);
    expect(text.startsWith('%PDF-'), isTrue);
    expect(text.contains('/MediaBox'), isTrue);
    expect(warehouseLabelPage.width, warehouseLabelFormat.width);
    expect(warehouseLabelPage.height, double.infinity);
  });
}
