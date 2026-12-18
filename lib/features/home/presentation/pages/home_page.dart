import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/plain_ui.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/addresses/presentation/providers/address_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/calendar/calendar_page.dart';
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

  /// The category's own photo when an admin uploaded one, else its badge.
  Widget _categoryIcon(String name, String imageUrl) {
    final badge = CategoryBadge(category: name);
    if (imageUrl.isEmpty) return badge;
    return ProductImage(
        url: imageUrl,
        category: name,
        width: 48,
        height: 48,
        borderRadius: BorderRadius.circular(AppRadius.md));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final featuredAsync = ref.watch(homeFeaturedProductsProvider);
    final kits = ref.watch(kitsProvider).value ?? const [];
    final notificationsAsync =
        uid == null ? null : ref.watch(notificationsProvider(uid));
    final unreadCount =
        notificationsAsync?.value?.where((n) => !n.read).length ?? 0;
    final banners = ref.watch(homeBannersProvider).value ?? const [];
    final festivals = ref.watch(festivalsProvider).value ?? const [];
    final categoriesAsync = ref.watch(categoriesProvider);
    final allCategories = categoriesAsync.value ?? const [];
    final firstName =
        (ref.watch(currentUserDocProvider).value?.name ?? '').split(' ').first;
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
      backgroundColor: colors.background,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          color: colors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, 16 + CurvyNavBar.clearance(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top bar: greeting with the delivery address, notifications bell.
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                firstName.isEmpty
                                    ? tr('Namaste \u{1F64F}')
                                    : tr('Namaste, {0}', [firstName]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontFamily: AppText.headingFamily,
                                    fontFamilyFallback: AppText.headingFallback,
                                    fontSize: AppText.title,
                                    fontWeight: FontWeight.w700,
                                    color: colors.text)),
                            // Where the order goes: tap to change.
                            InkWell(
                              key: const ValueKey('home-deliver-to'),
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                              onTap: () => context.push(RouteNames.addresses),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: AppSpace.xxs),
                                child: Row(
                                  children: [
                                    Icon(Icons.location_on_rounded,
                                        size: 14, color: colors.accentStrong),
                                    const SizedBox(width: AppSpace.xxs),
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
                                        style: TextStyle(
                                            fontSize: AppText.small,
                                            fontWeight: FontWeight.w600,
                                            color: colors.muted),
                                      ),
                                    ),
                                    Icon(Icons.keyboard_arrow_down_rounded,
                                        size: 16, color: colors.muted),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      _RoundIconButton(
                        icon: Icons.notifications_none,
                        tooltip: tr('Notifications'),
                        badge: unreadCount,
                        onTap: () => context.push(RouteNames.notifications),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  // Search bar: opens the real search page.
                  InkWell(
                    key: const ValueKey('home-search'),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    onTap: () => context.push(RouteNames.search),
                    child: Container(
                      height: 50,
                      decoration: AppCard.decoration(context: context),
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded, color: colors.muted),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Text(tr('Search for pooja items, brands...'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: colors.muted)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.xl),

                  // What the buyer is most likely here for, before browsing:
                  // the next festival, and their last order in one tap.
                  // One main message: the coming festival in its season,
                  // otherwise the way in to the puja planner.
                  const TodayStrip(),
                  if (ref.watch(nextFestivalProvider) != null)
                    const FestivalBanner()
                  else
                    const _PlannerCard(),

                  // Admin banners (hidden when none are set).
                  if (banners.isNotEmpty) ...[
                    HomeBannerCarousel(banners: banners),
                    const SizedBox(height: AppSpace.xxl),
                  ],

                  // Categories (admin order); hidden once loaded if there are none.
                  if (categoriesAsync.isLoading ||
                      allCategories.isNotEmpty) ...[
                    SectionTitle(
                      tr('Categories'),
                      accentBar: true,
                      padding: EdgeInsets.zero,
                      action: S.of(context).viewAll,
                      actionIcon: Icons.chevron_right,
                      onAction: () => context.push(RouteNames.categories),
                    ),
                    const SizedBox(height: AppSpace.md),
                    // One swipeable row: every category, no second row.
                    SizedBox(
                      height: 88,
                      child: ListView.separated(
                        key: const ValueKey('home-categories'),
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        itemCount:
                            allCategories.isEmpty ? 6 : allCategories.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: AppSpace.md),
                        itemBuilder: (context, index) {
                          if (allCategories.isEmpty) {
                            return const SizedBox(
                                width: 64, child: _CategoryPlaceholder());
                          }
                          final category = allCategories[index];
                          return SizedBox(
                            width: 68,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              onTap: () => context.push(
                                  RouteNames.categoryProductsPath(
                                      category.name)),
                              child: Column(
                                children: [
                                  _categoryIcon(
                                      category.name, category.imageUrl),
                                  const SizedBox(height: AppSpace.sm - 2),
                                  Text(tr(category.name),
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: AppText.caption,
                                          fontWeight: FontWeight.w500,
                                          color: colors.text)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),
                  ],

                  // A returning buyer's last order, once they've seen
                  // what's new. Takes no space for a first-time buyer.
                  const OrderAgainCard(),

                  // Festival collections (admin-managed); hidden when there are none.
                  if (festivals.isNotEmpty) ...[
                    SectionTitle(
                      S.of(context).festivalCollections,
                      accentBar: true,
                      padding: EdgeInsets.zero,
                      action: S.of(context).viewAll,
                      actionIcon: Icons.chevron_right,
                      onAction: () => context.push(RouteNames.festivals),
                    ),
                    const SizedBox(height: AppSpace.md),
                    SizedBox(
                      height: 120,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: festivals.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: AppSpace.md),
                        itemBuilder: (context, index) => FestivalTile(
                            festival: festivals[index], width: 100),
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),
                  ],

                  // Ritual checklists; hidden until some shop has a kit.
                  if (kits.isNotEmpty) ...[
                    SectionTitle(
                      S.of(context).poojaKits,
                      accentBar: true,
                      padding: EdgeInsets.zero,
                      action: S.of(context).viewAll,
                      actionIcon: Icons.chevron_right,
                      onAction: () => context.push(RouteNames.kits),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 12),
                      child: Text(S.of(context).poojaKitsSubtitle,
                          style: TextStyle(
                              fontSize: AppText.small, color: colors.muted)),
                    ),
                    KitRow(kits: kits),
                    const SizedBox(height: AppSpace.xl),
                  ],

                  // Featured products (bounded first page; full paginated
                  // browse lives at /products via "View All").
                  SectionTitle(
                    S.of(context).featuredProducts,
                    accentBar: true,
                    padding: EdgeInsets.zero,
                    action: S.of(context).viewAll,
                    actionIcon: Icons.chevron_right,
                    onAction: () => context.push(RouteNames.products),
                  ),
                  const SizedBox(height: AppSpace.md),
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
                                  style: TextStyle(color: colors.muted))),
                        );
                      }

                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: page.items.length,
                        gridDelegate: ProductGridDelegate.of(context),
                        itemBuilder: (context, index) =>
                            ProductCard(product: page.items[index]),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: BottomNavShellScope.hasShell(context)
          ? null
          : AppBottomNav(currentIndex: _navIndex),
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
    final colors = AppColors.of(context);
    Widget glyph = Icon(icon, color: colors.text, size: 22);
    if (badge > 0) {
      glyph = Badge(
        label: Text('$badge'),
        backgroundColor: colors.accentStrong,
        textColor: colors.onAccent,
        child: glyph,
      );
    }
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surface,
        shape: CircleBorder(side: BorderSide(color: colors.border)),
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
    final border = AppColors.of(context).border;
    return Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
              color: border, borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
        const SizedBox(height: AppSpace.sm),
        Container(
          width: 44,
          height: 8,
          decoration: BoxDecoration(
              color: border, borderRadius: BorderRadius.circular(4)),
        ),
      ],
    );
  }
}

/// "Plan a puja": the way in to the planner, under the festival card.
class _PlannerCard extends StatelessWidget {
  const _PlannerCard();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxl),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('home-planner'),
          onTap: () => context.push(RouteNames.planner),
          child: Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                const CategoryBadge(category: 'Pooja Kits'),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Plan a puja'),
                          style: AppText.heading(AppText.subtitle,
                              color: colors.text)),
                      Text(tr('Tell us the occasion, get everything you need in one tap.'),
                          style: TextStyle(
                              fontSize: AppText.small, color: colors.muted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: colors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
