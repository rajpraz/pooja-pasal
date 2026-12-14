import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/features/admin/dashboard/presentation/providers/admin_dashboard_providers.dart';

/// The admin's bottom bar, with counts of what needs doing on its tabs.
///
/// Indexes: 0 Dashboard, 1 Orders, 2 Products, 3 Sellers, 4 More.
class AdminBottomNav extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;

  const AdminBottomNav({super.key, required this.currentIndex, this.onTap});

  static const routes = [
    RouteNames.adminDashboard,
    RouteNames.adminOrders,
    RouteNames.adminProducts,
    RouteNames.adminSellers,
    RouteNames.adminMore,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminDashboardStatsProvider).value;
    return CurvyNavBar(
      group: 'admin',
      currentIndex: currentIndex,
      onTap: (i) {
        if (onTap != null) {
          onTap!(i);
        } else if (i != currentIndex) {
          context.go(routes[i]);
        }
      },
      items: [
        CurvyNavItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: tr('Home')),
        CurvyNavItem(
            icon: Icons.receipt_long_outlined,
            selectedIcon: Icons.receipt_long_rounded,
            label: tr('Orders'),
            badge: stats?.ordersToFulfil ?? 0),
        CurvyNavItem(
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2_rounded,
            label: tr('Products'),
            badge: stats?.outOfStockProducts ?? 0),
        CurvyNavItem(
            icon: Icons.storefront_outlined,
            selectedIcon: Icons.storefront_rounded,
            label: tr('Sellers'),
            badge: stats?.pendingSellerApplications ?? 0),
        CurvyNavItem(icon: Icons.menu_rounded, label: tr('More')),
      ],
    );
  }
}
