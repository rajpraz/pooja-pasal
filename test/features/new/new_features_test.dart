import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/token_store.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/business/data/business_remote_data_source.dart';
import 'package:pooja_pasal/features/business/domain/sales_report.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/business/presentation/pages/sales_report_page.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/features/calendar/calendar_page.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/shop_parts_card.dart';
import 'package:pooja_pasal/features/repeat_orders/repeat_order.dart';
import 'package:pooja_pasal/features/repeat_orders/repeat_orders_page.dart';

import '../../support/fakes.dart';

class _FakeBusiness extends BusinessRemoteDataSource {
  _FakeBusiness()
      : super(ApiClient(baseUrl: 'http://unused', tokenStore: TokenStore()));

  final List<(DateTime, DateTime)> asked = [];
  String? billFor;

  @override
  Future<SalesReport> report(
      {required DateTime from, required DateTime to, String label = ''}) async {
    asked.add((from, to));
    return const SalesReport(
      online: SalesTotals(count: 1, gross: 200, commission: 20, net: 260),
      counter: SalesTotals(count: 1, gross: 100, net: 100),
      total: SalesTotals(
          count: 2, gross: 300, commission: 20, delivery: 80, net: 360),
      topProducts: [('Sayapatri Mala', 3, 300)],
      printUrl: 'http://shop.test/print',
      csvUrl: 'http://shop.test/csv',
    );
  }

  @override
  Future<String> orderBillUrl(String orderId, {String? sellerId}) async {
    billFor = sellerId;
    return 'http://shop.test/bill';
  }
}

void main() {
  tearDown(() => L10n.nepali = false);

  final opened = <Uri>[];
  late _FakeBusiness business;

  Future<void> pump(WidgetTester tester, Widget page,
      {bool nepali = false, List<Object> events = const []}) async {
    // A small phone, so Nepali text that doesn't fit fails the test.
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    L10n.nepali = nepali;
    business = _FakeBusiness();
    opened.clear();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(
            const AuthSession(uid: 'u1', email: 'a@example.com'))),
        businessDataSourceProvider.overrideWithValue(business),
        linkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
        calendarProvider
            .overrideWith((ref) => Stream.value(events.cast<CalendarEvent>())),
        repeatOrdersProvider.overrideWith((ref) => Stream.value([
              RepeatOrder(
                  id: 'r1',
                  frequency: 'weekly',
                  nextDate: DateTime(2026, 12, 10),
                  items: const [('Sayapatri Mala', 2, 100)]),
            ])),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: Locale(nepali ? 'ne' : 'en'),
        supportedLocales: const [Locale('en'), Locale('ne')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: page,
      ),
    ));
    await tester.pumpAndSettle();
  }

  test('a Nepali month report covers that whole BS month', () {
    final months =
        ReportMonth.recent(DateTime(2026, 12, 8), bikramSambat: true);
    expect(months, hasLength(12));
    // Mangsir 2083, and the month before it ends the day before it starts.
    expect(months.first.from.isBefore(DateTime(2026, 12, 8)), isTrue);
    expect(months.first.to.isAfter(DateTime(2026, 12, 8)), isTrue);
    for (var i = 1; i < months.length; i++) {
      expect(months[i].to.add(const Duration(days: 1)).day,
          months[i - 1].from.day);
    }
    final english =
        ReportMonth.recent(DateTime(2027, 1, 5), bikramSambat: false);
    expect(english[1].from, DateTime(2026, 12));
    expect(english[1].to, DateTime(2026, 12, 31));
  });

  testWidgets('the sales report asks for the chosen month and prints it',
      (tester) async {
    await pump(tester, SalesReportPage(today: DateTime(2026, 12, 8)));
    expect(find.text('Rs.360'), findsOneWidget);

    await tester.tap(find.text('English month'));
    await tester.pumpAndSettle();
    expect(business.asked.last, (DateTime(2026, 12), DateTime(2026, 12, 31)));

    await tester.ensureVisible(find.text('Print or save as PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Print or save as PDF'));
    await tester.pumpAndSettle();
    expect(opened.single.path, '/print');
  });

  testWidgets('each shop in a shared order shows its own status and bill',
      (tester) async {
    await pump(
        tester,
        const Scaffold(
            body: ShopPartsCard(
                order: PoojaOrder(
          id: 'o1',
          buyerId: 'u1',
          sellerIds: ['s1', 's2'],
          items: [],
          totalAmount: 860,
          status: 'pending',
          shippingAddress: 'Thamel',
          shops: [
            OrderShopShare(
                sellerId: 's1', shopName: 'Bhandar', status: 'delivered'),
            OrderShopShare(sellerId: 's2', shopName: 'Pashupati'),
          ],
        ))));

    expect(find.textContaining('Delivered'), findsOneWidget);
    expect(find.textContaining('Waiting to confirm'), findsOneWidget);
    expect(find.text('Bill'), findsOneWidget, reason: 'only the delivered one');
    await tester.tap(find.text('Bill'));
    await tester.pumpAndSettle();
    expect(business.billFor, 's1');
  });

  testWidgets('deleting a repeat order asks first', (tester) async {
    await pump(tester, const RepeatOrdersPage());
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('repeat-delete-confirm')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('repeat-delete-confirm')), findsNothing);
    expect(find.text('Every week'), findsOneWidget, reason: 'still listed');
  });

  for (final nepali in [false, true]) {
    final language = nepali ? 'Nepali' : 'English';

    testWidgets(
        'calendar, repeat orders and report fit a small phone in $language',
        (tester) async {
      final soon = DateTime.now().add(const Duration(days: 9));
      await pump(tester, const CalendarPage(), nepali: nepali, events: [
        CalendarEvent(
            id: '1',
            name: 'Tihar',
            nameNe: 'तिहार',
            date: DateTime(soon.year, soon.month, soon.day)),
      ]);
      expect(find.text(nepali ? 'तिहार' : 'Tihar'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await pump(tester, const RepeatOrdersPage(), nepali: nepali);
      expect(find.text(nepali ? 'हरेक हप्ता' : 'Every week'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await pump(tester, SalesReportPage(today: DateTime(2026, 12, 8)),
          nepali: nepali);
      expect(tester.takeException(), isNull);
    });
  }
}
