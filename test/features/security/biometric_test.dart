import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/core/errors/app_exception.dart';
import 'package:pooja_pasal/core/security/biometric_lock.dart';
import 'package:pooja_pasal/core/security/lock_screen.dart';
import 'package:pooja_pasal/features/auth/domain/entities/app_user.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/login_page.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/splash_page.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/biometric_prompts.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/confirm_sign_out.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

class FakeBiometrics extends BiometricAuthenticator {
  FakeBiometrics(
      {this.available = true,
      this.passes = true,
      this.failWith = BiometricResult.cancelled,
      this.biometricKind = BiometricKind.fingerprint});

  bool available;
  bool passes;

  /// What a check that doesn't pass returns.
  BiometricResult failWith;
  BiometricKind biometricKind;
  int prompts = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<BiometricKind> kind() async => biometricKind;

  @override
  Future<BiometricResult> check(String reason) async {
    prompts++;
    return passes ? BiometricResult.success : failWith;
  }
}

class _Auth extends FakeAuthRepository {
  _Auth(super.session);

  int signOuts = 0;
  final signIns = <String>[];
  bool wrongPassword = false;

  /// Makes sign-in fail with this API error code instead.
  String? signInError;
  void Function()? afterSignIn;

  @override
  Future<void> signIn(
      {required String email,
      required String password,
      bool rememberMe = true}) async {
    if (wrongPassword) {
      throw const AuthException(
          'invalid-credentials', 'Incorrect email or password.');
    }
    if (signInError != null) {
      throw AuthException(signInError!, 'Could not connect.');
    }
    signIns.add('$email/$password');
    // The router leaves the login page as soon as someone is signed in.
    afterSignIn?.call();
  }

  /// Device tokens the server handed out, and the ones it has revoked.
  final issued = <String>[];
  final revoked = <String>{};
  bool issueFails = false;

  @override
  Future<String> issueDeviceLogin() async {
    if (issueFails) {
      throw const AuthException('unavailable', 'Could not connect.');
    }
    final token = 'tok${issued.length + 1}';
    issued.add(token);
    return token;
  }

  @override
  Future<void> signInWithDeviceToken(String deviceToken) async {
    if (revoked.contains(deviceToken)) {
      throw const AuthException('device-login-revoked',
          'This phone is no longer set up for fingerprint login.');
    }
    if (signInError != null) {
      throw AuthException(signInError!, 'Could not connect.');
    }
    signIns.add('device:$deviceToken');
    afterSignIn?.call();
  }

  @override
  Future<void> revokeDeviceLogin(String deviceToken) async =>
      revoked.add(deviceToken);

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

class _AlreadyChecked extends StartupCheckedController {
  @override
  bool build() => true;
}

const _session = AuthSession(uid: 'u1', email: 'a@b.c');

/// What turning biometric on leaves behind: a device token, no password.
Future<void> _turnedOn() async {
  await SavedLogin.save('a@b.c', 'tok-saved');
  await BiometricSettings.setEnabled(true);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> pump(WidgetTester tester, Widget home,
      {required FakeBiometrics bio,
      _Auth? auth,
      Size size = const Size(400, 800),
      List<Override> overrides = const []}) async {
    tester.view.physicalSize = size;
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
    Future<void> flip(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('biometric-switch')));
      await tester.pumpAndSettle();
    }

    testWidgets('turning it on needs the phone to accept, then keeps a token',
        (tester) async {
      final bio = FakeBiometrics(passes: false);
      final auth = _Auth(_session);
      await pump(tester, const Scaffold(body: BiometricSwitch()),
          bio: bio, auth: auth);
      await tester.pumpAndSettle();

      await flip(tester);
      expect(await BiometricSettings.isEnabled(), isFalse,
          reason: 'a failed check must not turn it on');
      expect(await SavedLogin.read(), isNull);
      expect(auth.issued, isEmpty, reason: 'no token before the check');

      bio.passes = true;
      await flip(tester);
      expect(await BiometricSettings.isEnabled(), isTrue);
      final saved = await SavedLogin.read();
      expect(saved?.deviceToken, 'tok1');
      expect(saved?.legacyPassword, isNull);
      expect(find.byKey(const ValueKey('save-login-password')), findsNothing,
          reason: 'no password is asked for, or kept');
    });

