import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/appearance_sheet.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/plain_ui.dart';
import 'package:pooja_pasal/core/widgets/privacy_policy_link.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:pooja_pasal/features/seller/dashboard/domain/entities/seller_dashboard_stats.dart';
import 'package:pooja_pasal/features/seller/dashboard/presentation/providers/seller_dashboard_stats_provider.dart';
import 'package:pooja_pasal/features/seller/orders/presentation/pages/seller_orders_page.dart';
import 'package:pooja_pasal/features/shops/presentation/shop_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';

/// The seller's app, in three tabs on the shared curved bar: Home (today's
/// sales, what needs doing, and the products), Orders, and Shop (the shop's
/// tools and the account). Same calm, flat look as the admin's.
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

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Log out?')),
        content: Text(tr('You can sign back in at any time.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child:
                  Text(tr('Logout'), style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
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
    final stats = ref.watch(sellerDashboardStatsProvider(uid)).value ??
        const SellerDashboardStats();

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      appBar: _tab == 0
          ? null
          : AppBar(title: Text(_tab == 1 ? tr('Orders') : tr('Shop'))),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: () => context.push(RouteNames.sellerProductNew),
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('Add product')),
            )
          : null,
      bottomNavigationBar: CurvyNavBar(
        group: 'seller',
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        items: [
          CurvyNavItem(
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
              label: tr('Home')),
          CurvyNavItem(
              icon: Icons.receipt_long_outlined,
              selectedIcon: Icons.receipt_long_rounded,
              label: tr('Orders'),
              badge: stats.pendingOrders),
          CurvyNavItem(
              icon: Icons.storefront_outlined,
              selectedIcon: Icons.storefront_rounded,
              label: tr('Shop')),
        ],
      ),
      body: switch (_tab) {
        0 => _HomeTab(
            uid: uid,
            stats: stats,
            onOrders: () => setState(() => _tab = 1),
            onToggleActive: _confirmToggleActive,
          ),
        1 => const SellerOrdersPage(),
        _ => _ShopTab(
            uid: uid,
            onLogout: _logout,
            onDeleteAccount: _deleteAccount,
          ),
      },
    );
  }
}

class _HomeTab extends ConsumerWidget {
  final String uid;
  final SellerDashboardStats stats;
  final VoidCallback onOrders;
  final ValueChanged<Product> onToggleActive;

