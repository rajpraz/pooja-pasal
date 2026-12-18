import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/cart/domain/cart_groups.dart';

/// Heading above one shop's items: its name, what its delivery costs, and
/// how close the order is to that shop's free delivery.
class CartShopHeader extends StatelessWidget {
  final CartShopGroup group;

  const CartShopHeader({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final shop = group.shop;
    if (shop == null) return const SizedBox.shrink();
    final s = S.of(context);
    final away = group.awayFromFreeDelivery;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.storefront_outlined, size: 18, color: AppColors.primary),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(shop.shopName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: AppText.body, fontWeight: FontWeight.w700)),
            ),
            Text(
                shop.deliveryFee == 0
                    ? tr('Free delivery')
                    : tr('Delivery {0}', [s.money(shop.deliveryFee)]),
                style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w600,
                    color: shop.deliveryFee == 0
                        ? AppColors.success
                        : AppColors.muted)),
          ]),
          if (away != null) ...[
            const SizedBox(height: AppSpace.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                key: const ValueKey('free-delivery-progress'),
                value: group.progress,
                minHeight: 6,
                backgroundColor: AppColors.border,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(tr('Add {0} more for free delivery', [s.money(away)]),
                style:
                    TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          ] else if (group.freeDeliveryEarned) ...[
            const SizedBox(height: AppSpace.xs),
            Row(children: [
              Icon(Icons.check_circle, size: 14, color: AppColors.success),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(tr('You got free delivery from this shop'),
                    style: TextStyle(
                        fontSize: AppText.small, color: AppColors.success)),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}
