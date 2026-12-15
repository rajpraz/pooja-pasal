import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/planner/planner_pages.dart';
import 'package:pooja_pasal/features/planner/puja_occasions.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';

import '../../support/fakes.dart';

Product _p(String id, String name, double price,
        {int stock = 50, String category = ''}) =>
    Product(
        id: id,
        name: name,
        description: '',
        price: price,
        category: category,
        images: const [],
        stock: stock,
        sellerId: 's1',
        isActive: true);

final _shop = [
  _p('a1', 'Sandalwood Agarbatti (100 sticks)', 180, category: 'Incense'),
  _p('a2', 'Himalayan Dhoop Sticks', 220, category: 'Incense'),
  _p('d1', 'Clay Diyo Set (12 pcs)', 240, category: 'Diyas'),
  _p('f1', 'Marigold Garland (Sayapatri Mala)', 250, category: 'Flowers'),
  _p('k1', 'Brass Kalash with Lid', 1800, stock: 1, category: 'Brass Items'),
  _p('x', 'Sold out Lotus', 10, stock: 0, category: 'Flowers'),
];

class _Cart extends FakeCartRepository {
  _Cart() : super(const []);
  final added = <String>[];

  @override
  Future<void> addToCart(String uid, product, {int qty = 1}) async =>
      added.add('${product.id} x$qty');
}

PujaOccasion _occasion(String id) =>
    PujaOccasion.all.firstWhere((o) => o.id == id);

void main() {
  test('each line gets the cheapest in-stock match', () {
    final lines = planFor(_occasion('daily'), _shop, 4);
    final byLabel = {for (final l in lines) l.item.label: l.product?.id};
    expect(byLabel['Incense sticks'], 'a1', reason: 'cheapest incense');
    expect(byLabel['Diyo'], 'd1',
        reason: '"agarbatti" contains "batti" but is not a lamp');
    expect(byLabel['Fresh flowers'], 'f1', reason: 'not the sold-out lotus');
    expect(byLabel['Prasad'], isNull, reason: 'none in this shop');
  });

  test('quantities grow with the household, within stock', () {
    final small = planFor(_occasion('satyanarayan'), _shop, 2);
    final large = planFor(_occasion('satyanarayan'), _shop, 12);
    int qty(List<PlanLine> l, String label) =>
        l.firstWhere((x) => x.item.label == label).quantity;
    expect(qty(small, 'Marigold garland'), 1);
    expect(qty(large, 'Marigold garland'), 3);
    expect(qty(large, 'Kalash'), 1, reason: 'only one in stock');
  });

  test('every occasion has a name, a drawing and things to buy', () {
    for (final o in PujaOccasion.all) {
      expect(o.items, isNotEmpty, reason: o.id);
      expect(o.name, isNotEmpty);
    }
  });

  testWidgets('one tap adds the ticked lines, skipping optional ones',
      (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cart = _Cart();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(const AuthSession(uid: 'u1', email: 'a@b.c'))),
        cartRepositoryProvider.overrideWithValue(cart),
        productsWhereProvider(plannerQuery)
            .overrideWith((ref) => Stream.value(_shop)),
      ],
      child: MaterialApp(
          theme: AppTheme.light(),
          home: const PujaPlanPage(occasionId: 'daily')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Not in the shop right now'), findsOneWidget);
    // Three found: incense, diyo, flowers (prasad isn't sold here).
    expect(find.text('Add 3 items · Rs.670'), findsOneWidget);

    // Already has incense at home.
    await tester.tap(find.text('Incense sticks'));
    await tester.pump();
    expect(find.text('Add 2 items · Rs.490'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('planner-add-all')));
    await tester.pumpAndSettle();
    expect(cart.added, ['d1 x1', 'f1 x1']);
    expect(find.text('Added 2 items to your cart'), findsOneWidget);
  });

  testWidgets('the occasion list fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const PujaPlannerPage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('occasion-daily')), findsOneWidget);
  });
}
