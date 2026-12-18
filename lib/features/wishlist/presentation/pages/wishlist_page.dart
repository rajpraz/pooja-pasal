import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/wishlist/domain/entities/wishlist_item.dart';
import 'package:pooja_pasal/features/wishlist/presentation/providers/wishlist_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';

class WishlistPage extends ConsumerWidget {
  const WishlistPage({super.key});

  Future<void> _remove(
      BuildContext context, WidgetRef ref, String uid, String productId) async {
    try {
      await ref
          .read(wishlistControllerProvider.notifier)
          .remove(uid, productId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Removed from wishlist'))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final inShell = BottomNavShellScope.hasShell(context);
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      return Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(title: Text(tr('Wishlist'))),
        body: EmptyView(
          icon: Icons.favorite_border,
          title: tr('Sign in to save items'),
          subtitle:
              tr('Your wishlist syncs across devices once you\'re signed in.'),
          action: ElevatedButton(
            onPressed: () => context.go('${RouteNames.login}?role=buyer'),
            child: Text(tr('Sign In')),
          ),
        ),
        bottomNavigationBar:
            inShell ? null : const AppBottomNav(currentIndex: 3),
      );
    }

    final wishlistAsync = ref.watch(wishlistProvider(uid));

    return Scaffold(
      backgroundColor: colors.background,
      extendBody: true,
      appBar: AppBar(
        title: Text(tr('Wishlist')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Icon(Icons.favorite, color: colors.accent),
          ),
        ],
      ),
      body: Refreshable(
          onRefresh: () async {
            ref.invalidate(wishlistProvider(uid));
          },
          child: wishlistAsync.when(
            loading: () => const SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: SkeletonGrid(),
            ),
            error: (err, st) => ErrorView(
                title: tr('Could not load wishlist'),
                error: err,
                onRetry: () => ref.invalidate(wishlistProvider(uid))),
            data: (items) {
              if (items.isEmpty) {
                return EmptyView(
                  icon: Icons.favorite_border,
                  title: tr('No favorites yet'),
                  subtitle:
                      tr('Tap the heart icon on any item to save it here.'),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Favorites'),
                        style: TextStyle(
                            fontSize: AppText.title,
                            fontWeight: FontWeight.bold,
                            color: colors.text)),
                    const SizedBox(height: AppSpace.md),
                    Expanded(
                      child: GridView.builder(
                        padding: EdgeInsets.only(
                            bottom: 16 + CurvyNavBar.clearance(context)),
                        itemCount: items.length,
                        gridDelegate: ProductGridDelegate.of(context),
                        itemBuilder: (context, index) {
                          return _WishlistTile(
                            item: items[index],
                            onRemove: () => _remove(
                                context, ref, uid, items[index].productId),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          )),
      bottomNavigationBar: inShell ? null : const AppBottomNav(currentIndex: 3),
    );
  }
}

/// Resolves the live product for a saved [item] and renders it — handles
/// the product having since been deleted (removed by the seller) or gone
/// out of stock, rather than trusting whatever data was true at save time.
class _WishlistTile extends ConsumerWidget {
  final WishlistItem item;
  final VoidCallback onRemove;

  const _WishlistTile({required this.item, required this.onRemove});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final productAsync = ref.watch(productProvider(item.productId));

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: ProductCard.maxTextScale,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: colors.border),
          ),
          child: productAsync.when(
            loading: () => const SkeletonPulse(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: Skeleton(height: double.infinity, radius: 12)),
                  SizedBox(height: AppSpace.sm),
                  Skeleton(width: 110),
                  SizedBox(height: AppSpace.sm),
                  Skeleton(width: 70, height: 11),
                  SizedBox(height: AppSpace.sm),
                  Skeleton(width: 60, height: 16),
                  SizedBox(height: AppSpace.sm),
                ],
              ),
            ),
            error: (err, st) =>
                _unavailableTile(context, tr('Could not load this item')),
            data: (product) {
              if (product == null) {
                return _unavailableTile(context, tr('No longer available'));
              }
              return _productTile(context, product);
            },
          ),
        ),
      ),
    );
  }

  Widget _unavailableTile(BuildContext context, String message) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(AppRadius.md)),
            alignment: Alignment.center,
            child: Icon(Icons.remove_shopping_cart_outlined,
                color: colors.muted, size: 32),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(message,
            maxLines: 2,
            style: TextStyle(color: colors.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpace.sm),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(onPressed: onRemove, child: Text(tr('Remove'))),
        ),
      ],
    );
  }

  Widget _productTile(BuildContext context, Product product) {
    final colors = AppColors.of(context);
    return GestureDetector(
      onTap: () => context.push(RouteNames.productDetailPath(product.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: SizedBox(
                    width: double.infinity,
                    child: ProductImage(
                        url: product.image,
                        category: product.category,
                        name: product.name,
                        borderRadius: BorderRadius.zero),
                  ),
                ),
                if (product.stock == 0)
                  Positioned(
                    left: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: colors.error,
                          borderRadius: BorderRadius.circular(AppRadius.xs)),
                      child: Text(tr('Out of stock'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: AppText.micro,
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      onPressed: onRemove,
                      tooltip: tr('Remove from wishlist'),
                      padding: EdgeInsets.zero,
                      style: IconButton.styleFrom(
                          backgroundColor: colors.surface,
                          minimumSize: const Size(44, 44)),
                      icon:
                          Icon(Icons.favorite, size: 16, color: colors.accent),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(product.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: AppSpace.xs),
          Text(tr('Rs.{0}', [amount(product.price)]),
              style: TextStyle(
                  color: colors.primary, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
