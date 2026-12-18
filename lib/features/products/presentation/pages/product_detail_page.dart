import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/constants/api_config.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/count_pop.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/domain/product_preview.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_delivery_info.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/related_products_row.dart';
import 'package:pooja_pasal/features/questions/product_questions.dart';
import 'package:pooja_pasal/features/reviews/presentation/widgets/review_list.dart';
import 'package:pooja_pasal/features/stock_alerts/presentation/stock_alert_providers.dart';
import 'package:pooja_pasal/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';
import 'package:share_plus/share_plus.dart';

class ProductDetailPage extends ConsumerStatefulWidget {
  final String productId;

  /// From the card that was tapped: shown until the fresh product arrives.
  final ProductPreview? preview;

  const ProductDetailPage({super.key, required this.productId, this.preview});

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

  /// The phone's share sheet, with a link that opens this product (in the
  /// app if it is installed, else a web preview).
  Future<void> _shareProduct(Product product) async {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      subject: product.name,
      text: tr('{0} for Rs.{1} on Pooja Pasal\n{2}', [
        product.name,
        amount(product.price),
        ApiConfig.productShareUrl(product.id).toString(),
      ]),
      // iPad shows the sheet as a popover: anchor it to the page.
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  /// Square photo carousel: dots over the photo, tap a real photo to zoom.
  Widget _buildGallery(Product product) {
    final images = product.images.isEmpty ? [''] : product.images;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: AspectRatio(
        // A real photo gets the full square; stand-in artwork doesn't
        // deserve half the screen.
        aspectRatio: product.images.isEmpty ? 16 / 10 : 1,
        child: Stack(
          children: [
            PageView.builder(
              controller: _imageController,
              itemCount: images.length,
              onPageChanged: (i) => setState(() => _imageIndex = i),
              itemBuilder: (context, index) => GestureDetector(
                onTap: images[index].isEmpty
                    ? null
                    : () => _openZoom(images, index),
                child: _withHero(
                  index,
                  ProductImage(
                      url: images[index],
                      category: product.category,
                      name: product.name,
                      borderRadius: BorderRadius.zero,
                      iconScale: 0.3),
                ),
              ),
            ),
            if (images.length > 1)
              Positioned(
                bottom: AppSpace.md,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    key: const ValueKey('gallery-dots'),
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.sm, vertical: AppSpace.xs + 1),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        images.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: _imageIndex == i ? 16 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: _imageIndex == i
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static bool _isRegularNeed(Product p) {
    final glyph = CategoryVisual.of(p.category, hint: p.name).glyph;
    return glyph == PujaGlyph.marigold ||
        glyph == PujaGlyph.incense ||
        glyph == PujaGlyph.prasad;
  }

  /// The first photo is where the tapped card's photo lands.
  Widget _withHero(int index, Widget photo) {
    final tag = widget.preview?.heroTag;
    return index == 0 && tag != null ? Hero(tag: tag, child: photo) : photo;
  }

  /// Full-screen photos to pinch and zoom; swipe between them, tap to close.
  void _openZoom(List<String> images, int start) {
    Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (context, _, __) =>
          _ZoomViewer(images: images, initial: start),
      transitionsBuilder: (context, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ));
  }

  Future<void> addToCart(Product product) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      await ref
          .read(cartControllerProvider.notifier)
          .addToCart(uid, product, qty: quantity);
      if (!mounted) return;
      unawaited(HapticFeedback.lightImpact());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(tr('Added {0} {1} to cart', [quantity, product.name])),
          // Leaves after a few seconds even with its button (Flutter keeps
          // snackbars with an action up until dismissed by default).
          persist: false,
          action: SnackBarAction(
              label: tr('View cart'),
              onPressed: () => context.push(RouteNames.cart)),
        ));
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
    // The card's copy fills the page while the fresh one loads.
    final product = productAsync.hasValue
        ? productAsync.value
        : productAsync.hasError
            ? null
            : widget.preview?.product;

    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      // The page is the product: no repeated "Product Details" title, and
      // saving and sharing live up here, out of the way of a long name.
      appBar: AppBar(
        actions: [
          if (product != null) ...[
            _WishlistButton(
                productId: product.id,
                onPressed: () => _toggleWishlist(product.id)),
            IconButton(
                icon: const Icon(Icons.ios_share_rounded),
                tooltip: tr('Share product'),
                onPressed: () => _shareProduct(product)),
            const _CartButton(),
          ],
        ],
      ),
      // Always reachable: price, quantity and buying sit in a bar at the
      // bottom instead of halfway down a long page.
      bottomNavigationBar: product == null ? null : _buyBar(product),
      body: product != null
          ? _buildBody(product)
          : productAsync.when(
              loading: () => const LoadingView(),
              error: (err, st) => ErrorView(
                  title: tr('Could not load product'),
                  error: err,
                  onRetry: () =>
                      ref.invalidate(productProvider(widget.productId))),
              data: (_) => Center(child: Text(tr('Product not found'))),
            ),
    );
  }

