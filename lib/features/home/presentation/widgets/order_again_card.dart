import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/reorder_action.dart';

/// The buyer's last delivered order, one tap from the cart again. Puja
/// samagri is bought over and over, so the second order should be the
/// easiest one. Takes no space for a first-time buyer.
class OrderAgainCard extends ConsumerWidget {
  const OrderAgainCard({super.key});

  /// The most recent order that actually arrived.
  static PoojaOrder? lastDelivered(List<PoojaOrder> orders) {
    final delivered = orders.where((o) => o.status == 'delivered').toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000))
          .compareTo(a.createdAt ?? DateTime(2000)));
    return delivered.firstOrNull;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    final orders = ref.watch(buyerOrdersProvider(uid)).value ?? const [];
    final last = lastDelivered(orders);
    if (last == null || last.items.isEmpty) return const SizedBox.shrink();

    final s = S.of(context);
    final names = last.items.take(2).map((i) => i.name).join(', ');
    final more = last.items.length - 2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(children: [
            Icon(Icons.replay_rounded, color: AppColors.accentStrong),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Order again'),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(more > 0 ? tr('{0} and {1} more', [names, more]) : names,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: AppText.small, color: AppColors.muted)),
                  Text(
                      s.money(
                          last.subtotal > 0 ? last.subtotal : last.totalAmount),
                      style: TextStyle(
                          fontSize: AppText.small, color: AppColors.muted)),
                ],
              ),
            ),
            OutlinedButton(
              key: const ValueKey('order-again'),
              onPressed: () => reorder(context, ref, last),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14)),
              child: Text(tr('Add to cart')),
            ),
          ]),
        ),
      ),
    );
  }
}
