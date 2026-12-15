import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/domain/order_labels.dart';

/// Where each shop has got with its part of the order, and its bill.
class ShopPartsCard extends ConsumerWidget {
  final PoojaOrder order;

  const ShopPartsCard({super.key, required this.order});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Column(
        children: [
          if (order.isShared)
            ListTile(
              dense: true,
              title: Text(tr('Each shop delivers its own items'),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          for (final shop in order.shops)
            ListTile(
              key: ValueKey('shop-part-${shop.sellerId}'),
              leading: Icon(Icons.storefront_outlined, color: AppColors.accent),
              title: Text(shop.shopName),
              subtitle: Text(
                  '${orderStatusLabel(shop.status, pickup: order.isPickup)} · ${s.money(shop.payable)}'),
              trailing: shop.billReady
                  ? TextButton(
                      onPressed: () => openPrintable(
                          context,
                          ref,
                          () => ref
                              .read(businessDataSourceProvider)
                              .orderBillUrl(order.id, sellerId: shop.sellerId)),
                      child: Text(tr('Bill')),
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}
