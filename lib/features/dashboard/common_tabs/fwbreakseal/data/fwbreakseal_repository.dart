import 'package:maleva/core/models/shared/employee_model.dart';
import 'package:get_it/get_it.dart';
import 'package:maleva/core/employee/employee_api.dart';
import 'package:maleva/core/di/injection.dart';
import 'package:maleva/core/rti/rti_api.dart';
import 'package:maleva/core/sale_order/sale_order_api.dart';

/// Forwarding break seal on the shared Java APIs: the job picker (`/job-numbers`, every bill type), the job (`/edit`),
/// the break seal officers (`PUT /{id}/forwarding`) and — fw7 (owner 2026-11-18, one SMK no = one release no) — the
/// release no read and saved by SMK no (`/api/forwarding-jobs/releases/by-smk`), never written on the job directly.
class FWBreakSealRepository {
  FWBreakSealRepository({SaleOrderApi? saleOrders, RtiApi? rti})
      : _saleOrderApi = saleOrders,
        _rtiApi = rti;

  final SaleOrderApi? _saleOrderApi;
  final RtiApi? _rtiApi;
  SaleOrderApi get _saleOrders => _saleOrderApi ?? sl<SaleOrderApi>();
  RtiApi get _rti => _rtiApi ?? sl<RtiApi>();

  /// `[{id, cNumber, forwardingSMKNo, forwardingSMKNo2, forwardingSMKNo3, ...}]`.
  Future<List<Map<String, dynamic>>> fetchJobs(int type) => _saleOrders.jobNumbers(type);

  /// The job's master with the Java names (`forwardingExitRef2`, `sealbreakbyRefid3`, ...).
  Future<Map<String, dynamic>> fetchSalesOrderDetails(int id, int cNumber) async =>
      (await _saleOrders.edit(id: id, saleOrderNo: cNumber)).master;

  /// The Operation employees, from the shared Java employee list.
  Future<List<EmployeeModel>> fetchEmployees() => GetIt.instance<EmployeeApi>().dropdown(type: 'Operation');

  /// fw7: the release no given for this SMK no (null = not given yet).
  Future<String?> releaseOf(String smkNo) async => (await _rti.releaseBySmk(smkNo)).releaseNo;

  /// fw7: gives the release no of one SMK no; nothing else on the job changes.
  Future<void> saveRelease(String smkNo, String releaseNo) => _rti.saveReleaseBySmk(smkNo, releaseNo);

  /// Only the given fields change; a null text or a 0 officer is left as it is.
  Future<void> updateForwarding(int saleOrderId, Map<String, dynamic> fields) =>
      _saleOrders.updateForwarding(saleOrderId, fields);
}
