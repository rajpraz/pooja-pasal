import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/shops/domain/shop.dart';
import 'package:pooja_pasal/features/shops/presentation/shop_providers.dart';

/// What getting this product costs and where it can be delivered, shown
/// before the buyer adds it to the cart: the shop's delivery fee, its free
/// delivery limit, the cities it serves, and pickup.
class ProductDeliveryInfo extends ConsumerWidget {
  final String sellerId;

  const ProductDeliveryInfo({super.key, required this.sellerId});

  /// The lines to show for [shop], in plain words.
  static List<(IconData, String)> lines(Shop shop, S s) => [
        (
          Icons.local_shipping_outlined,
          shop.deliveryFee == 0
              ? tr('Free delivery')
              : shop.freeDeliveryThreshold > 0
                  ? tr('Delivery {0} · free above {1}', [
                      s.money(shop.deliveryFee),
                      s.money(shop.freeDeliveryThreshold)
                    ])
                  : tr('Delivery {0}', [s.money(shop.deliveryFee)]),
        ),
        (
          Icons.map_outlined,
          shop.deliveryAreas.isEmpty
              ? tr('Delivers anywhere in Nepal')
              : tr('Delivers to {0}', [shop.deliveryAreas.map(tr).join(', ')]),
        ),
        if (shop.offersPickup)
          (Icons.storefront_outlined, tr('Pickup from the shop is free')),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (sellerId.isEmpty) return const SizedBox.shrink();
    final shop = ref.watch(shopProvider(sellerId)).value;
    if (shop == null) return const SizedBox.shrink();
    final s = S.of(context);
    return Container(
      key: const ValueKey('product-delivery-info'),
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (icon, text) in lines(shop, s))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Icon(icon, size: 16, color: AppColors.primary),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                    child: Text(text,
                        style: const TextStyle(fontSize: AppText.bodySmall))),
              ]),
            ),
        ],
      ),
    );
  }
}
