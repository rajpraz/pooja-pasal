import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_guards.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/features/addresses/presentation/pages/addresses_page.dart';
import 'package:pooja_pasal/features/admin/campaigns/festival_campaign_page.dart';
import 'package:pooja_pasal/features/admin/categories/presentation/pages/admin_categories_page.dart';
import 'package:pooja_pasal/features/admin/dashboard/presentation/pages/admin_dashboard_page.dart';
import 'package:pooja_pasal/features/admin/funnel/admin_funnel_page.dart';
import 'package:pooja_pasal/features/admin/more/admin_more_page.dart';
import 'package:pooja_pasal/features/admin/orders/presentation/pages/admin_order_detail_page.dart';
import 'package:pooja_pasal/features/admin/orders/presentation/pages/admin_orders_page.dart';
import 'package:pooja_pasal/features/admin/products/presentation/pages/admin_products_page.dart';
import 'package:pooja_pasal/features/admin/products/presentation/providers/admin_product_filter_provider.dart';
import 'package:pooja_pasal/features/admin/reviews/presentation/pages/admin_reviews_page.dart';
import 'package:pooja_pasal/features/admin/sellers/presentation/pages/admin_seller_detail_page.dart';
import 'package:pooja_pasal/features/admin/sellers/presentation/pages/admin_sellers_page.dart';
import 'package:pooja_pasal/features/admin/shared/admin_bottom_nav.dart';
import 'package:pooja_pasal/features/admin/storefront/presentation/pages/admin_festivals_page.dart';
import 'package:pooja_pasal/features/admin/storefront/presentation/pages/admin_storefront_page.dart';
import 'package:pooja_pasal/features/admin/users/presentation/pages/admin_user_detail_page.dart';
import 'package:pooja_pasal/features/admin/users/presentation/pages/admin_users_page.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/login_page.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/onboarding_page.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/otp_login_page.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/signup_page.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/splash_page.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/bulk/bulk_pages.dart';
import 'package:pooja_pasal/features/business/presentation/pages/admin_settlement_detail_page.dart';
import 'package:pooja_pasal/features/business/presentation/pages/admin_settlements_page.dart';
import 'package:pooja_pasal/features/business/presentation/pages/counter_sales_page.dart';
import 'package:pooja_pasal/features/business/presentation/pages/sales_report_page.dart';
import 'package:pooja_pasal/features/business/presentation/pages/seller_coupons_page.dart';
import 'package:pooja_pasal/features/business/presentation/pages/seller_settlement_page.dart';
import 'package:pooja_pasal/features/calendar/admin_calendar_page.dart';
import 'package:pooja_pasal/features/calendar/calendar_page.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/cart/presentation/pages/cart_page.dart';
import 'package:pooja_pasal/features/categories/presentation/pages/categories_page.dart';
import 'package:pooja_pasal/features/checkout/presentation/pages/checkout_page.dart';
import 'package:pooja_pasal/features/home/presentation/pages/home_page.dart';
import 'package:pooja_pasal/features/kits/presentation/pages/kit_detail_page.dart';
import 'package:pooja_pasal/features/kits/presentation/pages/kit_editor_page.dart';
import 'package:pooja_pasal/features/kits/presentation/pages/kits_page.dart';
import 'package:pooja_pasal/features/kits/presentation/pages/seller_kits_page.dart';
import 'package:pooja_pasal/features/notifications/presentation/pages/notification_page.dart';
import 'package:pooja_pasal/features/orders/presentation/pages/order_history_page.dart';
import 'package:pooja_pasal/features/orders/presentation/pages/track_order_page.dart';
import 'package:pooja_pasal/features/pandit/pandit_pages.dart';
import 'package:pooja_pasal/features/payments/presentation/pages/esewa_payment_page.dart';
import 'package:pooja_pasal/features/planner/build_thali_page.dart';
import 'package:pooja_pasal/features/planner/planner_pages.dart';
import 'package:pooja_pasal/features/planner/puja_guide_page.dart';
import 'package:pooja_pasal/features/points/points_page.dart';
import 'package:pooja_pasal/features/products/domain/product_preview.dart';
import 'package:pooja_pasal/features/products/presentation/pages/all_products_page.dart';
import 'package:pooja_pasal/features/products/presentation/pages/festival_collection_page.dart';
import 'package:pooja_pasal/features/products/presentation/pages/product_detail_page.dart';
import 'package:pooja_pasal/features/products/presentation/pages/search_page.dart';
import 'package:pooja_pasal/features/profile/presentation/pages/edit_profile_page.dart';
import 'package:pooja_pasal/features/profile/presentation/pages/help_support_page.dart';
import 'package:pooja_pasal/features/profile/presentation/pages/profile_page.dart';
import 'package:pooja_pasal/features/puja_dates/puja_dates_page.dart';
import 'package:pooja_pasal/features/questions/product_questions.dart';
import 'package:pooja_pasal/features/referral/referral_page.dart';
import 'package:pooja_pasal/features/repeat_orders/new_repeat_order_page.dart';
import 'package:pooja_pasal/features/repeat_orders/repeat_orders_page.dart';
import 'package:pooja_pasal/features/seller/dashboard/presentation/pages/seller_dashboard_page.dart';
import 'package:pooja_pasal/features/seller/insights/seller_insights_page.dart';
import 'package:pooja_pasal/features/seller/products/presentation/pages/add_product_page.dart';
import 'package:pooja_pasal/features/seller/products/presentation/pages/product_import_page.dart';
import 'package:pooja_pasal/features/shops/presentation/pages/shop_page.dart';
import 'package:pooja_pasal/features/shops/presentation/pages/shop_profile_edit_page.dart';
import 'package:pooja_pasal/features/wishlist/presentation/pages/wishlist_page.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

