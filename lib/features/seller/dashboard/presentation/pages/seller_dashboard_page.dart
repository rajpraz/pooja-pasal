import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/app/theme/appearance_sheet.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/privacy_policy_link.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/stat_card.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/biometric_prompts.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/confirm_sign_out.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:pooja_pasal/features/seller/dashboard/domain/entities/seller_dashboard_stats.dart';
import 'package:pooja_pasal/features/seller/dashboard/presentation/providers/seller_dashboard_stats_provider.dart';
import 'package:pooja_pasal/features/seller/dashboard/presentation/widgets/festival_plan_card.dart';
import 'package:pooja_pasal/features/seller/orders/presentation/pages/seller_orders_page.dart';
import 'package:pooja_pasal/features/seller/products/presentation/widgets/flash_sale_sheet.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class SellerDashboardPage extends ConsumerStatefulWidget {
  const SellerDashboardPage({super.key});

  @override
  ConsumerState<SellerDashboardPage> createState() =>
      _SellerDashboardPageState();
}

class _SellerDashboardPageState extends ConsumerState<SellerDashboardPage> {
  int _tab = 0;
  final Set<int> _visitedTabs = {0};

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      _visitedTabs.add(index);
    });
  }

  /// Sellers can't hard-delete a product (that's admin-only, since a
  /// deleted product could still be referenced by historical orders) —
  /// this toggles `isActive` instead.
  /// Adds stock without opening the full product form.
  Future<void> _restock(Product product) async {
    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _RestockSheet(product: product),
    );
    if (added == null || added <= 0 || !mounted) return;
    try {
      await ref.read(productRepositoryProvider).adjustStock(product.id, added);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Added {0} to {1}. Stock is now {2}.',
              [added, product.name, product.stock + added]))));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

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

  Future<void> logout() => confirmSignOut(context, ref,
      loginRoute: '${RouteNames.login}?role=seller');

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

    final titles = [
      tr('Today'),
      tr('My Products'),
      tr('Incoming Orders'),
      tr('More'),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      appBar: AppBar(title: Text(titles[_tab]), actions: [
        if (_tab == 1)
          IconButton(
            key: const ValueKey('seller-import'),
            tooltip: tr('Import products'),
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: () => context.push(RouteNames.sellerProductImport),
          ),
      ]),
      floatingActionButton: _tab == 1
          ? FloatingActionButton(
              tooltip: tr('Add Product'),
              onPressed: () => context.push(RouteNames.sellerProductNew),
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: CurvyNavBar(
        group: 'seller',
        currentIndex: _tab,
        onTap: _selectTab,
        items: [
          CurvyNavItem(
              icon: Icons.today_outlined,
              selectedIcon: Icons.today_rounded,
              label: tr('Today')),
          CurvyNavItem(
              icon: Icons.storefront_outlined,
              selectedIcon: Icons.storefront_rounded,
              label: tr('My Products')),
          CurvyNavItem(
              icon: Icons.receipt_long_outlined,
              selectedIcon: Icons.receipt_long_rounded,
              label: tr('Orders'),
              badge: stats.pendingOrders),
          CurvyNavItem(
              icon: Icons.menu_rounded,
              selectedIcon: Icons.menu_rounded,
              label: tr('More')),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _todayTab(stats),
          _visitedTabs.contains(1)
              ? _productsTab(uid)
              : const SizedBox.shrink(),
          _visitedTabs.contains(2)
              ? const SellerOrdersPage()
              : const SizedBox.shrink(),
          _visitedTabs.contains(3) ? _moreTab(uid) : const SizedBox.shrink(),
        ],
      ),
    );
  }

  // ---- Today: what needs doing, then the numbers ----

  Widget _todayTab(SellerDashboardStats stats) {
    final todo = <Widget>[
      if (stats.pendingOrders > 0)
        _todoCard(
          icon: Icons.pending_actions_outlined,
          color: AppColors.accentStrong,
          count: stats.pendingOrders,
          text: tr('{0} new order(s) to confirm', [stats.pendingOrders]),
          onTap: () => _selectTab(2),
        ),
      if (stats.dueSoonOrders > 0)
        _todoCard(
          icon: Icons.event_outlined,
          color: AppColors.error,
          count: stats.dueSoonOrders,
          text: tr('{0} order(s) have a puja date within {1} days',
              [stats.dueSoonOrders, PujaUrgency.dueSoonDays]),
          onTap: () => _selectTab(2),
        ),
      if (stats.lowStockProducts > 0)
        _todoCard(
          icon: Icons.warning_amber_outlined,
          color: AppColors.error,
          count: stats.lowStockProducts,
          text: tr(
              '{0} product(s) running low on stock', [stats.lowStockProducts]),
          onTap: () => _selectTab(1),
        ),
      if (stats.restockRequests > 0)
        _todoCard(
          icon: Icons.notifications_active_outlined,
          color: AppColors.accentStrong,
          count: stats.restockRequests,
          text: tr(
              '{0} restock request(s) from buyers — restock to notify them',
              [stats.restockRequests]),
          onTap: () => _selectTab(1),
        ),
    ];

    Widget quick(IconData icon, String label, String route) => Expanded(
          child: OutlinedButton(
            key: ValueKey('quick-$route'),
            onPressed: () => context.push(route),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(76),
                padding: const EdgeInsets.symmetric(horizontal: 6)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon),
                const SizedBox(height: 4),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: AppText.small)),
              ],
            ),
          ),
        );

    return ListView(
      padding:
          EdgeInsets.fromLTRB(16, 16, 16, 16 + CurvyNavBar.clearance(context)),
      children: [
        // The one number a shopkeeper checks first.
        Container(
          key: const ValueKey('today-sales'),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            color: AppColors.brand,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr("Today's Sales"),
                            style: const TextStyle(
                                color: Colors.white70,
                                fontSize: AppText.bodySmall)),
                        const SizedBox(height: 4),
                        Text(tr('Rs.{0}', [amount(stats.todaySales)]),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: AppText.brand,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(tr('Total Sales'),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: AppText.small)),
                      Text(tr('Rs.{0}', [amount(stats.totalSales)]),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: AppText.subtitle,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.lg),
              _WeekBars(sales: stats.lastWeekSales),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(tr('To do'),
            style: const TextStyle(
                fontFamily: AppText.headingFamily,
                fontFamilyFallback: AppText.headingFallback,
                fontSize: AppText.subtitle,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (todo.isEmpty)
          Container(
            key: const ValueKey('all-caught-up'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Row(children: [
              Icon(Icons.check_circle_outline, color: AppColors.success),
              const SizedBox(width: 10),
              Expanded(
                  child:
                      Text(tr('All caught up. Nothing needs you right now.'))),
            ]),
          )
        else
          ...todo,
        const SizedBox(height: 20),
        Row(children: [
          quick(Icons.add_circle_outline, tr('Add Product'),
              RouteNames.sellerProductNew),
          const SizedBox(width: 8),
          quick(Icons.point_of_sale, tr('Counter sales'),
              RouteNames.sellerCounterSales),
          const SizedBox(width: 8),
          quick(Icons.bar_chart_outlined, tr('Sales report'),
              RouteNames.sellerReports),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
              child: StatCard(
                  icon: Icons.storefront_outlined,
                  label: tr('Total Products'),
                  value: '${stats.totalProducts}')),
          const SizedBox(width: 10),
          Expanded(
              child: StatCard(
                  icon: Icons.local_shipping_outlined,
                  label: tr('Shipped Orders'),
                  value: '${stats.shippedOrders}')),
        ]),
        FestivalPlanCard(onRestock: _restockForFestival),
      ],
    );
  }

  /// "Add 35" on the festival card: last year's sales, less what's in stock.
  Future<void> _restockForFestival(String productId, int amount) async {
    try {
      await ref.read(productRepositoryProvider).adjustStock(productId, amount);
      ref.invalidate(festivalPlanProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Added {0} to stock', [amount]))));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  /// A tappable line in the to-do list.
  Widget _todoCard(
      {required IconData icon,
      required Color color,
      required int count,
      required String text,
      required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(text,
                      style: TextStyle(
                          color: color, fontWeight: FontWeight.w600))),
              Icon(Icons.chevron_right, color: color),
            ]),
          ),
        ),
      ),
    );
  }

  // ---- Products ----

  Widget _productsTab(String uid) {
    final productsAsync = ref.watch(sellerProductsProvider(uid));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: productsAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load products'),
            error: err,
            onRetry: () => ref.invalidate(sellerProductsProvider(uid))),
        data: (products) {
          if (products.isEmpty) {
            return EmptyView(
              icon: Icons.storefront_outlined,
              title: tr('No products yet'),
              subtitle:
                  tr('Add your own pooja items and let buyers discover them.'),
              action: Column(mainAxisSize: MainAxisSize.min, children: [
                FilledButton.icon(
                  onPressed: () => context.push(RouteNames.sellerProductNew),
                  icon: const Icon(Icons.add),
                  label: Text(tr('Add your first item')),
                ),
                TextButton(
                  onPressed: () => context.push(RouteNames.sellerProductImport),
                  child: Text(tr('Or import many from a spreadsheet')),
                ),
              ]),
            );
          }
          return ListView.builder(
            // Room for the bar and the "+" button above it.
            padding:
                EdgeInsets.only(bottom: 88 + CurvyNavBar.clearance(context)),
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
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    title: Text(product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppText.body,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: AppSpace.xxs),
                        Wrap(
                          spacing: AppSpace.sm,
                          runSpacing: AppSpace.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(formatRs(product.price),
                                style: TextStyle(
                                    fontSize: AppText.bodySmall,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.text)),
                            Text(tr('{0} in stock', [product.stock]),
                                style: TextStyle(
                                    fontSize: AppText.small,
                                    color: AppColors.muted)),
                            if (product.onSale)
                              _badge(tr('Sale -{0}%', [product.salePercentOff]),
                                  AppColors.error),
                            if (!product.isActive)
                              _badge(tr('Inactive'), AppColors.muted)
                            else if (product.isOutOfStock)
                              _badge(tr('Out of stock'), AppColors.error)
                            else if (product.isLowStock)
                              _badge(tr('Low stock'), AppColors.accentStrong),
                          ],
                        ),
                        if (product.restockRequests > 0)
                          Text(
                              tr('{0} buyer(s) waiting for restock',
                                  [product.restockRequests]),
                              style: TextStyle(
                                  fontSize: AppText.small,
                                  color: AppColors.accentStrong)),
                        // A quick restock, where it's needed.
                        if (product.isActive &&
                            (product.isLowStock || product.isOutOfStock))
                          TextButton.icon(
                            key: ValueKey('restock-${product.id}'),
                            onPressed: () => _restock(product),
                            style: TextButton.styleFrom(
                                foregroundColor: AppColors.success,
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 36),
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap),
                            icon: const Icon(Icons.add_box_outlined, size: 18),
                            label: Text(tr('Add stock')),
                          ),
                      ],
                    ),
                    // Tap the row to edit; hiding it is the rarer action.
                    onTap: () => context
                        .push(RouteNames.sellerProductEditPath(product.id)),
                    trailing: PopupMenuButton<VoidCallback>(
                      key: ValueKey('product-menu-${product.id}'),
                      tooltip: tr('More options'),
                      onSelected: (action) => action(),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: () => context.push(
                              RouteNames.sellerProductEditPath(product.id)),
                          child: Text(tr('Edit product')),
                        ),
                        PopupMenuItem(
                          value: () => _restock(product),
                          child: Text(tr('Add stock')),
                        ),
                        PopupMenuItem(
                          key: ValueKey('flash-sale-${product.id}'),
                          value: () =>
                              showFlashSaleSheet(context, ref, product),
                          child: Text(product.onSale
                              ? tr('Change flash sale')
                              : tr('Flash sale')),
                        ),
                        PopupMenuItem(
                          value: () => _confirmToggleActive(product),
                          child: Text(product.isActive
                              ? tr('Deactivate')
                              : tr('Reactivate')),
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
    );
  }

  // ---- More: everything else a shop can do, all in one place ----

  Widget _moreTab(String uid) {
    Widget tile(IconData icon, String label, VoidCallback onTap,
            {Color? color}) =>
        ListTile(
          leading: Icon(icon, color: color ?? AppColors.primary),
          title: Text(label, style: TextStyle(color: color)),
          trailing: Icon(Icons.chevron_right, color: AppColors.muted),
          onTap: onTap,
        );

    Widget group(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                child: Text(title,
                    style: TextStyle(
                        fontSize: AppText.small,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted)),
              ),
              Card(child: Column(children: children)),
            ],
          ),
        );

    return ListView(
      padding:
          EdgeInsets.fromLTRB(16, 16, 16, 16 + CurvyNavBar.clearance(context)),
      children: [
        group(tr('Sell'), [
          tile(Icons.point_of_sale, tr('Counter sales'),
              () => context.push(RouteNames.sellerCounterSales)),
          tile(Icons.checklist_outlined, tr('Pooja kits'),
              () => context.push(RouteNames.sellerKits)),
          tile(Icons.local_offer_outlined, tr('Coupons'),
              () => context.push(RouteNames.sellerCoupons)),
          tile(Icons.forum_outlined, tr('Buyer questions'),
              () => context.push(RouteNames.sellerQuestions)),
          tile(Icons.self_improvement_outlined, tr('Puja services'),
              () => context.push(RouteNames.sellerServices)),
        ]),
        group(tr('Money'), [
          tile(Icons.account_balance_wallet_outlined, tr('Payouts'),
              () => context.push(RouteNames.sellerSettlement)),
          tile(Icons.bar_chart_outlined, tr('Sales report'),
              () => context.push(RouteNames.sellerReports)),
          tile(Icons.insights_outlined, tr('Insights'),
              () => context.push(RouteNames.sellerInsights)),
        ]),
        group(tr('My shop'), [
          tile(Icons.edit_note_outlined, tr('Shop profile'),
              () => context.push(RouteNames.sellerShopProfile)),
          tile(Icons.visibility_outlined, tr('View my shop'),
              () => context.push(RouteNames.shopPath(uid))),
        ]),
        group(tr('App'), [
          tile(Icons.palette_outlined, tr('Appearance'),
              () => showAppearanceSheet(context, ref)),
          const BiometricSwitch(),
          tile(Icons.privacy_tip_outlined, tr('Privacy Policy'),
              () => openPrivacyPolicy(context)),
          tile(Icons.logout, tr('Logout'), logout),
          tile(Icons.delete_outline, tr('Delete account'), _deleteAccount,
              color: AppColors.error),
        ]),
      ],
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Text(label,
          style: TextStyle(
              color: color,
              fontSize: AppText.micro,
              fontWeight: FontWeight.w600)),
    );
  }
}

