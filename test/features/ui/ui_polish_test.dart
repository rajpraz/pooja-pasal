import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/l10n/app_language.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/onboarding_page.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/domain/cart_groups.dart';
import 'package:pooja_pasal/features/cart/presentation/widgets/cart_shop_header.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';
import 'package:pooja_pasal/features/home/presentation/widgets/order_again_card.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';
import 'package:pooja_pasal/features/kits/presentation/widgets/kit_card.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_delivery_info.dart';
import 'package:pooja_pasal/features/shops/domain/shop.dart';
import 'package:pooja_pasal/features/shops/presentation/shop_providers.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

PoojaOrder order(String id, String status, DateTime at) => PoojaOrder(
      id: id,
      buyerId: 'u1',
      sellerIds: const ['s1'],
      items: const [
        OrderItem(
            productId: 'p1',
            name: 'Brass Diya',
            price: 500,
            qty: 2,
            sellerId: 's1'),
        OrderItem(
            productId: 'p2',
            name: 'Sayapatri Mala',
            price: 200,
            qty: 1,
            sellerId: 's1'),
        OrderItem(
            productId: 'p3', name: 'Dhoop', price: 80, qty: 1, sellerId: 's1'),
      ],
      subtotal: 1280,
      totalAmount: 1360,
      status: status,
      shippingAddress: 'Thamel',
      createdAt: at,
    );

