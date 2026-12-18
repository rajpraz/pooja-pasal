import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';

/// Delivery companies and the shop's own rider, as the API names them.
const courierIds = ['own_rider', 'pathao', 'upaya', 'ncm', 'other'];

String courierLabel(String? id) => switch (id) {
      'own_rider' => tr("Shop's own rider"),
      'pathao' => 'Pathao',
      'upaya' => 'Upaya',
      'ncm' => 'Nepal Can Move',
      _ => tr('Other courier'),
    };

/// "Out with Pathao · PTH123", with Track and Call buttons, for each shop
/// that shared delivery details.
class DeliveryTrackingCard extends ConsumerWidget {
  final PoojaOrder order;
  const DeliveryTrackingCard({super.key, required this.order});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parts = order.shops.where((s) => s.hasTracking).toList();
    if (parts.isEmpty) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    final open = ref.read(linkOpenerProvider);
    final multiShop = order.shops.length > 1;
    return Container(
      key: const ValueKey('delivery-tracking'),
      margin: const EdgeInsets.only(top: AppSpace.lg),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: AppCard.decoration(context: context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.delivery_dining_outlined, color: colors.primary),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(tr('Delivery'),
                  style: AppText.heading(16, color: colors.text)),
            ),
          ]),
          for (final part in parts) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
                [
                  if (multiShop) part.shopName,
                  courierLabel(part.courier),
                  if (part.trackingCode != null) part.trackingCode!,
                ].join(' · '),
                style:
                    TextStyle(fontWeight: FontWeight.w600, color: colors.text)),
            if (part.riderName != null)
              Text(tr('Rider: {0}', [part.riderName]),
                  style: TextStyle(color: colors.muted)),
            Wrap(
              spacing: AppSpace.sm,
              children: [
                if (part.trackingUrl != null)
                  TextButton.icon(
                    key: ValueKey('track-${part.sellerId}'),
                    onPressed: () => open(Uri.parse(part.trackingUrl!)),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(tr('Track parcel')),
                  ),
                if (part.riderPhone != null)
                  TextButton.icon(
                    key: ValueKey('call-rider-${part.sellerId}'),
                    onPressed: () =>
                        open(Uri(scheme: 'tel', path: part.riderPhone)),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: Text(tr('Call rider')),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