  const _HomeTab({
    required this.uid,
    required this.stats,
    required this.onOrders,
    required this.onToggleActive,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(sellerProductsProvider(uid));
    final shopName = ref.watch(myShopProvider).value?.shopName.trim() ?? '';
    final userName = ref.watch(currentUserDocProvider).value?.name.trim() ?? '';
    final title = shopName.isNotEmpty
        ? shopName
        : (userName.isNotEmpty ? userName : tr('Your shop'));

    final todos = [
      if (stats.pendingOrders > 0)
        (
          Icons.local_shipping_outlined,
          tr('Orders to confirm or ship'),
          stats.pendingOrders,
          onOrders,
        ),
      if (stats.dueSoonOrders > 0)
        (
          Icons.event_outlined,
          tr('{0} order(s) have a puja date within {1} days',
              [stats.dueSoonOrders, PujaUrgency.dueSoonDays]),
          stats.dueSoonOrders,
          onOrders,
        ),
      if (stats.restockRequests > 0)
        (
          Icons.notifications_active_outlined,
          tr('Buyers waiting for a restock'),
          stats.restockRequests,
          null,
        ),
      if (stats.lowStockProducts > 0)
        (
          Icons.inventory_2_outlined,
          tr('Products running low'),
          stats.lowStockProducts,
          null,
        ),
    ];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(sellerProductsProvider(uid));
          ref.invalidate(sellerDashboardStatsProvider(uid));
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              20, 12, 20, 96 + CurvyNavBar.clearance(context)),
          children: [
            Text(tr('Your shop'),
                style: TextStyle(fontSize: 14, color: AppColors.muted)),
            const SizedBox(height: 2),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 26,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: AppColors.text)),
            const SizedBox(height: 24),
            Text(tr("Today's Sales"),
                style: TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(formatRs(stats.todaySales),
                  style: TextStyle(
                      fontSize: 34,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                      color: AppColors.text)),
            ),
            const SizedBox(height: 6),
            Text(tr('{0} in total', [formatRs(stats.totalSales)]),
                style: TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 20),
            PlainCard(
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    _Stat(tr('Products'), stats.totalProducts),
                    VerticalDivider(width: 1, color: AppColors.border),
                    _Stat(tr('Pending'), stats.pendingOrders),
                    VerticalDivider(width: 1, color: AppColors.border),
                    _Stat(tr('Shipped'), stats.shippedOrders),
                    VerticalDivider(width: 1, color: AppColors.border),
                    _Stat(tr('Low stock'), stats.lowStockProducts,
                        alert: stats.lowStockProducts > 0),
                  ],
                ),
              ),
            ),
            SectionTitle(tr('To do')),
            if (todos.isEmpty)
              PlainCard(
                child: PlainRow(
                  leading: Icon(Icons.check_circle_outline_rounded,
                      size: 20, color: AppColors.success),
                  title: tr('All caught up. Nothing needs you right now.'),
                ),
              )
            else
              plainRows(indent: 46, [
                for (final (icon, text, count, onTap) in todos)
                  PlainRow(
                    leading: Icon(icon, size: 20, color: AppColors.muted),
                    title: text,
                    trailing: _CountPill(count),
                    onTap: onTap,
                  ),
              ]),
            SectionTitle(tr('My Products')),
            ...productsAsync.when(
              loading: () => const [LoadingBlock(height: 200)],
              error: (err, _) => [
                ErrorView(
                    compact: true,
                    title: tr('Could not load products'),
                    error: err,
                    onRetry: () => ref.invalidate(sellerProductsProvider(uid))),
              ],
              data: (products) => [
                if (products.isEmpty)
                  PlainCard(
                    child: PlainRow(
                      leading: Icon(Icons.add_box_outlined,
                          size: 20, color: AppColors.accent),
                      title: tr('No products yet'),
                      subtitle: tr(
                          'Add your own pooja items and let buyers discover them.'),
                      onTap: () => context.push(RouteNames.sellerProductNew),
                    ),
                  )
                else
                  plainRows(indent: 70, [
                    for (final p in products)
                      _ProductRow(
                          product: p, onToggleActive: () => onToggleActive(p)),
                  ]),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;
  final bool alert;

  const _Stat(this.label, this.value, {this.alert = false});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 6),
            Text(formatCount(value),
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: alert ? AppColors.error : AppColors.text)),
          ],
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final int count;

  const _CountPill(this.count);

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      alignment: Alignment.center,
      child: Text(formatCount(count),
          style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.accent)),
    );
  }
}

/// A product: photo, name, price, stock and category, its state when it
/// needs attention, and a menu to edit it or hide it from buyers.
class _ProductRow extends StatelessWidget {
  final Product product;
  final VoidCallback onToggleActive;

  const _ProductRow({required this.product, required this.onToggleActive});

