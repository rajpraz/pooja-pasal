/// Centralized route *paths* (not widget references) for the whole app.
/// Every page navigates by pushing/going to one of these strings — never by
/// importing another feature's page class directly. Resource-specific
/// pages take a stable ID path parameter rather than a whole object; see
/// `app_router.dart` for how each path parameter is read back out.
class RouteNames {
  RouteNames._();

  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const signup = '/signup';
  static const forgotPassword = '/forgot-password';
  static const otpLogin = '/otp-login';

  static const home = '/home';

  /// Full unfiltered product grid (Home's "View All"). Self-fetches via
  /// the API rather than receiving the list through the
  /// constructor.
  static const products = '/products';

  /// Debounced prefix search over the active product catalog — see the
  /// batch-2 report for the documented scale limitation of this
  /// implementation.
  static const search = '/search';

  /// Product detail is reached by ID; the page fetches the product itself
  /// via `productProvider(productId)` rather than receiving a whole
  /// `Product`/display-map through the constructor.
  static const productDetail = '/products/:productId';
  static String productDetailPath(String productId) => '/products/$productId';

  static const festivals = '/festivals';
  static const festivalCollection = '/festivals/:festival';
  static String festivalCollectionPath(String festival) =>
      '/festivals/${Uri.encodeComponent(festival)}';

  static const categories = '/categories';
  static const categoryProducts = '/categories/:category';
  static String categoryProductsPath(String category) =>
      '/categories/${Uri.encodeComponent(category)}';

  static const cart = '/cart';
  static const wishlist = '/wishlist';
  static const addresses = '/addresses';

  /// `price` is a plain scalar checkout-summary preview (the authoritative
  /// total is recomputed server-side in createOrder), so it travels as a
  /// query parameter rather than needing an entity of its own.
  static const checkout = '/checkout';
  static String checkoutPath(double price) => '/checkout?price=$price';

  /// eSewa's WebView checkout — pushed with `context.push<bool>(...)`, pops
  /// `true` once `verifyEsewaPayment` has independently confirmed payment,
  /// `false` on failure/cancel/back.
  static const esewaPayment = '/payments/esewa/:orderId';
  static String esewaPaymentPath(String orderId) => '/payments/esewa/$orderId';

  static const orders = '/orders';

  /// Order tracking IS the order-detail page in this app — there's no
  /// separate summary-only view, so one route covers both.
  static const orderTracking = '/orders/:orderId';
  static String orderTrackingPath(String orderId) => '/orders/$orderId';

  static const notifications = '/notifications';

  static const profile = '/profile';
  static const editProfile = '/profile/edit';
  static const helpSupport = '/help-support';

  /// Seller "products" and "orders" are tabs *within* the dashboard widget
  /// (local tab state, not separate pushed pages) — see
  /// seller_dashboard_page.dart — so there is one route for the dashboard
  /// itself. Adding/editing a product is a genuine separate page.
  static const sellerDashboard = '/seller/dashboard';
  static const referral = '/referral';
  static const pujaDates = '/puja-dates';
  static const buildThali = '/build-thali';
  static const sellerQuestions = '/seller/questions';
  static const sellerInsights = '/seller/insights';
  static const pandits = '/pandits';
  static String panditsFor(String occasion) => '/pandits?occasion=$occasion';
  static const myBookings = '/bookings';
  static const sellerServices = '/seller/services';
  static const points = '/points';
  static const bulkOrders = '/bulk-orders';
  static const pujaGuide = '/puja-guide/:occasionId';
  static String pujaGuidePath(String occasionId) => '/puja-guide/$occasionId';
  static const adminBulkRequests = '/admin/bulk-requests';
  static const adminFunnel = '/admin/funnel';
  static const sellerProductNew = '/seller/products/new';
  static const sellerProductImport = '/seller/products/import';
  static const sellerProductEdit = '/seller/products/:productId/edit';
  static String sellerProductEditPath(String productId) =>
      '/seller/products/$productId/edit';

  static const adminDashboard = '/admin/dashboard';
  static const adminMore = '/admin/more';

  static const adminSellers = '/admin/sellers';
  static const adminSellerDetail = '/admin/sellers/:uid';
  static String adminSellerDetailPath(String uid) => '/admin/sellers/$uid';

  static const adminCategories = '/admin/categories';

  static const adminProducts = '/admin/products';

  static const adminOrders = '/admin/orders';
  static const adminOrderDetail = '/admin/orders/:orderId';
  static String adminOrderDetailPath(String orderId) =>
      '/admin/orders/$orderId';

  static const adminUsers = '/admin/users';
  static const adminUserDetail = '/admin/users/:uid';
  static String adminUserDetailPath(String uid) => '/admin/users/$uid';

  static const adminReviews = '/admin/reviews';

  /// A shop's public storefront (profile, kits, products) by seller id.
  static const shop = '/shops/:sellerId';
  static String shopPath(String sellerId) => '/shops/$sellerId';

  /// Ritual samagri checklists; detail lets the buyer untick what they
  /// already have before adding the rest to the cart.
  static const planner = '/planner';
  static const plannerOccasion = '/planner/:occasionId';
  static String plannerPath(String occasionId) => '/planner/$occasionId';

  static const kits = '/kits';
  static const kitDetail = '/kits/:kitId';
  static String kitDetailPath(String kitId) => '/kits/$kitId';

  static const sellerKits = '/seller/kits';
  static const sellerKitNew = '/seller/kits/new';
  static const sellerKitEdit = '/seller/kits/:kitId/edit';
  static String sellerKitEditPath(String kitId) => '/seller/kits/$kitId/edit';
  static const sellerShopProfile = '/seller/shop';

  /// The shop's business tools and the admin's side of payouts.
  static const calendar = '/calendar';
  static const repeatOrders = '/repeat-orders';
  static const newRepeatOrder = '/repeat-orders/new';
  static const sellerReports = '/seller/reports';
  static const adminCalendar = '/admin/calendar';

  static const sellerCoupons = '/seller/coupons';
  static const sellerCounterSales = '/seller/counter-sales';
  static const sellerSettlement = '/seller/payouts';
  static const adminSettlements = '/admin/settlements';
  static const adminSettlement = '/admin/settlements/:sellerId';
  static String adminSettlementPath(String sellerId) =>
      '/admin/settlements/$sellerId';
  static const adminFestivals = '/admin/festivals';
  static const adminCampaign = '/admin/campaign';

  static const adminStorefront = '/admin/storefront';
}