/// The last 7 days' sales as small bars on the sales card (today brightest),
/// so a seller sees at a glance whether the week is up or down.
class _WeekBars extends StatelessWidget {
  final List<double> sales;
  const _WeekBars({required this.sales});

  @override
  Widget build(BuildContext context) {
    final peak = sales.fold<double>(0, (a, b) => b > a ? b : a);
    return Semantics(
      label: tr('Sales over the last 7 days'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            key: const ValueKey('week-bars'),
            height: 36,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < sales.length; i++) ...[
                  Expanded(
                    child: Container(
                      // Days with no sales still show a stub.
                      height: peak == 0 ? 3 : 3 + 33 * (sales[i] / peak),
                      decoration: BoxDecoration(
                        color: Colors.white
                            .withValues(alpha: i == sales.length - 1 ? 1 : 0.4),
                        borderRadius: BorderRadius.circular(AppRadius.xs / 2),
                      ),
                    ),
                  ),
                  if (i < sales.length - 1) const SizedBox(width: AppSpace.xs),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Row(
            children: [
              Text(tr('Last 7 days'),
                  style: const TextStyle(
                      color: Colors.white70, fontSize: AppText.caption)),
              const Spacer(),
              Text(tr('Today'),
                  style: const TextStyle(
                      color: Colors.white70, fontSize: AppText.caption)),
            ],
          ),
        ],
      ),
    );
  }
}

/// "How many did you get?": quick amounts or any number.
class _RestockSheet extends StatefulWidget {
  final Product product;
  const _RestockSheet({required this.product});

  @override
  State<_RestockSheet> createState() => _RestockSheetState();
}

class _RestockSheetState extends State<_RestockSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typed = int.tryParse(_controller.text.trim()) ?? 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.xxl, 0, AppSpace.xxl,
          AppSpace.xxl + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Add stock'),
              style: TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.title,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: AppSpace.xs),
          Text(
              tr('{0} · {1} in stock now',
                  [widget.product.name, widget.product.stock]),
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              for (final n in const [5, 10, 25]) ...[
                Expanded(
                  child: OutlinedButton(
                    key: ValueKey('restock-add-$n'),
                    onPressed: () => Navigator.pop(context, n),
                    child: Text('+$n'),
                  ),
                ),
                if (n != 25) const SizedBox(width: AppSpace.sm),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(hintText: tr('Other amount')),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              ElevatedButton(
                onPressed:
                    typed > 0 ? () => Navigator.pop(context, typed) : null,
                style:
                    ElevatedButton.styleFrom(minimumSize: const Size(88, 52)),
                child: Text(tr('Add')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
