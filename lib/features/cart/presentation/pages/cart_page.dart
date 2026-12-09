import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/domain/cart_groups.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_line_validation.dart';
import 'package:pooja_pasal/features/cart/domain/pricing_service.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/widgets/cart_shop_header.dart';
import 'package:pooja_pasal/features/checkout/presentation/checkout_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class CartPage extends ConsumerWidget {
  const CartPage({super.key});

  Future<void> _updateQty(BuildContext context, WidgetRef ref, String uid,
      CartLineValidation line, int delta) async {
    try {
      await ref
          .read(cartControllerProvider.notifier)
          .updateQty(uid, line.item.productId, line.item.qty + delta);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              tr('Could not update cart: {0}', [friendlyErrorMessage(e)]))));
    }
  }

  Future<void> _removeItem(
      BuildContext context, WidgetRef ref, String uid, String productId) async {
    try {
      await ref
          .read(cartControllerProvider.notifier)
          .removeItem(uid, productId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Item removed from cart'))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              tr('Could not remove item: {0}', [friendlyErrorMessage(e)]))));
    }
  }

  void _confirmClearCart(BuildContext context, WidgetRef ref, String uid) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Clear cart?')),
        content: Text(tr('This will remove all items from your cart.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('Cancel'))),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await ref.read(cartControllerProvider.notifier).clearCart(uid);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(tr('Cart cleared'))));
            },
            child: Text(tr('Clear'), style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  /// Checkout is just the next screen (nothing is placed until "Place
  /// Order" there), so there's no "are you sure?" step here.
  void _checkout(BuildContext context, double totalPrice) {
    context.push(RouteNames.checkoutPath(totalPrice));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      return Scaffold(
          body: Center(child: Text(tr('Please log in to view your cart'))));
    }

    final validationAsync = ref.watch(cartValidationProvider(uid));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(S.of(context).navCart),
        actions: [
          if (validationAsync.hasValue && validationAsync.value!.isNotEmpty)
            IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: tr('Clear cart'),
                onPressed: () => _confirmClearCart(context, ref, uid))
        ],
      ),
      body: validationAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load cart'),
            error: err,
            onRetry: () => ref.invalidate(cartProvider(uid))),
        data: (lines) {
          final totalPrice = PricingService.subtotalFromValidated(lines);
          // The server's price (each shop's delivery fee, kit discounts);
          // the local estimate shows until it arrives.
          final summary = ref.watch(cartSummaryProvider).value;
          final kitDiscount = summary?.bundleDiscount ?? 0;
          final deliveryFee =
              summary?.deliveryFee ?? PricingService.deliveryFee;
          final grandTotal = summary != null && summary.subtotal > 0
              ? summary.total
              : PricingService.totalFromValidated(lines);
          final hasBlockingIssue = lines.any((line) => !line.isPurchasable);

          return Column(
            children: [
              Expanded(
                child: lines.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.shopping_cart_outlined,
                                size: 60, color: AppColors.accent),
                            const SizedBox(height: 10),
                            Text(tr('Your cart is empty'),
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(tr('Add puja essentials to start your order.'),
                                style: TextStyle(color: AppColors.muted)),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () => context.go(RouteNames.home),
                              child: Text(tr('Browse Products')),
                            ),
                          ],
                        ),
                      )
                    : ListView(
                        children: [
                          // Each shop delivers (and charges) on its own.
                          for (final group in groupCartByShop(
                              lines, summary?.shops ?? const [])) ...[
                            CartShopHeader(group: group),
                            for (final line in group.lines)
                              _CartLineTile(
                                line: line,
                                onIncrease: () =>
                                    _updateQty(context, ref, uid, line, 1),
                                onDecrease: () =>
                                    _updateQty(context, ref, uid, line, -1),
                                onRemove: () => _removeItem(
                                    context, ref, uid, line.item.productId),
                              ),
                          ],
                        ],
                      ),
              ),
              if (lines.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.shadow,
                          spreadRadius: 1,
                          blurRadius: 6,
                          offset: const Offset(0, -2))
                    ],
                  ),
                  child: Column(
                    children: [
                      if (hasBlockingIssue)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline,
                                  color: AppColors.error, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                    tr(
                                        'Some items are unavailable or low on stock. Remove or adjust them to continue.'),
                                    style: TextStyle(
                                        color: AppColors.error, fontSize: 12)),
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          Icon(Icons.local_shipping_outlined,
                              size: 16, color: AppColors.muted),
                          const SizedBox(width: 6),
                          Text(tr('Estimated delivery: 2-4 days'),
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.muted)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(S.of(context).subtotal,
                                style: const TextStyle(fontSize: 16)),
                            Text(tr('Rs.{0}', [totalPrice.toStringAsFixed(2)]),
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w600))
                          ]),
                      // Coupons are applied at checkout; kit bundle discounts
                      // already show here.
                      if (kitDiscount > 0) ...[
                        const SizedBox(height: 6),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(S.of(context).kitDiscount,
                                  style: const TextStyle(fontSize: 16)),
                              Text(
                                  tr('- Rs.{0}',
                                      [kitDiscount.toStringAsFixed(2)]),
                                  style: const TextStyle(fontSize: 16))
                            ]),
                      ],
                      const SizedBox(height: 6),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(S.of(context).delivery,
                                style: const TextStyle(fontSize: 16)),
                            Text(
                                deliveryFee == 0
                                    ? S.of(context).deliveryFree
                                    : tr('Rs.{0}',
                                        [deliveryFee.toStringAsFixed(0)]),
                                style: const TextStyle(fontSize: 16))
                          ]),
                      const Divider(height: 16),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(S.of(context).total,
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.bold)),
                            Text(tr('Rs.{0}', [grandTotal.toStringAsFixed(2)]),
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.bold))
                          ]),
                      const SizedBox(height: 10),
                      SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                              onPressed: hasBlockingIssue
                                  ? null
                                  : () => _checkout(context, totalPrice),
                              child: Text(S.of(context).proceedToCheckout))),
                      TextButton.icon(
                        onPressed: hasBlockingIssue
                            ? null
                            : () => context.push(RouteNames.newRepeatOrder),
                        icon: const Icon(Icons.event_repeat_outlined, size: 18),
                        label: Text(tr('Order these regularly')),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 2),
    );
  }
}

