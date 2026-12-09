import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/purchase_request/purchase_request_api.dart';
import 'package:maleva/features/purchase_requests/purchase_request_text.dart';
import 'package:maleva/features/purchase_requests/push_route.dart';

void main() {
  PurchaseRequestDraft draft({String item = 'Safety net', String qty = '1', String price = '150', String reason = 'Old one is torn'}) {
    final d = PurchaseRequestDraft()
      ..reason = reason
      ..department = 'Boarding';
    d.lines.first
      ..description = item
      ..quantity = qty
      ..unitPrice = price;
    return d;
  }

  Map<String, dynamic> header({String status = 'APPROVED', int lines = 1}) => {
        'id': 12,
        'number': 'PRF-000012',
        'requesterRefId': 7,
        'requesterName': 'Ali',
        'category': 'SAFETY',
        'urgent': false,
        'estimatedAmount': 150,
        'reason': 'torn',
        'status': status,
        'requestedAt': '2026-11-12T10:15:00',
        'approvedAmount': 150.0,
        'over': false,
        'lineCount': lines,
        'firstItem': 'Safety net',
      };

  test('a complete form can be sent', () {
    expect(purchaseFormProblem(draft()), isNull);
  });

  test('every missing part is named', () {
    expect(purchaseFormProblem(draft(item: ' ')), contains('Item 1: please write'));
    expect(purchaseFormProblem(draft(qty: '0')), contains('Quantity'));
    expect(purchaseFormProblem(draft(price: '')), contains('Estimated unit price'));
    expect(purchaseFormProblem(draft(reason: '  ')), contains('why it is needed'));
    expect(purchaseFormProblem(draft()..department = ''), 'Please choose the department.');
    expect(purchaseFormProblem(PurchaseRequestDraft()..lines.clear()), contains('at least one item'));
  });

  test('totals are quantity times price to the sen', () {
    final d = draft(qty: '3', price: '49.995');
    expect(purchaseLineTotal(d.lines.first), 149.99);
    d.lines.add(PurchaseLineDraft()
      ..description = 'Rope'
      ..quantity = '2'
      ..unitPrice = '1,000');
    expect(purchaseGrandTotal(d.lines), 2149.99);
    expect(rm(1250), 'RM 1,250.00');
    expect(rm(null), 'RM 0.00');
  });

  test('the Java answer is read as it is', () {
    final r = PurchaseRequest.fromJava(header(lines: 3));
    expect(r.number, 'PRF-000012');
    expect(r.approvedAmount, 150);
    expect(r.actualAmount, isNull);
    expect(r.requestedAt, DateTime(2026, 11, 12, 10, 15));
    expect(purchaseItemsLabel(r), 'Safety net +2 more');
    expect(purchaseStatusLabel(r.status), 'Approved - to buy');
  });

  test('the next step follows what the server allows', () {
    PurchaseRequestDetail detail({bool canAddBill = false, bool canClose = false, String status = 'APPROVED'}) =>
        PurchaseRequestDetail.fromJava({'header': header(status: status), 'canAddBill': canAddBill, 'canClose': canClose});
    expect(purchaseNextStep(detail(canAddBill: true)), contains('add the bill'));
    expect(purchaseNextStep(detail()), contains('Waiting for the requester'));
    expect(purchaseNextStep(detail(status: 'BOUGHT', canClose: true)), contains('close or send it back'));
    expect(purchaseStep('BOUGHT'), 2);
    expect(purchaseStep('REJECTED'), -1);
  });

  test('a purchase request notice opens the purchase requests page', () {
    expect(purchaseRequestRouteForType('PURCHASE_REQUEST'), purchaseRequestsPath);
    expect(purchaseRequestRouteForType('LEAVE_APPLIED'), isNull);
    expect(procurementHomePath.startsWith('/dashboard/'), isTrue);
  });

  test('the supplier list is read from the Supplier Master rows and searched by name', () {
    final names = PurchaseRequestApi.supplierNames([
      {'Id': 3, 'AccountName': 'Tan Hardware Sdn Bhd'},
      {'Id': 1, 'AccountName': '', 'SupplierName': ' ABC Safety '},
      {'Id': 9, 'AccountName': 'abc safety'},
      {'Id': 4, 'AccountName': ' '},
    ]);
    expect(names, ['ABC Safety', 'Tan Hardware Sdn Bhd']);
    final all = ['ABC Safety', 'Safety First', 'Tan Hardware Sdn Bhd'];
    expect(purchaseSupplierMatches(all, 'saf'), ['Safety First', 'ABC Safety']);
    expect(purchaseSupplierMatches(all, ''), all);
    expect(purchaseSupplierMatches(all, 'zzz'), isEmpty);
  });

  test('pictures show inline, other files open outside', () {
    expect(purchaseFileIsImage('/Upload/1/PurchaseRequest/12/doc1/a.JPG'), isTrue);
    expect(purchaseFileIsImage('/Upload/1/PurchaseRequest/12/doc2/quote.pdf'), isFalse);
    expect(purchaseFileName('/storage/emulated/0/Download/quote.pdf'), 'quote.pdf');
    expect(purchaseFilesLeft(0), maxPurchaseFiles);
    expect(purchaseFilesLeft(6), 2);
    expect(purchaseFilesLeft(9), 0);
  });
}
