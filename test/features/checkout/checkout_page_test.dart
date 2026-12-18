import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/addresses/domain/entities/address.dart';
import 'package:pooja_pasal/features/addresses/presentation/providers/address_providers.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/checkout/data/checkout_remote_data_source.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';
import 'package:pooja_pasal/features/checkout/presentation/checkout_providers.dart';
import 'package:pooja_pasal/features/checkout/presentation/pages/checkout_page.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/payments/presentation/providers/payment_providers.dart';

import '../../support/fakes.dart';

/// Prices like the API would for the one-shop test cart: Rs.80 delivery,
/// free pickup, any coupon takes Rs.100 off, BAD is refused.
class _FakePricing implements CheckoutPricing {
  final List<String> fulfilments = [];
  final List<String?> cities = [];

  @override
  Future<CheckoutQuote> quote({
    required List<CartItem> items,
    String? couponCode,
    String fulfilment = 'delivery',
    String? city,
    int usePoints = 0,
  }) async {
    fulfilments.add(fulfilment);
    cities.add(city);
    if (couponCode == 'BAD') throw Exception('Coupon is not valid');
    final subtotal =
        items.fold<double>(0, (sum, item) => sum + item.price * item.qty);
    final delivery = fulfilment == 'pickup' ? 0.0 : 80.0;
    final coupon = couponCode == null ? 0.0 : 100.0;
    return CheckoutQuote(
      subtotal: subtotal,
      couponCode: couponCode,
      couponDiscount: coupon,
      deliveryFee: delivery,
      total: subtotal - coupon + delivery,
      fulfilment: fulfilment,
      pickupAvailable: true,
      shops: [
        QuoteShop(
            sellerId: 's1',
            shopName: 'Bhandar',
            itemsSubtotal: subtotal,
            deliveryFee: delivery,
            offersPickup: true,
            pickupAddress: 'Gaushala',
            // This shop only delivers in the valley.
            deliversHere: city != 'Pokhara'),
      ],
    );
  }
}

const _home = Address(
  id: 'a1',
  label: 'Home',
  recipientName: 'Sita',
  phone: '9800000000',
  fullAddress: 'Thamel, Kathmandu',
  isDefault: true,
);

