import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/features/auth/presentation/dashboard_routes.dart';

/// Owner 2026-11-18: sale order today / month / year numbers for the CEO and every Super Admin; the CEO dashboard
/// stays the CEO's only.
void main() {
  test('CEO and Super Admin see sale order numbers; Admin and others do not', () {
    expect(canSeeSaleOrderNumbers(roleId: 100), isTrue);
    expect(canSeeSaleOrderNumbers(roleId: 200), isFalse);
    expect(canSeeSaleOrderNumbers(roleId: 300), isFalse);
    expect(canSeeSaleOrderNumbers(roleId: 0), isFalse);
  });

  test('the CEO dashboard stays the CEO only (role 100 + permission 1)', () {
    expect(isCeo(roleId: 100, permissionId: 1), isTrue);
    expect(isCeo(roleId: 100, permissionId: 0), isFalse);
    expect(dashboardRouteFor(isDriver: false, roleId: 100, permissionId: 0), '/dashboard/admin');
    expect(dashboardRouteFor(isDriver: false, roleId: 100, permissionId: 1), '/dashboard/ceo');
  });
}
