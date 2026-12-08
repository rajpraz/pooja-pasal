import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/business/presentation/widgets/statement_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Every shop and what is owed either way.
class AdminSettlementsPage extends ConsumerWidget {
  const AdminSettlementsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(shopBalancesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Seller Payouts'))),
      body: balances.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
        data: (shops) => shops.isEmpty
            ? Center(child: Text(tr('No sellers yet')))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final shop in shops)
                    Card(
                      child: ListTile(
                        onTap: () => context.push(
                            RouteNames.adminSettlementPath(shop.sellerId)),
                        title: Text(shop.shopName),
                        subtitle: Text(shop.summary.balance > 0
                            ? tr('You owe this shop')
                            : shop.summary.balance < 0
                                ? tr('Shop owes you')
                                : tr('Settled')),
                        trailing: Text(rupees(shop.summary.balance.abs()),
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: shop.summary.balance > 0
                                    ? AppColors.error
                                    : AppColors.success)),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
