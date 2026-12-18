import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/token_store.dart';
import 'package:pooja_pasal/core/services/push_notification_service.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/features/admin/funnel/admin_funnel_page.dart';
import 'package:pooja_pasal/features/bulk/bulk_pages.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/delivery_tracking_card.dart';
import 'package:pooja_pasal/features/pandit/pandit_pages.dart';
import 'package:pooja_pasal/features/planner/puja_guide_page.dart';
import 'package:pooja_pasal/features/planner/puja_occasions.dart';
import 'package:pooja_pasal/features/points/points_page.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/pages/product_detail_page.dart';
import 'package:pooja_pasal/features/repeat_orders/monthly_box.dart';
import 'package:pooja_pasal/features/seller/products/presentation/widgets/flash_sale_sheet.dart';

class _Tokens extends TokenStore {
  @override
  Future<String?> read() async => 't';
  @override
  Future<void> write(String value, {bool persist = true}) async {}
  @override
  Future<String?> readRememberedEmail() async => null;
  @override
  Future<void> writeRememberedEmail(String? email) async {}
  @override
  Future<void> clear() async {}
}

Product _p(String id, String name, double price,
        {int stock = 5, double? regular, double? sale}) =>
    Product(
        id: id,
        name: name,
        description: '',
        price: price,
        category: '',
        images: const [],
        stock: stock,
        sellerId: 's1',
        isActive: true,
        regularPrice: regular,
        salePrice: sale);

/// Requests the page made, as "METHOD path body".
final _sent = <String>[];

