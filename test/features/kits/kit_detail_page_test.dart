import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/token_store.dart';
import 'package:pooja_pasal/features/kits/data/kit_remote_data_source.dart';
import 'package:pooja_pasal/features/kits/presentation/kit_providers.dart';
import 'package:pooja_pasal/features/kits/presentation/pages/kit_detail_page.dart';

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

const _kit = {
  'id': 'k1',
  'name': 'Satyanarayan Puja Samagri',
  'ritual': 'Satyanarayan Puja',
  'sellerId': 's1',
  'sellerName': 'Shree Pooja Bhandar',
  'items': [
    {
      'productId': 'diyo',
      'name': 'Clay Diyo',
      'price': 20,
      'qty': 5,
      'stock': 50,
      'isAvailable': true,
      'note': 'aarati'
    },
    {
      'productId': 'ghee',
      'name': 'Cow Ghee',
      'price': 300,
      'qty': 1,
      'stock': 9,
      'isAvailable': true
    },
    {
      'productId': 'dhoop',
      'name': 'Dhoop',
      'price': 80,
      'qty': 1,
      'stock': 0,
      'isAvailable': false
    },
  ],
};

void main() {
  late List<Map<String, dynamic>> cartBodies;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    cartBodies = [];
    final api = ApiClient(
      baseUrl: 'https://api.test/api',
      tokenStore: _Tokens(),
      httpClient: MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/api/kits/k1') {
          return http.Response(jsonEncode({'data': _kit}), 200);
        }
        if (req.method == 'POST' &&
            req.url.path == '/api/kits/k1/add-to-cart') {
          cartBodies.add(jsonDecode(req.body) as Map<String, dynamic>);
          return http.Response(
              jsonEncode({
                'added': [
                  {
                    'productId': 'diyo',
                    'name': 'Clay Diyo',
                    'limitedByStock': false
                  }
                ],
                'skipped': <Object>[],
              }),
              200);
        }
        return http.Response('{"message":"Not found."}', 404);
      }),
    );
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const KitDetailPage(kitId: 'k1')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        kitDataSourceProvider.overrideWithValue(KitRemoteDataSource(api)),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('starts with every available item ticked; sold-out disabled',
      (tester) async {
    await pump(tester);

    expect(find.text('Satyanarayan Puja Samagri'), findsOneWidget);
    expect(find.text('2/3 selected'), findsOneWidget);
    expect(find.text('Add 2 items • Rs.400'), findsOneWidget,
        reason: '5×20 + 300');
    final dhoop = tester
        .widget<CheckboxListTile>(find.byKey(const ValueKey('kit-item-dhoop')));
    expect(dhoop.value, isFalse);
    expect(dhoop.onChanged, isNull);
  });

  testWidgets('adds only the items the buyer still needs', (tester) async {
    await pump(tester);

    // Already has ghee at home.
    await tester.tap(find.text('Cow Ghee'));
    await tester.pump();
    expect(find.text('Add 1 item • Rs.100'), findsOneWidget);

    await tester.tap(find.byKey(const Key('kit-add-to-cart')));
    await tester.pumpAndSettle();

    expect(cartBodies.single, {
      'productIds': ['diyo']
    });
    expect(find.text('Added 1 item to cart'), findsOneWidget);
  });

  testWidgets('cannot submit with nothing ticked', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Cow Ghee'));
    await tester.tap(find.text('Clay Diyo'));
    await tester.pump();

    expect(find.text('Select items to add'), findsOneWidget);
    final button =
        tester.widget<ElevatedButton>(find.byKey(const Key('kit-add-to-cart')));
    expect(button.onPressed, isNull);
  });
}