  @override
  Widget build(BuildContext context) {
    final (state, color) = !product.isActive
        ? (tr('Hidden'), AppColors.muted)
        : product.isOutOfStock
            ? (tr('Out of stock'), AppColors.error)
            : product.isLowStock
                ? (tr('Low stock'), AppColors.accent)
                : (null, AppColors.muted);
    final details = [
      formatRs(product.price),
      tr('Stock {0}', [formatCount(product.stock)]),
      tr(product.category),
    ].join(' · ');

    return InkWell(
      onTap: () => context.push(RouteNames.sellerProductEditPath(product.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(
          children: [
            Opacity(
              opacity: product.isActive ? 1 : 0.5,
              child: ProductImage(
                url: product.image,
                category: product.category,
                name: product.name,
                width: 44,
                height: 44,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: product.isActive
                              ? AppColors.text
                              : AppColors.muted)),
                  const SizedBox(height: 2),
                  Text(details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  if (state != null || product.restockRequests > 0) ...[
                    const SizedBox(height: 3),
                    Text(
                        [
                          if (state != null) state,
                          if (product.restockRequests > 0)
                            tr('{0} buyer(s) waiting for restock',
                                [product.restockRequests]),
                        ].join(' · '),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: color)),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: tr('More'),
              icon: Icon(Icons.more_vert_rounded, color: AppColors.muted),
              onSelected: (action) => action == 'edit'
                  ? context.push(RouteNames.sellerProductEditPath(product.id))
                  : onToggleActive(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(tr('Edit product'))),
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(product.isActive
                      ? tr('Hide from buyers')
                      : tr('Show to buyers')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The shop's tools and the account, grouped like a settings screen.
class _ShopTab extends ConsumerWidget {
  final String uid;
  final VoidCallback onLogout;
  final VoidCallback onDeleteAccount;

  const _ShopTab({
    required this.uid,
    required this.onLogout,
    required this.onDeleteAccount,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget item(
            IconData icon, String title, String? subtitle, VoidCallback onTap,
            {Color? color}) =>
        PlainRow(
          leading: Icon(icon, size: 20, color: color ?? AppColors.muted),
          title: title,
          subtitle: subtitle,
          onTap: onTap,
        );
    Widget group(String title, List<Widget> rows) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
              child: Text(title.toUpperCase(),
                  style: TextStyle(
                      fontSize: 11.5,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted)),
            ),
            plainRows(indent: 46, rows),
          ],
        );

    return ListView(
      padding:
          EdgeInsets.fromLTRB(16, 0, 16, 24 + CurvyNavBar.clearance(context)),
      children: [
        group(tr('Shop'), [
          item(
              Icons.edit_note_outlined,
              tr('Shop profile'),
              tr('Name, photo, delivery fee and hours'),
              () => context.push(RouteNames.sellerShopProfile)),
          item(
              Icons.visibility_outlined,
              tr('View my shop'),
              tr('See your shop the way buyers do'),
              () => context.push(RouteNames.shopPath(uid))),
          item(
              Icons.checklist_outlined,
              tr('Pooja kits'),
              tr('Bundles of items sold together'),
              () => context.push(RouteNames.sellerKits)),
          item(
              Icons.local_offer_outlined,
              tr('Coupons'),
              tr('Discounts for your shop'),
              () => context.push(RouteNames.sellerCoupons)),
        ]),
        group(tr('Money'), [
          item(
              Icons.point_of_sale,
              tr('Counter sales'),
              tr('Record sales made in the shop'),
              () => context.push(RouteNames.sellerCounterSales)),
          item(
              Icons.bar_chart_outlined,
              tr('Sales report'),
              tr('What sold, and when'),
              () => context.push(RouteNames.sellerReports)),
          item(
              Icons.account_balance_wallet_outlined,
              tr('Payouts'),
              tr('What you are owed, and payments made'),
              () => context.push(RouteNames.sellerSettlement)),
        ]),
        group(tr('Account'), [
          item(
              Icons.palette_outlined,
              tr('Appearance & language'),
              tr('Light or dark, English or Nepali'),
              () => showAppearanceSheet(context, ref)),
          item(Icons.privacy_tip_outlined, tr('Privacy Policy'), null,
              () => openPrivacyPolicy(context)),
          item(Icons.logout_rounded, tr('Logout'), null, onLogout,
              color: AppColors.error),
          item(Icons.delete_outline_rounded, tr('Delete account'), null,
              onDeleteAccount,
              color: AppColors.error),
        ]),
      ],
    );
  }
}