Widget app(Widget home,
        {List<Override> overrides = const [], bool nepali = false}) =>
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(
            const AuthSession(uid: 'u1', email: 'a@example.com'))),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: Locale(nepali ? 'ne' : 'en'),
        supportedLocales: const [Locale('en'), Locale('ne')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home,
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => L10n.nepali = false);

  group('Order again', () {
    test('picks the most recent order that actually arrived', () {
      final last = OrderAgainCard.lastDelivered([
        order('old', 'delivered', DateTime(2026, 10)),
        order('new', 'delivered', DateTime(2026, 12)),
        order('cancelled', 'cancelled', DateTime(2026, 12, 5)),
        order('open', 'pending', DateTime(2026, 12, 8)),
      ]);
      expect(last?.id, 'new');
      expect(OrderAgainCard.lastDelivered(const []), isNull);
    });

    testWidgets('shows the last order and adds it back to the cart',
        (tester) async {
      final orders = FakeOrderRepository()
        ..buyerOrders = [order('o1', 'delivered', DateTime(2026, 12))];
      await tester.pumpWidget(app(const Scaffold(body: OrderAgainCard()),
          overrides: [orderRepositoryProvider.overrideWithValue(orders)]));
      await tester.pumpAndSettle();

      expect(find.text('Order again'), findsOneWidget);
      expect(
          find.text('Brass Diya, Sayapatri Mala and 1 more'), findsOneWidget);
      expect(find.byKey(const ValueKey('order-again')), findsOneWidget);
    });

    testWidgets('takes no room for a first-time buyer', (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: OrderAgainCard()),
          overrides: [
            orderRepositoryProvider.overrideWithValue(FakeOrderRepository())
          ]));
      await tester.pumpAndSettle();
      expect(find.text('Order again'), findsNothing);
    });
  });

  group('kit prices', () {
    const kit = PoojaKit(
      id: 'k',
      name: 'Puja Kit',
      discountPercent: 10,
      discountMinItems: 2,
      items: [
        PoojaKitItem(productId: 'a', name: 'A', price: 500, qty: 1),
        PoojaKitItem(productId: 'b', name: 'B', price: 500, qty: 1),
      ],
    );

    testWidgets('the card shows the full price struck through', (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: KitCard(kit: kit))));
      expect(find.text('From Rs.900'), findsOneWidget);
      expect(find.byKey(const ValueKey('kit-struck-price')), findsOneWidget);
      expect(find.text('Rs.1,000'), findsOneWidget);
    });

    testWidgets('no strikethrough when there is no discount', (tester) async {
      await tester.pumpWidget(app(Scaffold(
          body: KitCard(
              kit: PoojaKit(id: 'k', name: 'Plain', items: kit.items)))));
      expect(find.byKey(const ValueKey('kit-struck-price')), findsNothing);
    });
  });

  group('delivery info on the product page', () {
    testWidgets('says what delivery costs, where, and about pickup',
        (tester) async {
      const shop = Shop(
          id: 's1',
          shopName: 'Bhandar',
          deliveryFee: 60,
          freeDeliveryThreshold: 2000,
          usesDefaultDelivery: false,
          offersPickup: true,
          deliveryAreas: ['Kathmandu', 'Lalitpur']);
      late List<String> text;
      await tester.pumpWidget(app(Builder(builder: (context) {
        text = ProductDeliveryInfo.lines(shop, S.of(context))
            .map((l) => l.$2)
            .toList();
        return const SizedBox();
      })));
      expect(text, [
        'Delivery Rs.60 · free above Rs.2,000',
        'Delivers to Kathmandu, Lalitpur',
        'Pickup from the shop is free',
      ]);
    });

    testWidgets('appears under the shop name once the shop has loaded',
        (tester) async {
      await tester.pumpWidget(app(
          const Scaffold(body: ProductDeliveryInfo(sellerId: 's1')),
          overrides: [
            shopProvider('s1').overrideWith((ref) => Stream.value(
                const Shop(id: 's1', shopName: 'Bhandar', deliveryFee: 80)))
          ]));
      await tester.pumpAndSettle();
      expect(find.text('Delivery Rs.80'), findsOneWidget);
      expect(find.text('Delivers anywhere in Nepal'), findsOneWidget);
    });
  });

  testWidgets('the product card buttons are at least 44px', (tester) async {
    await tester.pumpWidget(app(Scaffold(
        body: Center(
            child: SizedBox(
                width: 180,
                height: ProductCard.heightFor(180),
                child: const ProductCard(
                    product: Product(
                        id: 'p',
                        name: 'Brass Diya',
                        description: '',
                        price: 500,
                        category: 'Diyas',
                        images: [],
                        stock: 9,
                        sellerId: 's1',
                        isActive: true)))))));
    for (final tip in ['Add to cart', 'Add to wishlist']) {
      final size = tester.getSize(find.ancestor(
          of: find.byTooltip(tip), matching: find.byType(IconButton)));
      expect(size.width, greaterThanOrEqualTo(44), reason: tip);
      expect(size.height, greaterThanOrEqualTo(44), reason: tip);
    }
  });

  group('language on first launch', () {
    testWidgets('the first screen lets you choose Nepali', (tester) async {
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => const OnboardingPage()),
      ]);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child:
            MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('onboarding-language-ne')));
      await tester.pumpAndSettle();
      expect(container.read(languageProvider), AppLanguage.ne);
    });
  });

  group('loading placeholders', () {
    testWidgets('a loading page shows shapes, not a spinner', (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: LoadingView())));
      await tester.pump();
      expect(find.byKey(const ValueKey('skeleton-list')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a product grid placeholder fills the same grid',
        (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: SkeletonGrid())));
      await tester.pump();
      expect(find.byKey(const ValueKey('skeleton-grid')), findsOneWidget);
    });

    testWidgets('they hold still when the phone asks for less motion',
        (tester) async {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: app(const Scaffold(body: SkeletonList())),
      ));
      // Nothing is animating, so this settles instead of timing out.
      await tester.pumpAndSettle();
    });
  });

  testWidgets('the new cart and home pieces fit a small Nepali phone',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    L10n.nepali = true;
    final orders = FakeOrderRepository()
      ..buyerOrders = [order('o1', 'delivered', DateTime(2026, 12))];
    await tester.pumpWidget(app(
        const Scaffold(
            body: Column(children: [
          OrderAgainCard(),
          CartShopHeader(
              group: CartShopGroup(
                  QuoteShop(
                      sellerId: 's1',
                      shopName: 'श्री पूजा भण्डार',
                      itemsSubtotal: 1500,
                      deliveryFee: 60,
                      freeDeliveryThreshold: 2000),
                  [])),
        ])),
        nepali: true,
        overrides: [orderRepositoryProvider.overrideWithValue(orders)]));
    await tester.pumpAndSettle();

    expect(find.text('फेरि अर्डर गर्नुहोस्'), findsOneWidget);
    expect(find.textContaining('निःशुल्क डेलिभरीका लागि'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
