import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/warehouse_stock/warehouse_stock_api.dart';
import 'package:maleva/features/warehouse_stock/warehouse_stock_parts.dart';

void main() {
  test('the job card shows the AWB and BL copy numbers after the vessels (owner 2026-11-26)', () {
    final job = WarehouseJob.fromJava({
      'saleOrderId': 1, 'jobNo': 'MY002607064', 'customerName': 'BEN LINE AGENCIES (M) SDN BHD',
      'jobType': 'LAND TRANSPORT ONBOARD', 'portName': 'WESTPORT', 'berth': 'WESTPORT-B18', 'fromShip': '',
      'forShip': 'TONGA CHIEF', 'quantity': '1 PKG', 'weight': '50 KGS', 'awbNo': '176-12345675', 'blNo': 'BL-889',
    });
    final facts = warehouseFactsOfJob(job);
    expect(facts.map((f) => f.$1).toList(), [
      'Customer', 'Job type', 'Port', 'Offload vessel', 'Loading vessel', 'Air waybill (AWB) no', 'BL copy no',
      'Cargo / weight',
    ]);
    expect(facts[5].$2, '176-12345675');
    expect(facts[6].$2, 'BL-889');
  });

  test('an older backend without the numbers gives empty values; stored items leave the rows out', () {
    final job = WarehouseJob.fromJava({'jobNo': 'MY1'});
    expect(job.awbNo, '');
    expect(job.blNo, '');
    final itemFacts = warehouseJobFacts(
        customer: 'C', jobType: 'T', port: 'P', berth: '', fromShip: '', forShip: '', cargo: '1 PKG');
    expect(itemFacts.map((f) => f.$1), isNot(contains('BL copy no')));
  });
}
