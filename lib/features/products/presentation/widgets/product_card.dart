import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/domain/product_preview.dart';
import 'package:pooja_pasal/features/wishlist/presentation/providers/wishlist_providers.dart';

/// Lays product cards out in as many columns as fit (2 on a phone, up to 4
/// on wide screens), each exactly as tall as the card needs — no dead space
/// under the button, no overflow.
class ProductGridDelegate extends SliverGridDelegate {
  static const double spacing = 12;

  /// The phone's text size (MediaQuery's text scale), so the tiles grow
  /// with larger fonts. Use [ProductGridDelegate.of].
  final double textScale;

  const ProductGridDelegate({this.textScale = 1});

  /// A delegate sized for [context]'s text scale.
  factory ProductGridDelegate.of(BuildContext context) =>
      ProductGridDelegate(textScale: MediaQuery.textScalerOf(context).scale(1));

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final width = constraints.crossAxisExtent;
    final columns = (width / 170).floor().clamp(2, 4);
    final tileWidth = (width - spacing * (columns - 1)) / columns;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisSpacing: spacing,
      crossAxisSpacing: spacing,
      mainAxisExtent: ProductCard.heightFor(tileWidth, textScale: textScale),
    ).getLayout(constraints);
  }

  @override
  bool shouldRelayout(covariant ProductGridDelegate oldDelegate) =>
      oldDelegate.textScale != textScale;
}

/// Shared product grid tile — used by Home's featured section, the full
/// product browse, search results, and category listings, so the card
/// (image, badges, wishlist toggle, rating, price, add-to-cart) only exists
/// once.
class ProductCard extends ConsumerWidget {
  final Product product;

  const ProductCard({super.key, required this.product});

  /// The largest text size inside a card: above it the grid would turn
  /// into one card per screen, so the card stops growing there (the rest
  /// of the app keeps scaling).
  static const maxTextScale = 1.5;

  /// Height of the text block under the image at [textScale]: the text
  /// (about 80 of the base height) grows with the font, the button doesn't.
  static double infoHeight({double textScale = 1}) {
    final base = L10n.nepali ? 126.0 : 112.0;
    final scale = textScale.clamp(1.0, maxTextScale);
    return base + 80 * (scale - 1);
  }

  /// Total card height for a tile [width] wide at [textScale]: a near-square
  /// image plus the text block.
  static double heightFor(double width, {double textScale = 1}) =>
      (width - 16) * 0.92 + infoHeight(textScale: textScale) + 16;

