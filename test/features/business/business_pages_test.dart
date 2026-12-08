import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/token_store.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/business/data/business_remote_data_source.dart';
import 'package:pooja_pasal/features/business/domain/counter_sale.dart';
import 'package:pooja_pasal/features/business/domain/settlement.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/business/presentation/pages/admin_settlement_detail_page.dart';
import 'package:pooja_pasal/features/business/presentation/pages/counter_sales_page.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';

import '../../support/fakes.dart';

class _FakeBusiness extends BusinessRemoteDataSource {
  _FakeBusiness()
      : super(ApiClient(baseUrl: 'http://unused', tokenStore: TokenStore()));

  List<CounterLine>? sold;
  String? paidWith;
  (bool, double, String)? payout;

  @override
  Future<void> recordSale({
    required List<CounterLine> lines,
    required String paymentMethod,
    String customerName = '',
  }) async {
    sold = lines;
    paidWith = paymentMethod;
  }

  @override
  Stream<SettlementStatement> streamStatement(String sellerId) =>
      Stream.value(const SettlementStatement(
          sellerId: 's1',
          shopName: 'Bhandar',
          summary: SettlementSummary(balance: -90)));

  @override
  Future<void> recordPayout(
    String sellerId, {
    required bool toSeller,
    required double amount,
    required String method,
    String reference = '',
  }) async {
    payout = (toSeller, amount, method);
  }
}

void main() {
  Future<_FakeBusiness> pump(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final business = _FakeBusiness();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(
            const AuthSession(uid: 's1', email: 'shop@example.com'))),
        businessDataSourceProvider.overrideWithValue(business),
        sellerProductsProvider.overrideWith((ref, id) => Stream.value([
              Product.fromJson(const {
                'id': 'p1',
                'name': 'Brass Diya',
                'price': 100,
                'stock': 2,
              }),
            ])),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: page),
    ));
    await tester.pumpAndSettle();
    return business;
  }

  testWidgets('rings up a sale and never more than is in stock',
      (tester) async {
    final business = await pump(tester, const NewCounterSalePage());

    await tester.tap(find.byKey(const ValueKey('pos-p1')));
    await tester.pump();
    await tester.tap(find.byTooltip('More Brass Diya'));
    await tester.pump();
    await tester.tap(find.byTooltip('More Brass Diya'));
    await tester.pump();
    expect(find.text('Only 2 in stock'), findsOneWidget);

    await tester.tap(find.text('QR'));
    await tester.tap(find.byKey(const ValueKey('record-sale')));
    await tester.pumpAndSettle();

    expect(business.sold!.single.qty, 2);
    expect(business.paidWith, 'qr');
  });

  testWidgets('the payment dialog starts at what settles the balance',
      (tester) async {
    final business =
        await pump(tester, const AdminSettlementDetailPage(sellerId: 's1'));

    expect(find.text('Bhandar owes the platform'), findsOneWidget);
    await tester.tap(find.text('Record payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();

    expect(business.payout, (false, 90.0, 'bank'));
  });
}
