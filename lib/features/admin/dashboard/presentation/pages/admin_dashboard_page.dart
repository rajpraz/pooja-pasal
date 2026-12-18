import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/app/theme/appearance_sheet.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/plain_ui.dart';
import 'package:pooja_pasal/features/admin/analytics/admin_analytics.dart';
import 'package:pooja_pasal/features/admin/analytics/analytics_widgets.dart';
import 'package:pooja_pasal/features/admin/dashboard/domain/entities/admin_dashboard_stats.dart';
import 'package:pooja_pasal/features/admin/dashboard/presentation/providers/admin_dashboard_providers.dart';
import 'package:pooja_pasal/features/admin/shared/admin_bottom_nav.dart';
import 'package:pooja_pasal/features/admin/shared/admin_order_row.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';

/// The admin's home, kept calm: revenue for the chosen period with a light
/// chart, three supporting numbers, what needs doing, the next festival,
/// recent orders, and what is selling. Neutral surfaces, one accent.
class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminDashboardStatsProvider);
    final period = ref.watch(analyticsPeriodProvider);
    final analyticsAsync = ref.watch(adminAnalyticsProvider(period));
    // Keep the last numbers on screen while another period loads.
    final analytics = analyticsAsync.value;
    final name = ref.watch(currentUserDocProvider).value?.name.trim() ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      bottomNavigationBar: BottomNavShellScope.hasShell(context)
          ? null
          : const AdminBottomNav(currentIndex: 0),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminDashboardStatsProvider);
            ref.invalidate(adminAnalyticsProvider(period));
            ref.invalidate(adminAllOrdersProvider);
          },
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                20, 12, 20, 32 + CurvyNavBar.clearance(context)),
            children: [
              _Header(name: name.isEmpty ? tr('Admin') : name.split(' ').first),
              const SizedBox(height: AppSpace.xl),
              _PeriodTabs(
                value: period,
                onChanged: (p) =>
                    ref.read(analyticsPeriodProvider.notifier).set(p),
              ),
              const SizedBox(height: AppSpace.xxl),
              if (analytics == null && analyticsAsync.hasError)
                ErrorView(
                  compact: true,
                  title: tr('Could not load sales'),
                  error: analyticsAsync.error!,
                  onRetry: () => ref.invalidate(adminAnalyticsProvider(period)),
                )
              else if (analytics == null)
                const LoadingBlock(height: 260)
              else ...[
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: analyticsAsync.isLoading ? 0.5 : 1,
                  child: _Revenue(data: analytics),
                ),
                const SizedBox(height: AppSpace.xl),
                _KpiStrip(data: analytics),
              ],
              ...statsAsync.when(
                loading: () => const [
                  SizedBox(height: AppSpace.xxl),
                  LoadingBlock(height: 120),
                ],
                error: (err, _) => [
                  const SizedBox(height: AppSpace.xxl),
                  ErrorView(
                      compact: true,
                      title: tr('Could not load dashboard'),
                      error: err,
                      onRetry: () =>
                          ref.invalidate(adminDashboardStatsProvider)),
                ],
                data: (stats) => [
                  SectionTitle(tr('To do')),
                  _TodoList(stats: stats),
                ],
              ),
              if (analytics != null) ...[
                SectionTitle(tr('Next festival')),
                _FestivalRow(festival: analytics.nextFestival),
              ],
              SectionTitle(tr('Recent orders'),
                  action: tr('See all'),
                  onAction: () => context.go(RouteNames.adminOrders)),
              const _RecentOrders(),
              if (analytics != null) ...[
                SectionTitle(tr('Top products')),
                _TopProducts(products: analytics.topProducts),
                SectionTitle(tr('Sales by category')),
                _Categories(categories: analytics.categories),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  final String name;

  const _Header({required this.name});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return tr('Good morning');
    if (h < 17) return tr('Good afternoon');
    return tr('Good evening');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_greeting(),
                  style: TextStyle(
                      fontSize: AppText.body, color: AppColors.muted)),
              const SizedBox(height: AppSpace.xxs),
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontFamily: AppText.headingFamily,
                      fontFamilyFallback: AppText.headingFallback,
                      fontSize: AppText.display,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: AppColors.text)),
            ],
          ),
        ),
        IconButton(
          tooltip: tr('Appearance'),
          style: IconButton.styleFrom(
            side: BorderSide(color: AppColors.border),
          ),
          icon: Icon(Icons.tune_rounded, color: AppColors.text, size: 20),
          onPressed: () => showAppearanceSheet(context, ref),
        ),
      ],
    );
  }
}

/// 7 days / 30 days / 12 months as a quiet segmented control.
class _PeriodTabs extends StatelessWidget {
  final AnalyticsPeriod value;
  final ValueChanged<AnalyticsPeriod> onChanged;

