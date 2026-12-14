import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/pages/search_page.dart';
import 'package:pooja_pasal/features/products/presentation/providers/search_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

Product _p(String id, String name, double price, {int stock = 5}) => Product(
    id: id,
    name: name,
    description: '',
    price: price,
    category: 'Diyas',
    images: const [],
    stock: stock,
    sellerId: 's1',
    isActive: true);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> search(WidgetTester tester, List<Product> results) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        searchResultsProvider.overrideWith((ref) async => results),
        categoriesProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const SearchPage()),
    ));
    await tester.enterText(find.byType(TextField), 'diya');
    // Past the 400ms debounce.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  /// The product names in reading order (rows, then left to right).
  List<String> shownNames(WidgetTester tester) {
    final names = [
      for (final name in ['Clay Diya', 'Brass Diya', 'Silver Diya'])
        if (find.text(name).evaluate().isNotEmpty) name,
    ];
    Offset at(String n) => tester.getTopLeft(find.text(n));
    names.sort((a, b) => at(a).dy != at(b).dy
        ? at(a).dy.compareTo(at(b).dy)
        : at(a).dx.compareTo(at(b).dx));
    return names;
  }

  final products = [
    _p('1', 'Brass Diya', 900),
    _p('2', 'Clay Diya', 120),
    _p('3', 'Silver Diya', 2500, stock: 0),
  ];

  testWidgets('sorts by price both ways', (tester) async {
    await search(tester, products);
    expect(find.text('3 results'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sort-priceLow')));
    await tester.pumpAndSettle();
    expect(shownNames(tester), ['Clay Diya', 'Brass Diya', 'Silver Diya']);
    await tester.tap(find.byKey(const ValueKey('sort-priceHigh')));
    await tester.pumpAndSettle();
    expect(shownNames(tester), ['Silver Diya', 'Brass Diya', 'Clay Diya']);
  });

  testWidgets('"In stock" hides sold-out items', (tester) async {
    await search(tester, products);
    await tester.tap(find.byKey(const ValueKey('filter-in-stock')));
    await tester.pumpAndSettle();
    expect(find.text('2 results'), findsOneWidget);
    expect(find.text('Silver Diya'), findsNothing);
  });

  testWidgets('no results is not a dead end', (tester) async {
    await search(tester, const []);
    expect(find.text('No results for "diya"'), findsOneWidget);
    expect(find.text('Try a different keyword, or browse a category.'),
        findsOneWidget);
  });
}
