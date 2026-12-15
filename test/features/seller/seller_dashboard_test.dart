import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/domain/repositories/product_repository.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/seller/dashboard/domain/entities/seller_dashboard_stats.dart';
import 'package:pooja_pasal/features/seller/dashboard/presentation/pages/seller_dashboard_page.dart';
import 'package:pooja_pasal/features/seller/dashboard/presentation/providers/seller_dashboard_stats_provider.dart';
import 'package:pooja_pasal/features/seller/dashboard/presentation/widgets/festival_plan_card.dart';

import '../../support/fakes.dart';

/// Records restocks; nothing else is used by these tests.
class _Products implements ProductRepository {
  final restocks = <String>[];

  @override
  Future<void> adjustStock(String productId, int delta) async =>
      restocks.add('$productId +$delta');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Products products;

  Future<List<String>> pump(WidgetTester tester, SellerDashboardStats stats,
      {Size size = const Size(400, 900)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final visited = <String>[];
    products = _Products();
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const SellerDashboardPage()),
      for (final path in [
        RouteNames.sellerCounterSales,
        RouteNames.sellerSettlement,
        RouteNames.sellerReports,
      ])
        GoRoute(
            path: path,
            builder: (_, __) {
              visited.add(path);
              return Text('opened $path');
            }),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(
            const AuthSession(uid: 's1', email: 'shop@example.com'))),
        sellerDashboardStatsProvider('s1').overrideWithValue(AsyncData(stats)),
        productRepositoryProvider.overrideWithValue(products),
        festivalPlanProvider.overrideWith((ref) async => FestivalPlan('Tihar',
                'Tihar', DateTime.now().add(const Duration(days: 20)), [
              const FestivalPlanItem('p1', 'Brass Diya', 10, 45, 35),
              const FestivalPlanItem('p2', 'Garland', 50, 20, 0),
            ])),
        sellerProductsProvider('s1').overrideWith((ref) => Stream.value([
              Product.fromJson(const {
                'id': 'p1',
                'name': 'Brass Diya',
                'price': 100,
                'stock': 2,
                'sellerId': 's1',
                'isActive': true,
              })
            ])),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await tester.pumpAndSettle();
    return visited;
  }

  testWidgets('opens on what needs doing, with today\'s sales first',
      (tester) async {
    await pump(
        tester,
        const SellerDashboardStats(
            pendingOrders: 3,
            dueSoonOrders: 1,
            lowStockProducts: 2,
            restockRequests: 4,
            todaySales: 1250,
            totalSales: 90000));

    expect(find.byKey(const ValueKey('today-sales')), findsOneWidget);
    expect(find.text('Rs.1,250'), findsOneWidget);
    expect(find.text('3 new order(s) to confirm'), findsOneWidget);
    expect(find.textContaining('puja date within'), findsOneWidget);
    expect(find.text('2 product(s) running low on stock'), findsOneWidget);
    expect(find.byKey(const ValueKey('all-caught-up')), findsNothing);
  });

  testWidgets('the sales card shows the last 7 days', (tester) async {
    await pump(
        tester,
        const SellerDashboardStats(
            lastWeekSales: [0, 200, 0, 800, 400, 0, 1250]));
    expect(find.byKey(const ValueKey('week-bars')), findsOneWidget);
    expect(find.text('Last 7 days'), findsOneWidget);
  });

  testWidgets('a low-stock product can be restocked in two taps',
      (tester) async {
    await pump(tester, const SellerDashboardStats(lowStockProducts: 1));
    await tester.tap(find.byTooltip('My Products'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restock-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restock-add-10')));
    await tester.pumpAndSettle();
    expect(products.restocks, ['p1 +10']);
    expect(find.textContaining('Stock is now 12'), findsOneWidget);
  });

  testWidgets('says so when nothing needs doing', (tester) async {
    await pump(tester, const SellerDashboardStats());
    expect(find.byKey(const ValueKey('all-caught-up')), findsOneWidget);
  });

  testWidgets('a to-do line takes the seller to the right tab', (tester) async {
    await pump(tester, const SellerDashboardStats(lowStockProducts: 2));

    await tester.tap(find.text('2 product(s) running low on stock'));
    await tester.pumpAndSettle();
    expect(find.text('My Products'), findsWidgets);
    expect(find.text('Brass Diya'), findsOneWidget);
  });

  testWidgets('every shop tool is one tap away on More', (tester) async {
    final visited = await pump(tester, const SellerDashboardStats());

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    for (final label in [
      'Counter sales',
      'Pooja kits',
      'Coupons',
      'Payouts',
      'Sales report',
      'Shop profile',
      'View my shop',
      'Appearance',
      'Logout',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    await tester.tap(find.text('Payouts'));
    await tester.pumpAndSettle();
    expect(visited, [RouteNames.sellerSettlement]);
  });

  testWidgets('quick actions on Today open the tools', (tester) async {
    final visited = await pump(tester, const SellerDashboardStats());

    await tester.tap(
        find.byKey(const ValueKey('quick-${RouteNames.sellerCounterSales}')));
    await tester.pumpAndSettle();
    expect(visited, [RouteNames.sellerCounterSales]);
  });

  for (final nepali in [false, true]) {
    testWidgets(
        'every tab fits a small phone in ${nepali ? 'Nepali' : 'English'}',
        (tester) async {
      L10n.nepali = nepali;
      addTearDown(() => L10n.nepali = false);
      await pump(
          tester,
          const SellerDashboardStats(
              pendingOrders: 3,
              dueSoonOrders: 1,
              lowStockProducts: 2,
              restockRequests: 4,
              todaySales: 1250,
              totalSales: 90000),
          size: const Size(360, 640));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip(nepali ? 'मेरा सामान' : 'My Products'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip(nepali ? 'थप' : 'More'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the festival card restocks to last year\'s sales',
      (tester) async {
    await pump(tester, const SellerDashboardStats());
    await tester.ensureVisible(find.byKey(const ValueKey('festival-plan')));
    expect(find.text('Getting ready for Tihar'), findsOneWidget);
    expect(find.text('10 in stock · sold 45 last year'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plan-restock-p1')));
    await tester.pumpAndSettle();
    expect(products.restocks, ['p1 +35']);
  });
}
