import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/features/profile/presentation/pages/help_support_page.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/festival.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/home_banner.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/support_info.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';

void main() {
  group('Festival', () {
    test('parses the API shape', () {
      final f = Festival.fromJson({
        'id': 'f1',
        'name': 'Tihar',
        'tagline': 'Lights',
        'color': '#7A1E1E',
        'imageUrl': '',
        'sortOrder': 2,
        'isActive': true,
        'productCount': 5,
      });
      expect(f.name, 'Tihar');
      expect(f.productCount, 5);
      expect(f.displayColor, const Color(0xFF7A1E1E));
    });

    test('falls back to the same theme colour for the same name', () {
      const a = Festival(id: '1', name: 'Holi');
      const b = Festival(id: '2', name: 'Holi', color: 'not-a-colour');
      expect(a.displayColor, b.displayColor);
    });

    test('parseHexColor accepts #RRGGBB with or without # only', () {
      expect(parseHexColor('e8590c'), const Color(0xFFE8590C));
      expect(parseHexColor('#FFF'), isNull);
      expect(parseHexColor(''), isNull);
    });
  });

  test('HomeBanner and SupportInfo round-trip', () {
    const banner =
        HomeBanner(imageUrl: 'https://x/b.jpg', link: '/festivals/Tihar');
    expect(HomeBanner.fromJson(banner.toJson()).link, '/festivals/Tihar');

    final info = SupportInfo.fromJson({
      'email': 'help@shop.test',
      'phone': '',
      'hours': '9-5',
      'faqs': [
        {'question': 'Q?', 'answer': 'A.'},
        'junk',
      ],
    });
    expect(info.faqs.single.question, 'Q?');
    expect(SupportInfo.fromJson(info.toJson()).email, 'help@shop.test');
  });

  testWidgets('Help & Support shows the admin content and hides blank fields',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        supportInfoProvider.overrideWith((ref) =>
            Stream.value(const SupportInfo(
              email: 'help@shop.test',
              faqs: [
                Faq(question: 'How do returns work?', answer: 'Within 3 days.')
              ],
            ))),
      ],
      child: const MaterialApp(home: HelpSupportPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('How do returns work?'), findsOneWidget);
    expect(find.text('help@shop.test'), findsOneWidget);
    expect(find.text('Call us'), findsNothing); // no phone set

    await tester.tap(find.text('How do returns work?'));
    await tester.pumpAndSettle();
    expect(find.text('Within 3 days.'), findsOneWidget);
  });

  testWidgets(
      'Help & Support with nothing published shows a friendly empty state',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        supportInfoProvider
            .overrideWith((ref) => Stream.value(const SupportInfo())),
      ],
      child: const MaterialApp(home: HelpSupportPage()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Help is on the way'), findsOneWidget);
  });
}
