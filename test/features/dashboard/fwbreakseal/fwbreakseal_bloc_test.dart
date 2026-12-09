import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/models/shared/employee_model.dart';
import 'package:maleva/core/utils/app_preferences.dart';
import 'package:maleva/features/dashboard/common_tabs/fwbreakseal/bloc/fwbreakseal_bloc.dart';
import 'package:maleva/features/dashboard/common_tabs/fwbreakseal/bloc/fwbreakseal_event.dart';
import 'package:maleva/features/dashboard/common_tabs/fwbreakseal/bloc/fwbreakseal_state.dart';
import 'package:maleva/features/dashboard/common_tabs/fwbreakseal/data/fwbreakseal_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// fw7 (owner 2026-11-18): one SMK no, one job, one release no — Forwarding Exit Update reads and gives the release no
/// by SMK no and never writes release nos on the job.
class _FakeRepo extends FWBreakSealRepository {
  final Map<String, String?> releases = {'J25D11005196': 'R-1'};
  final List<(String, String)> saved = [];
  final List<Map<String, dynamic>> forwarding = [];

  @override
  Future<List<Map<String, dynamic>>> fetchJobs(int type) async => [
        {'id': 7, 'cNumber': 1, 'forwardingSMKNo2': 'J25D11005196'},
      ];

  @override
  Future<List<EmployeeModel>> fetchEmployees() async => [];

  @override
  Future<Map<String, dynamic>> fetchSalesOrderDetails(int id, int cNumber) async =>
      // the job leg still holds an OLD release no: it must not be shown for the picked SMK no
      {'forwardingExitRef2': 'OLD-FROM-JOB', 'sealbreakbyRefid2': 0};

  @override
  Future<String?> releaseOf(String smkNo) async => releases[smkNo];

  @override
  Future<void> saveRelease(String smkNo, String releaseNo) async => saved.add((smkNo, releaseNo));

  @override
  Future<void> updateForwarding(int saleOrderId, Map<String, dynamic> fields) async => forwarding.add(fields);
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.init();
  });

  Future<(FWBreakSealBloc, _FakeRepo)> picked() async {
    final repo = _FakeRepo();
    final bloc = FWBreakSealBloc(repository: repo)..add(const FWBreakSealInitialised());
    await _settle();
    bloc.add(const FWBreakSealSmkSelected(smkType: 2, prediction: {'id': 7, 'cNumber': 1, 'forwardingSMKNo2': 'J25D11005196'}));
    await _settle();
    return (bloc, repo);
  }

  test('the release no shown is the one of the picked SMK no, not the job leg', () async {
    final (bloc, _) = await picked();
    expect(bloc.state.slot2.smkNo, 'J25D11005196');
    expect(bloc.state.slot2.exRef, 'R-1');
    await bloc.close();
  });

  test('saving gives only the changed release no by SMK no and never sends release nos to the job', () async {
    final (bloc, repo) = await picked();
    bloc.add(const FWBreakSealExRefChanged(smkType: 2, value: ' R-2 '));
    bloc.add(const FWBreakSealUpdateSubmitted());
    await _settle();
    expect(repo.saved, [('J25D11005196', 'R-2')]);
    expect(repo.forwarding.single.keys, isNot(contains('forwardingExitRef')));
    expect(repo.forwarding.single.keys.where((k) => k.startsWith('forwardingExitRef')), isEmpty);
    expect(bloc.state.screenStatus, FWScreenStatus.success);
    await bloc.close();
  });

  test('an unchanged release no is not saved again', () async {
    final (bloc, repo) = await picked();
    bloc.add(const FWBreakSealUpdateSubmitted());
    await _settle();
    expect(repo.saved, isEmpty);
    expect(repo.forwarding, hasLength(1));
    await bloc.close();
  });

  test('a release no cannot be removed here', () async {
    final (bloc, repo) = await picked();
    final statuses = <FWScreenStatus>[];
    final sub = bloc.stream.listen((s) => statuses.add(s.screenStatus));
    bloc.add(const FWBreakSealExRefChanged(smkType: 2, value: ''));
    bloc.add(const FWBreakSealUpdateSubmitted());
    await _settle();
    expect(statuses, contains(FWScreenStatus.failure));
    expect(repo.saved, isEmpty);
    expect(repo.forwarding, isEmpty);
    await sub.cancel();
    await bloc.close();
  });

  test('typing a different SMK no clears the release no of the old one', () async {
    final (bloc, _) = await picked();
    bloc.add(const FWBreakSealSmkChanged(smkType: 2, value: 'J25D1100'));
    await _settle();
    expect(bloc.state.slot2.exRef, '');
    await bloc.close();
  });
}
