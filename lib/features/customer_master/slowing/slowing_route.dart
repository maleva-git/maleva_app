/// Where the Monday "booking less" notice opens (change `customer-slowing-warning`). The server's notice kind is
/// `CUSTOMER_SLOWING` and its link `/customers/slowing`, the same path as the web page.
const String customerSlowingPath = '/customers/slowing';
const String customerSlowingType = 'CUSTOMER_SLOWING';

String? customerSlowingRoute(String? type) => type == customerSlowingType ? customerSlowingPath : null;
