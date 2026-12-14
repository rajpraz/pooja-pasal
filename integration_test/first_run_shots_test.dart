// Screenshots of the first-run screens (splash, then onboarding) as a new
// user sees them. Run with test_driver/integration_test.dart; set
// --dart-define=TOUR_THEME=dark for the dark theme.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pooja_pasal/app/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first run', (tester) async {
    const theme = String.fromEnvironment('TOUR_THEME', defaultValue: 'light');
    SharedPreferences.setMockInitialValues({'theme_mode': theme});
    await tester.pumpWidget(const ProviderScope(child: App()));

    Future<void> frames(int ms) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await frames(250);
    await binding.takeScreenshot('a_splash_early');
    await frames(1000);
    await binding.takeScreenshot('b_splash');
    await frames(4000);
    await binding.takeScreenshot('c_onboarding_1');
    for (final name in ['d_onboarding_2', 'e_onboarding_3']) {
      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
      await frames(1200);
      await binding.takeScreenshot(name);
    }
    expect(tester.takeException(), isNull);
  });
}
