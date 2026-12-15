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
import 'package:pooja_pasal/features/planner/build_thali_page.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/puja_dates/puja_date.dart';
import 'package:pooja_pasal/features/puja_dates/puja_dates_page.dart';
import 'package:pooja_pasal/features/questions/product_questions.dart';
import 'package:pooja_pasal/features/seller/insights/seller_insights_page.dart';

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

Product _p(String id, String name, double price, {int stock = 5}) => Product(
    id: id,
    name: name,
    description: '',
    price: price,
    category: '',
    images: const [],
    stock: stock,
    sellerId: 's1',
    isActive: true);

Future<void> _pump(WidgetTester tester, Widget page,
    {List<Object> overrides = const [], MockClientHandler? api}) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      if (api != null)
        apiClientProvider.overrideWithValue(ApiClient(
            baseUrl: 'https://api.test/api',
            tokenStore: _Tokens(),
            httpClient: MockClient(api))),
      ...overrides.cast(),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: page),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('thali options: cheapest first, in stock only, one slot per product',
      () {
    final options = thaliOptions([
      _p('a', 'Brass Thali Set', 900),
      _p('b', 'Steel Puja Thali', 400),
      _p('c', 'Clay Diyo', 50),
      _p('d', 'Sandalwood Agarbatti', 120),
      _p('e', 'Brass Ghanti', 300, stock: 0),
    ]);
    final thali = options[ThaliSlot.all.first]!;
    expect(thali.map((p) => p.id), ['b', 'a']);
    expect(options[ThaliSlot.all[1]]!.map((p) => p.id), ['c'],
        reason: 'agarbatti is incense, not a diyo');
    expect(options[ThaliSlot.all[2]], isEmpty, reason: 'sold out');
  });

  test('notification taps open the right screen', () {
    expect(routeForPush('puja_date', ''), RouteNames.pujaDates);
    expect(routeForPush('cart_reminder', ''), RouteNames.cart);
    expect(routeForPush('product_question', ''), RouteNames.sellerQuestions);
    expect(routeForPush('question_answered', '', productId: 'p1'),
        RouteNames.productDetailPath('p1'));
  });

  testWidgets('family puja dates: list, then add one with upcoming dates',
      (tester) async {
    final posted = <Map<String, dynamic>>[];
    final next = DateTime.now().add(const Duration(days: 5));
    await _pump(tester, const PujaDatesPage(), api: (req) async {
      if (req.method == 'POST') {
        posted.add(jsonDecode(req.body) as Map<String, dynamic>);
        return http.Response('{"data":{}}', 201);
      }
      return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 'd1',
                'name': "Ba's shraddha",
                'kind': 'shraddha',
                'bsMonth': 9,
                'bsDay': 12,
                'nextDate': ymd(next),
              }
            ]
          }),
          200);
    });
    expect(find.text("Ba's shraddha"), findsOneWidget);
    expect(find.textContaining('In 5 days'), findsOneWidget);
    expect(find.byKey(const ValueKey('puja-date-plan-d1')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('puja-date-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('puja-date-name')), 'Aama birthday');
    await tester.tap(find.byKey(const ValueKey('puja-kind-birthday')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('puja-date-save')));
    await tester.tap(find.byKey(const ValueKey('puja-date-save')));
    await tester.pumpAndSettle();
    expect(posted.single['kind'], 'birthday');
    expect(posted.single['nextDates'] as List, hasLength(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('insights show the comparison, best sellers and slow stock',
      (tester) async {
    await _pump(tester, const SellerInsightsPage(), overrides: [
      sellerInsightsProvider.overrideWith((ref) async => const SellerInsights(
            last30: 12000,
            previous30: 10000,
            bestSellers: [InsightLine('Clay Diyo', 40, 2000)],
            slowStock: [InsightLine('Brass Kalash', 6, 4800)],
            festivalName: 'Tihar',
            festivalThisYear: 9000,
            festivalLastYear: 6000,
          )),
    ]);
    expect(find.text('+20%'), findsOneWidget);
    expect(find.text('+50%'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Brass Kalash'), 100);
    expect(find.text('Clay Diyo'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(changeLabel(80, 100), '−20%');
    expect(changeLabel(5, 0), isNull);
  });

  testWidgets('seller answers a question', (tester) async {
    final answers = <String>[];
    await _pump(tester, const SellerQuestionsPage(), api: (req) async {
      if (req.method == 'POST') {
        answers.add((jsonDecode(req.body) as Map)['answer'] as String);
        return http.Response('{"data":{}}', 200);
      }
      return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 'q1',
                'productId': 'p1',
                'productName': 'Copper Kalash',
                'question': 'Is this pure copper?',
                'askedBy': 'Sita',
              }
            ]
          }),
          200);
    });
    expect(find.text('Is this pure copper?'), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('answer-q1')), 'Yes, pure.');
    await tester.ensureVisible(find.byKey(const ValueKey('answer-send-q1')));
    await tester.tap(find.byKey(const ValueKey('answer-send-q1')));
    await tester.pumpAndSettle();
    expect(answers, ['Yes, pure.']);
    expect(tester.takeException(), isNull);
  });
}
