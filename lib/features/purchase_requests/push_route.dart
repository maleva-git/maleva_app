/// Purchase requests on their own page, opened from the side menu by every employee (openspec change
/// pr1-purchase-request).
const String purchaseRequestsPath = '/purchase_requests';

/// The same page as the home of a procurement sign-in (role 1900). It starts with `/dashboard/` so a notice that
/// started the app opens after sign-in (see `installPendingPushRouteOpener`).
const String procurementHomePath = '/dashboard/procurement';

/// The bell and push kind of every purchase request notice (backend `PurchaseRequestService.BELL_KIND`).
const String purchaseRequestNoticeType = 'PURCHASE_REQUEST';

/// Where a push or notice of [type] opens; null when it is not a purchase request notice.
String? purchaseRequestRouteForType(String? type) => type == purchaseRequestNoticeType ? purchaseRequestsPath : null;
