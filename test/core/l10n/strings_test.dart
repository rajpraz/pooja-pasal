import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';

void main() {
  Future<S> stringsFor(WidgetTester tester, String language) async {
    late S s;
    await tester.pumpWidget(MaterialApp(
      locale: Locale(language),
      supportedLocales: const [Locale('en'), Locale('ne')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(builder: (context) {
        s = S.of(context);
        return const SizedBox();
      }),
    ));
    await tester.pumpAndSettle();
    return s;
  }

  testWidgets('English shows the AD date with the Bikram Sambat date',
      (tester) async {
    final s = await stringsFor(tester, 'en');
    expect(s.day(DateTime(2026, 12, 8)), 'Tue, 8 Dec 2026 (22 Mangsir 2083)');
    expect(s.money(1250), 'Rs.1,250');
  });

  testWidgets('Nepali leads with the BS date and uses Nepali digits',
      (tester) async {
    final s = await stringsFor(tester, 'ne');
    expect(s.isNepali, isTrue);
    // 1 Baishakh 2083 is the Nepali new year.
    expect(s.day(DateTime(2026, 4, 14)), contains('१ बैशाख २०८३'));
    expect(s.money(1250), 'रु.१,२५०');
    expect(s.addToCart, isNot('Add to Cart'));
  });

  test('digits convert only the numbers', () {
    expect(toNepaliDigits('10% / 2083'), '१०% / २०८३');
  });
}
