import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';

/// The buyer's bottom bar (Home / Categories / Cart / Wishlist / Profile).
/// Reads the live cart count when [cartCount] is omitted so the badge stays
/// visible on every tab, not just Home.
class AppBottomNav extends ConsumerWidget {
  final int currentIndex;
  final int? cartCount;
  final ValueChanged<int>? onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    this.cartCount,
    this.onTap,
  });

  static const _routes = [
    RouteNames.home,
    RouteNames.categories,
    RouteNames.cart,
    RouteNames.wishlist,
    RouteNames.profile,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    var resolvedCartCount = cartCount;
    if (resolvedCartCount == null) {
      final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
      resolvedCartCount =
          uid == null ? 0 : (ref.watch(cartProvider(uid)).value?.length ?? 0);
    }
    return CurvyNavBar(
      group: 'buyer',
      currentIndex: currentIndex,
      onTap: (index) {
        if (onTap != null) {
          onTap!(index);
        } else if (index != currentIndex) {
          context.go(_routes[index]);
        }
      },
      items: [
        CurvyNavItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: s.navHome),
        CurvyNavItem(
            icon: Icons.grid_view_outlined,
            selectedIcon: Icons.grid_view_rounded,
            label: s.navCategories),
        CurvyNavItem(
            icon: Icons.shopping_cart_outlined,
            selectedIcon: Icons.shopping_cart_rounded,
            label: s.navCart,
            badge: resolvedCartCount),
        CurvyNavItem(
            icon: Icons.favorite_border_rounded,
            selectedIcon: Icons.favorite_rounded,
            label: s.navWishlist),
        CurvyNavItem(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: s.navProfile),
      ],
    );
  }
}
