import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/addresses/presentation/providers/address_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/calendar/calendar_page.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/features/home/presentation/widgets/home_banner_carousel.dart';
import 'package:pooja_pasal/features/home/presentation/widgets/order_again_card.dart';
import 'package:pooja_pasal/features/kits/presentation/kit_providers.dart';
import 'package:pooja_pasal/features/kits/presentation/widgets/kit_card.dart';
import 'package:pooja_pasal/features/notifications/presentation/providers/notification_providers.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';
import 'package:pooja_pasal/features/storefront/presentation/widgets/festival_tile.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final int _navIndex = 0;

  /// How many category shortcuts fit before the "More" tile (two rows of 4).
  static const _quickCategoryCount = 7;
  static String get _moreLabel => tr('More');

  /// The category's own photo when an admin uploaded one, else its badge.
  Widget _categoryIcon(String name, String imageUrl, bool isMore) {
    final badge = CategoryBadge(
        category: name, icon: isMore ? Icons.grid_view_outlined : null);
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
    final name = ref.read(currentUserDocProvider).value?.name.trim() ?? '';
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
                          name.isNotEmpty
                              ? tr('Namaste, {0}', [name])
                              : tr('Welcome'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (user != null && user.email.isNotEmpty)
                          Text(
                            user.email,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            tile(Icons.person_outline, tr('Profile'),
                () => context.push(RouteNames.profile)),
            tile(Icons.grid_view_outlined, tr('Categories'),
                () => context.push(RouteNames.categories)),
            tile(Icons.favorite_border, tr('Wishlist'),
                () => context.push(RouteNames.wishlist)),
            tile(Icons.receipt_long_outlined, tr('Order History'),
                () => context.push(RouteNames.orders)),
            tile(Icons.location_on_outlined, tr('Addresses'),
                () => context.push(RouteNames.addresses)),
            tile(Icons.help_outline, tr('Help & Support'),
                () => context.push(RouteNames.helpSupport)),
            const Spacer(),
            const Divider(height: 1),
            tile(Icons.logout, tr('Log out'), () async {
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
    final kits = ref.watch(kitsProvider).value ?? const [];
    final cartAsync = uid == null ? null : ref.watch(cartProvider(uid));
    final cartCount = cartAsync?.value?.length ?? 0;
    final notificationsAsync =
        uid == null ? null : ref.watch(notificationsProvider(uid));
    final unreadCount =
        notificationsAsync?.value?.where((n) => !n.read).length ?? 0;
    final banners = ref.watch(homeBannersProvider).value ?? const [];
    final festivals = ref.watch(festivalsProvider).value ?? const [];
    final categoriesAsync = ref.watch(categoriesProvider);
    final allCategories = categoriesAsync.value ?? const [];
    // A "More" tile only when some categories don't fit in two rows.
    final hasMoreCategories = allCategories.length > _quickCategoryCount + 1;
    final quickCategories = allCategories
        .take(hasMoreCategories ? _quickCategoryCount : _quickCategoryCount + 1)
        .toList();
    final addresses =
        uid == null ? null : ref.watch(addressesProvider(uid)).value;
    final deliverTo = addresses == null || addresses.isEmpty
        ? null
        : addresses.firstWhere((a) => a.isDefault,
            orElse: () => addresses.first);

    Future<void> refresh() async {
      ref.invalidate(homeBannersProvider);
      ref.invalidate(festivalsProvider);
      ref.invalidate(categoriesProvider);
      ref.invalidate(kitsProvider);
      ref.invalidate(homeFeaturedProductsProvider);
      if (uid != null) ref.invalidate(notificationsProvider(uid));
      // Keep the spinner up until the main content is back (errors show inline).
      try {
        await ref.read(homeFeaturedProductsProvider.future);
      } catch (_) {}
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      drawer: _buildDrawer(context),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, 16 + CurvyNavBar.clearance(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top bar: menu, brand, bell
                  Row(
                    children: [
                      Builder(
                        builder: (context) => _RoundIconButton(
                          icon: Icons.menu,
                          tooltip: tr('Menu'),
                          onTap: () => Scaffold.of(context).openDrawer(),
                        ),
                      ),
                      const Spacer(),
                      Column(
                        children: [
                          Text(tr('Namaste \u{1F64F}'),
                              style: TextStyle(
                                  fontSize: 11,
                                  letterSpacing: 1,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentStrong)),
                          Text(tr('Pooja Pasal'),
                              style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryDark)),
                        ],
                      ),
                      const Spacer(),
                      _RoundIconButton(
                        icon: Icons.notifications_none,
                        tooltip: tr('Notifications'),
                        badge: unreadCount,
                        onTap: () => context.push(RouteNames.notifications),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Deliver to
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => context.push(RouteNames.addresses),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(Icons.location_on_outlined,
                              size: 18, color: AppColors.accent),
                          const SizedBox(width: 4),
                          Text(tr('Deliver to'),
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.muted)),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              deliverTo == null
                                  ? tr('Add a delivery address')
                                  : [
                                      if (deliverTo.label.isNotEmpty)
                                        tr(deliverTo.label),
                                      deliverTo.fullAddress,
                                    ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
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
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withValues(alpha: 0.10),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      child: Row(
                        children: [
                          Icon(Icons.search, color: AppColors.accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(tr('Search for pooja items, brands...'),
                                style: TextStyle(color: AppColors.muted)),
                          ),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.tune,
                                size: 18, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // What the buyer is most likely here for, before browsing:
                  // the next festival, and their last order in one tap.
                  const FestivalBanner(),
                  const OrderAgainCard(),

                  // Admin banners (hidden when none are set).
                  if (banners.isNotEmpty) ...[
                    HomeBannerCarousel(banners: banners),
                    const SizedBox(height: 24),
                  ],

                  // Categories (admin order); hidden once loaded if there are none.
                  if (categoriesAsync.isLoading ||
                      quickCategories.isNotEmpty) ...[
                    _SectionHeader(
                      title: tr('Categories'),
                      onViewAll: () => context.push(RouteNames.categories),
                    ),
                    const SizedBox(height: 12),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: quickCategories.isEmpty
                          ? 8
                          : quickCategories.length +
                              (hasMoreCategories ? 1 : 0),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 8,
                        mainAxisExtent: 84,
                      ),
                      itemBuilder: (context, index) {
                        if (quickCategories.isEmpty) {
                          return const _CategoryPlaceholder();
                        }
                        final isMore = index == quickCategories.length;
                        final category = isMore ? null : quickCategories[index];
                        final name = category?.name ?? _moreLabel;
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          // Each tile opens its own category; "More" lists them all.
                          onTap: () => context.push(isMore
                              ? RouteNames.categories
                              : RouteNames.categoryProductsPath(name)),
                          child: Column(
                            children: [
                              _categoryIcon(
                                  name, category?.imageUrl ?? '', isMore),
                              const SizedBox(height: 6),
                              Text(isMore ? name : tr(name),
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
                    _SectionHeader(
                      title: S.of(context).festivalCollections,
                      onViewAll: () => context.push(RouteNames.festivals),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 120,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: festivals.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) => FestivalTile(
                            festival: festivals[index], width: 100),
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],

                  // Ritual checklists; hidden until some shop has a kit.
                  if (kits.isNotEmpty) ...[
                    _SectionHeader(
                      title: S.of(context).poojaKits,
                      onViewAll: () => context.push(RouteNames.kits),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 12),
                      child: Text(S.of(context).poojaKitsSubtitle,
                          style:
                              TextStyle(fontSize: 12, color: AppColors.muted)),
                    ),
                    KitRow(kits: kits),
                    const SizedBox(height: 22),
                  ],

                  // Featured products (bounded first page; full paginated
                  // browse lives at /products via "View All").
                  _SectionHeader(
                    title: S.of(context).featuredProducts,
                    onViewAll: () => context.push(RouteNames.products),
                  ),
                  const SizedBox(height: 12),
                  featuredAsync.when(
                    loading: () => const SkeletonGrid(),
                    error: (err, st) => ErrorView(
                        compact: true,
                        title: tr('Could not load products'),
                        error: err,
                        onRetry: () =>
                            ref.invalidate(homeFeaturedProductsProvider)),
                    data: (page) {
                      if (page.items.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                              child: Text(
                                  tr('No products yet. Check back soon!'),
                                  style: TextStyle(color: AppColors.muted))),
                        );
                      }

                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: page.items.length,
                        gridDelegate: const ProductGridDelegate(),
                        itemBuilder: (context, index) =>
                            ProductCard(product: page.items[index]),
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

/// "Title ........ View All" row above each home section.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onViewAll});

  final String title;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 8),
            Text(title,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text)),
          ],
        ),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onViewAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                Text(S.of(context).viewAll,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentStrong)),
                Icon(Icons.chevron_right, size: 16, color: AppColors.accent),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Round white icon button used in the home top bar; shows an unread badge.
class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    Widget glyph = Icon(icon, color: AppColors.text, size: 22);
    if (badge > 0) {
      glyph = Badge(
        label: Text('$badge'),
        backgroundColor: AppColors.accentStrong,
        textColor: AppColors.onAccent,
        child: glyph,
      );
    }
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surface,
        shape: CircleBorder(side: BorderSide(color: AppColors.border)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(10), child: glyph),
        ),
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
          decoration: BoxDecoration(
              color: AppColors.border, borderRadius: BorderRadius.circular(14)),
        ),
        const SizedBox(height: 8),
        Container(
          width: 44,
          height: 8,
          decoration: BoxDecoration(
              color: AppColors.border, borderRadius: BorderRadius.circular(4)),
        ),
      ],
    );
  }
}