  const _PeriodTabs({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final labels = {
      AnalyticsPeriod.week: tr('7 days'),
      AnalyticsPeriod.month: tr('30 days'),
      AnalyticsPeriod.year: tr('12 months'),
    };
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.text.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          for (final p in AnalyticsPeriod.values)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(p),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p == value
                        ? (Theme.of(context).brightness == Brightness.dark
                            ? AppColors.of(context).text.withValues(alpha: 0.14)
                            : AppColors.of(context).surface)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    boxShadow: p == value
                        ? [
                            BoxShadow(
                                color: AppColors.shadow,
                                blurRadius: 4,
                                offset: const Offset(0, 1)),
                          ]
                        : null,
                  ),
                  child: Text(labels[p]!,
                      style: TextStyle(
                          fontSize: AppText.bodySmall,
                          fontWeight:
                              p == value ? FontWeight.w600 : FontWeight.w500,
                          color:
                              p == value ? AppColors.text : AppColors.muted)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "↑ 18%" or "↓ 4%" as plain coloured text, or nothing to compare with.
class _Change extends StatelessWidget {
  final Kpi kpi;
  final double size;

  const _Change({required this.kpi, this.size = 12});

  @override
  Widget build(BuildContext context) {
    final change = kpi.change;
    if (change == null) {
      return Text(kpi.value > 0 ? tr('New') : '—',
          style: TextStyle(fontSize: size, color: AppColors.muted));
    }
    final up = change >= 0;
    final pct = change.abs() * 100;
    final text = up && pct >= 200
        ? '${formatCount(change + 1 >= 10 ? (change + 1).round() : double.parse((change + 1).toStringAsFixed(1)))}×'
        : pct >= 100
            ? '${formatCount(pct.round())}%'
            : '${formatCount(double.parse(pct.toStringAsFixed(1)))}%';
    return Text('${up ? '↑' : '↓'} $text',
        style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w600,
            color: up ? AppColors.success : AppColors.error));
  }
}

class _Revenue extends StatelessWidget {
  final AdminAnalytics data;

  const _Revenue({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('Revenue'),
            style:
                TextStyle(fontSize: AppText.bodySmall, color: AppColors.muted)),
        const SizedBox(height: AppSpace.xs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(formatRs(data.revenue.value),
              style: TextStyle(
                  fontSize: AppText.brand,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                  color: AppColors.text)),
        ),
        const SizedBox(height: AppSpace.sm),
        Row(
          children: [
            _Change(kpi: data.revenue, size: 13),
            const SizedBox(width: AppSpace.sm),
            Flexible(
              child: Text(comparedWith(data.period),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: AppText.bodySmall, color: AppColors.muted)),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.lg),
        SalesChart(data: data, compact: true),
      ],
    );
  }
}

/// Orders, average order and new buyers in one card, split by hairlines.
class _KpiStrip extends StatelessWidget {
  final AdminAnalytics data;

  const _KpiStrip({required this.data});

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, String value, Kpi kpi) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: AppText.small, color: AppColors.muted)),
                const SizedBox(height: AppSpace.sm),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: TextStyle(
                          fontSize: AppText.title,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text)),
                ),
                const SizedBox(height: AppSpace.xs),
                _Change(kpi: kpi),
              ],
            ),
          ),
        );
    Widget rule() => VerticalDivider(width: 1, color: AppColors.border);

    return PlainCard(
      child: IntrinsicHeight(
        child: Row(
          children: [
            cell(tr('Orders'), formatCount(data.orders.value.round()),
                data.orders),
            rule(),
            cell(
                tr('Average order'),
                formatRs(data.averageOrder.value.roundToDouble()),
                data.averageOrder),
            rule(),
            cell(tr('New buyers'), formatCount(data.newBuyers.value.round()),
                data.newBuyers),
          ],
        ),
      ),
    );
  }
}

class _TodoList extends StatelessWidget {
  final AdminDashboardStats stats;

  const _TodoList({required this.stats});

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        Icons.how_to_reg_outlined,
        tr('Seller applications to review'),
        stats.pendingSellerApplications,
        RouteNames.adminSellers,
      ),
      (
        Icons.local_shipping_outlined,
        tr('Orders not shipped yet'),
        stats.ordersToFulfil,
        '${RouteNames.adminOrders}?status=pending',
      ),
      (
        Icons.remove_shopping_cart_outlined,
        tr('Products out of stock'),
        stats.outOfStockProducts,
        '${RouteNames.adminProducts}?filter=lowStock',
      ),
      (
        Icons.inventory_2_outlined,
        tr('Products running low'),
        stats.lowStockProducts,
        '${RouteNames.adminProducts}?filter=lowStock',
      ),
    ].where((i) => i.$3 > 0).toList();

    if (items.isEmpty) {
      return PlainCard(
        child: PlainRow(
          leading: Icon(Icons.check_circle_outline_rounded,
              size: 20, color: AppColors.success),
          title: tr('All caught up. Nothing needs you right now.'),
        ),
      );
    }
    return plainRows(indent: 46, [
      for (final (icon, title, count, route) in items)
        PlainRow(
          leading: Icon(icon, size: 20, color: AppColors.muted),
          title: title,
          trailing: Container(
            constraints: const BoxConstraints(minWidth: 26),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            alignment: Alignment.center,
            child: Text(formatCount(count),
                style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentStrong)),
          ),
          onTap: () => context.go(route),
        ),
    ]);
  }
}

