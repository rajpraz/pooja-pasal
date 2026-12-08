import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/appearance_sheet.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/privacy_policy_link.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/stat_card.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:pooja_pasal/features/seller/dashboard/domain/entities/seller_dashboard_stats.dart';
import 'package:pooja_pasal/features/seller/dashboard/presentation/providers/seller_dashboard_stats_provider.dart';
import 'package:pooja_pasal/features/seller/orders/presentation/pages/seller_orders_page.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';

class SellerDashboardPage extends ConsumerStatefulWidget {
  const SellerDashboardPage({super.key});

  @override
  ConsumerState<SellerDashboardPage> createState() =>
      _SellerDashboardPageState();
}

class _SellerDashboardPageState extends ConsumerState<SellerDashboardPage> {
  int _tab = 0;

  /// Sellers can't hard-delete a product (that's admin-only, since a
  /// deleted product could still be referenced by historical orders) —
  /// this toggles `isActive` instead.
  Future<void> _confirmToggleActive(Product product) async {
    final activating = !product.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
            activating ? tr('Reactivate product?') : tr('Deactivate product?')),
        content: Text(activating
            ? tr('"{0}" will be visible to buyers again.', [product.name])
            : tr(
                '"{0}" will be hidden from buyers. You can reactivate it any time.',
                [product.name])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(activating ? tr('Reactivate') : tr('Deactivate'),
                style: TextStyle(
                    color: activating ? AppColors.success : AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref
          .read(productRepositoryProvider)
          .updateProduct(product.id, {'isActive': activating});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(activating
                ? tr('Product reactivated.')
                : tr('Product deactivated.'))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  Future<void> logout() async {
    await ref.read(signOutActionProvider)();
    if (!mounted) return;
    context.go('${RouteNames.login}?role=seller');
  }

  Future<void> _deleteAccount() async {
    if (!await showDeleteAccountDialog(context, ref) || !mounted) return;
    context.go('${RouteNames.login}?role=seller');
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Your account has been deleted.'))));
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      return Scaffold(body: Center(child: Text(tr('Not signed in'))));
    }
    final productsAsync = ref.watch(sellerProductsProvider(uid));
    final statsAsync = ref.watch(sellerDashboardStatsProvider(uid));
    final stats = statsAsync.value ?? const SellerDashboardStats();

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      appBar: AppBar(
        title: Text(_tab == 0 ? tr('Sell Pooja Items') : tr('Incoming Orders')),
        actions: [
          PopupMenuButton<String>(
            tooltip: tr('My shop'),
            icon: const Icon(Icons.storefront),
            onSelected: (route) => context.push(route),
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: RouteNames.sellerCounterSales,
                  child: ListTile(
                      leading: const Icon(Icons.point_of_sale),
                      title: Text(tr('Counter sales')))),
              PopupMenuItem(
                  value: RouteNames.sellerSettlement,
                  child: ListTile(
                      leading:
                          const Icon(Icons.account_balance_wallet_outlined),
                      title: Text(tr('Payouts')))),
              PopupMenuItem(
                  value: RouteNames.sellerReports,
                  child: ListTile(
                      leading: const Icon(Icons.bar_chart_outlined),
                      title: Text(tr('Sales report')))),
              PopupMenuItem(
                  value: RouteNames.sellerCoupons,
                  child: ListTile(
                      leading: const Icon(Icons.local_offer_outlined),
                      title: Text(tr('Coupons')))),
              PopupMenuItem(
                  value: RouteNames.sellerKits,
                  child: ListTile(
                      leading: const Icon(Icons.checklist_outlined),
                      title: Text(tr('Pooja kits')))),
              PopupMenuItem(
                  value: RouteNames.sellerShopProfile,
                  child: ListTile(
                      leading: const Icon(Icons.edit_note_outlined),
                      title: Text(tr('Shop profile')))),
              PopupMenuItem(
                  value: RouteNames.shopPath(uid),
                  child: ListTile(
                      leading: const Icon(Icons.visibility_outlined),
                      title: Text(tr('View my shop')))),
            ],
          ),
          const AppearanceButton(),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: logout,
            tooltip: tr('Logout'),
          ),
          PopupMenuButton<void>(
            tooltip: tr('More'),
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: () => openPrivacyPolicy(context),
                child: Text(tr('Privacy Policy')),
              ),
              PopupMenuItem(
                onTap: _deleteAccount,
                child: Text(tr('Delete account'),
                    style: TextStyle(color: AppColors.error)),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton(
              onPressed: () => context.push(RouteNames.sellerProductNew),
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: CurvyNavBar(
        group: 'seller',
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        items: [
          CurvyNavItem(
              icon: Icons.storefront_outlined,
              selectedIcon: Icons.storefront_rounded,
              label: tr('My Products')),
          CurvyNavItem(
              icon: Icons.receipt_long_outlined,
              selectedIcon: Icons.receipt_long_rounded,
              label: tr('Orders')),
        ],
      ),
      body: _tab == 0
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GridView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    // A fixed tile height (not an aspect ratio) so the value and label
                    // always fit, whatever the screen width.
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      mainAxisExtent: StatCard.height,
                    ),
                    children: [
                      StatCard(
                          icon: Icons.today_outlined,
                          label: tr("Today's Sales"),
                          value: tr(
                              'Rs.{0}', [stats.todaySales.toStringAsFixed(0)])),
                      StatCard(
                          icon: Icons.payments_outlined,
                          label: tr('Total Sales'),
                          value: tr(
                              'Rs.{0}', [stats.totalSales.toStringAsFixed(0)])),
                      StatCard(
                          icon: Icons.storefront_outlined,
                          label: tr('Total Products'),
                          value: '${stats.totalProducts}'),
                      StatCard(
                          icon: Icons.pending_actions_outlined,
                          label: tr('Pending Orders'),
                          value: '${stats.pendingOrders}'),
                      StatCard(
                          icon: Icons.local_shipping_outlined,
                          label: tr('Shipped Orders'),
                          value: '${stats.shippedOrders}'),
                      StatCard(
                          icon: Icons.warning_amber_outlined,
                          label: tr('Low Stock'),
                          value: '${stats.lowStockProducts}',
                          color: stats.lowStockProducts > 0
                              ? AppColors.error
                              : null),
                    ],
                  ),
                  if (stats.dueSoonOrders > 0)
                    _alert(
                      icon: Icons.event_outlined,
                      color: AppColors.error,
                      text: tr('{0} order(s) have a puja date within {1} days',
                          [stats.dueSoonOrders, PujaUrgency.dueSoonDays]),
                      action: tr('View'),
                      onTap: () => setState(() => _tab = 1),
                    ),
                  if (stats.restockRequests > 0)
                    _alert(
                      icon: Icons.notifications_active_outlined,
                      color: AppColors.accent,
                      text: tr(
                          '{0} restock request(s) from buyers — restock to notify them',
                          [stats.restockRequests]),
                    ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: productsAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (err, st) => ErrorView(
                          title: tr('Could not load products'),
                          error: err,
                          onRetry: () =>
                              ref.invalidate(sellerProductsProvider(uid))),
                      data: (products) {
                        if (products.isEmpty) {
                          return Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.storefront_outlined,
                                  size: 70, color: AppColors.primary),
                              const SizedBox(height: 16),
                              Text(tr('No products yet'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Text(
                                tr('Add your own pooja items and let buyers discover them.'),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 24),
                              ElevatedButton(
                                onPressed: () =>
                                    context.push(RouteNames.sellerProductNew),
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary),
                                child: Text(tr('Add your first item')),
                              )
                            ],
                          );
                        }
                        return ListView.builder(
                          // Room for the bar and the "+" button above it.
                          padding: EdgeInsets.only(
                              bottom: 88 + CurvyNavBar.clearance(context)),
                          itemCount: products.length,
                          itemBuilder: (context, index) {
                            final product = products[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Opacity(
                                opacity: product.isActive ? 1 : 0.6,
                                child: ListTile(
                                  contentPadding: const EdgeInsets.all(12),
                                  // ListTile caps leading height, so keep it a true square.
                                  leading: ProductImage(
                                    url: product.image,
                                    category: product.category,
                                    name: product.name,
                                    width: 48,
                                    height: 48,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                          child: Text(product.name,
                                              overflow: TextOverflow.ellipsis)),
                                      if (!product.isActive)
                                        _badge(tr('Inactive'), AppColors.muted)
                                      else if (product.isOutOfStock)
                                        _badge(
                                            tr('Out of stock'), AppColors.error)
                                      else if (product.isLowStock)
                                        _badge(
                                            tr('Low stock'), AppColors.accent),
                                    ],
                                  ),
                                  subtitle: Text([
                                    tr('Rs.{0} • Stock: {1} • {2}', [
                                      product.price.toStringAsFixed(0),
                                      product.stock,
                                      product.category
                                    ]),
                                    if (product.restockRequests > 0)
                                      tr('{0} buyer(s) waiting for restock',
                                          [product.restockRequests]),
                                  ].join('\n')),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: Icon(Icons.edit_outlined,
                                            color: AppColors.primary),
                                        tooltip: tr('Edit product'),
                                        onPressed: () => context.push(
                                            RouteNames.sellerProductEditPath(
                                                product.id)),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                            product.isActive
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                            color: product.isActive
                                                ? AppColors.error
                                                : AppColors.success),
                                        tooltip: product.isActive
                                            ? tr('Deactivate')
                                            : tr('Reactivate'),
                                        onPressed: () =>
                                            _confirmToggleActive(product),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            )
          : const SellerOrdersPage(),
    );
  }

  /// A one-line call to action above the product list; only shown when
  /// there is something to do, so it costs no space otherwise.
  Widget _alert(
      {required IconData icon,
      required Color color,
      required String text,
      String? action,
      VoidCallback? onTap}) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: color,
                      fontWeight: FontWeight.w600))),
          if (action != null) TextButton(onPressed: onTap, child: Text(action)),
        ],
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 10, fontWeight: FontWeight.w600)),
    );
  }
}