void main() {
  late FakeOrderRepository orders;
  late FakeCartRepository cart;
  late _FakePricing pricing;

  Future<void> pumpCheckout(WidgetTester tester,
      {Size size = const Size(800, 2400)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    orders = FakeOrderRepository();
    pricing = _FakePricing();
    cart = FakeCartRepository(const [
      CartItem(
          productId: 'p1',
          name: 'Brass Diya',
          price: 500,
          qty: 2,
          image: '',
          sellerId: 's1'),
    ]);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const CheckoutPage(price: 1000)),
      GoRoute(path: '/home', builder: (_, __) => const Text('Home')),
      GoRoute(
          path: '/orders/:id',
          builder: (_, s) => Text('TRACK ${s.pathParameters['id']}')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(
            const AuthSession(uid: 'u1', email: 'sita@example.com'))),
        cartRepositoryProvider.overrideWithValue(cart),
        addressRepositoryProvider
            .overrideWithValue(FakeAddressRepository(const [_home])),
        orderRepositoryProvider.overrideWithValue(orders),
        checkoutPricingProvider.overrideWithValue(pricing),
        citiesProvider.overrideWith((ref) async => ['Kathmandu', 'Pokhara']),
        // The server only offers Cash on Delivery here.
        availablePaymentMethodsProvider.overrideWith((ref) async => ['cod']),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'uses the default saved address and only offers what the server accepts',
      (tester) async {
    await pumpCheckout(tester);

    expect(find.text('Home'), findsOneWidget, reason: 'saved address label');
    expect(find.text('Sita, Thamel, Kathmandu, 9800000000'), findsOneWidget);
    expect(find.text('Khalti (Unavailable)'), findsOneWidget);
    expect(find.text('eSewa (Unavailable)'), findsOneWidget);
    expect(find.text('Cash on Delivery'), findsOneWidget);
    expect(find.textContaining('Rs.1,080'), findsWidgets,
        reason: '1000 + 80 delivery');
  });

  testWidgets('asks for a payment method before placing anything',
      (tester) async {
    await pumpCheckout(tester);

    await tester.tap(find.textContaining('Place Order'));
    await tester.pump();

    // The problem is shown beside the field, not in a message that vanishes.
    expect(find.text('Choose a payment method'), findsOneWidget);
    expect(orders.placed, isEmpty);
  });

  testWidgets('places a cash-on-delivery order and tells the buyer what to pay',
      (tester) async {
    await pumpCheckout(tester);

    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();
    await tester.tap(find.textContaining('Place Order'));
    await tester.pumpAndSettle();

    expect(orders.placed.single, {
      'items': 1,
      'shippingAddress': 'Sita, Thamel, Kathmandu, 9800000000',
      'paymentMethod': 'cod',
      'couponCode': null,
      'neededBy': null,
      'buyerNote': '',
    });
    expect(cart.clears, 1);
    expect(find.text('Order placed successfully'), findsOneWidget);
    expect(find.textContaining('Pay Rs.1,080 on delivery'), findsOneWidget,
        reason: "the server's total, not the preview");
  });

  testWidgets('after ordering, only "Continue shopping" leaves the dialog',
      (tester) async {
    await pumpCheckout(tester);
    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();
    await tester.tap(find.textContaining('Place Order'));
    await tester.pumpAndSettle();

    // Tapping outside or going back must not drop the buyer onto a checkout
    // for an order that's already placed.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Order placed successfully'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Order placed successfully'), findsOneWidget);

    // The checkout behind it has nothing left to order again.
    await tester.tap(find.text('Continue shopping'));
    await tester.pumpAndSettle();
    expect(orders.placed, hasLength(1));
  });

  testWidgets('after ordering, "Track order" opens the new order',
      (tester) async {
    await pumpCheckout(tester);
    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();
    await tester.tap(find.textContaining('Place Order'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('success-track')));
    await tester.pumpAndSettle();
    expect(find.textContaining('TRACK '), findsOneWidget);
  });

  testWidgets('a gift with a note, delivered in the morning', (tester) async {
    await pumpCheckout(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('slot-morning')));
    await tester.tap(find.byKey(const ValueKey('slot-morning')));
    await tester.ensureVisible(find.byKey(const ValueKey('gift-switch')));
    await tester.tap(find.byKey(const ValueKey('gift-switch')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('gift-message')), 'Happy Tihar, Hajurba!');
    await tester.ensureVisible(find.text('Cash on Delivery'));
    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();
    await tester.tap(find.textContaining('Place Order'));
    await tester.pumpAndSettle();
    expect(orders.placed.single['isGift'], 'Happy Tihar, Hajurba!');
    expect(orders.placed.single['deliverySlot'], 'morning');
  });

  testWidgets('sends the puja date and a note to the shop with the order',
      (tester) async {
    await pumpCheckout(tester);
    final now = DateTime.now();
    final expected = DateTime(now.year, now.month, now.day + 2);

    expect(find.text('No specific date'), findsOneWidget);
    await tester.tap(find.text('Set date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Needed by'), findsOneWidget,
        reason: 'defaults to two days ahead, enough for normal delivery');

    await tester.enterText(
        find.widgetWithText(TextField, 'Note to the shop (optional)'),
        'Call before delivery');
    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();
    await tester.tap(find.textContaining('Place Order'));
    await tester.pumpAndSettle();

    expect(orders.placed.single['neededBy'], expected);
    expect(orders.placed.single['buyerNote'], 'Call before delivery');
  });

  testWidgets('warns when the puja is sooner than normal delivery',
      (tester) async {
    await pumpCheckout(tester);
    await tester.tap(find.text('Set date'));
    await tester.pumpAndSettle();
    // Pick today in the calendar.
    await tester.tap(find.text('${DateTime.now().day}').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Your puja is today'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear puja date'));
    await tester.pump();
    expect(find.text('No specific date'), findsOneWidget);
  });

  testWidgets('applies a coupon to the preview and sends it with the order',
      (tester) async {
    await pumpCheckout(tester);

    await tester.enterText(
        find.widgetWithText(TextField, 'Enter coupon code'), 'dashain10');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Discount (DASHAIN10)'), findsOneWidget);
    expect(find.textContaining('Rs.980'), findsWidgets,
        reason: '1000 - 100 + 80');
    expect(find.text('Remove'), findsOneWidget);

    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();
    await tester.tap(find.textContaining('Place Order'));
    await tester.pumpAndSettle();

    expect(orders.placed.single['couponCode'], 'DASHAIN10');
  });

  testWidgets('shows the API refusal and keeps the cart', (tester) async {
    await pumpCheckout(tester);
    orders.error = Exception('out of stock');

    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();
    await tester.tap(find.textContaining('Place Order'));
    await tester.pumpAndSettle();

    expect(find.text('Order placed successfully'), findsNothing);
    expect(cart.clears, 0);
  });

  testWidgets('store pickup: free, no address needed, pay at the shop',
      (tester) async {
    await pumpCheckout(tester);

    expect(find.textContaining('Gaushala'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fulfilment-pickup')));
    await tester.pumpAndSettle();

    expect(find.text('Deliver to'), findsNothing);
    expect(find.textContaining('Rs.1,000'), findsWidgets,
        reason: 'no delivery fee for pickup');

    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();
    await tester.tap(find.textContaining('Place Order'));
    await tester.pumpAndSettle();

    expect(orders.placed.single['fulfilment'], 'pickup');
    expect(orders.placed.single['shippingAddress'], '');
    expect(pricing.fulfilments, contains('pickup'));
  });

  testWidgets('a refused coupon shows the reason and is not applied',
      (tester) async {
    await pumpCheckout(tester);

    await tester.enterText(
        find.widgetWithText(TextField, 'Enter coupon code'), 'bad');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Discount'), findsNothing);
    expect(find.textContaining('Rs.1,080'), findsWidgets);
  });

  testWidgets('warns when a shop does not deliver to the chosen city',
      (tester) async {
    await pumpCheckout(tester);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pokhara').last);
    await tester.pumpAndSettle();

    expect(pricing.cities.last, 'Pokhara');
    expect(find.textContaining('Bhandar does not deliver to Pokhara'),
        findsOneWidget);
  });

  testWidgets('works in Nepali on a small phone', (tester) async {
    L10n.nepali = true;
    addTearDown(() => L10n.nepali = false);
    await pumpCheckout(tester, size: const Size(360, 640));

    await tester.scrollUntilVisible(find.text('डेलिभरीमा नगद'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();

    expect(find.text('डेलिभरीमा नगद'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a 320pt-wide phone, payment section included',
      (tester) async {
    await pumpCheckout(tester, size: const Size(320, 568));
    await tester.scrollUntilVisible(find.text('Cash on Delivery'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Cash on Delivery'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Items in your order'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the delivery choice folds into one line and can be reopened',
      (tester) async {
    await pumpCheckout(tester);

    expect(find.byKey(const ValueKey('fulfilment-pickup')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fulfilment-delivery')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fulfilment-pickup')), findsNothing);
    expect(find.byKey(const ValueKey('fulfilment-summary')), findsOneWidget);

    await tester.tap(find.text('Change').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fulfilment-pickup')), findsOneWidget);
  });

  testWidgets('Place Order stays on screen however long the page is',
      (tester) async {
    await pumpCheckout(tester, size: const Size(360, 500));

    final button = find.textContaining('Place Order');
    expect(button, findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pump();
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(500));
    expect(button.hitTestable(), findsOneWidget);
  });
}