/// Renders a single cart line against the validation already computed by
/// `cartValidationProvider` (its live-product check) rather than each tile
/// re-querying the product itself.
class _CartLineTile extends StatelessWidget {
  final CartLineValidation line;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onRemove;

  const _CartLineTile({
    required this.line,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRemove,
  });

  String? get _issue {
    if (!line.exists) return tr('No longer available');
    if (!line.isActive) return tr('No longer available');
    final stock = line.product?.stock ?? 0;
    if (stock == 0) return tr('Out of stock');
    if (stock < line.item.qty) return tr('Only {0} left', [stock]);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final issue = _issue;
    final stock = line.product?.stock ?? 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: issue != null
            ? Border.all(color: AppColors.error.withValues(alpha: 0.4))
            : null,
        boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 8)],
      ),
      child: Row(
        children: [
          ProductImage(
              url: line.item.image,
              name: line.item.name,
              width: 56,
              height: 56,
              borderRadius: BorderRadius.circular(10)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.item.name,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(tr('Rs.{0}', [line.effectivePrice.toStringAsFixed(0)]),
                        style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600)),
                    if (line.priceChanged) ...[
                      const SizedBox(width: 6),
                      Text(
                          tr('(was Rs.{0})',
                              [line.item.price.toStringAsFixed(0)]),
                          style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 11,
                              decoration: TextDecoration.lineThrough)),
                    ],
                  ],
                ),
                if (issue != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(issue,
                        style: TextStyle(
                            color: AppColors.error,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      onPressed: onDecrease,
                      icon: const Icon(Icons.remove, size: 16),
                      tooltip: tr('Decrease quantity'),
                      style: IconButton.styleFrom(
                          backgroundColor: AppColors.card,
                          minimumSize: const Size(44, 44),
                          padding: EdgeInsets.zero),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('${line.item.qty}'),
                    ),
                    IconButton(
                      onPressed: (line.exists && line.item.qty >= stock)
                          ? null
                          : onIncrease,
                      icon: const Icon(Icons.add, size: 16),
                      tooltip: tr('Increase quantity'),
                      style: IconButton.styleFrom(
                          backgroundColor: AppColors.card,
                          minimumSize: const Size(44, 44),
                          padding: EdgeInsets.zero),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
              icon: Icon(Icons.delete_outline, color: AppColors.primary),
              tooltip: tr('Remove item'),
              onPressed: onRemove),
        ],
      ),
    );
  }
}