  Widget _buildBody(Product product) {
    final colors = AppColors.of(context);
    final description = product.description.isEmpty
        ? tr('No description available')
        : product.description;
    final shortDescription = description.length > 140 && !_expanded
        ? '${description.substring(0, 140)}...'
        : description;
    final inStock = product.stock > 0;

    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- What it is
        if (product.category.isNotEmpty)
          Text(tr(product.category).toUpperCase(),
              style: TextStyle(
                  fontSize: AppText.caption,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                  color: colors.accentStrong)),
        const SizedBox(height: AppSpace.xs),
        Text(product.name,
            style: TextStyle(
                fontFamily: AppText.headingFamily,
                fontFamilyFallback: AppText.headingFallback,
                fontSize: AppText.headline,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: colors.text)),
        if (product.ratingCount > 0) ...[
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Icon(Icons.star_rounded, size: 18, color: colors.accent),
              const SizedBox(width: AppSpace.xs),
              Text(product.ratingAverage.toStringAsFixed(1),
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: colors.text)),
              const SizedBox(width: AppSpace.xs),
              Text(tr('({0} reviews)', [product.ratingCount]),
                  style:
                      TextStyle(fontSize: AppText.small, color: colors.muted)),
            ],
          ),
        ],
        const SizedBox(height: AppSpace.md),

        // ---- Price and stock
        // Wraps the chip under the price on a narrow phone.
        Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(tr('Rs.{0}', [amount(product.price)]),
                style: TextStyle(
                    fontSize: AppText.display,
                    fontWeight: FontWeight.w700,
                    color: colors.text)),
            if (product.onSale)
              Text(tr('Rs.{0}', [amount(product.regularPrice)]),
                  style: TextStyle(
                      fontSize: AppText.body,
                      color: colors.muted,
                      decoration: TextDecoration.lineThrough)),
            _StockChip(product: product),
          ],
        ),
        if (product.onSale && product.saleEndsAt != null) ...[
          const SizedBox(height: AppSpace.xs),
          Row(
            key: const ValueKey('sale-ends'),
            children: [
              Icon(Icons.local_fire_department_outlined,
                  size: 18, color: colors.error),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                    tr('{0}% off · sale ends {1}', [
                      product.salePercentOff,
                      saleEndsLabel(product.saleEndsAt!),
                    ]),
                    style: TextStyle(
                        color: colors.error, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpace.lg),

        // ---- Who sells it, and how it reaches you
        if (product.sellerName.isNotEmpty)
          Container(
            decoration: AppCard.decoration(context: context),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: product.sellerId.isEmpty
                        ? null
                        : () =>
                            context.push(RouteNames.shopPath(product.sellerId)),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor:
                                colors.accent.withValues(alpha: 0.12),
                            child: Icon(Icons.storefront_rounded,
                                size: 18, color: colors.accentStrong),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(S.of(context).soldBy(product.sellerName),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: colors.text)),
                                Text(tr('Visit shop'),
                                    style: TextStyle(
                                        fontSize: AppText.small,
                                        color: colors.accentStrong)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: colors.muted),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 1, color: colors.border),
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: ProductDeliveryInfo(sellerId: product.sellerId),
                  ),
                ],
              ),
            ),
          ),
        if (!inStock) ...[
          const SizedBox(height: AppSpace.lg),
          NotifyMeButton(productId: product.id),
        ],
        // Things used up every week (flowers, incense, prasad) can come on
        // their own.
        if (inStock && _isRegularNeed(product)) ...[
          const SizedBox(height: AppSpace.md),
          OutlinedButton.icon(
            key: const ValueKey('detail-subscribe'),
            onPressed: () => context.push(RouteNames.newRepeatOrder, extra: [
              CartItem(
                  productId: product.id,
                  name: product.name,
                  price: product.price,
                  qty: quantity,
                  image: product.image,
                  sellerId: product.sellerId),
            ]),
            icon: const Icon(Icons.event_repeat_rounded),
            label: Text(tr('Get it fresh every week')),
          ),
        ],
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.page, AppSpace.sm, AppSpace.page, AppSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Side by side on a tablet, stacked on a phone.
          if (MediaQuery.sizeOf(context).width >= 600)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildGallery(product)),
                const SizedBox(width: AppSpace.xxl),
                Expanded(child: facts),
              ],
            )
          else ...[
            _buildGallery(product),
            const SizedBox(height: AppSpace.xl),
            facts,
          ],

          // ---- About
          const SizedBox(height: AppSpace.xxl),
          Text(S.of(context).productDetails,
              style: TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.subtitle,
                  fontWeight: FontWeight.w700,
                  color: colors.text)),
          const SizedBox(height: AppSpace.sm),
          Text(shortDescription,
              style: TextStyle(
                  fontSize: AppText.body, color: colors.muted, height: 1.5)),
          if (description.length > 140)
            TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 40),
                  alignment: Alignment.centerLeft),
              child: Text(_expanded ? tr('Show less') : tr('Read More')),
            ),

          // ---- Reviews and more
          const SizedBox(height: AppSpace.xxl),
          Text(S.of(context).ratingsReviews,
              style: TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.subtitle,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: AppSpace.sm),
          ReviewList(productId: product.id),
          const SizedBox(height: AppSpace.xl),
          ProductQuestionsSection(product: product),
          const SizedBox(height: AppSpace.xl),
          RelatedProductsRow(current: product),
        ],
      ),
    );
  }

  /// The pinned bar: quantity and both ways to buy, or "notify me" when the
  /// product is sold out.
  Widget? _buyBar(Product product) {
    if (product.stock <= 0) return null;
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
        boxShadow: AppShadow.barOf(context),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.page, AppSpace.md, AppSpace.page, AppSpace.md),
          child: Row(
            children: [
              _QtyStepper(
                value: quantity,
                max: product.stock,
                onChanged: (v) => setState(() => quantity = v),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('detail-add-to-cart'),
                  onPressed: () => addToCart(product),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8)),
                  child: FittedBox(child: Text(S.of(context).addToCart)),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: ElevatedButton(
                  key: const ValueKey('detail-buy-now'),
                  onPressed: () => buyNow(product),
                  style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8)),
                  child: FittedBox(child: Text(S.of(context).buyNow)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The cart, with how many lines it holds: it bounces when one is added, so
/// the buyer sees where the item went.
class _CartButton extends ConsumerWidget {
  const _CartButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final count =
        uid == null ? 0 : ref.watch(cartProvider(uid)).value?.length ?? 0;
    final colors = AppColors.of(context);
    return IconButton(
      key: const ValueKey('detail-cart'),
      tooltip: tr('View cart'),
      onPressed: () => context.push(RouteNames.cart),
      icon: CountPop(
        count: count,
        child: Badge(
          isLabelVisible: count > 0,
          label: Text(formatCount(count)),
          backgroundColor: colors.accentStrong,
          textColor: colors.onAccent,
          child: const Icon(Icons.shopping_cart_outlined),
        ),
      ),
    );
  }
}

