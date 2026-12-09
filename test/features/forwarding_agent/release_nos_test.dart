import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/rti/rti_api.dart';
import 'package:maleva/features/forwarding_agent/release_nos/release_nos_cubit.dart';

/// Release nos per FW job (owner 2026-11-02): read the Java page as it is, label rows, key rows.
void main() {
  final json = {
    'pending': 2,
    'cards': [
      {
        'fwJobId': 7, 'fwJobNo': 'FW2611-0005', 'day': '2026-11-02', 'truck': 'SP 7151', 'fromRti': true, 'source': 'RTI',
        'stopId': 101, 'place': 'WESTPORT', 'activityType': 'BREAK_SEAL', 'agentName': 'KUMAR', 'given': 1, 'total': 3,
        'rows': [
          {'jobId': 1, 'jobNo': 'MY001', 'customer': 'HELLMANN', 'leg': 1, 'formType': 'K8', 'releaseNo': '12345'},
          {'jobId': 1, 'jobNo': 'MY001', 'customer': 'HELLMANN', 'leg': 3, 'formType': 'K8', 'releaseNo': null},
          {'jobId': 2, 'jobNo': 'MY002', 'customer': 'PAC OCEAN', 'leg': 1, 'formType': 'K8'},
        ],
      },
    ],
  };

  test('reads the page, one card per FW job with its job rows', () {
    final page = ReleaseNosPage.fromJava(json);
    expect(page.pending, 2);
    final card = page.cards.single;
    expect(card.fwJobNo, 'FW2611-0005');
    expect(card.source, 'RTI');
    expect(card.stopId, 101);
    expect(card.allGiven, isFalse);
    expect(card.rows.map((r) => r.given), [true, false, false]);
  });

  test('a job with several K8 shows the leg; each row has its own key', () {
    final card = ReleaseNosPage.fromJava(json).cards.single;
    expect(releaseNoRowLabel(card.rows[1], card.rows), 'MY001  ·  K8 (leg 3)');
    expect(releaseNoRowLabel(card.rows[2], card.rows), 'MY002  ·  K8');
    expect(releaseRowKey(card, card.rows[0]), isNot(releaseRowKey(card, card.rows[1])));
  });

  test('the SMK no is shown next to the job no, or "No SMK yet"', () {
    expect(releaseNoRowSmk(const ReleaseNoRow(jobId: 1, leg: 1, smkNo: ' J25D11006879 ')), 'SMK J25D11006879');
    expect(releaseNoRowSmk(const ReleaseNoRow(jobId: 1, leg: 1)), 'No SMK yet');
    expect(releaseNoRowSmk(const ReleaseNoRow(jobId: 1, leg: 1, smkNo: '  ')), 'No SMK yet');
  });
}
