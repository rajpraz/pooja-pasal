import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/admin/campaigns/festival_campaign_page.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/festival.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';

void main() {
  testWidgets('picking a festival suggests a code; fits a small phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        allFestivalsProvider.overrideWith((ref) => Stream.value(const [
              Festival(id: '1', name: 'Tihar'),
              Festival(id: '2', name: 'Dashain'),
            ])),
      ],
      child: MaterialApp(
          theme: AppTheme.light(), home: const FestivalCampaignPage()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('campaign-festival-Tihar')));
    await tester.pump();
    expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('campaign-code')))
            .controller!
            .text,
        'TIHAR10');
    expect(tester.takeException(), isNull);
  });
}
