// End-to-end tour of the real app on a device or simulator, against a
// running API. Taps through the buyer, seller and admin journeys and saves a
// screenshot at every step.
//
// Run against a local, seeded backend (never production: it places orders):
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/app_tour_test.dart \
//     --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
//
// Uses the seeded demo accounts (DatabaseSeeder): buyer@, seller@ and
// admin@poojapasal.test, password "password123".
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pooja_pasal/app/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

late IntegrationTestWidgetsFlutterBinding binding;
late WidgetTester t;
int _step = 0;

/// Pumps frames for [d] without waiting for animations to stop (the app has
/// polling streams and looping animations, so pumpAndSettle can hang).
Future<void> wait([Duration d = const Duration(seconds: 2)]) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Every visible text on screen, for the log.
List<String> visibleTexts() {
  final out = <String>{};
  for (final e in find.byType(Text).hitTestable().evaluate()) {
    final w = e.widget as Text;
    final s = (w.data ?? w.textSpan?.toPlainText() ?? '').trim();
    if (s.isNotEmpty) out.add(s.replaceAll('\n', ' '));
  }
  return out.toList();
}

/// Saves a screenshot and logs what the screen says and any exception.
Future<void> shot(String name) async {
  await wait(const Duration(milliseconds: 800));
  _step++;
  final id = '${_step.toString().padLeft(2, '0')}_$name';
  final error = t.takeException();
  // ignore: avoid_print
  print('QA|$id|${error == null ? 'ok' : 'EXCEPTION: $error'}|'
      '${visibleTexts().take(40).join(' ¦ ')}');
  await binding.takeScreenshot(id);
}

Future<bool> tapText(String text, {bool last = false}) async {
  final f = find.text(text).hitTestable();
  if (f.evaluate().isEmpty) {
    // ignore: avoid_print
    print('QA|MISSING|tap "$text"');
    return false;
  }
  await t.tap(last ? f.last : f.first);
  await wait();
  return true;
}

Future<bool> tapContaining(String text) async {
  final f = find.textContaining(text).hitTestable();
  if (f.evaluate().isEmpty) {
    // ignore: avoid_print
    print('QA|MISSING|tap containing "$text"');
    return false;
  }
  await t.tap(f.last);
  await wait();
  return true;
}

/// Drags the page up, a bit at a time, until [text] can be tapped (lazy
/// lists only build what is near the screen).
Future<void> scrollTo(String text) async {
  final size = t.view.physicalSize / t.view.devicePixelRatio;
  for (var i = 0; i < 12; i++) {
    final f = find.textContaining(text).hitTestable();
    if (f.evaluate().isNotEmpty) {
      // Mid-screen, clear of the floating bottom bar.
      await Scrollable.ensureVisible(f.evaluate().first, alignment: 0.4);
      await wait(const Duration(milliseconds: 400));
      return;
    }
    await t.dragFrom(Offset(size.width / 2, size.height * 0.6),
        Offset(0, -size.height * 0.35));
    await wait(const Duration(milliseconds: 600));
  }
  // ignore: avoid_print
  print('QA|MISSING|scroll to "$text"');
}

Future<void> logOut() async {
  await tapTooltip('Profile');
  await scrollTo('Logout');
  await tapText('Logout');
  final confirm = find.byKey(const ValueKey('logout-confirm'));
  if (confirm.evaluate().isNotEmpty) await t.tap(confirm);
  await wait(const Duration(seconds: 3));
}

Future<bool> tapTooltip(String tooltip) async {
  final f = find.byTooltip(tooltip).hitTestable();
  if (f.evaluate().isEmpty) {
    // ignore: avoid_print
    print('QA|MISSING|tooltip "$tooltip"');
    return false;
  }
  await t.tap(f.first);
  await wait();
  return true;
}

