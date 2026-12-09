import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/rti/rti_api.dart';
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/view/release_no_sheet.dart';
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/view/release_proof_sheet.dart';
import 'package:mocktail/mocktail.dart';

class _Api extends Mock implements RtiApi {}

const _job = StopJob(jobId: 2123, jobNo: 'J25210102123', leg: 2, formType: 'K8', smkNo: 'SMK-B222', proofFiles: 2);

void main() {
  test('reads the proof count and the file', () {
    expect(StopJob.fromJava({'jobId': 1, 'leg': 1, 'proofFiles': 3}).proofFiles, 3);
    expect(StopJob.fromJava({'jobId': 1, 'leg': 1}).proofFiles, 0);
    final f = ReleaseProof.fromJava({'fileName': 'release.pdf', 'path': '/Upload/6/ReleaseProof/2123/SMK SMK-B222/release.pdf', 'contentType': 'application/pdf'});
    expect(f.isPdf, isTrue);
  });

  testWidgets('the proof sheet offers camera, photos and file, and lists the files', (tester) async {
    final api = _Api();
    when(() => api.releaseFiles(5, 2123, 2, fwJob: false)).thenAnswer((_) async => const [
          ReleaseProof(fileName: 'release.pdf', path: '/Upload/6/ReleaseProof/2123/SMK SMK-B222/release.pdf', contentType: 'application/pdf'),
        ]);
    when(() => api.fileUrl(any())).thenAnswer((i) => 'https://x${i.positionalArguments.first}');
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ReleaseProofSheet(stopId: 5, job: _job, label: 'SMK SMK-B222 · K8 (leg 2)', api: api))));
    await tester.pumpAndSettle();
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('File / PDF'), findsOneWidget);
    expect(find.text('release.pdf'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each release no row has its photo / PDF button with the count', (tester) async {
    final api = _Api();
    when(() => api.stopJobs(5)).thenAnswer((_) async => const [
          _job,
          StopJob(jobId: 2123, jobNo: 'J25210102123', leg: 1, formType: 'K8', smkNo: 'SMK-A111'),
        ]);
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ReleaseNoSheet(stopId: 5, title: 'RTI1', api: api))));
    await tester.pumpAndSettle();
    expect(find.text('Proof · 2 files'), findsOneWidget);
    expect(find.text('Add photo / PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
