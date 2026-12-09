import 'package:maleva/core/session/app_session.dart';

import '../domain/entities/ir_report.dart';

/// What the signed-in user may do with incident reports.
///
/// Everyone sees every report and may file a new one. A report can be changed
/// by the person who filed it or by an admin (or the GM), and deleted by an admin (or the GM) only.
///
/// Enforced in the app: the Java /api/ir endpoints require a login and scope
/// rows to the company, but do not check these per-user rights, so this keeps
/// users from mistakes, not a caller who goes around the app.
class IrPermissions {
  const IrPermissions({
    this.canAdd = true,
    this.canEditAny = false,
    this.canDeleteAny = false,
    this.employeeId = 0,
    this.driverId = 0,
  });

  /// A driver login (driver app, owner 2026-12-04): files new reports and reads the ones that
  /// name them; no edit or delete. The server enforces the same (IrDriverAccess).
  factory IrPermissions.forDriver(int driverId) => IrPermissions(driverId: driverId);

  factory IrPermissions.forSession(AppSession session) {
    final isAdmin = adminRoleIds.contains(session.roleId);
    return IrPermissions(
      canEditAny: isAdmin,
      canDeleteAny: isAdmin,
      employeeId: session.employeeId,
    );
  }

  /// UserRoles SUPERADMIN (100), ADMIN (200) and GM (2000, owner 2026-12-04: edit any + delete like Admin).
  static const adminRoleIds = {100, 200, 2000};

  final bool canAdd;
  final bool canEditAny;
  final bool canDeleteAny;

  /// EmployeeMaster.Id of the user; 0 when there is none (a driver login).
  final int employeeId;

  /// DriverMaster id when the user is a driver login; 0 in the office app.
  final int driverId;

  bool get isDriver => driverId != 0;

  bool canEdit(IrReport report) =>
      canEditAny || (employeeId != 0 && report.reporterId == employeeId);

  bool canDelete(IrReport report) => canDeleteAny;

  /// Narrows these rights by a menu entry's PageAdd / PageEdit / PageDelete
  /// flags. Never widens them.
  IrPermissions limitedTo({required bool add, required bool edit, required bool delete}) {
    return IrPermissions(
      canAdd: canAdd && add,
      canEditAny: canEditAny && edit,
      canDeleteAny: canDeleteAny && delete,
      employeeId: edit ? employeeId : 0,
    );
  }
}