  Future<void> _addToCart(BuildContext context, WidgetRef ref) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      await ref.read(cartControllerProvider.notifier).addToCart(uid, product);
      if (!context.mounted) return;
      unawaited(HapticFeedback.lightImpact());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(tr('{0} added to cart', [product.name])),
          // Leaves after a few seconds even with its button (Flutter keeps
          // snackbars with an action up until dismissed by default).
          persist: false,
          action: SnackBarAction(
              label: tr('View cart'),
              onPressed: () => context.push(RouteNames.cart)),
        ));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              tr('Could not add to cart: {0}', [friendlyErrorMessage(e)]))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    // One product can be on a page twice (featured and related), and two
    // heroes can't share a tag: the card's own element tells them apart.
    final heroTag = 'product-${product.id}-${identityHashCode(context)}';
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final saved = uid == null
        ? false
        : ref.watch(wishlistProvider(uid).select((state) =>
            state.value?.any((e) => e.productId == product.id) ?? false));
    final soldOut = product.isOutOfStock;
    final textScale =
        MediaQuery.textScalerOf(context).scale(1).clamp(1.0, maxTextScale);

    // Text inside the card grows with the phone's setting up to
    // [maxTextScale], matching the height the grid gives the tile.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxTextScale,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(RouteNames.productDetailPath(product.id),
              extra: ProductPreview(product: product, heroTag: heroTag)),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: heroTag,
                        child: ProductImage(
                            url: product.image,
                            category: product.category,
                            name: product.name),
                      ),
                      if (soldOut)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.45),
                            child: Center(
                              child: Text(tr('Sold out'),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5)),
                            ),
                          ),
                        ),
                      if (product.festivalTag.isNotEmpty)
                        Positioned(
                          left: 6,
                          top: 6,
                          child: _Badge(
                              label: product.festivalTag,
                              color: AppColors.brand),
                        ),
                      if (product.onSale)
                        Positioned(
                          left: 6,
                          top: product.festivalTag.isNotEmpty ? 30 : 6,
                          child: _Badge(
                              key: const ValueKey('sale-badge'),
                              label: tr('-{0}%', [product.salePercentOff]),
                              spoken: tr('{0}% off', [product.salePercentOff]),
                              color: colors.error),
                        ),
                      if (product.isLowStock)
                        Positioned(
                          left: 6,
                          bottom: 6,
                          child: _Badge(
                              label: tr('Only {0} left', [product.stock]),
                              color: colors.accentStrong),
                        ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          onPressed: () {
                            if (uid == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(tr(
                                          'Please sign in to save items.'))));
                              return;
                            }
                            ref
                                .read(wishlistControllerProvider.notifier)
                                .toggle(uid, product.id);
                          },
                          tooltip: saved
                              ? tr('Remove from wishlist')
                              : tr('Add to wishlist'),
                          // 44px tap area (the minimum for a thumb) around a
                          // smaller visible circle.
                          style: IconButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            fixedSize: const Size(44, 44),
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.surface.withValues(alpha: 0.92),
                            ),
                            child: Icon(
                                saved ? Icons.favorite : Icons.favorite_border,
                                size: 18,
                                color: colors.accentStrong),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: infoHeight(textScale: textScale),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: AppText.bodySmall,
                                fontWeight: FontWeight.w600,
                                color: colors.text)),
                        const SizedBox(height: AppSpace.xxs),
                        Text(
                            product.sellerName.isEmpty
                                ? product.category
                                : tr('by {0}', [product.sellerName]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: AppText.caption,
                                color: colors.muted)),
                        const SizedBox(height: AppSpace.xs),
                        if (product.ratingCount > 0)
                          Semantics(
                              label: tr('Rated {0} from {1} reviews', [
                                product.ratingAverage.toStringAsFixed(1),
                                product.ratingCount
                              ]),
                              excludeSemantics: true,
                              child: Row(
                                children: [
                                  Icon(Icons.star_rounded,
                                      size: 14, color: colors.accent),
                                  const SizedBox(width: AppSpace.xxs),
                                  Text(
                                      '${product.ratingAverage.toStringAsFixed(1)} · ${product.ratingCount}',
                                      style: TextStyle(
                                          fontSize: AppText.caption,
                                          color: colors.muted)),
                                ],
                              ))
                        else
                          const SizedBox(height: AppSpace.md),
                        const Spacer(),
                        Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                label: product.onSale
                                    ? tr('{0}, was {1}', [
                                        tr('Rs.{0}', [amount(product.price)]),
                                        tr('Rs.{0}',
                                            [amount(product.regularPrice)])
                                      ])
                                    : tr('Rs.{0}', [amount(product.price)]),
                                excludeSemantics: true,
                                child: Text.rich(
                                    TextSpan(
                                      text:
                                          tr('Rs.{0}', [amount(product.price)]),
                                      children: [
                                        if (product.onSale)
                                          TextSpan(
                                              text:
                                                  ' ${amount(product.regularPrice)}',
                                              style: TextStyle(
                                                  fontSize: AppText.caption,
                                                  fontWeight: FontWeight.w400,
                                                  color: colors.muted,
                                                  decoration: TextDecoration
                                                      .lineThrough)),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: AppText.body,
                                        fontWeight: FontWeight.w700,
                                        color: colors.primary)),
                              ),
                            ),
                            IconButton.filled(
                              onPressed: soldOut
                                  ? null
                                  : () => _addToCart(context, ref),
                              tooltip:
                                  soldOut ? tr('Sold out') : tr('Add to cart'),
                              style: IconButton.styleFrom(
                                backgroundColor: colors.accentStrong,
                                foregroundColor: colors.onAccent,
                                disabledBackgroundColor: colors.border,
                                minimumSize: const Size(44, 44),
                                fixedSize: const Size(44, 44),
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(Icons.add_shopping_cart_rounded,
                                  size: 18),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  /// What a screen reader says, when [label] reads badly aloud ("-20%").
  final String? spoken;

  const _Badge(
      {super.key, required this.label, required this.color, this.spoken});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
          color: color, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Text(label,
          semanticsLabel: spoken,
          style: const TextStyle(
              color: Colors.white,
              fontSize: AppText.micro,
              fontWeight: FontWeight.w600)),
    );
  }
}
