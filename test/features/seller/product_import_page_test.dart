import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/seller/products/presentation/pages/product_import_page.dart';

void main() {
  test('reads per-row problems from a failed import', () {
    expect(
        importProblems({
          'data': {
            'created': 0,
            'errors': [
              {'row': 3, 'message': 'Price must be a number.'},
              {'row': 5, 'message': 'Unknown category.'},
            ],
          },
        }),
        [(3, 'Price must be a number.'), (5, 'Unknown category.')]);
    expect(importProblems(null), isEmpty);
    expect(importProblems({'message': 'x'}), isEmpty);
  });

  testWidgets('shows the column format and fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child:
          MaterialApp(theme: AppTheme.light(), home: const ProductImportPage()),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('name,price,stock,category'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-pick')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
