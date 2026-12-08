import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/appearance_sheet.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/stat_card.dart';
import 'package:pooja_pasal/features/admin/dashboard/presentation/providers/admin_dashboard_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';

class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    await ref.read(signOutActionProvider)();
    if (!context.mounted) return;
    context.go(RouteNames.login);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminDashboardStatsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(tr('Admin Dashboard')),
        actions: [
          const AppearanceButton(),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: tr('Logout'),
            onPressed: () => _logout(context, ref),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(adminDashboardStatsProvider),
        child: statsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, st) => ListView(
            children: [
              const SizedBox(height: 80),
              ErrorView(
                  title: tr('Could not load dashboard'),
                  error: err,
                  onRetry: () => ref.invalidate(adminDashboardStatsProvider)),
            ],
          ),
          data: (stats) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(tr('Overview'),
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.text)),
              const SizedBox(height: 10),
              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                // A fixed tile height (not an aspect ratio) so the value and label
                // always fit, whatever the screen width.
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: StatCard.height,
                ),
                children: [
                  StatCard(
                      icon: Icons.people_outline,
                      label: tr('Total Users'),
                      value: '${stats.totalUsers}'),
                  StatCard(
                      icon: Icons.storefront_outlined,
                      label: tr('Total Sellers'),
                      value: '${stats.totalSellers}'),
                  StatCard(
                      icon: Icons.pending_actions_outlined,
                      label: tr('Pending Applications'),
                      value: '${stats.pendingSellerApplications}',
                      color: stats.pendingSellerApplications > 0
                          ? AppColors.accent
                          : null),
                  StatCard(
                      icon: Icons.inventory_2_outlined,
                      label: tr('Total Products'),
                      value: '${stats.totalProducts}'),
                  StatCard(
                      icon: Icons.visibility_outlined,
                      label: tr('Active Products'),
                      value: '${stats.activeProducts}'),
                  StatCard(
                      icon: Icons.warning_amber_outlined,
                      label: tr('Low Stock'),
                      value: '${stats.lowStockProducts}',
                      color:
                          stats.lowStockProducts > 0 ? AppColors.error : null),
                  StatCard(
                      icon: Icons.receipt_long_outlined,
                      label: tr('Total Orders'),
                      value: '${stats.totalOrders}'),
                  StatCard(
                      icon: Icons.hourglass_empty,
                      label: tr('Pending Orders'),
                      value: '${stats.pendingOrders}'),
                  StatCard(
                      icon: Icons.local_shipping_outlined,
                      label: tr('Shipped'),
                      value: '${stats.shippedOrders}'),
                  StatCard(
                      icon: Icons.check_circle_outline,
                      label: tr('Delivered'),
                      value: '${stats.deliveredOrders}'),
                  StatCard(
                      icon: Icons.cancel_outlined,
                      label: tr('Cancelled'),
                      value: '${stats.cancelledOrders}'),
                  StatCard(
                      icon: Icons.payments_outlined,
                      label: tr('Recent Revenue'),
                      value: tr(
                          'Rs.{0}', [stats.recentRevenue.toStringAsFixed(0)])),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 16),
                child: Text(
                  tr('"Recent Revenue" is paid orders from the last 30 days, not an all-time total.'),
                  style: TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                      fontStyle: FontStyle.italic),
                ),
              ),
              Text(tr('Manage'),
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.text)),
              const SizedBox(height: 10),
              _menuTile(
                context,
                icon: Icons.storefront_outlined,
                title: tr('Sellers'),
                subtitle: tr('Review pending seller applications'),
                badge: stats.pendingSellerApplications,
                onTap: () => context.push(RouteNames.adminSellers),
              ),
              _menuTile(
                context,
                icon: Icons.category_outlined,
                title: tr('Categories'),
                subtitle: tr('Create, edit, activate or deactivate categories'),
                onTap: () => context.push(RouteNames.adminCategories),
              ),
              _menuTile(
                context,
                icon: Icons.temple_hindu_outlined,
                title: tr('Festivals'),
                subtitle: tr('Festival collections shown on the home screen'),
                onTap: () => context.push(RouteNames.adminFestivals),
              ),
              _menuTile(
                context,
                icon: Icons.web_outlined,
                title: tr('Home & Support'),
                subtitle: tr('Home banners, support contact and FAQs'),
                onTap: () => context.push(RouteNames.adminStorefront),
              ),
              _menuTile(
                context,
                icon: Icons.inventory_2_outlined,
                title: tr('Products'),
                subtitle: tr('Moderate products, activate or deactivate'),
                badge: stats.lowStockProducts,
                onTap: () => context.push(RouteNames.adminProducts),
              ),
              _menuTile(
                context,
                icon: Icons.receipt_long_outlined,
                title: tr('Orders'),
                subtitle: tr('View and manage every order'),
                onTap: () => context.push(RouteNames.adminOrders),
              ),
              _menuTile(
                context,
                icon: Icons.people_outline,
                title: tr('Users'),
                subtitle: tr('View accounts, grant admin access'),
                onTap: () => context.push(RouteNames.adminUsers),
              ),
              _menuTile(
                context,
                icon: Icons.account_balance_wallet_outlined,
                title: tr('Seller payouts'),
                subtitle: tr('Who owes whom, record payments'),
                onTap: () => context.push(RouteNames.adminSettlements),
              ),
              _menuTile(
                context,
                icon: Icons.temple_hindu_outlined,
                title: tr('Festival calendar'),
                subtitle: tr('Festival and Ekadashi dates'),
                onTap: () => context.push(RouteNames.adminCalendar),
              ),
              _menuTile(
                context,
                icon: Icons.rate_review_outlined,
                title: tr('Reviews'),
                subtitle: tr('Moderate buyer reviews'),
                onTap: () => context.push(RouteNames.adminReviews),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    int badge = 0,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle,
            style: TextStyle(color: AppColors.muted, fontSize: 12)),
        trailing: badge > 0
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(20)),
                child: Text('$badge',
                    style: const TextStyle(color: Colors.white, fontSize: 11)),
              )
            : Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.muted),
        onTap: onTap,
      ),
    );
  }
}
