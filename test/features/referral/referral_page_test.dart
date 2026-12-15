import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/referral/referral_page.dart';

void main() {
  test('reads the invite summary', () {
    final s = ReferralSummary.fromJson(const {
      'code': 'PPAB12CD',
      'reward': 100,
      'minimumOrder': 500,
      'invited': 2,
      'rewarded': 1,
      'canClaim': false,
      'coupons': [
        {
          'code': 'THANKS-XYZ',
          'amount': 100,
          'minimumOrder': 500,
          'expiresAt': '2027-03-01T00:00:00Z'
        },
      ],
    });
    expect(s.code, 'PPAB12CD');
    expect(s.coupons.single.code, 'THANKS-XYZ');
    expect(s.coupons.single.expiresAt, isNotNull);
  });

  testWidgets('shows the code, rewards and friend-code box on a small phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        referralProvider.overrideWith((ref) async => ReferralSummary(
              code: 'PPAB12CD',
              reward: 100,
              minimumOrder: 500,
              invited: 1,
              rewarded: 1,
              canClaim: true,
              coupons: [
                RewardCoupon('THANKS-XYZ', 100, 500, DateTime(2027, 3, 2)),
              ],
            )),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const ReferralPage()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('PPAB12CD'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('THANKS-XYZ'), 100,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('THANKS-XYZ'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('referral-friend-code')), 100,
        scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const ValueKey('referral-claim')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
