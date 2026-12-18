import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/domain/cart_groups.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_line_validation.dart';
import 'package:pooja_pasal/features/cart/domain/pricing_service.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/widgets/cart_shop_header.dart';
import 'package:pooja_pasal/features/checkout/presentation/checkout_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';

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
    final colors = AppColors.of(context);
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final inShell = BottomNavShellScope.hasShell(context);
    if (uid == null) {
      return Scaffold(
          body: Center(child: Text(tr('Please log in to view your cart'))));
    }

    final validationAsync = ref.watch(cartValidationProvider(uid));

    return Scaffold(
      backgroundColor: colors.background,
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
      body: Refreshable(
          onRefresh: () => ref.refresh(cartValidationProvider(uid).future),
          child: validationAsync.when(
            loading: () => const SingleChildScrollView(
                padding: EdgeInsets.all(AppSpace.page), child: SkeletonList()),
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
                        ? Padding(
                            padding: EdgeInsets.only(
                                bottom: inShell
                                    ? CurvyNavBar.clearance(context)
                                    : 0),
                            child: EmptyView(
                              icon: Icons.shopping_cart_outlined,
                              title: tr('Your cart is empty'),
                              subtitle: tr(
                                  'Add puja essentials to start your order.'),
                              action: ElevatedButton(
                                onPressed: () => context.go(RouteNames.home),
                                child: Text(tr('Browse Products')),
                              ),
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
                      padding: EdgeInsets.fromLTRB(16, 16, 16,
                          16 + (inShell ? CurvyNavBar.clearance(context) : 0)),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        boxShadow: [
                          BoxShadow(
                              color: colors.shadow,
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
                                color: colors.error.withValues(alpha: 0.08),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.error_outline,
                                      color: colors.error, size: 18),
                                  const SizedBox(width: AppSpace.sm),
                                  Expanded(
                                    child: Text(
                                        tr(
                                            'Some items are unavailable or low on stock. Remove or adjust them to continue.'),
                                        style: TextStyle(
                                            color: colors.error,
                                            fontSize: AppText.small)),
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: [
                              Icon(Icons.local_shipping_outlined,
                                  size: 16, color: colors.muted),
                              const SizedBox(width: AppSpace.sm),
                              Text(tr('Estimated delivery: 2-4 days'),
                                  style: TextStyle(
                                      fontSize: AppText.small,
                                      color: colors.muted)),
                            ],
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(S.of(context).subtotal,
                                    style: const TextStyle(
                                        fontSize: AppText.subtitle)),
                                Text(tr('Rs.{0}', [amount(totalPrice)]),
                                    style: const TextStyle(
                                        fontSize: AppText.subtitle,
                                        fontWeight: FontWeight.w600))
                              ]),
                          // Coupons are applied at checkout; kit bundle discounts
                          // already show here.
                          if (kitDiscount > 0) ...[
                            const SizedBox(height: AppSpace.sm),
                            Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(S.of(context).kitDiscount,
                                      style: const TextStyle(
                                          fontSize: AppText.subtitle)),
                                  Text(tr('- Rs.{0}', [amount(kitDiscount)]),
                                      style: const TextStyle(
                                          fontSize: AppText.subtitle))
                                ]),
                          ],
                          const SizedBox(height: AppSpace.sm),
                          Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(S.of(context).delivery,
                                    style: const TextStyle(
                                        fontSize: AppText.subtitle)),
                                Text(
                                    deliveryFee == 0
                                        ? S.of(context).deliveryFree
                                        : tr('Rs.{0}', [amount(deliveryFee)]),
                                    style: const TextStyle(
                                        fontSize: AppText.subtitle))
                              ]),
                          const Divider(height: 16),
                          Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(S.of(context).total,
                                    style: const TextStyle(
                                        fontSize: AppText.title,
                                        fontWeight: FontWeight.bold)),
                                Text(tr('Rs.{0}', [amount(grandTotal)]),
                                    style: const TextStyle(
                                        fontSize: AppText.title,
                                        fontWeight: FontWeight.bold))
                              ]),
                          const SizedBox(height: AppSpace.sm),
                          SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                  onPressed: hasBlockingIssue
                                      ? null
                                      : () => _checkout(context, totalPrice),
                                  child:
                                      Text(S.of(context).proceedToCheckout))),
                          TextButton.icon(
                            onPressed: hasBlockingIssue
                                ? null
                                : () => context.push(RouteNames.newRepeatOrder),
                            icon: const Icon(Icons.event_repeat_outlined,
                                size: 18),
                            label: Text(tr('Order these regularly')),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          )),
      bottomNavigationBar: inShell ? null : const AppBottomNav(currentIndex: 2),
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
    final colors = AppColors.of(context);
    final issue = _issue;
    final stock = line.product?.stock ?? 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
            color: issue != null
                ? colors.error.withValues(alpha: 0.4)
                : colors.border),
      ),
      child: Row(
        children: [
          ProductImage(
              url: line.item.image,
              name: line.item.name,
              width: 56,
              height: 56,
              borderRadius: BorderRadius.circular(AppRadius.sm)),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.item.name,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: AppSpace.xs),
                Row(
                  children: [
                    Text(tr('Rs.{0}', [amount(line.effectivePrice)]),
                        style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w600)),
                    if (line.priceChanged) ...[
                      const SizedBox(width: AppSpace.sm),
                      Text(tr('(was Rs.{0})', [amount(line.item.price)]),
                          style: TextStyle(
                              color: colors.muted,
                              fontSize: AppText.caption,
                              decoration: TextDecoration.lineThrough)),
                    ],
                  ],
                ),
                if (issue != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(issue,
                        style: TextStyle(
                            color: colors.error,
                            fontSize: AppText.small,
                            fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: AppSpace.sm),
                Row(
                  children: [
                    IconButton(
                      onPressed: onDecrease,
                      icon: const Icon(Icons.remove, size: 16),
                      tooltip: tr('Decrease quantity'),
                      style: IconButton.styleFrom(
                          backgroundColor: colors.card,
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
                          backgroundColor: colors.card,
                          minimumSize: const Size(44, 44),
                          padding: EdgeInsets.zero),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
              icon: Icon(Icons.delete_outline, color: colors.primary),
              tooltip: tr('Remove item'),
              onPressed: onRemove),
        ],
      ),
    );
  }
}
