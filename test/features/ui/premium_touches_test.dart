import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/count_pop.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/pages/order_history_page.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/domain/product_preview.dart';
import 'package:pooja_pasal/features/products/presentation/pages/product_detail_page.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/reviews/presentation/providers/review_providers.dart';

import '../../support/fakes.dart';

const _product = Product(
  id: 'p1',
  name: 'Brass Diya',
  description: 'Polished by hand.',
  price: 500,
  category: 'Diyas',
  images: [],
  stock: 9,
  sellerId: '',
  isActive: true,
);

void main() {
  late Completer<Product?> fresh;

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    fresh = Completer();
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        // The same product twice, as Home and "related" can do.
        builder: (_, __) => Scaffold(
          body: Row(
            children: [
              for (var i = 0; i < 2; i++)
                SizedBox(
                    width: 180,
                    height: ProductCard.heightFor(180),
                    child: const ProductCard(product: _product)),
            ],
          ),
        ),
      ),
      GoRoute(
        path: RouteNames.productDetail,
        builder: (_, state) => ProductDetailPage(
            productId: 'p1', preview: state.extra as ProductPreview?),
      ),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(const AuthSession(uid: 'u1', email: 'a@b.c'))),
        cartRepositoryProvider.overrideWithValue(FakeCartRepository(const [])),
        productProvider('p1').overrideWith((ref) => fresh.future),
        reviewsForProductProvider('p1')
            .overrideWith((ref) => Stream.value(const [])),
        productsWhereProvider.overrideWith((ref, q) => Stream.value(const [])),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a tapped card opens complete while the fresh copy loads',
      (tester) async {
    await pump(tester);
    await tester.tap(find.byType(ProductCard).first);
    // Part-way through: the photo is in flight, with no clash between the
    // two cards for the same product.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(fresh.isCompleted, isFalse);
    expect(find.byKey(const ValueKey('detail-add-to-cart')), findsOneWidget);
    expect(find.text('Brass Diya'), findsOneWidget);

    // It turned out to be gone: say so, don't keep selling the old copy.
    fresh.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Product not found'), findsOneWidget);
    expect(find.byKey(const ValueKey('detail-add-to-cart')), findsNothing);
  });

  testWidgets('photo and facts sit side by side on a tablet', (tester) async {
    await pump(tester, size: const Size(820, 1100));
    await tester.tap(find.byType(ProductCard).first);
    await tester.pumpAndSettle();
    final photo = tester.getRect(find.byType(ProductImage).first);
    final name = tester.getRect(find.text('Brass Diya'));
    expect(name.left, greaterThan(photo.right));
    expect(name.top, lessThan(photo.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the cart icon bounces on an increase only', (tester) async {
    Future<double> scaleAfter(int count, {bool still = false}) async {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: CountPop(count: count, child: const SizedBox(width: 10)),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 110));
      final scale = tester
          .widget<ScaleTransition>(find.descendant(
              of: find.byType(CountPop),
              matching: find.byType(ScaleTransition)))
          .scale
          .value;
      await tester.pumpAndSettle();
      return scale;
    }

    expect(await scaleAfter(1), 1, reason: 'not on first build');
    expect(await scaleAfter(2), greaterThan(1.1));
    expect(await scaleAfter(1), 1, reason: 'not when something is removed');
    expect(await scaleAfter(5, still: true), 1, reason: 'reduce motion');
  });

  testWidgets('an order says where it is and, separately, about the money',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(const AuthSession(uid: 'u1', email: 'a@b.c'))),
        buyerOrdersProvider('u1').overrideWith((ref) => Stream.value(const [
              PoojaOrder(
                  id: 'o1aaaaaaaa',
                  buyerId: 'u1',
                  sellerIds: ['s1'],
                  items: [],
                  totalAmount: 240,
                  status: 'pending',
                  shippingAddress: 'Thamel'),
            ])),
      ],
      child:
          MaterialApp(theme: AppTheme.light(), home: const OrderHistoryPage()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Waiting to confirm'), findsOneWidget);
    expect(find.text('Pay on delivery'), findsOneWidget);
    expect(find.text('Pending'), findsNothing);
  });

  test('moments read like a person wrote them', () {
    final now = DateTime(2026, 12, 15, 18);
    expect(formatMoment(DateTime(2026, 12, 15, 10, 5), now: now),
        '15 Dec, 10:05 AM');
    expect(formatMoment(DateTime(2025, 1, 2, 0, 30), now: now),
        '2 Jan 2025, 12:30 AM');
    expect(formatMoment(DateTime(2026, 6, 1, 12), now: now), '1 Jun, 12:00 PM');
    expect(formatMoment(null), '');
  });
}
