import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/pages/product_detail_page.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/reviews/presentation/providers/review_providers.dart';

import '../../support/fakes.dart';

class _Cart extends FakeCartRepository {
  _Cart() : super(const []);
  final added = <String>[];

  @override
  Future<void> addToCart(String uid, product, {int qty = 1}) async =>
      added.add('${product.id} x$qty');
}

Product _product(
        {int stock = 20,
        List<String> images = const [],
        String category = 'Diyas'}) =>
    Product(
      id: 'p1',
      name: 'Brass Diya',
      description: 'Hand-polished brass diya for daily aarati.',
      price: 1250,
      category: category,
      images: images,
      stock: stock,
      sellerId: '',
      sellerName: 'Shree Pooja Bhandar',
      isActive: true,
    );

void main() {
  late _Cart cart;

  Future<void> open(WidgetTester tester, Product product,
      {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    cart = _Cart();
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const ProductDetailPage(productId: 'p1')),
      GoRoute(path: RouteNames.cart, builder: (_, __) => const Text('CART')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(const AuthSession(uid: 'u1', email: 'a@b.c'))),
        cartRepositoryProvider.overrideWithValue(cart),
        productProvider('p1').overrideWith((ref) async => product),
        reviewsForProductProvider('p1')
            .overrideWith((ref) => Stream.value(const [])),
        productsWhereProvider.overrideWith((ref, q) => Stream.value(const [])),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('price, quantity and buying stay pinned at the bottom',
      (tester) async {
    await open(tester, _product());
    final bar =
        tester.getRect(find.byKey(const ValueKey('detail-add-to-cart')));
    expect(bar.bottom, greaterThan(844 - 90),
        reason: 'in the bar at the bottom of the screen');
    expect(find.text('Rs.1,250'), findsOneWidget);
    expect(find.text('In Stock'), findsOneWidget);
  });

  testWidgets('the stepper sets how many go in the cart', (tester) async {
    await open(tester, _product(stock: 3));
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Increase quantity'));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
    }
    expect(find.text('3'), findsOneWidget);
    // Never past the stock.
    final plus = tester.widget<IconButton>(find.ancestor(
        of: find.byIcon(Icons.add_rounded), matching: find.byType(IconButton)));
    expect(plus.onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('detail-add-to-cart')));
    await tester.pumpAndSettle();
    expect(cart.added, ['p1 x3']);
    expect(find.text('View cart'), findsOneWidget);
    // It goes away by itself, so it doesn't follow the buyer around.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('View cart'), findsNothing);
  });

  testWidgets('Buy Now adds and opens the cart', (tester) async {
    await open(tester, _product());
    await tester.tap(find.byKey(const ValueKey('detail-buy-now')));
    await tester.pumpAndSettle();
    expect(cart.added, ['p1 x1']);
    expect(find.text('CART'), findsOneWidget);
  });

  testWidgets('a sold-out product has no buy bar, just "notify me"',
      (tester) async {
    await open(tester, _product(stock: 0));
    expect(find.byKey(const ValueKey('detail-add-to-cart')), findsNothing);
    expect(find.text('Out of Stock'), findsOneWidget);
  });

  testWidgets('several photos show dots over the gallery', (tester) async {
    await open(tester, _product(images: const ['', '']));
    expect(find.byKey(const ValueKey('gallery-dots')), findsOneWidget);
  });

  testWidgets('fits a small phone', (tester) async {
    await open(tester, _product(), size: const Size(320, 568));
    expect(tester.takeException(), isNull);
  });

  testWidgets('everyday items offer a weekly order', (tester) async {
    await open(tester, _product(category: 'Flowers'));
    expect(find.byKey(const ValueKey('detail-subscribe')), findsOneWidget);
  });

  testWidgets('a lamp does not', (tester) async {
    await open(tester, _product());
    expect(find.byKey(const ValueKey('detail-subscribe')), findsNothing);
  });
}
