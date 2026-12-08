import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';

/// The buyer's bottom bar (Home / Categories / Cart / Wishlist / Profile).
/// Self-contained: it knows its own tab→route mapping and navigates via
/// GoRouter directly, so the pages that host it need no `onTap` of their own.
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final int cartCount;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    this.cartCount = 0,
  });

  static const _routes = [
    RouteNames.home,
    RouteNames.categories,
    RouteNames.cart,
    RouteNames.wishlist,
    RouteNames.profile,
  ];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return CurvyNavBar(
      group: 'buyer',
      currentIndex: currentIndex,
      onTap: (index) {
        if (index != currentIndex) context.go(_routes[index]);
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
            badge: cartCount),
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