Future<void> logIn(String email) async {
  final fields = find.byType(TextField);
  await t.enterText(fields.at(0), email);
  await t.enterText(fields.at(1), 'password123');
  await t.testTextInput.receiveAction(TextInputAction.done);
  await wait(const Duration(milliseconds: 500));
  await tapText('Log in', last: true);
  await wait(const Duration(seconds: 4));
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app tour', (tester) async {
    t = tester;
    // --dart-define=TOUR_THEME=dark tours the dark theme.
    const theme = String.fromEnvironment('TOUR_THEME', defaultValue: 'light');
    SharedPreferences.setMockInitialValues({'theme_mode': theme});
    // --dart-define=TOUR_SIZE=small|tablet renders at another screen size,
    // so overflow on a small phone or odd layouts on a tablet show up.
    const size = String.fromEnvironment('TOUR_SIZE');
    if (size.isNotEmpty) {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size == 'small'
          ? const Size(640, 1136) // 320 x 568
          : const Size(2048, 2732); // 1024 x 1366
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(const ProviderScope(child: App()));
    await wait(const Duration(seconds: 5));
    await shot('first_launch');

    // Onboarding.
    await tapText('Next');
    await shot('onboarding_2');
    await tapText('Next');
    await shot('onboarding_3');
    // The last slide: new users go to sign-up; the tour has an account.
    await tapText('I already have an account');
    await shot('login');

    // Buyer.
    await logIn('buyer@poojapasal.test');
    await shot('buyer_home');
    await t.fling(find.byType(Scrollable).first, const Offset(0, -600), 1500);
    await wait();
    await shot('buyer_home_scrolled');
    await t.fling(find.byType(Scrollable).first, const Offset(0, 3000), 3000);
    await wait();

    await tapTooltip('Categories');
    await shot('buyer_categories');
    await tapTooltip('Cart');
    await shot('buyer_cart_empty');
    await tapTooltip('Wishlist');
    await shot('buyer_wishlist');
    await tapTooltip('Profile');
    await shot('buyer_profile');
    await scrollTo('Festival calendar');
    await tapText('Festival calendar');
    await shot('festival_calendar');
    await t.pageBack();
    await wait();
    await tapTooltip('Home');
    await scrollTo('Festival Collections');
    await tapText('Tihar');
    await shot('festival_page');
    await t.pageBack();
    await wait();
    // Back to the top of Home, where the search bar is.
    await t.fling(find.byType(Scrollable).first, const Offset(0, 4000), 4000);
    await wait();

    // Search and open a product.
    await tapText('Search for pooja items, brands...');
    await shot('buyer_search');
    final field = find.byType(TextField).hitTestable();
    if (field.evaluate().isNotEmpty) {
      await t.enterText(field.first, 'Agarbatti');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await wait(const Duration(seconds: 3));
    }
    await shot('buyer_search_results');
    await tapText('Sandalwood Agarbatti (100 sticks)');
    await shot('buyer_product');
    await tapText('Add to Cart');
    await shot('buyer_added');
    await t.pageBack();
    await wait();
    await t.pageBack();
    await wait();

    // Cart and checkout (cash on delivery).
    await tapTooltip('Cart');
    await shot('buyer_cart');
    await tapText('Proceed to Checkout');
    await wait(const Duration(seconds: 3));
    await shot('checkout_top');
    await scrollTo('Cash on Delivery');
    await tapText('Cash on Delivery');
    await shot('checkout_payment');
    await tapContaining('Place Order');
    await wait(const Duration(seconds: 5));
    await shot('order_placed');
    await tapText('Continue shopping');
    await tapTooltip('Profile');
    await tapText('My Orders');
    await wait(const Duration(seconds: 3));
    await shot('buyer_orders');
    await tapContaining('#');
    await wait();
    await shot('buyer_track_order');
    await t.pageBack();
    await wait();
    await t.pageBack();
    await wait();
    await logOut();
    await shot('after_logout');

    // Seller.
    await logIn('seller@poojapasal.test');
    await shot('seller_today');
    for (final tab in ['My Products', 'Orders', 'More']) {
      await tapTooltip(tab);
      await wait();
      await shot('seller_${tab.toLowerCase().replaceAll(' ', '_')}');
    }
    await tapTooltip('Orders');
    await tapContaining('Waiting to confirm (');
    await shot('seller_pending');
    await tapContaining('Confirm order');
    await wait(const Duration(seconds: 3));
    await shot('seller_order_advanced');
    await tapTooltip('More');
    // Top to bottom, scrolling to each, so it works on a short screen too.
    for (final tool in ['Counter sales', 'Payouts', 'Sales report']) {
      await scrollTo(tool);
      if (!await tapText(tool)) continue;
      await wait(const Duration(seconds: 3));
      await shot('seller_${tool.toLowerCase().replaceAll(' ', '_')}');
      await t.pageBack();
      await wait();
    }
    await scrollTo('Logout');
    await tapText('Logout');
    final confirm = find.byKey(const ValueKey('logout-confirm'));
    if (confirm.evaluate().isNotEmpty) await t.tap(confirm);
    await wait(const Duration(seconds: 3));

    // Admin.
    await logIn('admin@poojapasal.test');
    await shot('admin_home');
    await t.fling(find.byType(Scrollable).first, const Offset(0, -700), 1500);
    await wait();
    await shot('admin_home_scrolled');
    for (final tab in ['Orders', 'Products', 'Sellers', 'More']) {
      await tapTooltip(tab);
      await wait(const Duration(seconds: 3));
      await shot('admin_${tab.toLowerCase()}');
    }
  });
}
