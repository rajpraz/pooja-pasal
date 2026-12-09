import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/security/biometric_lock.dart';
import 'package:pooja_pasal/core/security/lock_screen.dart';
import 'package:pooja_pasal/features/auth/domain/entities/app_user.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/splash_page.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/biometric_prompts.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/confirm_sign_out.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

class FakeBiometrics implements BiometricAuthenticator {
  FakeBiometrics({this.available = true, this.passes = true});

  bool available;
  bool passes;
  int prompts = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return passes;
  }
}

class _Auth extends FakeAuthRepository {
  _Auth(super.session);

  int signOuts = 0;

  @override
  Future<AppUser?> getUserDoc(String uid) async => const AppUser(
      uid: 'u1',
      name: 'Sita',
      email: 'a@b.c',
      phone: '1',
      role: 'buyer',
      address: '');

  @override
  Future<void> signOut() async => signOuts++;
}

const _session = AuthSession(uid: 'u1', email: 'a@b.c');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester, Widget home,
      {required FakeBiometrics bio,
      _Auth? auth,
      List<Override> overrides = const []}) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => home),
      GoRoute(
          path: RouteNames.home, builder: (_, __) => const Text('HOME PAGE')),
      GoRoute(
          path: RouteNames.login, builder: (_, __) => const Text('LOGIN PAGE')),
      GoRoute(
          path: RouteNames.onboarding,
          builder: (_, __) => const Text('ONBOARDING')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth ?? _Auth(_session)),
        biometricAuthenticatorProvider.overrideWithValue(bio),
        ...overrides,
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
  }

  group('settings', () {
    testWidgets('turning it on needs the phone to accept first',
        (tester) async {
      final bio = FakeBiometrics(passes: false);
      await pump(tester, const Scaffold(body: BiometricSwitch()), bio: bio);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('biometric-switch')));
      await tester.pumpAndSettle();
      expect(await BiometricSettings.isEnabled(), isFalse,
          reason: 'a failed check must not lock the user in');

      bio.passes = true;
      await tester.tap(find.byKey(const ValueKey('biometric-switch')));
      await tester.pumpAndSettle();
      expect(await BiometricSettings.isEnabled(), isTrue);
    });

    testWidgets('a phone without fingerprint or face shows no switch',
        (tester) async {
      await pump(tester, const Scaffold(body: BiometricSwitch()),
          bio: FakeBiometrics(available: false));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('biometric-switch')), findsNothing);
    });
  });

  group('after signing in', () {
    Widget host() => Scaffold(
        body: Builder(
            builder: (context) => TextButton(
                onPressed: () => offerBiometricUnlock(context),
                child: const Text('offer'))));

    testWidgets('offers once, and turns on when accepted', (tester) async {
      await pump(tester, host(), bio: FakeBiometrics());
      await tester.tap(find.text('offer'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('enable-biometric')));
      await tester.pumpAndSettle();
      expect(await BiometricSettings.isEnabled(), isTrue);

      // Never asks again.
      await tester.tap(find.text('offer'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('enable-biometric')), findsNothing);
    });

    testWidgets('"Not now" is remembered and nothing turns on', (tester) async {
      await pump(tester, host(), bio: FakeBiometrics());
      await tester.tap(find.text('offer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(await BiometricSettings.isEnabled(), isFalse);
      expect(await BiometricSettings.wasOffered(), isTrue);
    });

    testWidgets('says nothing on a phone without biometrics', (tester) async {
      await pump(tester, host(), bio: FakeBiometrics(available: false));
      await tester.tap(find.text('offer'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('the splash screen', () {
    testWidgets('opens straight away when unlock is off', (tester) async {
      final bio = FakeBiometrics();
      await pump(tester, const SplashPage(), bio: bio);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('HOME PAGE'), findsOneWidget);
      expect(bio.prompts, 0);
    });

    testWidgets('asks first when unlock is on, then opens', (tester) async {
      await BiometricSettings.setEnabled(true);
      final bio = FakeBiometrics(passes: false);
      await pump(tester, const SplashPage(), bio: bio);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('unlock-button')), findsOneWidget);
      expect(find.text('HOME PAGE'), findsNothing,
          reason: 'must not open before the check passes');

      bio.passes = true;
      await tester.tap(find.byKey(const ValueKey('unlock-button')));
      await tester.pumpAndSettle();
      expect(find.text('HOME PAGE'), findsOneWidget);
    });

    testWidgets('"use password" signs out and opens the login page',
        (tester) async {
      await BiometricSettings.setEnabled(true);
      final auth = _Auth(_session);
      await pump(tester, const SplashPage(),
          bio: FakeBiometrics(passes: false), auth: auth);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byKey(const ValueKey('use-password')));
      await tester.pumpAndSettle();
      expect(auth.signOuts, 1);
      expect(find.text('LOGIN PAGE'), findsOneWidget);
      expect(await BiometricSettings.isEnabled(), isFalse,
          reason: 'signing out forgets the choice');
    });

    testWidgets('a signed-out visitor sees onboarding, never a prompt',
        (tester) async {
      await BiometricSettings.setEnabled(true);
      final bio = FakeBiometrics();
      await pump(tester, const SplashPage(), bio: bio, auth: _Auth(null));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('ONBOARDING'), findsOneWidget);
      expect(bio.prompts, 0);
    });

    testWidgets('shows the logo and fits a small phone', (tester) async {
      await pump(tester, const SplashPage(), bio: FakeBiometrics());
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byType(Image), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });
  });

  group('coming back to the app', () {
    late DateTime clock;

    Future<FakeBiometrics> openGate(WidgetTester tester,
        {bool enabled = true, AuthSession? session = _session}) async {
      await BiometricSettings.setEnabled(enabled);
      final bio = FakeBiometrics(passes: false);
      clock = DateTime(2026, 12, 9, 10);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_Auth(session)),
          biometricAuthenticatorProvider.overrideWithValue(bio),
          authStateProvider.overrideWith((ref) => Stream.value(session)),
        ],
        child: MaterialApp(
            theme: AppTheme.light(),
            home: BiometricGate(
                now: () => clock, child: const Scaffold(body: Text('SECRET')))),
      ));
      await tester.pumpAndSettle();
      return bio;
    }

    Future<void> leaveFor(WidgetTester tester, Duration away) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      clock = clock.add(away);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    testWidgets('a short trip does not lock', (tester) async {
      await openGate(tester);
      await leaveFor(tester, const Duration(seconds: 20));
      expect(find.byKey(const ValueKey('unlock-button')), findsNothing);
    });

    testWidgets('a long trip locks, and the phone check opens it again',
        (tester) async {
      final bio = await openGate(tester);
      await leaveFor(tester, const Duration(minutes: 2));
      expect(find.byKey(const ValueKey('unlock-button')), findsOneWidget);
      expect(bio.prompts, 1, reason: 'asks by itself');

      bio.passes = true;
      await tester.tap(find.byKey(const ValueKey('unlock-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('unlock-button')), findsNothing);
      expect(find.text('SECRET'), findsOneWidget);
    });

    testWidgets('never locks when the setting is off', (tester) async {
      await openGate(tester, enabled: false);
      await leaveFor(tester, const Duration(minutes: 5));
      expect(find.byKey(const ValueKey('unlock-button')), findsNothing);
    });

    testWidgets('never locks a signed-out app', (tester) async {
      await openGate(tester, session: null);
      await leaveFor(tester, const Duration(minutes: 5));
      expect(find.byKey(const ValueKey('unlock-button')), findsNothing);
    });
  });

  group('logging out', () {
    Widget host(_Auth auth) => Scaffold(
        body: Consumer(
            builder: (context, ref, _) => TextButton(
                onPressed: () => confirmSignOut(context, ref),
                child: const Text('Log out now'))));

    testWidgets('asks first, and Cancel keeps you signed in', (tester) async {
      final auth = _Auth(_session);
      await pump(tester, host(auth), bio: FakeBiometrics(), auth: auth);
      await tester.tap(find.text('Log out now'));
      await tester.pumpAndSettle();
      expect(find.text('Log out?'), findsOneWidget);
      expect(auth.signOuts, 0, reason: 'nothing happens before the answer');

      await tester.tap(find.byKey(const ValueKey('logout-cancel')));
      await tester.pumpAndSettle();
      expect(auth.signOuts, 0);
      expect(find.text('LOGIN PAGE'), findsNothing);
    });

    testWidgets('confirming signs out and opens the login page',
        (tester) async {
      final auth = _Auth(_session);
      await pump(tester, host(auth), bio: FakeBiometrics(), auth: auth);
      await tester.tap(find.text('Log out now'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('logout-confirm')));
      await tester.pumpAndSettle();
      expect(auth.signOuts, 1);
      expect(find.text('LOGIN PAGE'), findsOneWidget);
    });
  });
}
