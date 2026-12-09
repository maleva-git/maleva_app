import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/models/shared/sale_edit_detail_model.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/past_dates.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/salesorderadd_state.dart';
import 'package:maleva/features/transaction/salesorder/add/bloc/save_review.dart';

const _t = '2026-12-04 09:00:00';
final _today = DateTime(2026, 12, 4, 10);

SaleEditDetailModel item(String name, {double qty = 1, double rate = 100}) =>
    SaleEditDetailModel(0, 0, 0, 7, 0, 0, qty, 0, 0, 0, 0, 0, rate, rate, qty * rate, 'C', name, '', 0, 0);

SalesOrderAddLoaded form({int editId = 0}) => SalesOrderAddLoaded(
      editId: editId,
      dtpSaleOrderdate: '2026-12-04',
      dtpOETAdate: _t,
      dtpOETBdate: _t,
      dtpOETDdate: _t,
      dtpLETAdate: _t,
      dtpLETBdate: _t,
      dtpLETDdate: _t,
      dtpFlightTimedate: _t,
      dtpPickUpdate: _t,
      dtpDeliverydate: _t,
      dtpWHEntrydate: _t,
      dtpWHExitdate: _t,
      dtpFW1date: _t,
      dtpFW2date: _t,
      dtpFW3date: _t,
    );

SalesOrderAddLoaded filled({int editId = 0}) => form(editId: editId).copyWith(
    custId: 5,
    txtCustomer: 'DAIKIN',
    jobTypeId: 2,
    txtJobType: 'IMPORT',
    statusId: 1,
    txtJobStatus: 'NEW',
    productViewList: [item('TRANSPORT', qty: 2, rate: 450)],
    totalAmount: 900);

ReviewRow row(SaveReview r, String section, String label) =>
    r.sections.firstWhere((s) => s.title == section).rows.firstWhere((x) => x.label == label);

