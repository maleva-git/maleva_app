import 'package:maleva/core/utils/app_preferences.dart';

/// The dashboard a session opens, for manual login and for session restore alike.
///
/// The manual-login map (owner decision, clarification Q01): role 200 opens the
/// admin dashboard and an unmapped role the unauthorized page. The splash used
/// to send 200 to `/dashboard/subadmin` and unmapped roles to the admin
/// dashboard; that route now has no entry point.
///
/// The CEO (role 100 with permission id 1, change `ceo-analytics-dashboard`)
/// opens the CEO analytics dashboard; every other role 100 user keeps the
/// admin dashboard. The server checks the same rule on every CEO endpoint.
String dashboardRouteFor({required bool isDriver, required int roleId, required int permissionId}) {
  if (isDriver) return '/driver_dashboard';
  if (isCeo(roleId: roleId, permissionId: permissionId)) return '/dashboard/ceo';
  switch (roleId) {
    case 100: // SUPERADMIN
    case 200: // ADMIN
    case 400: // OPERATIONADMIN
      return '/dashboard/admin';
    case 800: // HR (owner 2026-11-27): own home with Driver / Truck Maintenance; "All HR tabs" opens the admin tabs
      return '/dashboard/hr';
    case 300: // CUSTOMERSERVICE (sales)
      return '/dashboard/sales';
    case 500: // BOARDINGOFFICER
    case 600: // BOARDINGOFFICERADMIN
      return '/dashboard/boarding';
    case 700: // WAREHOUSE (owner 2026-11-17, change ws1-warehouse-stock-in): Stock in + Stored cargo
      return '/dashboard/warehouse';
    case 900: // ACCOUNTS
    case 1100: // PAYABLE (change payable-desk-today; the web maps 1100 to its payable desk too)
      return '/dashboard/payable';
    case 1000: // TRANSPORTATION
      return '/dashboard/transport';
    case 1200: // RECEIVABLE
      return '/dashboard/receivable';
    case 1300: // MAINTENANCE
      return '/dashboard/maintenance';
    case 1400: // FORWARDING AGENT
      return '/dashboard/forwarding_agent';
    case 1500: // AIR FREIGHT
      return '/dashboard/air_freight';
    case 1700: // FORWARDING LEADER (owner 2026-11-03): the leader's overview + every forwarding team tab
      return '/dashboard/forwarding_leader';
    case 1800: // ZB ENTRY (owner 2026-12-03): the ZB form is web only; in the app, Truck & Driver Details
      return '/dashboard/zb_entry';
    case 1900: // PROCUREMENT (change pr1-purchase-request): the purchase requests are their whole desk
      return '/dashboard/procurement';
    case 2000: // GM (change gm-invoice-dashboard): the customer invoice dashboard
      return '/dashboard/gm';
    default:
      return '/unauthorized';
  }
}

/// Role 100 (SUPERADMIN) with permission id 1: the CEO.
bool isCeo({required int roleId, required int permissionId}) => roleId == 100 && permissionId == 1;

/// Whether the signed-in user is the CEO. Sale order today / month / year numbers are shown to the
/// CEO only (owner, 2026-10-22; change ceo-only-sale-order-numbers); the server refuses everyone else.
bool signedInIsCeo() => isCeo(roleId: AppPreferences.getRoleId(), permissionId: AppPreferences.getPermissionId());

/// Who may see sale order today / month / year numbers: the CEO and every Super Admin (role 100, owner 2026-11-18;
/// the CEO's only from 2026-10-22). Admin and other roles still do not; the server checks the same rule. The CEO
/// dashboard itself stays the CEO's only ([signedInIsCeo]).
bool canSeeSaleOrderNumbers({required int roleId}) => roleId == 100;

bool signedInSeesSaleOrderNumbers() => canSeeSaleOrderNumbers(roleId: AppPreferences.getRoleId());
