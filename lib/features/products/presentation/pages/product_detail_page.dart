import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_delivery_info.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/related_products_row.dart';
import 'package:pooja_pasal/features/reviews/presentation/widgets/review_list.dart';
import 'package:pooja_pasal/features/stock_alerts/presentation/stock_alert_providers.dart';
import 'package:pooja_pasal/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class ProductDetailPage extends ConsumerStatefulWidget {
  final String productId;

  const ProductDetailPage({super.key, required this.productId});

  @override
  ConsumerState<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends ConsumerState<ProductDetailPage> {
  int quantity = 1;
  bool _expanded = false;
  int _imageIndex = 0;
  final _imageController = PageController();

  @override
  void dispose() {
    _imageController.dispose();
    super.dispose();
  }

  void _shareProduct(Product product) {
    Clipboard.setData(ClipboardData(
        text: tr('Check out {0} on Pooja Pasal - Rs.{1}',
            [product.name, product.price])));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Product details copied to clipboard'))),
    );
  }

  Widget _buildGallery(Product product) {
    final images = product.images.isEmpty ? [''] : product.images;
    return Column(
      children: [
        Container(
          height: 260,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                  color: AppColors.shadow, blurRadius: 16, spreadRadius: 1)
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: PageView.builder(
              controller: _imageController,
              itemCount: images.length,
              onPageChanged: (i) => setState(() => _imageIndex = i),
              itemBuilder: (context, index) => ProductImage(
                  url: images[index],
                  category: product.category,
                  name: product.name,
                  borderRadius: BorderRadius.zero,
                  iconScale: 0.22),
            ),
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              images.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _imageIndex == i ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _imageIndex == i ? AppColors.accent : AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> addToCart(Product product) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      await ref
          .read(cartControllerProvider.notifier)
          .addToCart(uid, product, qty: quantity);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(tr('Added {0} {1} to cart', [quantity, product.name]))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                tr('Could not add to cart: {0}', [friendlyErrorMessage(e)]))),
      );
    }
  }

  Future<void> _toggleWishlist(String productId) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Please sign in to save items.'))));
      return;
    }
    final isSaved = await ref
        .read(wishlistControllerProvider.notifier)
        .toggle(uid, productId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              isSaved ? tr('Added to wishlist') : tr('Removed from wishlist'))),
    );
  }

  Future<void> buyNow(Product product) async {
    await addToCart(product);
    if (!mounted) return;
    unawaited(context.push(RouteNames.cart));
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(productProvider(widget.productId));

    return Scaffold(
      backgroundColor: AppColors.background,
      // The page is the product: no repeated "Product Details" title, and
      // saving and sharing live up here, out of the way of a long name.
      appBar: AppBar(
        actions: [
          if (productAsync.value case final product?) ...[
            _WishlistButton(
                productId: product.id,
                onPressed: () => _toggleWishlist(product.id)),
            IconButton(
                icon: const Icon(Icons.ios_share_rounded),
                tooltip: tr('Share product'),
                onPressed: () => _shareProduct(product)),
          ],
        ],
      ),
      body: productAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load product'),
            error: err,
            onRetry: () => ref.invalidate(productProvider(widget.productId))),
        data: (product) {
          if (product == null) {
            return Center(child: Text(tr('Product not found')));
          }
          return _buildBody(product);
        },
      ),
    );
  }

  Widget _buildBody(Product product) {
    final description = product.description.isEmpty
        ? tr('No description available')
        : product.description;
    final shortDescription = description.length > 90 && !_expanded
        ? '${description.substring(0, 90)}...'
        : description;

    final inStock = product.stock > 0;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildGallery(product),
            const SizedBox(height: 18),
            Text(product.name,
                style: TextStyle(
                    fontSize: 22,
                    height: 1.25,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text)),
            const SizedBox(height: 4),
            if (product.ratingCount > 0)
              Row(
                children: [
                  ...List.generate(
                    5,
                    (i) => Icon(
                      i < product.ratingAverage.round()
                          ? Icons.star
                          : Icons.star_border,
                      size: 16,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                      tr('{0} ({1} reviews)', [
                        product.ratingAverage.toStringAsFixed(1),
                        product.ratingCount
                      ]),
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            if (product.sellerName.isNotEmpty) ...[
              const SizedBox(height: 4),
              InkWell(
                onTap: product.sellerId.isEmpty
                    ? null
                    : () => context.push(RouteNames.shopPath(product.sellerId)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.storefront_outlined,
                          size: 14, color: AppColors.accent),
                      const SizedBox(width: 4),
                      Text(S.of(context).soldBy(product.sellerName),
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.accentStrong,
                              fontWeight: FontWeight.w600)),
                      Icon(Icons.chevron_right,
                          size: 14, color: AppColors.accent),
                    ],
                  ),
                ),
              ),
              ProductDeliveryInfo(sellerId: product.sellerId),
            ],
            const SizedBox(height: 8),
            if (product.category.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(product.category,
                    style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(tr('Rs.{0}', [amount(product.price)]),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary)),
                const Spacer(),
                Text(
                    !inStock
                        ? S.of(context).outOfStock
                        : product.isLowStock
                            ? tr('Only {0} left', [product.stock])
                            : S.of(context).inStock,
                    style: TextStyle(
                        color: !inStock
                            ? AppColors.error
                            : product.isLowStock
                                ? AppColors.accent
                                : AppColors.success,
                        fontWeight: FontWeight.w600,
                        fontSize: 12)),
              ],
            ),
            const SizedBox(height: 16),
            if (inStock)
              Row(
                children: [
                  Text(S.of(context).quantity,
                      style: TextStyle(color: AppColors.muted)),
                  const SizedBox(width: 12),
                  Row(
                    children: [
                      IconButton(
                          onPressed: () => setState(
                              () => quantity = quantity > 1 ? quantity - 1 : 1),
                          icon: const Icon(Icons.remove, size: 18),
                          tooltip: tr('Decrease quantity'),
                          style: IconButton.styleFrom(
                              backgroundColor: AppColors.card,
                              minimumSize: const Size(44, 44),
                              padding: EdgeInsets.zero)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text('$quantity',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                          onPressed: quantity >= product.stock
                              ? null
                              : () => setState(() => quantity += 1),
                          icon: const Icon(Icons.add, size: 18),
                          tooltip: tr('Increase quantity'),
                          style: IconButton.styleFrom(
                              backgroundColor: AppColors.card,
                              minimumSize: const Size(44, 44),
                              padding: EdgeInsets.zero)),
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 20),
            Text(S.of(context).productDetails,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text)),
            const SizedBox(height: 8),
            Text(shortDescription,
                style: TextStyle(
                    fontSize: 14, color: AppColors.muted, height: 1.5)),
            if (description.length > 90)
              GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(_expanded ? tr('Show less') : tr('Read More'),
                      style: TextStyle(
                          color: AppColors.accentStrong,
                          fontWeight: FontWeight.w600,
                          fontSize: 13)),
                ),
              ),
            const SizedBox(height: 24),
            if (inStock)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => addToCart(product),
                      child: Text(S.of(context).addToCart),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => buyNow(product),
                      child: Text(S.of(context).buyNow),
                    ),
                  ),
                ],
              )
            else
              NotifyMeButton(productId: product.id),
            const SizedBox(height: 28),
            Text(S.of(context).ratingsReviews,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text)),
            const SizedBox(height: 10),
            ReviewList(productId: product.id),
            const SizedBox(height: 20),
            RelatedProductsRow(current: product),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

/// The heart in the app bar, filled when the product is in the wishlist.
class _WishlistButton extends ConsumerWidget {
  final String productId;
  final VoidCallback onPressed;

  const _WishlistButton({required this.productId, required this.onPressed});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final saved = uid != null &&
        ref.watch(wishlistProvider(uid).select((state) =>
            state.value?.any((e) => e.productId == productId) ?? false));
    return IconButton(
      icon: Icon(saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: saved ? AppColors.accent : null),
      tooltip: saved ? tr('Remove from wishlist') : tr('Add to wishlist'),
      onPressed: onPressed,
    );
  }
}
