import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/business/domain/settlement.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Every shop and what is owed either way: totals first, then the shops
/// with money outstanding, then those that are settled.
class AdminSettlementsPage extends ConsumerWidget {
  const AdminSettlementsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(shopBalancesProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Seller Payouts')), actions: [
        IconButton(
          key: const ValueKey('payouts-export'),
          tooltip: tr('Download spreadsheet'),
          icon: const Icon(Icons.download_rounded),
          onPressed: () => openPrintable(context, ref,
              () => ref.read(businessDataSourceProvider).settlementsCsvUrl()),
        ),
      ]),
      body: balances.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load payouts'),
            error: e,
            onRetry: () => ref.invalidate(shopBalancesProvider)),
        data: (shops) {
          if (shops.isEmpty) {
            return EmptyView(
              icon: Icons.account_balance_wallet_outlined,
              title: tr('No sellers yet'),
              subtitle: tr(
                  'Once shops start selling, what you owe them (and what they owe you) shows up here.'),
            );
          }
          final sorted = [...shops]..sort((a, b) =>
              b.summary.balance.abs().compareTo(a.summary.balance.abs()));
          final youOwe = shops
              .where((s) => s.summary.balance > 0)
              .fold<double>(0, (a, s) => a + s.summary.balance);
          final theyOwe = shops
              .where((s) => s.summary.balance < 0)
              .fold<double>(0, (a, s) => a - s.summary.balance);

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(shopBalancesProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _TotalTile(
                        label: tr('You owe shops'),
                        amount: youOwe,
                        color: AppColors.error,
                        icon: Icons.north_east_rounded,
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: _TotalTile(
                        label: tr('Shops owe you'),
                        amount: theyOwe,
                        color: AppColors.success,
                        icon: Icons.south_west_rounded,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                  child: Text(
                      tr(
                          'Online payments come to you, so you owe the shop its earnings. Cash on delivery goes to the shop, so it owes you the commission. Tap a shop to see its statement and record a payment.'),
                      style: TextStyle(
                          color: AppColors.muted,
                          fontSize: AppText.small,
                          height: 1.4)),
                ),
                SectionHeader(title: tr('Shops')),
                for (final shop in sorted) _ShopRow(shop: shop),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TotalTile extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final IconData icon;

  const _TotalTile({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final zero = amount == 0;
    return AdminCard(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                    color: (zero ? AppColors.muted : color)
                        .withValues(alpha: 0.12),
                    shape: BoxShape.circle),
                child:
                    Icon(icon, size: 14, color: zero ? AppColors.muted : color),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.muted, fontSize: AppText.small)),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(formatRs(amount),
                style: TextStyle(
                    fontSize: AppText.number,
                    fontWeight: FontWeight.w800,
                    color: zero ? AppColors.text : color)),
          ),
        ],
      ),
    );
  }
}

class _ShopRow extends StatelessWidget {
  final ShopBalance shop;

  const _ShopRow({required this.shop});

  @override
  Widget build(BuildContext context) {
    final balance = shop.summary.balance;
    final (label, color) = balance > 0
        ? (tr('You owe'), AppColors.error)
        : balance < 0
            ? (tr('Owes you'), AppColors.success)
            : (tr('Settled'), AppColors.muted);
    return AdminCard(
      onTap: () => context.push(RouteNames.adminSettlementPath(shop.sellerId)),
      child: Row(
        children: [
          InitialAvatar(name: shop.shopName),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(shop.shopName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: AppColors.text)),
                const SizedBox(height: AppSpace.xxs),
                Text(
                    [
                      if (shop.summary.settledOrders == 1)
                        tr('1 order')
                      else
                        tr('{0} orders', [shop.summary.settledOrders]),
                      if (shop.summary.grossSales > 0)
                        tr('{0} sales', [formatRs(shop.summary.grossSales)]),
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.muted, fontSize: AppText.small)),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (balance != 0)
                Text(formatRs(balance.abs()),
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.text)),
              const SizedBox(height: AppSpace.xs),
              StatusPill(
                label: label,
                color: color,
                icon: balance == 0 ? Icons.check_rounded : null,
              ),
            ],
          ),
          Icon(Icons.chevron_right, color: AppColors.muted),
        ],
      ),
    );
  }
}