    testWidgets('if the server can\'t issue a token, it stays off',
        (tester) async {
      final auth = _Auth(_session)..issueFails = true;
      await pump(tester, const Scaffold(body: BiometricSwitch()),
          bio: FakeBiometrics(), auth: auth);
      await tester.pumpAndSettle();
      await flip(tester);
      expect(await BiometricSettings.isEnabled(), isFalse);
      expect(await SavedLogin.read(), isNull);
      expect(find.text('Could not turn on biometric unlock'), findsOneWidget);
    });

    testWidgets('cancelling the prompt stays quiet; a lockout explains',
        (tester) async {
      final bio = FakeBiometrics(passes: false);
      await pump(tester, const Scaffold(body: BiometricSwitch()), bio: bio);
      await tester.pumpAndSettle();
      await flip(tester);
      expect(find.text('Could not turn on biometric unlock'), findsNothing);

      bio.failWith = BiometricResult.lockedOut;
      await flip(tester);
      expect(find.textContaining('Too many attempts'), findsOneWidget);
      expect(await BiometricSettings.isEnabled(), isFalse);
    });

    testWidgets('turning it off forgets the token and revokes it',
        (tester) async {
      await _turnedOn();
      final auth = _Auth(_session);
      await pump(tester, const Scaffold(body: BiometricSwitch()),
          bio: FakeBiometrics(), auth: auth);
      await tester.pumpAndSettle();
      await flip(tester);
      expect(await BiometricSettings.isEnabled(), isFalse);
      expect(await SavedLogin.read(), isNull);
      expect(auth.revoked, {'tok-saved'});
    });

    test('"on" without a saved login is not on, and is reset', () async {
      SharedPreferences.setMockInitialValues({'biometric_unlock': true});
      expect(await BiometricSettings.isEnabled(), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('biometric_unlock'), isNull);
    });