/// Review before save (change sale-order-review-before-save): the job read back on one page, grouped like the web,
/// with what stops the save and what looks wrong marked, each pointing at its form box.
void main() {
  group('stops', () {
    test('customer, job type, status and no item line stop the save and point at their boxes', () {
      final r = buildSaveReview(form(), now: _today);
      expect(r.blocking.map((x) => x.label), ['Customer', 'Job type', 'Job status', 'Items']);
      expect(r.firstBlocking!.fieldId, 'search_customer');
      expect(r.blocking.last.fieldId, kItemsFieldId);
      expect(r.tabLevel(ReviewTab.job), ReviewLevel.missing);
    });

    test('a filled job has nothing that stops the save', () {
      final r = buildSaveReview(filled(), now: _today);
      expect(r.blocking, isEmpty);
      expect(r.firstBlocking, isNull);
      // a job type with no vessel legs (TR): nothing to check either
      final tr = filled().copyWith(visibleLoadingVessel: false, visibleOffVessel: false);
      expect(buildSaveReview(tr, now: _today).warnings, 0);
    });

    test('a past date on a new job stops the save (the web rule), not on a saved job', () {
      final past = filled().copyWith(checkBoxValuePickUp: true, dtpPickUpdate: '2026-12-01 08:00:00');
      final pickup = row(buildSaveReview(past, now: _today), 'Dates', 'Pickup');
      expect(pickup.blocks, isTrue);
      expect(pickup.note, kPastNote);
      expect(pickup.fieldId, 'dtpPickUpdate');
      expect(pickup.tabIndex, ReviewTab.address);

      final saved = filled(editId: 9).copyWith(checkBoxValuePickUp: true, dtpPickUpdate: '2026-12-01 08:00:00');
      expect(row(buildSaveReview(saved, now: _today), 'Dates', 'Pickup').level, ReviewLevel.ok);
    });

    test('a must-fill box of the job type stops a new job', () {
      final s = filled().copyWith(
          visibleOffVessel: true, visibleOPort: true, fieldPermission: {'txtOPort': true}, txtOffVessel: 'QINGDAO STAR');
      final r = buildSaveReview(s, now: _today, mustFill: {'O PORT'});
      final port = row(r, 'Route & ports', 'Off port');
      expect(port.blocks, isTrue);
      expect(port.fieldId, 'search_o_port');
      expect(port.note, 'Please select Off Port (O Port)');
      expect(r.tabLevel(ReviewTab.off), ReviewLevel.missing);
    });
  });

  group('warnings', () {
    test('delivery before pickup and ETD before ETA are marked but do not stop', () {
      final s = filled().copyWith(
        checkBoxValuePickUp: true, dtpPickUpdate: '2026-12-06 08:00:00',
        checkBoxValueDelivery: true, dtpDeliverydate: '2026-12-05 08:00:00',
        visibleOffVessel: true, visibleOETA: true, visibleOETD: true, txtOffVessel: 'QINGDAO STAR', txtOPort: 'PTP',
        checkBoxValueOETA: true, dtpOETAdate: '2026-12-06 09:00:00',
        checkBoxValueOETD: true, dtpOETDdate: '2026-12-05 20:00:00',
      );
      final r = buildSaveReview(s, now: _today);
      expect(row(r, 'Dates', 'Delivery').note, 'Before the pickup');
      expect(row(r, 'Dates', 'Off ETD').note, 'Before the ETA');
      expect(row(r, 'Dates', 'Off ETA').value, '06 Dec 2026 09:00');
      expect(r.blocking, isEmpty);
      expect(r.tabLevel(ReviewTab.off), ReviewLevel.warning);
    });

    test('a named vessel without an ETA asks for it; an empty optional box does not mark the tab', () {
      final s = filled().copyWith(visibleOffVessel: true, visibleOETA: true, txtOffVessel: 'QINGDAO STAR');
      final r = buildSaveReview(s, now: _today);
      expect(row(r, 'Dates', 'Off ETA').note, kNotFilled);
      expect(r.tabLevel(ReviewTab.off), ReviewLevel.ok);
    });

    test('a date more than a year ahead asks to check the year', () {
      final s = filled().copyWith(checkBoxValuePickUp: true, dtpPickUpdate: '2028-12-04 08:00:00');
      expect(row(buildSaveReview(s, now: _today), 'Dates', 'Pickup').note, startsWith('More than a year'));
    });

    test('an item line with rate 0 is "no price yet"; each line shows qty x rate', () {
      final s = filled().copyWith(productViewList: [item('TRANSPORT', qty: 2, rate: 450), item('SEAL', qty: 1, rate: 0)]);
      final r = buildSaveReview(s, now: _today);
      expect(row(r, 'Items & charges', 'TRANSPORT').value, '2 × 450.00 = 900.00');
      final seal = row(r, 'Items & charges', 'SEAL');
      expect(seal.note, 'No price yet (rate 0)');
      expect(seal.blocks, isFalse);
      expect(seal.fieldId, kItemsFieldId);
    });
  });

  group('read back', () {
    test('a new job says the server gives the number; a saved job shows its number', () {
      expect(row(buildSaveReview(filled().copyWith(txtJobNo: 'MY0026'), now: _today), 'Customer & job', 'Job no').value,
          'Given by the server when saved');
      expect(row(buildSaveReview(filled(editId: 3).copyWith(txtJobNo: 'MY0026'), now: _today), 'Customer & job', 'Job no')
          .value, 'MY0026');
    });

    test('sections the job type does not use are left off', () {
      final r = buildSaveReview(filled().copyWith(visibleLoadingVessel: false, visibleOffVessel: false,
          visibleFORWARDING: false, visibleZB: false), now: _today);
      expect(r.sections.map((s) => s.title), isNot(contains('Forwarding')));
      expect(r.sections.expand((s) => s.rows).any((x) => x.label.startsWith('Loading')), isFalse);
    });

    test('several pickup addresses show their first lines', () {
      final s = filled().copyWith(pickUpAddressList: ['ACME SDN BHD\nLOT 5', 'BETA\nJALAN 2']);
      expect(row(buildSaveReview(s, now: _today), 'Addresses', 'Pickup address').value, '2 addresses: ACME SDN BHD · BETA');
    });
  });

  group('changes on a saved job', () {
    test('a changed status shows the old value; an unchanged row is not marked', () {
      final opened = filled(editId: 9).copyWith(txtJobStatus: 'BOOKED');
      final now = opened.copyWith(txtJobStatus: 'DELIVERED');
      final r = buildSaveReview(now, now: _today, original: opened);
      final status = row(r, 'Customer & job', 'Job status');
      expect(status.changed, isTrue);
      expect(status.was, 'BOOKED');
      expect(row(r, 'Customer & job', 'Customer').changed, isFalse);
      expect(r.changes, 1);
    });

    test('a cleared remark is listed as Cleared; a new job has no change marks', () {
      final opened = filled(editId: 9).copyWith(txtRemarks: 'FRAGILE');
      final r = buildSaveReview(opened.copyWith(txtRemarks: ''), now: _today, original: opened);
      final remark = row(r, 'Customer & job', 'Remarks');
      expect(remark.value, 'Cleared');
      expect(remark.was, 'FRAGILE');

      final fresh = buildSaveReview(filled().copyWith(txtRemarks: 'X'), now: _today, original: filled());
      expect(fresh.changes, 0);
    });
  });

  group('past dates (the web rule)', () {
    test('by day: earlier today is allowed, yesterday is not; unticked and hidden legs are skipped', () {
      final s = form().copyWith(
        visibleLoadingVessel: true,
        checkBoxValueLETA: true, dtpLETAdate: '2026-12-03 23:00:00',
        checkBoxValuePickUp: true, dtpPickUpdate: '2026-12-04 01:00:00',
        visibleOffVessel: false, checkBoxValueOETA: true, dtpOETAdate: '2026-11-01 08:00:00',
        checkBoxValueDelivery: false, dtpDeliverydate: '2026-11-01 08:00:00',
      );
      final p = pastDateProblems(s, today: _today);
      expect(p.map((x) => x.fieldId), ['dtpLETAdate']);
      expect(p.single.message, 'Loading ETA 03.12.2026 is a past date. A new job cannot have a date before today.');
      expect(p.single.tabIndex, ReviewTab.loading);
    });

    test('a saved job is never checked', () {
      final s = form(editId: 4).copyWith(checkBoxValuePickUp: true, dtpPickUpdate: '2026-01-01 08:00:00');
      expect(pastDateProblems(s, today: _today), isEmpty);
    });
  });
}
