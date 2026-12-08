import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/addresses/presentation/providers/address_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/features/home/presentation/widgets/home_banner_carousel.dart';
import 'package:pooja_pasal/features/notifications/presentation/providers/notification_providers.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';
import 'package:pooja_pasal/features/storefront/presentation/widgets/festival_tile.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final int _navIndex = 0;

  /// How many category shortcuts fit before the "More" tile (two rows of 4).
  static const _quickCategoryCount = 7;

  Widget _sectionHeader(String title, VoidCallback onViewAll) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.text)),
        TextButton(
          onPressed: onViewAll,
          style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact, foregroundColor: AppColors.accent),
          child: const Text('View All', style: TextStyle(fontSize: 12)),
        ),
      ],
    );
  }

  /// The category's own photo when an admin uploaded one, else its badge.
  Widget _categoryIcon(String name, String imageUrl, bool isMore) {
    final badge = CategoryBadge(category: name, icon: isMore ? Icons.grid_view_outlined : null);
    if (imageUrl.isEmpty) return badge;
    return ProductImage(
        url: imageUrl,
        category: name,
        width: 48,
        height: 48,
        borderRadius: BorderRadius.circular(14));
  }

  Widget _buildDrawer(BuildContext context) {
    final user = ref.read(authRepositoryProvider).currentUser;
    final profile = ref.read(currentUserDocProvider).value;
    final name = profile?.name.trim() ?? '';
    Widget tile(IconData icon, String label, VoidCallback onTap) {
      return ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(label),
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
      );
    }

    return Drawer(
      backgroundColor: AppColors.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: AppColors.brand),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.accentLight,
                    child: const Icon(Icons.person, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isNotEmpty ? 'Namaste, $name' : 'Namaste',
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (user != null && user.email.isNotEmpty)
                          Text(
                            user.email,
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            tile(Icons.person_outline, 'Profile', () => context.push(RouteNames.profile)),
            tile(Icons.grid_view_outlined, 'Categories', () => context.push(RouteNames.categories)),
            tile(Icons.favorite_border, 'Wishlist', () => context.push(RouteNames.wishlist)),
            tile(Icons.receipt_long_outlined, 'Order History',
                () => context.push(RouteNames.orders)),
            tile(Icons.location_on_outlined, 'Addresses', () => context.push(RouteNames.addresses)),
            tile(Icons.help_outline, 'Help & Support', () => context.push(RouteNames.helpSupport)),
            const Spacer(),
            const Divider(height: 1),
            tile(Icons.logout, 'Log out', () async {
              await ref.read(signOutActionProvider)();
              if (!context.mounted) return;
              context.go(RouteNames.login);
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final featuredAsync = ref.watch(homeFeaturedProductsProvider);
    final cartAsync = uid == null ? null : ref.watch(cartProvider(uid));
    final cartCount = cartAsync?.value?.length ?? 0;
    final notificationsAsync = uid == null ? null : ref.watch(notificationsProvider(uid));
    final unreadCount = notificationsAsync?.value?.where((n) => !n.read).length ?? 0;
    final banners = ref.watch(homeBannersProvider).value ?? const [];
    final festivals = ref.watch(festivalsProvider).value ?? const [];
    final categoriesAsync = ref.watch(categoriesProvider);
    final allCategories = categoriesAsync.value ?? const [];
    final hasMoreCategories = allCategories.length > _quickCategoryCount + 1;
    // A "More" tile only when some categories don't fit in two rows.
    final quickCategories = allCategories
        .take(hasMoreCategories ? _quickCategoryCount : _quickCategoryCount + 1)
        .toList();
    final addresses = uid == null ? null : ref.watch(addressesProvider(uid)).value;
    final deliverTo = addresses == null || addresses.isEmpty
        ? null
        : addresses.firstWhere((a) => a.isDefault, orElse: () => addresses.first);

    Future<void> refresh() async {
      ref.invalidate(homeBannersProvider);
      ref.invalidate(festivalsProvider);
      ref.invalidate(categoriesProvider);
      ref.invalidate(homeFeaturedProductsProvider);
      if (uid != null) ref.invalidate(notificationsProvider(uid));
      // Keep the spinner up until the main content is back (errors show inline).
      try {
        await ref.read(homeFeaturedProductsProvider.future);
      } catch (_) {}
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: _buildDrawer(context),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: refresh,
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top bar: menu, title, bell
                  Row(
                    children: [
                      Builder(
                        builder: (context) => IconButton(
                          onPressed: () => Scaffold.of(context).openDrawer(),
                          icon: Icon(Icons.menu, color: AppColors.text),
                          tooltip: 'Menu',
                        ),
                      ),
                      const Spacer(),
                      Text('Pooja Pasal',
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.primary)),
                      const Spacer(),
                      IconButton(
                        onPressed: () => context.push(RouteNames.notifications),
                        icon: unreadCount > 0
                            ? Badge(
                                label: Text('$unreadCount'),
                                backgroundColor: AppColors.accent,
                                child: Icon(Icons.notifications_none, color: AppColors.text),
                              )
                            : Icon(Icons.notifications_none, color: AppColors.text),
                        tooltip: 'Notifications',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Deliver to
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => context.push(RouteNames.addresses),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(Icons.location_on_outlined, size: 18, color: AppColors.accent),
                          const SizedBox(width: 4),
                          Text('Deliver to',
                              style: TextStyle(fontSize: 12, color: AppColors.muted)),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              deliverTo == null
                                  ? 'Add a delivery address'
                                  : '${deliverTo.label.isNotEmpty ? '${deliverTo.label} · ' : ''}'
                                      '${deliverTo.fullAddress}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const Icon(Icons.keyboard_arrow_down, size: 18),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Search bar — opens the real search page instead of
                  // filtering an already-loaded list inline.
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => context.push(RouteNames.search),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          Icon(Icons.search, color: AppColors.muted),
                          const SizedBox(width: 10),
                          Text('Search for pooja items, brands...',
                              style: TextStyle(color: AppColors.muted)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Admin banners (hidden when none are set).
                  if (banners.isNotEmpty) ...[
                    HomeBannerCarousel(banners: banners),
                    const SizedBox(height: 22),
                  ],

                  // Categories (admin order); hidden once loaded if there are none.
                  if (categoriesAsync.isLoading || quickCategories.isNotEmpty) ...[
                    _sectionHeader('Categories', () => context.push(RouteNames.categories)),
                    const SizedBox(height: 12),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: quickCategories.isEmpty
                          ? 8
                          : quickCategories.length + (hasMoreCategories ? 1 : 0),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 8,
                        mainAxisExtent: 84,
                      ),
                      itemBuilder: (context, index) {
                        if (quickCategories.isEmpty) return const _CategoryPlaceholder();
                        final isMore = index == quickCategories.length;
                        final category = isMore ? null : quickCategories[index];
                        final name = category?.name ?? 'More';
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          // Each tile opens its own category; "More" lists them all.
                          onTap: () => context.push(isMore
                              ? RouteNames.categories
                              : RouteNames.categoryProductsPath(name)),
                          child: Column(
                            children: [
                              _categoryIcon(name, category?.imageUrl ?? '', isMore),
                              const SizedBox(height: 6),
                              Text(name,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.text)),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 22),
                  ],

                  // Festival collections (admin-managed); hidden when there are none.
                  if (festivals.isNotEmpty) ...[
                    _sectionHeader(
                        'Festival Collections', () => context.push(RouteNames.festivals)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 110,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: festivals.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) =>
                            FestivalTile(festival: festivals[index], width: 100),
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],

                  // Featured products (bounded first page; full paginated
                  // browse lives at /products via "View All").
                  _sectionHeader('Featured Products', () => context.push(RouteNames.products)),
                  const SizedBox(height: 12),
                  featuredAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, st) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: ErrorView(
                          compact: true,
                          title: 'Could not load products',
                          error: err,
                          onRetry: () => ref.invalidate(homeFeaturedProductsProvider)),
                    ),
                    data: (page) {
                      if (page.items.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                              child: Text('No products yet. Check back soon!',
                                  style: TextStyle(color: AppColors.muted))),
                        );
                      }

                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: page.items.length,
                        gridDelegate: const ProductGridDelegate(),
                        itemBuilder: (context, index) => ProductCard(product: page.items[index]),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _navIndex,
        cartCount: cartCount,
      ),
    );
  }
}

/// Grey stand-in for a category tile while the list loads.
class _CategoryPlaceholder extends StatelessWidget {
  const _CategoryPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration:
              BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(14)),
        ),
        const SizedBox(height: 8),
        Container(
          width: 44,
          height: 8,
          decoration:
              BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(4)),
        ),
      ],
    );
  }
}