    testWidgets(
        'a phone with no screen lock shows the switch, disabled, with why',
        (tester) async {
      await pump(tester, const Scaffold(body: BiometricSwitch()),
          bio: FakeBiometrics(available: false));
      await tester.pumpAndSettle();
      final tile = tester.widget<SwitchListTile>(
          find.byKey(const ValueKey('biometric-switch')));
      expect(tile.onChanged, isNull);
      expect(find.textContaining('Set up a fingerprint'), findsOneWidget);
    });
  });

  group('the splash screen', () {
    testWidgets('opens straight away when unlock is off', (tester) async {
      final bio = FakeBiometrics();
      await pump(tester, const SplashPage(), bio: bio);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('HOME PAGE'), findsOneWidget);
      expect(bio.prompts, 0);
    });

    testWidgets('asks first when unlock is on, then opens', (tester) async {
      await _turnedOn();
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

    testWidgets(
        'a second pass through the splash (after signing in) never asks',
        (tester) async {
      await _turnedOn();
      final bio = FakeBiometrics();
      await pump(tester, const SplashPage(), bio: bio, overrides: [
        startupCheckedProvider.overrideWith(_AlreadyChecked.new),
      ]);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(bio.prompts, 0);
      expect(find.text('HOME PAGE'), findsOneWidget);
    });

    testWidgets('"use password" signs out and opens the login page',
        (tester) async {
      await _turnedOn();
      final auth = _Auth(_session);
      await pump(tester, const SplashPage(),
          bio: FakeBiometrics(passes: false), auth: auth);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byKey(const ValueKey('use-password')));
      await tester.pumpAndSettle();
      expect(auth.signOuts, 1);
      expect(find.text('LOGIN PAGE'), findsOneWidget);
      expect(await BiometricSettings.isEnabled(), isTrue,
          reason: 'logging out keeps fingerprint login on');
    });

    testWidgets('a signed-out visitor sees onboarding, never a prompt',
        (tester) async {
      await _turnedOn();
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

  group('where the setting is kept', () {
    test('in secure storage, not plain preferences', () async {
      await _turnedOn();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('biometric_unlock'), isNull);
      expect(await const FlutterSecureStorage().read(key: 'biometric_unlock'),
          'true');
      expect(await BiometricSettings.isEnabled(), isTrue);
    });

    test('a switch-off written to preferences does not unlock', () async {
      await _turnedOn();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('biometric_unlock', false);
      expect(await BiometricSettings.isEnabled(), isTrue);
    });

    test('an older build\'s setting is moved over, login kept', () async {
      // The previous build: switch in preferences, login in the Keychain.
      SharedPreferences.setMockInitialValues({'biometric_unlock': true});
      FlutterSecureStorage.setMockInitialValues({
        'biometric_login_email': 'a@b.c',
        'biometric_login_password': 'secret1',
      });
      expect(await BiometricSettings.isEnabled(), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('biometric_unlock'), isNull);
      expect((await SavedLogin.read())?.legacyPassword, 'secret1',
          reason: 'kept until the next fingerprint login swaps it');
    });

    test('a fresh install drops the password a previous install left',
        () async {
      // The Keychain kept these through an uninstall; preferences did not.
      FlutterSecureStorage.setMockInitialValues({
        'biometric_unlock': 'true',
        'biometric_login_email': 'a@b.c',
        'biometric_login_password': 'secret1',
      });
      expect(await BiometricSettings.isEnabled(), isFalse);
      expect(await SavedLogin.read(), isNull);
      expect(
          await const FlutterSecureStorage()
              .read(key: 'biometric_login_password'),
          isNull);
    });
  });

  group('coming back to the app', () {
    late DateTime clock;

    Future<FakeBiometrics> openGate(WidgetTester tester,
        {bool enabled = true, AuthSession? session = _session}) async {
      if (enabled) await _turnedOn();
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

    testWidgets('while locked, screen readers and taps miss the app',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await openGate(tester);
      expect(find.semantics.byLabel('SECRET'), findsOneWidget);
      await leaveFor(tester, const Duration(minutes: 2));
      expect(find.semantics.byLabel('SECRET'), findsNothing);
      semantics.dispose();
    });

    testWidgets('a lockout is explained on the lock screen', (tester) async {
      final bio = await openGate(tester);
      bio.failWith = BiometricResult.lockedOut;
      await leaveFor(tester, const Duration(minutes: 2));
      await tester.tap(find.byKey(const ValueKey('unlock-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lock-error')), findsOneWidget);
      expect(find.textContaining('Too many attempts'), findsOneWidget);
    });

    testWidgets('a cancel says nothing', (tester) async {
      await openGate(tester);
      await leaveFor(tester, const Duration(minutes: 2));
      expect(find.byKey(const ValueKey('lock-error')), findsNothing);
    });

    testWidgets('never locks when the setting is off', (tester) async {
      await openGate(tester, enabled: false);
      await leaveFor(tester, const Duration(minutes: 5));
      expect(find.byKey(const ValueKey('unlock-button')), findsNothing);
    });

    testWidgets('hides the app in the app switcher, shows it on return',
        (tester) async {
      await openGate(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byKey(const ValueKey('privacy-cover')), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.byKey(const ValueKey('privacy-cover')), findsNothing);
      expect(find.text('SECRET'), findsOneWidget);
    });

    testWidgets('no cover when the setting is off', (tester) async {
      await openGate(tester, enabled: false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byKey(const ValueKey('privacy-cover')), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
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

  group('logging in after logout', () {
    testWidgets('opening the page never asks by itself; the button does',
        (tester) async {
      await _turnedOn();
      final auth = _Auth(_session);
      final bio = FakeBiometrics();
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: bio, auth: auth);
      await tester.pumpAndSettle();
      expect(bio.prompts, 0, reason: 'logging out must not ask right away');
      expect(auth.signIns, isEmpty);

      await tester.tap(find.byKey(const ValueKey('biometric-login')));
      await tester.pumpAndSettle();
      expect(bio.prompts, 1);
      expect(auth.signIns, ['device:tok-saved'],
          reason: 'signs in with the device token, not a password');
      expect(find.text('HOME PAGE'), findsOneWidget);
    });

    testWidgets('a failed check just leaves the button to try again',
        (tester) async {
      await _turnedOn();
      final auth = _Auth(_session);
      final bio = FakeBiometrics(passes: false);
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: bio, auth: auth);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('biometric-login')));
      await tester.pumpAndSettle();
      expect(bio.prompts, 1);
      expect(auth.signIns, isEmpty);
      expect(find.byKey(const ValueKey('biometric-login')), findsOneWidget);
    });

    testWidgets(
        'tapping it with nothing saved: password once, then in, then on',
        (tester) async {
      final bio = FakeBiometrics();
      final auth = _Auth(_session);
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: bio, auth: auth);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'a@b.c');
      await tester.tap(find.byKey(const ValueKey('biometric-login')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('first-biometric-password')), 'pw12345');
      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(auth.signIns, ['a@b.c/pw12345']);
      final saved = await SavedLogin.read();
      expect(saved?.deviceToken, 'tok1');
      expect(saved?.legacyPassword, isNull, reason: 'the password is not kept');
      expect(await BiometricSettings.isEnabled(), isTrue);
    });

    testWidgets(
        'turning it on still finishes when the router leaves the page first',
        (tester) async {
      final gone = ValueNotifier(false);
      final auth = _Auth(_session)..afterSignIn = () => gone.value = true;
      final bio = FakeBiometrics();
      await pump(
          tester,
          ValueListenableBuilder<bool>(
              valueListenable: gone,
              builder: (_, isGone, __) =>
                  isGone ? const Text('MOVED ON') : const LoginPage()),
          size: const Size(900, 1600),
          bio: bio,
          auth: auth);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'a@b.c');
      await tester.tap(find.byKey(const ValueKey('biometric-login')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('first-biometric-password')), 'pw12345');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(bio.prompts, 1, reason: 'asked once, not again');
      expect(await BiometricSettings.isEnabled(), isTrue);
      expect((await SavedLogin.read())?.deviceToken, 'tok1');
    });

    testWidgets('a revoked token (password changed) is forgotten',
        (tester) async {
      await _turnedOn();
      final auth = _Auth(_session)..revoked.add('tok-saved');
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: FakeBiometrics(), auth: auth);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('biometric-login')));
      await tester.pumpAndSettle();
      expect(await SavedLogin.read(), isNull);
      expect(find.textContaining('no longer set up'), findsOneWidget);
    });

    testWidgets('a password saved by an older build is swapped for a token',
        (tester) async {
      SharedPreferences.setMockInitialValues({'biometric_unlock': true});
      FlutterSecureStorage.setMockInitialValues({
        'biometric_login_email': 'a@b.c',
        'biometric_login_password': 'secret1',
      });
      final auth = _Auth(_session);
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: FakeBiometrics(), auth: auth);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('biometric-login')));
      await tester.pumpAndSettle();
      expect(auth.signIns, ['a@b.c/secret1']);
      final saved = await SavedLogin.read();
      expect(saved?.deviceToken, 'tok1');
      expect(
          await const FlutterSecureStorage()
              .read(key: 'biometric_login_password'),
          isNull,
          reason: 'the password leaves the phone');
    });

    testWidgets('an older build\'s password that changed is forgotten',
        (tester) async {
      SharedPreferences.setMockInitialValues({'biometric_unlock': true});
      FlutterSecureStorage.setMockInitialValues({
        'biometric_login_email': 'a@b.c',
        'biometric_login_password': 'old',
      });
      final auth = _Auth(_session)..wrongPassword = true;
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: FakeBiometrics(), auth: auth);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('biometric-login')));
      await tester.pumpAndSettle();
      expect(await SavedLogin.read(), isNull);
    });

    for (final code in [
      'unavailable',
      'deadline-exceeded',
      'resource-exhausted'
    ]) {
      testWidgets('no connection ($code) keeps the saved login',
          (tester) async {
        await _turnedOn();
        final auth = _Auth(_session)..signInError = code;
        await pump(tester, const LoginPage(),
            size: const Size(900, 1600), bio: FakeBiometrics(), auth: auth);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('biometric-login')));
        await tester.pumpAndSettle();
        expect((await SavedLogin.read())?.deviceToken, 'tok-saved');
        expect(await BiometricSettings.isEnabled(), isTrue);
        expect(find.byKey(const ValueKey('biometric-login')), findsOneWidget);
      });
    }

    testWidgets('a phone with no screen lock has no button', (tester) async {
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: FakeBiometrics(available: false));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('biometric-login')), findsNothing);
    });

    testWidgets('"use a different account" forgets it', (tester) async {
      await _turnedOn();
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: FakeBiometrics(passes: false));
      await tester.pumpAndSettle();
      await tester
          .ensureVisible(find.byKey(const ValueKey('different-account')));
      await tester.tap(find.byKey(const ValueKey('different-account')));
      await tester.pumpAndSettle();
      expect(await SavedLogin.read(), isNull);
      expect(await BiometricSettings.isEnabled(), isFalse);
      expect(find.byKey(const ValueKey('different-account')), findsNothing);
    });

    testWidgets('a password login never asks about fingerprint',
        (tester) async {
      final auth = _Auth(_session);
      final bio = FakeBiometrics();
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: bio, auth: auth);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'a@b.c');
      await tester.enterText(find.byType(TextFormField).at(1), 'pw12345');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(bio.prompts, 0);
      expect(find.text('HOME PAGE'), findsOneWidget);
      expect(await BiometricSettings.isEnabled(), isFalse,
          reason: 'only turned on by choice');
    });

    testWidgets('a password login gets a fresh token (the old may be revoked)',
        (tester) async {
      await _turnedOn();
      final auth = _Auth(_session);
      await pump(tester, const LoginPage(),
          size: const Size(900, 1600), bio: FakeBiometrics(), auth: auth);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'a@b.c');
      await tester.enterText(find.byType(TextFormField).at(1), 'newpw99');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect((await SavedLogin.read())?.deviceToken, 'tok1');
    });
  });

  group('lock screen', () {
    testWidgets('follows dark mode', (tester) async {
      AppColors.use(AppPalette.dark);
      addTearDown(() => AppColors.use(AppPalette.light));
      await tester.pumpWidget(ProviderScope(
        overrides: [
          biometricAuthenticatorProvider
              .overrideWithValue(FakeBiometrics(passes: false)),
        ],
        child: MaterialApp(
            theme: AppTheme.dark(),
            home: LockScreen(onUnlocked: () {}, onUsePassword: () async {})),
      ));
      await tester.pumpAndSettle();
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppPalette.dark.background);
      final title = tester.widget<Text>(find.text('Pooja Pasal is locked'));
      expect(title.style?.color, AppPalette.dark.text);
    });
  });

  test('phone errors map to what the user is told', () {
    BiometricResult r(LocalAuthExceptionCode c) =>
        LocalAuthBiometrics.resultFor(c);
    expect(r(LocalAuthExceptionCode.userCanceled), BiometricResult.cancelled);
    expect(r(LocalAuthExceptionCode.systemCanceled), BiometricResult.cancelled);
    expect(
        r(LocalAuthExceptionCode.temporaryLockout), BiometricResult.lockedOut);
    expect(
        r(LocalAuthExceptionCode.biometricLockout), BiometricResult.lockedOut);
    expect(
        r(LocalAuthExceptionCode.noCredentialsSet), BiometricResult.notSetUp);
    expect(r(LocalAuthExceptionCode.deviceError), BiometricResult.failed);
    expect(biometricResultMessage(BiometricResult.cancelled), isNull);
    expect(biometricResultMessage(BiometricResult.success), isNull);
  });
}
