import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/features/admin/orders/presentation/providers/admin_order_filter_provider.dart';
import 'package:pooja_pasal/features/admin/shared/admin_bottom_nav.dart';
import 'package:pooja_pasal/features/admin/shared/admin_order_row.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

String _filterLabel(String? status) => status == null
    ? tr('All')
    : L10n.nepali
        ? trCode(status)
        : status[0].toUpperCase() + status.substring(1);

/// Every order across every buyer, most recent 200 (bounded — see
/// `adminAllOrdersProvider`), newest first, searchable by buyer, phone or
/// order number. Tap through to `AdminOrderDetailPage` for full
/// item/buyer/statusHistory detail and status changes.
class AdminOrdersPage extends ConsumerStatefulWidget {
  final String? initialStatus;
  final String? routeUri;

  const AdminOrdersPage({super.key, this.initialStatus, this.routeUri});

  @override
  ConsumerState<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends ConsumerState<AdminOrdersPage> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    _syncInitialFilter();
  }

  @override
  void didUpdateWidget(AdminOrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.routeUri != oldWidget.routeUri) {
      _syncInitialFilter();
    }
  }

  void _syncInitialFilter() {
    final status = widget.initialStatus;
    if (status != null && adminOrderFilterTabs.contains(status)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(adminOrderStatusFilterProvider.notifier).set(status);
        }
      });
    }
  }

  bool _search(PoojaOrder o) {
    final q = _query.trim().toLowerCase().replaceFirst('#', '');
    if (q.isEmpty) return true;
    return '${o.id} ${o.customerName} ${o.customerPhone}'
        .toLowerCase()
        .contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(adminAllOrdersProvider);
    final activeFilter = ref.watch(adminOrderStatusFilterProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Orders'))),
      extendBody: true,
      bottomNavigationBar: BottomNavShellScope.hasShell(context)
          ? null
          : const AdminBottomNav(currentIndex: 1),
      body: ordersAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load orders'),
            error: err,
            onRetry: () => ref.invalidate(adminAllOrdersProvider)),
        data: (allOrders) {
          if (allOrders.isEmpty) {
            return EmptyView(
              icon: Icons.receipt_long_outlined,
              title: tr('No orders yet'),
              subtitle: tr('Orders placed by buyers will show up here.'),
            );
          }
          final searched = allOrders.where(_search).toList()
            ..sort((a, b) => (b.createdAt ?? DateTime(0))
                .compareTo(a.createdAt ?? DateTime(0)));
          final orders = activeFilter == null
              ? searched
              : searched.where((o) => o.status == activeFilter).toList();

          return Column(
            children: [
              AdminSearchField(
                hint: tr('Search by buyer, phone or order #'),
                onChanged: (v) => setState(() => _query = v),
              ),
              AdminFilterChips<String?>(
                values: adminOrderFilterTabs,
                selected: activeFilter,
                label: _filterLabel,
                count: (tab) => tab == null
                    ? searched.length
                    : searched.where((o) => o.status == tab).length,
                onSelected: (tab) =>
                    ref.read(adminOrderStatusFilterProvider.notifier).set(tab),
              ),
              Expanded(
                child: orders.isEmpty
                    ? EmptyView(
                        icon: _query.isEmpty
                            ? Icons.filter_list_off
                            : Icons.search_off,
                        title: _query.isEmpty
                            ? tr('No {0} orders',
                                [_filterLabel(activeFilter).toLowerCase()])
                            : tr('No orders match "{0}"', [_query.trim()]),
                        subtitle: tr('Try a different filter.'),
                      )
                    : RefreshIndicator(
                        onRefresh: () async =>
                            ref.invalidate(adminAllOrdersProvider),
                        child: ListView.builder(
                          padding: EdgeInsets.fromLTRB(
                              16, 6, 16, 24 + CurvyNavBar.clearance(context)),
                          itemCount: orders.length,
                          itemBuilder: (context, index) => AdminCard(
                            padding: EdgeInsets.zero,
                            child: AdminOrderRow(order: orders[index]),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