Future<void> _pump(WidgetTester tester, Widget page,
    {required Map<String, Object> responses,
    List<Object> overrides = const []}) async {
  _sent.clear();
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final client = MockClient((req) async {
    _sent.add('${req.method} ${req.url.path} ${req.body}');
    final key = '${req.method} ${req.url.path.replaceFirst('/api', '')}';
    final body = responses[key] ?? {'success': true};
    return http.Response(jsonEncode(body), 200,
        headers: {'content-type': 'application/json'});
  });
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(ApiClient(
          baseUrl: 'https://api.test/api',
          tokenStore: _Tokens(),
          httpClient: client)),
      ...overrides.cast(),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: page),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('flash sales', () {
    test('the product keeps its regular price for saving', () {
      final p = Product.fromJson({
        'id': 'p1',
        'name': 'Ghee',
        'price': 400,
        'regularPrice': 500,
        'salePrice': 400,
        'saleEndsAt': '2026-12-20T10:00:00Z',
        'stock': 3,
      });
      expect(p.onSale, isTrue);
      expect(p.salePercentOff, 20);
      expect(p.toJson()['price'], 500,
          reason: 'editing mid-sale must not save the sale price');
      expect(p.toDisplayMap()['oldPrice'], 500);

      final plain = Product.fromJson({'id': 'p2', 'name': 'Diyo', 'price': 50});
      expect(plain.onSale, isFalse);
      expect(plain.regularPrice, 50);
      expect(plain.toJson()['price'], 50);
    });

    test('sale end reads as today, tomorrow or a date', () {
      final now = DateTime(2026, 12, 18, 9);
      expect(saleEndsLabel(DateTime(2026, 12, 18, 18), now: now), 'today 6 PM');
      expect(saleEndsLabel(DateTime(2026, 12, 19, 10), now: now), 'tomorrow');
      expect(saleEndsLabel(DateTime(2026, 12, 25, 10), now: now), '2026-12-25');
    });

    testWidgets('the seller starts a sale only below the regular price',
        (tester) async {
      final product = _p('p1', 'Pure Ghee', 500);
      await _pump(
          tester,
          Consumer(
              builder: (context, ref, _) => Scaffold(
                  body: TextButton(
                      onPressed: () =>
                          showFlashSaleSheet(context, ref, product),
                      child: const Text('open')))),
          responses: const {});
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const ValueKey('sale-price')), '600');
      await tester.pump();
      expect(
          tester
              .widget<FilledButton>(find.byKey(const ValueKey('sale-start')))
              .onPressed,
          isNull);

      await tester.enterText(find.byKey(const ValueKey('sale-price')), '400');
      await tester.tap(find.byKey(const ValueKey('sale-for-72')));
      await tester.pump();
      expect(find.text('20% off'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sale-start')));
      await tester.pumpAndSettle();
      expect(_sent.single, startsWith('POST /api/seller/products/p1/sale'));
      expect(_sent.single, contains('"salePrice":400'));
    });
  });

  test('the monthly box takes the cheapest in-stock item of each kind', () {
    final items = monthlyBoxItems([
      _p('g1', 'Cow Ghee 1L', 900),
      _p('g2', 'Pure Ghee 500ml', 500),
      _p('i1', 'Sandalwood Agarbatti', 120),
      _p('w1', 'Cotton Batti', 60, stock: 0),
      _p('c1', 'Camphor Tablets', 80),
    ]);
    expect(items.map((i) => i.productId), ['g2', 'i1', 'c1']);
  });

  test('new notifications open the right screen', () {
    expect(routeForPush('price_drop', '', productId: 'p1'),
        RouteNames.productDetailPath('p1'));
    expect(routeForPush('points', 'o1'), RouteNames.points);
    expect(routeForPush('puja_booking', ''), RouteNames.myBookings);
    expect(routeForPush('seller_booking', ''), RouteNames.sellerServices);
    expect(routeForPush('bulk_request', ''), RouteNames.adminBulkRequests);
    expect(routeForPush('bulk_update', ''), RouteNames.bulkOrders);
    expect(routeForPush('order_tracking', 'o1'),
        RouteNames.orderTrackingPath('o1'));
  });

  testWidgets('the buyer sees the courier, and can track and call',
      (tester) async {
    final opened = <Uri>[];
    final order = PoojaOrder.fromJson({
      'id': 'o1',
      'pointsUsed': 20,
      'shops': [
        {
          'sellerId': 's1',
          'shopName': 'Shop',
          'courier': 'pathao',
          'trackingCode': 'PTH1',
          'trackingUrl': 'https://pathao.test/t/PTH1',
          'riderName': 'Ram',
          'riderPhone': '9800000001',
        }
      ],
    });
    expect(order.pointsUsed, 20);
    await _pump(tester, Scaffold(body: DeliveryTrackingCard(order: order)),
        responses: const {},
        overrides: [
          linkOpenerProvider.overrideWithValue((Uri u) async {
            opened.add(u);
            return true;
          }),
        ]);
    expect(find.text('Pathao · PTH1'), findsOneWidget);
    expect(find.text('Rider: Ram'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('track-s1')));
    await tester.tap(find.byKey(const ValueKey('call-rider-s1')));
    expect(opened.map((u) => u.toString()),
        ['https://pathao.test/t/PTH1', 'tel:9800000001']);
  });

  testWidgets('booking a pandit sends the date, time and address',
      (tester) async {
    await _pump(tester, const PujaServicesPage(), responses: {
      'GET /puja-services': {
        'data': [
          {
            'id': 'sv1',
            'shopName': 'Pashupati Pasal',
            'name': 'Satyanarayan Puja',
            'occasion': 'satyanarayan',
            'price': 5100,
            'durationMinutes': 120,
          }
        ]
      },
    });
    expect(find.text('Satyanarayan Puja'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('book-sv1')));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('booking-send')))
            .onPressed,
        isNull,
        reason: 'needs a date, address and phone');

    await tester.tap(find.byKey(const ValueKey('booking-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('booking-address')), 'Baneshwor, KTM');
    await tester.enterText(
        find.byKey(const ValueKey('booking-phone')), '9800000002');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('booking-send')));
    await tester.tap(find.byKey(const ValueKey('booking-send')));
    await tester.pumpAndSettle();
    final post = _sent.firstWhere((r) => r.startsWith('POST'));
    expect(post, startsWith('POST /api/puja-services/sv1/book'));
    expect(post, contains('"time":"09:00"'));
    expect(post, contains('"address":"Baneshwor, KTM"'));
  });

  testWidgets('the shop confirms a pending booking', (tester) async {
    await _pump(tester, const SellerServicesPage(), responses: {
      'GET /seller/bookings': {
        'data': [
          {
            'id': 'b1',
            'serviceName': 'Satyanarayan Puja',
            'date': '2026-12-25',
            'time': '09:30',
            'status': 'pending',
            'buyerName': 'Sita',
            'address': 'Baneshwor',
            'phone': '9800000002',
          }
        ]
      },
      'GET /seller/puja-services': {'data': <Object>[]},
    });
    expect(find.textContaining('Sita'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('booking-confirm-b1')));
    await tester.pumpAndSettle();
    expect(_sent.where((r) => r.startsWith('POST')).single,
        'POST /api/seller/bookings/b1/status {"status":"confirmed"}');
  });

  testWidgets('points page shows the balance and history', (tester) async {
    await _pump(tester, const PointsPage(), responses: {
      'GET /points': {
        'data': {
          'balance': 30,
          'earnPerRupees': 100,
          'maxPercent': 20,
          'entries': [
            {'kind': 'earn', 'points': 30, 'note': 'Earned on order #AB12'},
          ],
        }
      },
    });
    expect(find.byKey(const ValueKey('points-balance')), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('+30'), 200);
    expect(find.text('Earned on order #AB12'), findsOneWidget);
  });

  testWidgets('a bulk request needs the essentials, then is sent',
      (tester) async {
    await _pump(tester, const BulkOrderPage(), responses: {
      'GET /bulk-requests': {'data': <Object>[]}
    });
    await tester.enterText(find.byKey(const ValueKey('bulk-org')), 'Mandir');
    await tester.enterText(find.byKey(const ValueKey('bulk-name')), 'Hari');
    await tester.enterText(
        find.byKey(const ValueKey('bulk-phone')), '9800000003');
    await tester.enterText(
        find.byKey(const ValueKey('bulk-items')), '500 diyo, 20 kg ghee');
    await tester.pump();
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('bulk-send')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('bulk-send')));
    await tester.pumpAndSettle();
    final post = _sent.firstWhere((r) => r.startsWith('POST'));
    expect(post, startsWith('POST /api/bulk-requests'));
    expect(post, contains('"organisation":"Mandir"'));
  });

  testWidgets('admin funnel shows each step', (tester) async {
    await _pump(tester, const AdminFunnelPage(), responses: {
      'GET /admin/funnel': {
        'data': {
          'steps': [
            {'step': 'view', 'count': 200},
            {'step': 'cart', 'count': 50},
            {'step': 'checkout', 'count': 20},
            {'step': 'order', 'count': 10},
          ],
          'rates': {
            'viewToCart': 25,
            'cartToCheckout': 40,
            'checkoutToOrder': 50,
            'viewToOrder': 5
          },
        }
      },
    });
    expect(find.text('200'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.textContaining('5.0% of people'), findsOneWidget);
  });

  testWidgets('every planner occasion has a guide that renders',
      (tester) async {
    for (final o in PujaOccasion.all) {
      expect(pujaGuideSteps[o.id], isNotNull, reason: o.id);
    }
    await _pump(tester, const PujaGuidePage(occasionId: 'satyanarayan'),
        responses: const {});
    expect(find.text('Step 1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('guide-step-0')));
    await tester.pump();
    expect(
        tester
            .widget<CheckboxListTile>(
                find.byKey(const ValueKey('guide-step-0')))
            .value,
        isTrue);
  });
}
