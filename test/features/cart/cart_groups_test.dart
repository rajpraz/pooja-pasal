import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/domain/cart_groups.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_line_validation.dart';
import 'package:pooja_pasal/features/cart/presentation/pages/cart_page.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';
import 'package:pooja_pasal/features/checkout/presentation/checkout_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';

import '../../support/fakes.dart';

CartLineValidation line(String id, String sellerId, {double price = 500}) =>
    CartLineValidation(
      item: CartItem(
          productId: id,
          name: 'Item $id',
          price: price,
          qty: 1,
          image: '',
          sellerId: sellerId),
      product: Product.fromJson({
        'id': id,
        'name': 'Item $id',
        'price': price,
        'stock': 9,
        'isActive': true,
        'sellerId': sellerId,
      }),
    );

const bhandar = QuoteShop(
    sellerId: 's1',
    shopName: 'Bhandar',
    itemsSubtotal: 1500,
    deliveryFee: 60,
    freeDeliveryThreshold: 2000);
const pashupati = QuoteShop(
    sellerId: 's2',
    shopName: 'Pashupati',
    itemsSubtotal: 2500,
    freeDeliveryThreshold: 2000);

void main() {
  test('lines are grouped by shop, in the order shops first appear', () {
    final groups = groupCartByShop(
        [line('a', 's2'), line('b', 's1'), line('c', 's2')],
        [bhandar, pashupati]);
    expect(groups.map((g) => g.shop?.shopName), ['Pashupati', 'Bhandar']);
    expect(groups.first.lines.map((l) => l.item.productId), ['a', 'c']);
  });

  test('how far a shop is from free delivery', () {
    final groups = groupCartByShop(
        [line('a', 's1'), line('b', 's2')], [bhandar, pashupati]);
    expect(groups[0].awayFromFreeDelivery, 500);
    expect(groups[0].progress, 0.75);
    expect(groups[1].awayFromFreeDelivery, isNull);
    expect(groups[1].freeDeliveryEarned, isTrue);
  });

  test('lines the server has not priced yet still show', () {
    final groups = groupCartByShop([line('a', 's1')], const []);
    expect(groups.single.shop, isNull);
    expect(groups.single.awayFromFreeDelivery, isNull);
  });

  testWidgets('the cart shows each shop with its own delivery progress',
      (tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(
            const AuthSession(uid: 'u1', email: 'a@example.com'))),
        cartValidationProvider('u1')
            .overrideWith((ref) async => [line('a', 's1'), line('b', 's2')]),
        cartSummaryProvider.overrideWith((ref) => Stream.value(
            const CheckoutQuote(
                subtotal: 4000,
                total: 4060,
                deliveryFee: 60,
                shops: [bhandar, pashupati]))),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const CartPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Bhandar'), findsOneWidget);
    expect(find.text('Pashupati'), findsOneWidget);
    expect(find.text('Add Rs.500 more for free delivery'), findsOneWidget);
    expect(find.text('You got free delivery from this shop'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('free-delivery-progress')), findsOneWidget);
  });
}