/// The next festival as one row: its date, how far away it is, and how
/// many products are running low for it.
class _FestivalRow extends StatelessWidget {
  final NextFestival? festival;

  const _FestivalRow({required this.festival});

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final f = festival;
    if (f == null) {
      return PlainCard(
        child: PlainRow(
          leading: Icon(Icons.event_outlined, size: 20, color: AppColors.muted),
          title: tr('Add festival dates'),
          onTap: () => context.push(RouteNames.adminCalendar),
        ),
      );
    }
    final when = switch (f.daysAway) {
      0 => tr('Today'),
      1 => tr('Tomorrow'),
      _ => tr('in {0} days', [formatCount(f.daysAway)]),
    };
    final low = f.stockAlerts.length;
    final details = [
      when,
      if (f.productsOnSale > 0)
        tr('{0} on sale', [formatCount(f.productsOnSale)]),
      if (f.lastYearRevenue > 0)
        tr('{0} last year', [formatRs(f.lastYearRevenue)]),
    ].join(' · ');

    return PlainCard(
      child: PlainRow(
        leading: Container(
          width: 46,
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(tr(_months[f.date.month - 1]).toUpperCase(),
                  style: TextStyle(
                      fontSize: AppText.micro,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: AppColors.accentStrong)),
              Text(formatCount(f.date.day),
                  style: TextStyle(
                      fontSize: AppText.title,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text)),
            ],
          ),
        ),
        title: f.name,
        subtitle: details,
        trailing: low > 0
            ? Text(tr('{0} low', [formatCount(low)]),
                style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error))
            : null,
        onTap: () => low > 0
            ? context.go('${RouteNames.adminProducts}?filter=lowStock')
            : context.push(RouteNames.adminCalendar),
      ),
    );
  }
}

class _RecentOrders extends ConsumerWidget {
  const _RecentOrders();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(adminAllOrdersProvider).value;
    if (orders == null) return const LoadingBlock(height: 150);
    if (orders.isEmpty) {
      return PlainCard(child: PlainRow(title: tr('No orders yet')));
    }
    final latest = [...orders]..sort((a, b) =>
        (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    return plainRows(indent: 66, [
      for (var i = 0; i < latest.length && i < 3; i++)
        AdminOrderRow(order: latest[i], dense: true),
    ]);
  }
}

class _TopProducts extends StatelessWidget {
  final List<TopProduct> products;

  const _TopProducts({required this.products});

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return PlainCard(
          child: PlainRow(title: tr('No sales in this period yet.')));
    }
    return plainRows(indent: 42, [
      for (var i = 0; i < products.length; i++)
        PlainRow(
          leading: SizedBox(
            width: 16,
            child: Text(formatCount(i + 1),
                style: TextStyle(
                    fontSize: AppText.bodySmall,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted)),
          ),
          title: products[i].name,
          subtitle: tr('{0} sold', [formatCount(products[i].units)]),
          trailing: Text(formatRs(products[i].revenue),
              style: TextStyle(
                  fontSize: AppText.body,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text)),
        ),
    ]);
  }
}

/// Each category's share of revenue as a thin bar, all in the one accent.
class _Categories extends StatelessWidget {
  final List<CategorySales> categories;

  const _Categories({required this.categories});

  @override
  Widget build(BuildContext context) {
    final total = categories.fold<double>(0, (a, c) => a + c.revenue);
    if (total == 0) {
      return PlainCard(
          child: PlainRow(title: tr('No sales in this period yet.')));
    }
    return PlainCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        child: Column(
          children: [
            for (final c in categories)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(tr(c.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: AppText.bodySmall,
                                  color: AppColors.text)),
                        ),
                        Text(formatRs(c.revenue),
                            style: TextStyle(
                                fontSize: AppText.small,
                                color: AppColors.muted)),
                        SizedBox(
                          width: 44,
                          child: Text(
                              c.revenue / total < 0.005
                                  ? '<${formatCount(1)}%'
                                  : '${formatCount((c.revenue / total * 100).round())}%',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  fontSize: AppText.bodySmall,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.text)),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.sm),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: c.revenue / total,
                        minHeight: 5,
                        color: AppColors.accent,
                        backgroundColor: AppColors.text.withValues(alpha: 0.06),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
