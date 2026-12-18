import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/addresses/domain/entities/address.dart';
import 'package:pooja_pasal/features/addresses/presentation/pages/addresses_page.dart';
import 'package:pooja_pasal/features/addresses/presentation/providers/address_providers.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/features/calendar/calendar_page.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/profile/presentation/pages/profile_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  DateTime inDays(int d) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(Duration(days: d));
  }

  Future<CalendarEvent?> nextFestival(List<CalendarEvent> events) async {
    final container = ProviderContainer(overrides: [
      calendarProvider.overrideWith((ref) => Stream.value(events)),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(calendarProvider, (_, __) {});
    addTearDown(sub.close);
    await container.read(calendarProvider.future);
    return container.read(nextFestivalProvider);
  }

  test('home leads with the festival in its season, else the planner',
      () async {
    final soon = await nextFestival([
      CalendarEvent(id: '1', name: 'Tihar', date: inDays(12)),
    ]);
    expect(soon?.name, 'Tihar');
    expect(
        await nextFestival([
          CalendarEvent(id: '1', name: 'Dashain', date: inDays(90)),
        ]),
        isNull);
  });

  testWidgets('a product card reads well to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const product = Product(
      id: 'p1',
      name: 'Brass diyo',
      description: '',
      price: 400,
      regularPrice: 500,
      salePrice: 400,
      category: 'Brass Items',
      images: [],
      stock: 20,
      sellerId: 's1',
      sellerName: 'Pasal',
      isActive: true,
      ratingAverage: 4.5,
      ratingCount: 12,
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(const AuthSession(uid: 'u1', email: 'a@b.c'))),
        cartRepositoryProvider.overrideWithValue(FakeCartRepository(const [])),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
                width: 150,
                height: ProductCard.heightFor(150),
                child: const ProductCard(product: product)),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // The card is one item to a screen reader: words, not "-20%" or a
    // bare struck-through number.
    expect(
        find.semantics.byLabel(RegExp(r'^20% off\nBrass diyo\nby Pasal\n'
            r'Rated 4\.5 from 12 reviews\nRs\.\s?400, was Rs\.\s?500$')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  for (final nepali in [false, true]) {
    testWidgets(
        'profile shortcuts fit a small phone in ${nepali ? 'Nepali' : 'English'}',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      L10n.nepali = nepali;
      addTearDown(() => L10n.nepali = false);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(const AuthSession(uid: 'u1', email: 'a@b.c'))),
          cartRepositoryProvider
              .overrideWithValue(FakeCartRepository(const [])),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: Locale(nepali ? 'ne' : 'en'),
          supportedLocales: const [Locale('en'), Locale('ne')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const ProfilePage(),
        ),
      ));
      await tester.pumpAndSettle();
      for (final key in [
        'profile-orders',
        'profile-wishlist',
        'profile-points'
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget);
      }
      expect(find.text(nepali ? 'पूजा र चाडपर्व' : 'Puja & festivals'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a second tap on Save does not save the address twice',
      (tester) async {
    final repo = _SlowAddresses();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(const AuthSession(uid: 'u1', email: 'a@b.c'))),
        addressRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const AddressesPage()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Recipient name'), 'Sita');
    await tester.enterText(
        find.widgetWithText(TextField, 'Phone number'), '9800000001');
    await tester.enterText(
        find.widgetWithText(TextField, 'Full address'), 'Baneshwor');
    final save = find.byKey(const ValueKey('address-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    await tester.tap(save, warnIfMissed: false);
    await tester.pump();
    expect(repo.adds, 1);
    repo.done.complete();
    await tester.pumpAndSettle();
    expect(save, findsNothing, reason: 'the sheet closes once saved');
  });
}

class _SlowAddresses extends FakeAddressRepository {
  _SlowAddresses() : super(const []);
  int adds = 0;
  final done = Completer<void>();

  @override
  Future<void> add(String uid, Address address) {
    adds++;
    return done.future;
  }
}