/// "In stock", "Only 3 left" or "Out of stock" as a small coloured chip.
class _StockChip extends StatelessWidget {
  final Product product;
  const _StockChip({required this.product});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = S.of(context);
    final (label, color) = product.stock <= 0
        ? (s.outOfStock, colors.error)
        : product.isLowStock
            ? (tr('Only {0} left', [product.stock]), colors.accentStrong)
            : (s.inStock, colors.success);
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm + 2, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(label,
          style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: AppText.small)),
    );
  }
}

/// − n + in one compact control.
class _QtyStepper extends StatelessWidget {
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  const _QtyStepper(
      {required this.value, required this.max, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String tip, VoidCallback? onTap) => IconButton(
          onPressed: onTap,
          tooltip: tip,
          icon: Icon(icon, size: 18),
          style: IconButton.styleFrom(
              minimumSize: const Size(40, 48), padding: EdgeInsets.zero),
        );
    return Container(
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.of(context).border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, tr('Decrease quantity'),
              value > 1 ? () => onChanged(value - 1) : null),
          SizedBox(
            width: 24,
            child: Text('$value',
                key: const ValueKey('detail-qty'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
          ),
          btn(Icons.add_rounded, tr('Increase quantity'),
              value < max ? () => onChanged(value + 1) : null),
        ],
      ),
    );
  }
}

/// Photos full screen: pinch to zoom, swipe between them, tap to close.
class _ZoomViewer extends StatefulWidget {
  final List<String> images;
  final int initial;
  const _ZoomViewer({required this.images, required this.initial});

  @override
  State<_ZoomViewer> createState() => _ZoomViewerState();
}

class _ZoomViewerState extends State<_ZoomViewer> {
  late final _controller = PageController(initialPage: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.images.length,
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: CachedNetworkImage(
                    imageUrl: widget.images[i],
                    fit: BoxFit.contain,
                    placeholder: (_, __) => const CircularProgressIndicator(),
                    errorWidget: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: tr('Close'),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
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
          color: saved ? AppColors.of(context).accent : null),
      tooltip: saved ? tr('Remove from wishlist') : tr('Add to wishlist'),
      onPressed: onPressed,
    );
  }
}

/// "today 6 PM", "tomorrow" or a date, for when a flash sale ends.
String saleEndsLabel(DateTime endsAt, {DateTime? now}) {
  final local = endsAt.toLocal();
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final day = DateUtils.dateOnly(local);
  final diff = day.difference(today).inDays;
  if (diff <= 0) {
    final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
    return tr('today {0} {1}', [h, local.hour < 12 ? 'AM' : 'PM']);
  }
  if (diff == 1) return tr('tomorrow');
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
}
