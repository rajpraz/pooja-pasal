// Large text (the phone's font size setting): the main screens must lay out
// without overflowing at 130% and 200% on a 360pt-wide phone.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/onboarding_page.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/features/calendar/calendar_page.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/pages/product_detail_page.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/reviews/presentation/providers/review_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

const _product = Product(
  id: 'p1',
  name: 'Brass Panas Batti, five-wick aarati lamp',
  description: 'Five-wick brass oil lamp for aarati, polished by hand.',
  price: 2400,
  category: 'Brass Items',
  images: [],
  stock: 3,
  sellerId: '',
  sellerName: 'Pashupati Samagri Bhandar',
  isActive: true,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester, Widget page, double scale,
      {List<dynamic> overrides = const []}) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(const AuthSession(uid: 'u1', email: 'a@b.c'))),
        cartRepositoryProvider.overrideWithValue(FakeCartRepository(const [])),
        ...overrides.cast(),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: page,
      ),
    ));
    await tester.pumpAndSettle();
  }

  for (final scale in [1.3, 2.0]) {
    final pct = '${(scale * 100).round()}%';

    testWidgets('onboarding at $pct', (tester) async {
      await pump(tester, const OnboardingPage(), scale);
      expect(tester.takeException(), isNull);
    });

    testWidgets('product page at $pct', (tester) async {
      await pump(tester, const ProductDetailPage(productId: 'p1'), scale,
          overrides: [
            productProvider('p1').overrideWith((ref) async => _product),
            reviewsForProductProvider('p1')
                .overrideWith((ref) => Stream.value(const [])),
            productsWhereProvider
                .overrideWith((ref, q) => Stream.value(const [])),
          ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('product card in a phone grid at $pct', (tester) async {
      // Two columns on a 360pt phone: ~164pt per card.
      await pump(
          tester,
          Scaffold(
            body: Center(
              child: SizedBox(
                width: 164,
                height: ProductCard.heightFor(164),
                child: const ProductCard(product: _product),
              ),
            ),
          ),
          scale);
      expect(tester.takeException(), isNull);
    });

    testWidgets('festival banner at $pct', (tester) async {
      final soon = DateTime.now().add(const Duration(days: 5));
      await pump(
          tester,
          const Scaffold(
              body: Padding(
                  padding: EdgeInsets.all(16), child: FestivalBanner())),
          scale,
          overrides: [
            calendarProvider.overrideWith((ref) => Stream.value([
                  CalendarEvent(id: '1', name: 'Maha Shivaratri', date: soon),
                ])),
          ]);
      expect(tester.takeException(), isNull);
    });
  }
}
