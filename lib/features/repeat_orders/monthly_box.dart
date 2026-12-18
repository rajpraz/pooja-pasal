import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/planner/planner_pages.dart';
import 'package:pooja_pasal/features/planner/puja_occasions.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';

/// What a home shrine uses up each month, by how to find it in the shop.
const monthlyBoxSlots = <List<String>>[
  ['ghee', 'ghiu'],
  ['agarbatti', 'incense', 'dhoop'],
  ['batti', 'wick', 'cotton'],
  ['camphor', 'kapur'],
  ['sindoor', 'abir', 'tika'],
];

/// One in-stock product per slot (the cheapest), never the same twice.
List<CartItem> monthlyBoxItems(List<Product> products) {
  final picked = <String>{};
  final items = <CartItem>[];
  for (final keywords in monthlyBoxSlots) {
    final options = products
        .where((p) =>
            p.isActive &&
            !p.isOutOfStock &&
            !picked.contains(p.id) &&
            matchesKeywords(p, keywords))
        .toList()
      ..sort((a, b) => a.price.compareTo(b.price));
    final best = options.firstOrNull;
    if (best == null) continue;
    picked.add(best.id);
    items.add(CartItem(
        productId: best.id,
        name: best.name,
        price: best.price,
        qty: 1,
        image: best.image,
        sellerId: best.sellerId));
  }
  return items;
}

/// "Monthly essentials box": ghee, incense, wicks and the rest, delivered
/// every month as a repeat order the buyer can edit before saving.
class MonthlyBoxCard extends ConsumerStatefulWidget {
  const MonthlyBoxCard({super.key});

  @override
  ConsumerState<MonthlyBoxCard> createState() => _MonthlyBoxCardState();
}

class _MonthlyBoxCardState extends ConsumerState<MonthlyBoxCard> {
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      final products =
          await ref.read(productsWhereProvider(plannerQuery).future);
      final items = monthlyBoxItems(products);
      if (!mounted) return;
      if (items.isEmpty) {
        showMessage(context, tr('These items are not in the shop right now.'));
        return;
      }
      await context.push(RouteNames.newRepeatOrder,
          extra: (items: items, frequency: 'monthly'));
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      key: const ValueKey('monthly-box'),
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: AppCard.decoration(context: context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.inventory_2_outlined, color: colors.primary, size: 28),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(tr('Monthly essentials box'),
                  style: AppText.heading(16, color: colors.text)),
            ),
          ]),
          const SizedBox(height: AppSpace.xs),
          Text(tr('Ghee, incense, wicks, camphor and sindoor every month.'),
              style: TextStyle(color: colors.muted)),
          const SizedBox(height: AppSpace.sm),
          FilledButton(
            key: const ValueKey('monthly-box-start'),
            onPressed: _busy ? null : _start,
            child: Text(tr('Set up')),
          ),
        ],
      ),
    );
  }
}