final goRouterProvider = Provider<GoRouter>((ref) {
  final authRepository = ref.watch(authRepositoryProvider);
  final refreshStream =
      GoRouterRefreshStream(authRepository.authStateChanges());
  ref.onDispose(refreshStream.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RouteNames.splash,
    refreshListenable: refreshStream,
    redirect: (context, state) => routeGuard(ref, state),
    routes: [
      GoRoute(
          path: RouteNames.splash,
          builder: (context, state) =>
              SplashPage(from: state.uri.queryParameters['from'])),
      GoRoute(
          path: RouteNames.onboarding,
          builder: (context, state) => const OnboardingPage()),
      GoRoute(
        path: RouteNames.login,
        builder: (context, state) =>
            LoginPage(role: state.uri.queryParameters['role'] ?? 'buyer'),
      ),
      GoRoute(
        path: RouteNames.signup,
        builder: (context, state) =>
            SignUpPage(role: state.uri.queryParameters['role'] ?? 'buyer'),
      ),
      GoRoute(
          path: RouteNames.otpLogin,
          builder: (context, state) => const OtpLoginPage()),
      GoRoute(
          path: RouteNames.forgotPassword,
          builder: (context, state) => const ForgotPasswordPage()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _BuyerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
                path: RouteNames.home,
                builder: (context, state) => const HomePage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: RouteNames.categories,
                builder: (context, state) => const CategoriesPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: RouteNames.cart,
                builder: (context, state) => const CartPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: RouteNames.wishlist,
                builder: (context, state) => const WishlistPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: RouteNames.profile,
                builder: (context, state) => const ProfilePage()),
          ]),
        ],
      ),
      GoRoute(
          path: RouteNames.products,
          builder: (context, state) => const AllProductsPage()),
      GoRoute(
          path: RouteNames.search,
          builder: (context, state) => const SearchPage()),
      GoRoute(
        path: RouteNames.productDetail,
        builder: (context, state) => ProductDetailPage(
            productId: state.pathParameters['productId']!,
            // Absent when opened from a link or a notification.
            preview: switch (state.extra) {
              final ProductPreview preview => preview,
              _ => null,
            }),
      ),
      GoRoute(
          path: RouteNames.festivals,
          builder: (context, state) => const AllFestivalCollectionsPage()),
      GoRoute(
        path: RouteNames.festivalCollection,
        builder: (context, state) => FestivalCollectionPage(
            festival: Uri.decodeComponent(state.pathParameters['festival']!)),
      ),
      GoRoute(
        path: RouteNames.categoryProducts,
        builder: (context, state) => CategoryProductsPage(
            category: Uri.decodeComponent(state.pathParameters['category']!)),
      ),
      GoRoute(
          path: RouteNames.addresses,
          builder: (context, state) => const AddressesPage()),
      GoRoute(
        path: RouteNames.checkout,
        builder: (context, state) => CheckoutPage(
            price:
                double.tryParse(state.uri.queryParameters['price'] ?? '') ?? 0),
      ),
      GoRoute(
        path: RouteNames.esewaPayment,
        builder: (context, state) =>
            EsewaPaymentPage(orderId: state.pathParameters['orderId']!),
      ),
      GoRoute(
          path: RouteNames.orders,
          builder: (context, state) => const OrderHistoryPage()),
      GoRoute(
        path: RouteNames.orderTracking,
        builder: (context, state) =>
            TrackOrderPage(orderId: state.pathParameters['orderId']!),
      ),
      GoRoute(
          path: RouteNames.notifications,
          builder: (context, state) => const NotificationsPage()),
      GoRoute(
          path: RouteNames.editProfile,
          builder: (context, state) => const EditProfilePage()),
      GoRoute(
          path: RouteNames.helpSupport,
          builder: (context, state) => const HelpSupportPage()),
      GoRoute(
          path: RouteNames.referral,
          builder: (context, state) => const ReferralPage()),
      GoRoute(
          path: RouteNames.pujaDates,
          builder: (context, state) => const PujaDatesPage()),
      GoRoute(
          path: RouteNames.buildThali,
          builder: (context, state) => const BuildThaliPage()),
      GoRoute(
          path: RouteNames.sellerQuestions,
          builder: (context, state) => const SellerQuestionsPage()),
      GoRoute(
          path: RouteNames.sellerInsights,
          builder: (context, state) => const SellerInsightsPage()),
      GoRoute(
          path: RouteNames.pandits,
          builder: (context, state) => PujaServicesPage(
              occasion: state.uri.queryParameters['occasion'])),
      GoRoute(
          path: RouteNames.myBookings,
          builder: (context, state) => const MyBookingsPage()),
      GoRoute(
          path: RouteNames.sellerServices,
          builder: (context, state) => const SellerServicesPage()),
      GoRoute(
          path: RouteNames.points,
          builder: (context, state) => const PointsPage()),
      GoRoute(
          path: RouteNames.bulkOrders,
          builder: (context, state) => const BulkOrderPage()),
      GoRoute(
          path: RouteNames.pujaGuide,
          builder: (context, state) =>
              PujaGuidePage(occasionId: state.pathParameters['occasionId']!)),
      GoRoute(
          path: RouteNames.adminBulkRequests,
          builder: (context, state) => const AdminBulkRequestsPage()),
      GoRoute(
          path: RouteNames.adminFunnel,
          builder: (context, state) => const AdminFunnelPage()),
      GoRoute(
          path: RouteNames.sellerDashboard,
          builder: (context, state) => const SellerDashboardPage()),
      GoRoute(
        path: RouteNames.sellerProductNew,
        builder: (context, state) => const AddProductPage(),
      ),
      GoRoute(
        path: RouteNames.sellerProductImport,
        builder: (context, state) => const ProductImportPage(),
      ),
      GoRoute(
        path: RouteNames.sellerProductEdit,
        builder: (context, state) =>
            AddProductPage(productId: state.pathParameters['productId']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _AdminShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
                path: RouteNames.adminDashboard,
                builder: (context, state) => const AdminDashboardPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: RouteNames.adminOrders,
              builder: (context, state) => AdminOrdersPage(
                initialStatus: state.uri.queryParameters['status'],
                routeUri: state.uri.toString(),
              ),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: RouteNames.adminProducts,
              builder: (context, state) {
                final filter = AdminProductFilter.values
                    .asNameMap()[state.uri.queryParameters['filter']];
                return AdminProductsPage(
                  initialFilter: filter,
                  routeUri: state.uri.toString(),
                );
              },
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: RouteNames.adminSellers,
                builder: (context, state) => const AdminSellersPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: RouteNames.adminMore,
                builder: (context, state) => const AdminMorePage()),
          ]),
        ],
      ),
      GoRoute(
        path: RouteNames.adminSellerDetail,
        builder: (context, state) =>
            AdminSellerDetailPage(uid: state.pathParameters['uid']!),
      ),
      GoRoute(
          path: RouteNames.adminCategories,
          builder: (context, state) => const AdminCategoriesPage()),
      GoRoute(
        path: RouteNames.adminOrderDetail,
        builder: (context, state) =>
            AdminOrderDetailPage(orderId: state.pathParameters['orderId']!),
      ),
      GoRoute(
          path: RouteNames.adminUsers,
          builder: (context, state) => const AdminUsersPage()),
      GoRoute(
        path: RouteNames.adminUserDetail,
        builder: (context, state) =>
            AdminUserDetailPage(uid: state.pathParameters['uid']!),
      ),
      GoRoute(
          path: RouteNames.adminReviews,
          builder: (context, state) => const AdminReviewsPage()),
      GoRoute(
        path: RouteNames.shop,
        builder: (context, state) =>
            ShopPage(sellerId: state.pathParameters['sellerId']!),
      ),
      GoRoute(
          path: RouteNames.planner,
          builder: (context, state) => const PujaPlannerPage()),
      GoRoute(
          path: RouteNames.plannerOccasion,
          builder: (context, state) =>
              PujaPlanPage(occasionId: state.pathParameters['occasionId']!)),
      GoRoute(
          path: RouteNames.kits, builder: (context, state) => const KitsPage()),
      GoRoute(
        path: RouteNames.kitDetail,
        builder: (context, state) =>
            KitDetailPage(kitId: state.pathParameters['kitId']!),
      ),
      GoRoute(
          path: RouteNames.sellerKits,
          builder: (context, state) => const SellerKitsPage()),
      // Before the `:kitId` route so "new" isn't read as an id.
      GoRoute(
          path: RouteNames.sellerKitNew,
          builder: (context, state) => const KitEditorPage()),
      GoRoute(
        path: RouteNames.sellerKitEdit,
        builder: (context, state) =>
            KitEditorPage(kitId: state.pathParameters['kitId']!),
      ),
      GoRoute(
          path: RouteNames.sellerShopProfile,
          builder: (context, state) => const ShopProfileEditPage()),
      GoRoute(
          path: RouteNames.calendar,
          builder: (context, state) => const CalendarPage()),
      GoRoute(
          path: RouteNames.repeatOrders,
          builder: (context, state) => const RepeatOrdersPage()),
      GoRoute(
          path: RouteNames.newRepeatOrder,
          builder: (context, state) => switch (state.extra) {
                (:final List<CartItem> items, :final String frequency) =>
                  NewRepeatOrderPage(items: items, initialFrequency: frequency),
                final List<CartItem> items => NewRepeatOrderPage(items: items),
                _ => const NewRepeatOrderPage(),
              }),
      GoRoute(
          path: RouteNames.sellerReports,
          builder: (context, state) => const SalesReportPage()),
      GoRoute(
          path: RouteNames.adminCalendar,
          builder: (context, state) => const AdminCalendarPage()),
      GoRoute(
          path: RouteNames.sellerCoupons,
          builder: (context, state) => const SellerCouponsPage()),
      GoRoute(
          path: RouteNames.sellerCounterSales,
          builder: (context, state) => const CounterSalesPage()),
      GoRoute(
          path: RouteNames.sellerSettlement,
          builder: (context, state) => const SellerSettlementPage()),
      GoRoute(
          path: RouteNames.adminSettlements,
          builder: (context, state) => const AdminSettlementsPage()),
      GoRoute(
        path: RouteNames.adminSettlement,
        builder: (context, state) => AdminSettlementDetailPage(
            sellerId: state.pathParameters['sellerId']!),
      ),
      GoRoute(
          path: RouteNames.adminFestivals,
          builder: (context, state) => const AdminFestivalsPage()),
      GoRoute(
          path: RouteNames.adminCampaign,
          builder: (context, state) => const FestivalCampaignPage()),
      GoRoute(
          path: RouteNames.adminStorefront,
          builder: (context, state) => const AdminStorefrontPage()),
    ],
  );
});

/// Persistent buyer tab shell so scroll positions and the curved bottom bar
/// stay intact across tab switches.
class _BuyerShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const _BuyerShell({required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return BottomNavShellScope(
      child: Scaffold(
        backgroundColor: AppColors.of(context).background,
        extendBody: true,
        body: navigationShell,
        bottomNavigationBar: AppBottomNav(
          currentIndex: navigationShell.currentIndex,
          onTap: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
        ),
      ),
    );
  }
}

/// Persistent admin tab shell so filter chips, scroll state, and the curved
/// bottom bar stay smooth across tab switches.
class _AdminShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const _AdminShell({required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return BottomNavShellScope(
      child: Scaffold(
        backgroundColor: AppColors.of(context).background,
        extendBody: true,
        body: navigationShell,
        bottomNavigationBar: AdminBottomNav(
          currentIndex: navigationShell.currentIndex,
          onTap: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
        ),
      ),
    );
  }
}
